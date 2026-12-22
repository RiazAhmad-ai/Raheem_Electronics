import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/formatters.dart';
import '../../domain/models/product.dart';
import '../../services/csv_export_service.dart';
import '../../services/receipt_pdf_service.dart';
import '../../state/shop_controller.dart';
import '../shortcuts/app_shortcuts.dart';
import '../theme/app_theme.dart';
import '../widgets/app_search_field.dart';
import '../widgets/category_filter_bar.dart';
import '../widgets/product_badges.dart';
import '../widgets/product_form_dialog.dart';
import '../widgets/product_image.dart';
import '../widgets/product_sort_dropdown.dart';
import '../widgets/security_pin_dialog.dart';
import '../widgets/view_mode_toggle.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({
    super.key,
    required this.controller,
    this.shortcutDispatcher,
  });

  final ShopController controller;
  final ShortcutDispatcher? shortcutDispatcher;

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  late final TextEditingController _searchController;
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: widget.controller.inventorySearchQuery,
    );
    widget.shortcutDispatcher?.register(this, {
      ShortcutAction.focusSearch: _focusSearch,
      ShortcutAction.createNew: _openAddDialog,
      ShortcutAction.toggleView: () => widget.controller.setInventoryGridView(
        !widget.controller.isInventoryGridView,
      ),
    });
  }

  @override
  void dispose() {
    widget.shortcutDispatcher?.unregister(this);
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _focusSearch() {
    _searchFocusNode.requestFocus();
    _searchController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _searchController.text.length,
    );
  }

  Future<void> _exportInventoryCsv() async {
    final path = await CsvExportService.exportProducts(
      widget.controller.allProducts,
    );
    if (path != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Inventory exported to: $path'),
          backgroundColor: AppTheme.primary,
        ),
      );
    }
  }

  Future<void> _printBarcode(Product product) async {
    await ReceiptPdfService.printBarcodeLabel(
      product,
      shopName: widget.controller.billSettings.effectiveShopName,
    );
  }

  Future<void> _openStockInDialog(Product product) async {
    final qtyCtrl = TextEditingController(text: '10');
    final costCtrl = TextEditingController(
      text: product.costPrice > 0
          ? (product.costPrice == product.costPrice.roundToDouble()
                ? product.costPrice.toInt().toString()
                : product.costPrice.toStringAsFixed(2))
          : '',
    );
    final supplierCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    String? errorText;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.move_to_inbox_rounded, color: AppTheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Stock-In: ${product.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Current Stock: ${product.quantity} pcs',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Quantity to Add *',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: costCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d{0,2}'),
                          ),
                        ],
                        decoration: const InputDecoration(
                          labelText: 'Purchase Cost / Unit',
                          prefixText: 'Rs. ',
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: supplierCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Supplier / Dealer Name (Optional)',
                    hintText: 'e.g. Hall Road Distributor',
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Invoice / Notes (Optional)',
                    isDense: true,
                  ),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    errorText!,
                    style: TextStyle(
                      color: Colors.red.shade700,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () {
                final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
                if (qty <= 0) {
                  setDialogState(
                    () => errorText = 'Enter a valid quantity (> 0).',
                  );
                  return;
                }
                Navigator.of(ctx).pop(true);
              },
              icon: const Icon(Icons.check_rounded, size: 18),
              label: const Text('Record Stock-In'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      final qty = int.tryParse(qtyCtrl.text.trim()) ?? 0;
      final cost = double.tryParse(costCtrl.text.trim()) ?? 0.0;
      await widget.controller.recordStockPurchase(
        product: product,
        quantity: qty,
        unitCost: cost,
        supplierName: supplierCtrl.text.trim(),
        notes: notesCtrl.text.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Added +$qty stock to "${product.name}"${supplierCtrl.text.trim().isNotEmpty ? ' (${supplierCtrl.text.trim()})' : ''}.',
            ),
            backgroundColor: AppTheme.primary,
          ),
        );
      }
    }
    qtyCtrl.dispose();
    costCtrl.dispose();
    supplierCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _openAddDialog() async {
    final result = await showDialog<ProductFormResult>(
      context: context,
      builder: (_) => const ProductFormDialog(),
    );
    if (result == null) return;

    await widget.controller.addProduct(
      name: result.name,
      quantity: result.quantity,
      priceCode: result.priceCode,
      sellingPrice: result.sellingPrice,
      wholesalePrice: result.wholesalePrice,
      costPrice: result.costPrice,
      category: result.category,
      warranty: result.warranty,
      serialNumber: result.serialNumber,
      sourceImagePath: result.newSourceImagePath,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Added "${result.name}" to inventory.')),
    );
  }

  Future<void> _openEditDialog(Product product) async {
    final result = await showDialog<ProductFormResult>(
      context: context,
      builder: (_) => ProductFormDialog(
        existingProduct: product,
        existingImageFilePath: widget.controller.resolveImageFilePath(
          product.imageRelativePath,
        ),
      ),
    );
    if (result == null) return;

    final updated = product.copyWith(
      name: result.name,
      quantity: result.quantity,
      priceCode: result.priceCode,
      sellingPrice: result.sellingPrice,
      wholesalePrice: result.wholesalePrice,
      costPrice: result.costPrice,
      category: result.category,
      warranty: result.warranty,
      serialNumber: result.serialNumber,
    );

    await widget.controller.updateProduct(
      updated,
      newSourceImagePath: result.newSourceImagePath,
      removeImage: result.removeImage,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Updated "${result.name}".')),
    );
  }

  Future<void> _confirmDelete(Product product) async {
    final pinOk = await verifySecurityPin(
      context,
      widget.controller,
      title: 'Delete Product Lock',
      subtitle: 'Verify PIN to delete product "${product.name}".',
    );
    if (!pinOk || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Product?'),
        content: Text(
          'Are you sure you want to permanently delete "${product.name}" from inventory?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || product.id == null) return;

    await widget.controller.deleteProduct(product.id!);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Deleted "${product.name}".')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.controller.inventoryProducts;
    final isGrid = widget.controller.isInventoryGridView;

    return Column(
      children: [
        _buildTopHeader(isGrid),
        _buildSummaryStrip(),
        if (widget.controller.availableCategories.isNotEmpty)
          _buildCategoryFilterBar(),
        Expanded(
          child: products.isEmpty
              ? _buildEmptyState()
              : isGrid
                  ? _buildInventoryGridView(products)
                  : ListView.separated(
                      padding: const EdgeInsets.all(20),
                      itemCount: products.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) =>
                          _buildInventoryRow(products[index]),
                    ),
        ),
      ],
    );
  }

  Widget _buildTopHeader(bool isGrid) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.borderSubtle)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 820;
          final titleBlock = const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Inventory',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                'Add, edit, and manage stock & alphabetical price tags',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          );

          final controls = Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: constraints.maxWidth < 460
                    ? double.infinity
                    : (isNarrow ? 210 : 240),
                child: AppSearchField(
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  hintText: 'Filter inventory (Ctrl+F)...',
                  showClear: widget.controller.inventorySearchQuery.isNotEmpty,
                  onChanged: widget.controller.setInventorySearchQuery,
                  onClear: () => widget.controller.setInventorySearchQuery(''),
                ),
              ),
              ProductSortDropdown(
                value: widget.controller.inventorySort,
                onSelected: widget.controller.setInventorySort,
                tooltip: 'Sort inventory',
              ),
              Tooltip(
                message: 'Export inventory to CSV (Excel)',
                child: OutlinedButton.icon(
                  onPressed: widget.controller.allProducts.isEmpty
                      ? null
                      : _exportInventoryCsv,
                  icon: const Icon(Icons.download_rounded, size: 17),
                  label: const Text('Export CSV'),
                ),
              ),
              GridListViewToggle(
                isGrid: isGrid,
                cardSize: widget.controller.gridCardSize,
                onChanged: widget.controller.setInventoryGridView,
                onSizeChanged: widget.controller.setGridCardSize,
              ),
              Tooltip(
                message: 'Add New Product (Ctrl+N)',
                child: FilledButton.icon(
                  onPressed: _openAddDialog,
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('Add Product'),
                ),
              ),
            ],
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                titleBlock,
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerRight, child: controls),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: titleBlock),
              const SizedBox(width: 16),
              controls,
            ],
          );
        },
      ),
    );
  }

  Widget _buildCategoryFilterBar() {
    return CategoryFilterBar(
      categories: widget.controller.availableCategories,
      selectedCategory: widget.controller.inventoryCategoryFilter,
      onSelectCategory: widget.controller.setInventoryCategoryFilter,
      backgroundColor: const Color(0xFFF8FAFC),
    );
  }

  Widget _buildSummaryStrip() {
    final activeFilter = widget.controller.inventoryStockFilter;

    void toggleFilter(InventoryStockFilter target) {
      if (target == InventoryStockFilter.all || activeFilter == target) {
        widget.controller.setInventoryStockFilter(InventoryStockFilter.all);
      } else {
        widget.controller.setInventoryStockFilter(target);
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.borderSubtle)),
      ),
      child: Wrap(
        spacing: 14,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _SummaryMetric(
            icon: Icons.category_outlined,
            label: 'Total Products',
            value: '${widget.controller.allProducts.length}',
            color: AppTheme.textPrimary,
            selected: activeFilter == InventoryStockFilter.all,
            tooltip: 'Show all products',
            onTap: () => toggleFilter(InventoryStockFilter.all),
          ),
          _SummaryMetric(
            icon: Icons.layers_outlined,
            label: 'Total Stock Units',
            value: '${widget.controller.totalStockUnits}',
            color: AppTheme.primary,
          ),
          _SummaryMetric(
            icon: Icons.warning_amber_rounded,
            label: 'Low Stock',
            value: '${widget.controller.lowStockCount}',
            color: const Color(0xFFC2410C),
            selected: activeFilter == InventoryStockFilter.lowStock,
            tooltip: 'Click to filter Low Stock products',
            onTap: () => toggleFilter(InventoryStockFilter.lowStock),
          ),
          _SummaryMetric(
            icon: Icons.error_outline_rounded,
            label: 'Out of Stock',
            value: '${widget.controller.outOfStockCount}',
            color: const Color(0xFFB91C1C),
            selected: activeFilter == InventoryStockFilter.outOfStock,
            tooltip: 'Click to filter Out of Stock products',
            onTap: () => toggleFilter(InventoryStockFilter.outOfStock),
          ),
        ],
      ),
    );
  }

  Widget _buildInventoryGridView(List<Product> products) {
    final cardSize = widget.controller.gridCardSize;
    final isXS = cardSize == GridCardSize.extraSmall;
    final isSmall = cardSize == GridCardSize.small || isXS;

    return GridView.builder(
      padding: EdgeInsets.all(isXS ? 10 : (isSmall ? 14 : 20)),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: cardSize.maxCrossAxisExtent,
        mainAxisExtent: cardSize.mainAxisExtent + 16,
        crossAxisSpacing: isXS ? 8 : (isSmall ? 12 : 16),
        mainAxisSpacing: isXS ? 8 : (isSmall ? 12 : 16),
      ),
      itemCount: products.length,
      itemBuilder: (context, index) {
        final product = products[index];
        final productId = product.id!;
        return Card(
          child: Padding(
            padding: EdgeInsets.all(isXS ? 7 : (isSmall ? 9 : 12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ProductImage(
                    resolvedFilePath: widget.controller.resolveImageFilePath(
                      product.imageRelativePath,
                    ),
                    productName: product.name,
                    borderRadius: isXS ? 8 : 10,
                    iconSize: isXS ? 26 : (isSmall ? 32 : 42),
                  ),
                ),
                SizedBox(height: isXS ? 5 : (isSmall ? 7 : 10)),
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isXS ? 12.5 : (isSmall ? 13.5 : 15),
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                if (product.serialNumber.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'SN: ${product.serialNumber}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: isXS ? 10 : 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
                SizedBox(height: isXS ? 3 : (isSmall ? 4 : 6)),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    QuantityBadge(quantity: product.quantity, compact: true),
                    PriceCodeTag(code: product.priceCode, compact: true),
                  ],
                ),
                SizedBox(height: isXS ? 4 : (isSmall ? 6 : 8)),
                SizedBox(
                  width: double.infinity,
                  child: ProductPriceDisplay(
                    retailPrice: product.sellingPrice,
                    wholesalePrice: product.wholesalePrice,
                    compact: true,
                  ),
                ),
                SizedBox(height: isXS ? 4 : (isSmall ? 6 : 10)),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 2,
                  runSpacing: 4,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton.outlined(
                          tooltip: 'Decrease quantity (-1)',
                          padding: EdgeInsets.zero,
                          style: IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          constraints: BoxConstraints.tightFor(
                            width: isSmall ? 22 : 26,
                            height: isSmall ? 22 : 26,
                          ),
                          onPressed: product.quantity > 0
                              ? () =>
                                  widget.controller.adjustStock(productId, -1)
                              : null,
                          icon: Icon(Icons.remove, size: isSmall ? 12 : 13),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: isSmall ? 3 : 5,
                          ),
                          child: _InventoryQuantityField(
                            quantity: product.quantity,
                            compact: isSmall,
                            onCommit: (qty) => widget.controller
                                .setStockQuantity(productId, qty),
                          ),
                        ),
                        IconButton.outlined(
                          tooltip: 'Increase quantity (+1)',
                          padding: EdgeInsets.zero,
                          style: IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          constraints: BoxConstraints.tightFor(
                            width: isSmall ? 22 : 26,
                            height: isSmall ? 22 : 26,
                          ),
                          onPressed: () =>
                              widget.controller.adjustStock(productId, 1),
                          icon: Icon(Icons.add, size: isSmall ? 12 : 13),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Edit product',
                          padding: EdgeInsets.zero,
                          style: IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          constraints: BoxConstraints.tightFor(
                            width: isSmall ? 26 : 34,
                            height: isSmall ? 26 : 34,
                          ),
                          onPressed: () => _openEditDialog(product),
                          icon: Icon(
                            Icons.edit_outlined,
                            size: isSmall ? 17 : 20,
                            color: AppTheme.primary,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete product',
                          padding: EdgeInsets.zero,
                          style: IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          constraints: BoxConstraints.tightFor(
                            width: isSmall ? 26 : 34,
                            height: isSmall ? 26 : 34,
                          ),
                          onPressed: () => _confirmDelete(product),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: isSmall ? 17 : 20,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInventoryRow(Product product) {
    final productId = product.id!;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxWidth < 620;
            final infoBlock = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                    if (product.serialNumber.isNotEmpty ||
                        product.category.isNotEmpty ||
                        product.warranty.isNotEmpty ||
                        product.costPrice > 0) ...[
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (product.category.isNotEmpty) product.category,
                          if (product.costPrice > 0)
                            'Cost: ${formatCurrency(product.costPrice)}',
                          if (product.warranty.isNotEmpty)
                            'Wty: ${product.warranty}',
                          if (product.serialNumber.isNotEmpty)
                            'SN: ${product.serialNumber}',
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    PriceCodeTag(code: product.priceCode),
                    ProductPriceDisplay(
                      retailPrice: product.sellingPrice,
                      wholesalePrice: product.wholesalePrice,
                      compact: true,
                    ),
                  ],
                ),
              ],
            );

            final actionsBlock = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton.outlined(
                  tooltip: 'Decrease quantity (-1)',
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  constraints: const BoxConstraints.tightFor(
                    width: 28,
                    height: 28,
                  ),
                  onPressed: product.quantity > 0
                      ? () => widget.controller.adjustStock(productId, -1)
                      : null,
                  icon: const Icon(Icons.remove, size: 14),
                ),
                SizedBox(
                  width: 56,
                  child: Column(
                    children: [
                      _InventoryQuantityField(
                        quantity: product.quantity,
                        compact: false,
                        onCommit: (qty) =>
                            widget.controller.setStockQuantity(productId, qty),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'in stock',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.outlined(
                  tooltip: 'Increase quantity (+1)',
                  padding: EdgeInsets.zero,
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  constraints: const BoxConstraints.tightFor(
                    width: 28,
                    height: 28,
                  ),
                  onPressed: () => widget.controller.adjustStock(productId, 1),
                  icon: const Icon(Icons.add, size: 14),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Stock-In (Supplier Purchase)',
                  onPressed: () => _openStockInDialog(product),
                  icon: const Icon(
                    Icons.move_to_inbox_rounded,
                    color: AppTheme.success,
                  ),
                ),
                IconButton(
                  tooltip: 'Print Barcode / Price Sticker',
                  onPressed: () => _printBarcode(product),
                  icon: const Icon(
                    Icons.qr_code_2_rounded,
                    color: AppTheme.info,
                  ),
                ),
                IconButton(
                  tooltip: 'Edit product',
                  onPressed: () => _openEditDialog(product),
                  icon: const Icon(Icons.edit_outlined, color: AppTheme.primary),
                ),
                IconButton(
                  tooltip: 'Delete product',
                  onPressed: () => _confirmDelete(product),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                  ),
                ),
              ],
            );

            if (isCompact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      ProductImage(
                        resolvedFilePath: widget.controller
                            .resolveImageFilePath(product.imageRelativePath),
                        productName: product.name,
                        width: 60,
                        height: 60,
                        borderRadius: 8,
                        iconSize: 26,
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: infoBlock),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerRight, child: actionsBlock),
                ],
              );
            }

            return Row(
              children: [
                ProductImage(
                  resolvedFilePath: widget.controller.resolveImageFilePath(
                    product.imageRelativePath,
                  ),
                  productName: product.name,
                  width: 60,
                  height: 60,
                  borderRadius: 8,
                  iconSize: 26,
                ),
                const SizedBox(width: 16),
                Expanded(child: infoBlock),
                const SizedBox(width: 16),
                actionsBlock,
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final hasAny = widget.controller.allProducts.isNotEmpty;
    final hasStockFilter =
        widget.controller.inventoryStockFilter != InventoryStockFilter.all;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.inventory_2_outlined,
            size: 56,
            color: Color(0xFF94A3B8),
          ),
          const SizedBox(height: 12),
          Text(
            hasAny ? 'No matching inventory items' : 'Inventory is empty',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            hasAny
                ? 'Clear the search or stock filter to view items.'
                : 'Click "Add Product" (Ctrl+N) to add your first item.',
            style: const TextStyle(color: AppTheme.textSecondary),
          ),
          if (hasAny && hasStockFilter) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => widget.controller.setInventoryStockFilter(
                InventoryStockFilter.all,
              ),
              icon: const Icon(Icons.filter_alt_off_outlined),
              label: const Text('Show All Products'),
            ),
          ] else if (!hasAny) ...[
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _openAddDialog,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add First Product'),
            ),
          ],
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.selected = false,
    this.tooltip,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool selected;
  final String? tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: selected
            ? color.withValues(alpha: 0.1)
            : (onTap != null ? const Color(0xFFF8FAFC) : Colors.transparent),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selected
              ? color.withValues(alpha: 0.65)
              : (onTap != null ? AppTheme.borderSubtle : Colors.transparent),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 6),
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? color : AppTheme.textSecondary,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;

    final clickable = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: content,
    );
    return tooltip != null
        ? Tooltip(message: tooltip!, child: clickable)
        : clickable;
  }
}

class _InventoryQuantityField extends StatefulWidget {
  const _InventoryQuantityField({
    required this.quantity,
    required this.compact,
    required this.onCommit,
  });

  final int quantity;
  final bool compact;
  final ValueChanged<int> onCommit;

  @override
  State<_InventoryQuantityField> createState() =>
      _InventoryQuantityFieldState();
}

class _InventoryQuantityFieldState extends State<_InventoryQuantityField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.quantity}');
    _focusNode = FocusNode()..addListener(_handleFocusChange);
  }

  @override
  void didUpdateWidget(covariant _InventoryQuantityField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quantity != widget.quantity && !_focusNode.hasFocus) {
      _controller.text = '${widget.quantity}';
    }
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_handleFocusChange)
      ..dispose();
    _controller.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (!_focusNode.hasFocus) {
      _commit();
    }
  }

  void _commit() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null) {
      _controller.text = '${widget.quantity}';
      return;
    }
    final clamped = parsed < 0 ? 0 : parsed;
    if (clamped != widget.quantity) {
      widget.onCommit(clamped);
    } else if (_controller.text != '${widget.quantity}') {
      _controller.text = '${widget.quantity}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isZero = widget.quantity <= 0;
    return SizedBox(
      width: widget.compact ? 34 : 42,
      height: widget.compact ? 22 : 26,
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        textAlign: TextAlign.center,
        maxLines: 1,
        onTap: () {
          _controller.selection = TextSelection(
            baseOffset: 0,
            extentOffset: _controller.text.length,
          );
        },
        onSubmitted: (_) => _commit(),
        onTapOutside: (_) => _focusNode.unfocus(),
        style: TextStyle(
          fontSize: widget.compact ? 11.5 : 13,
          fontWeight: FontWeight.w800,
          color: isZero ? Colors.red.shade700 : AppTheme.textPrimary,
        ),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          contentPadding: EdgeInsets.symmetric(
            horizontal: 3,
            vertical: widget.compact ? 2 : 4,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: AppTheme.borderSubtle),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: AppTheme.borderSubtle),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: const BorderSide(color: AppTheme.primary, width: 1.4),
          ),
        ),
      ),
    );
  }
}
