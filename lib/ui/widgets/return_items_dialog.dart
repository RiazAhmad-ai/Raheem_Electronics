import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../domain/models/khata_account.dart';
import '../../domain/models/product.dart';
import '../../domain/models/sale_receipt.dart';
import '../../state/shop_controller.dart';
import '../shortcuts/app_shortcuts.dart';
import '../theme/app_theme.dart';
import 'app_search_field.dart';
import 'product_badges.dart';
import 'product_image.dart';

/// Dialog for returning one or more items from an existing [SaleReceipt] bill.
/// Restores returned stock to inventory and, for Khata bills, posts a Credit
/// entry automatically to the shopkeeper's Khata ledger.
class ReturnBillItemsDialog extends StatefulWidget {
  const ReturnBillItemsDialog({
    super.key,
    required this.receipt,
    required this.controller,
  });

  final SaleReceipt receipt;
  final ShopController controller;

  @override
  State<ReturnBillItemsDialog> createState() => _ReturnBillItemsDialogState();
}

class _ReturnBillItemsDialogState extends State<ReturnBillItemsDialog> {
  final Map<int, int> _returnQty = {};
  final TextEditingController _notesController = TextEditingController();
  bool _isSaving = false;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  int _qtyFor(SaleReceiptLine line) =>
      line.id == null ? 0 : (_returnQty[line.id!] ?? 0);

  double get _totalRefund {
    double sum = 0;
    for (final line in widget.receipt.items) {
      sum += _qtyFor(line) * line.unitPrice;
    }
    return sum;
  }

  int get _totalUnitsReturning {
    int count = 0;
    for (final line in widget.receipt.items) {
      count += _qtyFor(line);
    }
    return count;
  }

  Future<void> _submit() async {
    if (_totalUnitsReturning <= 0 || _isSaving) return;
    setState(() => _isSaving = true);
    try {
      final refund = await widget.controller.returnSaleItems(
        receipt: widget.receipt,
        returnQtyBySaleItemId: _returnQty,
        notes: _notesController.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(refund);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Return failed: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final productById = <int, Product>{
      for (final p in widget.controller.allProducts)
        if (p.id != null) p.id!: p,
    };

    return DialogSubmitShortcuts(
      onSubmit: _submit,
      child: AlertDialog(
      title: Row(
        children: [
          const Icon(
            Icons.assignment_return_rounded,
            color: AppTheme.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Return Saman — ${widget.receipt.receiptNumber}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${widget.receipt.customerName} • ${formatDateTime(widget.receipt.createdAt)}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.receipt.isKhata)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: const Text(
                  'Khata Bill: Return karne par stock wapis add hoga aur shopkeeper ke Khata mein Jama/Credit automatically darj ho jayega.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 310),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: widget.receipt.items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final line = widget.receipt.items[index];
                  final product = line.productId != null
                      ? productById[line.productId!]
                      : null;
                  final maxReturn = line.returnableQuantity;
                  final selectedQty = _qtyFor(line);
                  final canEdit = line.id != null && maxReturn > 0;

                  return Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 44,
                          height: 44,
                          child: ProductImage(
                            resolvedFilePath: widget.controller
                                .resolveImageFilePath(
                                  product?.imageRelativePath,
                                ),
                            productName: line.productName,
                            borderRadius: 8,
                            iconSize: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                line.productName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                [
                                  'Liya: ${line.quantity}',
                                  if (line.returnedQuantity > 0)
                                    'Wapis: ${line.returnedQuantity}',
                                  'Baqi Returnable: $maxReturn',
                                  'Rate: ${formatCurrency(line.unitPrice)}',
                                ].join(' • '),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!canEdit)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'All Returned',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          )
                        else
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton.outlined(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints.tightFor(
                                  width: 28,
                                  height: 28,
                                ),
                                onPressed: selectedQty > 0
                                    ? () => setState(
                                        () => _returnQty[line.id!] =
                                            selectedQty - 1,
                                      )
                                    : null,
                                icon: const Icon(Icons.remove, size: 15),
                              ),
                              SizedBox(
                                width: 34,
                                child: Text(
                                  '$selectedQty',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              IconButton.outlined(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints.tightFor(
                                  width: 28,
                                  height: 28,
                                ),
                                onPressed: selectedQty < maxReturn
                                    ? () => setState(
                                        () => _returnQty[line.id!] =
                                            selectedQty + 1,
                                      )
                                    : null,
                                icon: const Icon(Icons.add, size: 15),
                              ),
                            ],
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'Return Reason / Note (Optional)',
                hintText: 'e.g. Defective, size change, customer return',
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.receipt.isKhata
                        ? 'Khata Credit Amount ($_totalUnitsReturning pcs)'
                        : 'Refund Amount ($_totalUnitsReturning pcs)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primary,
                    ),
                  ),
                  Text(
                    formatCurrency(_totalRefund),
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: (_totalUnitsReturning > 0 && !_isSaving) ? _submit : null,
          icon: const Icon(Icons.assignment_return_rounded, size: 18),
          label: Text(
            widget.receipt.isKhata
                ? 'Return & Credit Khata'
                : 'Return & Restore Stock',
          ),
        ),
      ],
      ),
    );
  }
}

/// Dialog accessible from Home/Cart for returning either from a recent bill
/// or doing a direct product return (Retail, Wholesale, or Khata Shopkeeper).
class QuickReturnDialog extends StatefulWidget {
  const QuickReturnDialog({super.key, required this.controller});

  final ShopController controller;

  @override
  State<QuickReturnDialog> createState() => _QuickReturnDialogState();
}

class _QuickReturnDialogState extends State<QuickReturnDialog> {
  bool _fromBill = true;
  final Map<int, int> _selectedProductQty = {};
  bool _useWholesale = false;
  KhataAccount? _selectedKhata;
  final TextEditingController _refundController = TextEditingController(
    text: '0',
  );
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _billSearchController = TextEditingController();
  final TextEditingController _productSearchController =
      TextEditingController();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.controller.allReceipts.every((r) => !r.hasReturnableItems)) {
      _fromBill = false;
    }
  }

  @override
  void dispose() {
    _refundController.dispose();
    _noteController.dispose();
    _billSearchController.dispose();
    _productSearchController.dispose();
    super.dispose();
  }

  void _syncRefundFromSelection() {
    final productById = <int, Product>{
      for (final p in widget.controller.allProducts)
        if (p.id != null) p.id!: p,
    };
    double total = 0;
    for (final entry in _selectedProductQty.entries) {
      final p = productById[entry.key];
      if (p == null || entry.value <= 0) continue;
      final unit = _useWholesale && p.wholesalePrice > 0
          ? p.wholesalePrice
          : p.sellingPrice;
      total += unit * entry.value;
    }
    _refundController.text = total == total.roundToDouble()
        ? total.toInt().toString()
        : total.toStringAsFixed(2);
  }

  void _toggleProduct(Product p) {
    final id = p.id;
    if (id == null) return;
    setState(() {
      if (_selectedProductQty.containsKey(id)) {
        _selectedProductQty.remove(id);
      } else {
        _selectedProductQty[id] = 1;
      }
      _syncRefundFromSelection();
    });
  }

  void _setProductQty(int productId, int qty) {
    setState(() {
      if (qty <= 0) {
        _selectedProductQty.remove(productId);
      } else {
        _selectedProductQty[productId] = qty;
      }
      _syncRefundFromSelection();
    });
  }

  Future<void> _submitDirectReturn() async {
    final productById = <int, Product>{
      for (final p in widget.controller.allProducts)
        if (p.id != null) p.id!: p,
    };
    final items = <({Product product, int quantity})>[];
    for (final entry in _selectedProductQty.entries) {
      final p = productById[entry.key];
      if (p != null && entry.value > 0) {
        items.add((product: p, quantity: entry.value));
      }
    }
    final refund = double.tryParse(_refundController.text.trim()) ?? 0;
    if (items.isEmpty || _isSaving) return;

    setState(() => _isSaving = true);
    try {
      await widget.controller.recordQuickReturns(
        items: items,
        refundAmount: refund < 0 ? 0 : refund,
        khataAccount: _selectedKhata,
        notes: _noteController.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Return failed: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final billQuery = _billSearchController.text.trim().toLowerCase();
    final returnableReceipts = widget.controller.allReceipts
        .where((r) {
          if (!r.hasReturnableItems) return false;
          if (billQuery.isEmpty) return true;
          return r.receiptNumber.toLowerCase().contains(billQuery) ||
              r.customerName.toLowerCase().contains(billQuery) ||
              r.customerPhone.toLowerCase().contains(billQuery) ||
              r.items.any(
                (item) => item.productName.toLowerCase().contains(billQuery),
              );
        })
        .take(25)
        .toList();

    final productQuery = _productSearchController.text.trim().toLowerCase();
    final allProducts = widget.controller.allProducts;
    final filteredProducts = productQuery.isEmpty
        ? allProducts
        : allProducts.where((p) {
            return p.name.toLowerCase().contains(productQuery) ||
                p.priceCode.toLowerCase().contains(productQuery) ||
                p.serialNumber.toLowerCase().contains(productQuery);
          }).toList();
    final productById = <int, Product>{
      for (final p in allProducts)
        if (p.id != null) p.id!: p,
    };
    final selectedEntries = _selectedProductQty.entries
        .where((e) => productById.containsKey(e.key) && e.value > 0)
        .toList();
    final totalSelectedItems = selectedEntries.length;
    final totalSelectedUnits = selectedEntries.fold<int>(
      0,
      (sum, e) => sum + e.value,
    );
    final khatas = widget.controller.allKhataAccounts;

    return DialogSubmitShortcuts(
      onSubmit: _submitDirectReturn,
      child: AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.assignment_return_rounded, color: AppTheme.primary),
            SizedBox(width: 10),
            Text('Saman Wapsi / Return'),
          ],
        ),
      content: SizedBox(
        width: 580,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.receipt_long_outlined, size: 16),
                    label: Text('Bill se Return'),
                  ),
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.inventory_2_outlined, size: 16),
                    label: Text('Direct Product Return'),
                  ),
                ],
                selected: {_fromBill},
                onSelectionChanged: (s) => setState(() => _fromBill = s.first),
              ),
              const SizedBox(height: 12),
              if (_fromBill) ...[
                AppSearchField(
                  controller: _billSearchController,
                  hintText: 'Search bill #, customer, phone, ya product...',
                  onChanged: (_) => setState(() {}),
                  onClear: () => setState(() {}),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 300),
                  child: returnableReceipts.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(
                            child: Text(
                              'Koi matching returnable bill nahi mila. "Direct Product Return" use karein.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppTheme.textSecondary),
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: returnableReceipts.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final r = returnableReceipts[index];
                            return ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                                side: const BorderSide(
                                  color: AppTheme.borderSubtle,
                                ),
                              ),
                              tileColor: const Color(0xFFF8FAFC),
                              leading: Icon(
                                r.isKhata
                                    ? Icons.menu_book_rounded
                                    : Icons.receipt_long_rounded,
                                color: AppTheme.primary,
                              ),
                              title: Text(
                                '${r.receiptNumber} • ${r.customerName}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              subtitle: Text(
                                '${formatDateTime(r.createdAt)} • ${r.itemCount} items • ${formatCurrency(r.totalAmount)}',
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: FilledButton.tonal(
                                onPressed: () async {
                                  final nav = Navigator.of(context);
                                  final refund = await showDialog<double>(
                                    context: context,
                                    builder: (_) => ReturnBillItemsDialog(
                                      receipt: r,
                                      controller: widget.controller,
                                    ),
                                  );
                                  if (refund != null && refund > 0 && mounted) {
                                    nav.pop(true);
                                  }
                                },
                                child: const Text('Select'),
                              ),
                            );
                          },
                        ),
                ),
              ] else ...[
                if (allProducts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Inventory mein koi product nahi hai.'),
                  )
                else ...[
                  AppSearchField(
                    controller: _productSearchController,
                    hintText: 'Search product name, code, ya serial #...',
                    onChanged: (_) => setState(() {}),
                    onClear: () => setState(() {}),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 195),
                    child: filteredProducts.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(20),
                            child: Center(
                              child: Text(
                                'Koi matching product nahi mila.',
                                style: TextStyle(color: AppTheme.textSecondary),
                              ),
                            ),
                          )
                        : ListView.separated(
                            shrinkWrap: true,
                            itemCount: filteredProducts.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 6),
                            itemBuilder: (context, index) {
                              final p = filteredProducts[index];
                              final pid = p.id;
                              final selectedQty = pid != null
                                  ? (_selectedProductQty[pid] ?? 0)
                                  : 0;
                              final isSelected = selectedQty > 0;
                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => _toggleProduct(p),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppTheme.primaryLight
                                        : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppTheme.primary
                                          : AppTheme.borderSubtle,
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Checkbox(
                                        value: isSelected,
                                        visualDensity: VisualDensity.compact,
                                        onChanged: (_) => _toggleProduct(p),
                                      ),
                                      SizedBox(
                                        width: 48,
                                        height: 48,
                                        child: ProductImage(
                                          resolvedFilePath: widget.controller
                                              .resolveImageFilePath(
                                                p.imageRelativePath,
                                              ),
                                          productName: p.name,
                                          borderRadius: 8,
                                          iconSize: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 2,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                Text(
                                                  p.name,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 13.5,
                                                  ),
                                                ),
                                                PriceCodeTag(
                                                  code: p.priceCode,
                                                  compact: true,
                                                ),
                                                QuantityBadge(
                                                  quantity: p.quantity,
                                                  compact: true,
                                                ),
                                              ],
                                            ),
                                            if (p.serialNumber.isNotEmpty) ...[
                                              const SizedBox(height: 2),
                                              Text(
                                                'SN: ${p.serialNumber}',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppTheme.textSecondary,
                                                ),
                                              ),
                                            ],
                                            const SizedBox(height: 3),
                                            ProductPriceDisplay(
                                              retailPrice: p.sellingPrice,
                                              wholesalePrice: p.wholesalePrice,
                                              compact: true,
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (isSelected && pid != null) ...[
                                        const SizedBox(width: 6),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton.outlined(
                                              padding: EdgeInsets.zero,
                                              constraints:
                                                  const BoxConstraints.tightFor(
                                                    width: 24,
                                                    height: 24,
                                                  ),
                                              onPressed: () => _setProductQty(
                                                pid,
                                                selectedQty - 1,
                                              ),
                                              icon: const Icon(
                                                Icons.remove,
                                                size: 13,
                                              ),
                                            ),
                                            SizedBox(
                                              width: 28,
                                              child: Text(
                                                '$selectedQty',
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                            IconButton.outlined(
                                              padding: EdgeInsets.zero,
                                              constraints:
                                                  const BoxConstraints.tightFor(
                                                    width: 24,
                                                    height: 24,
                                                  ),
                                              onPressed: () => _setProductQty(
                                                pid,
                                                selectedQty + 1,
                                              ),
                                              icon: const Icon(
                                                Icons.add,
                                                size: 13,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: totalSelectedItems > 0
                          ? AppTheme.primaryLight.withValues(alpha: 0.65)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: totalSelectedItems > 0
                            ? AppTheme.primary.withValues(alpha: 0.35)
                            : AppTheme.borderSubtle,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              totalSelectedItems == 0
                                  ? 'Selected Items: 0 (Upar se products select karein)'
                                  : 'Selected: $totalSelectedItems item(s) • $totalSelectedUnits pcs',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: totalSelectedItems > 0
                                    ? AppTheme.primary
                                    : AppTheme.textSecondary,
                              ),
                            ),
                            if (totalSelectedItems > 0)
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    _selectedProductQty.clear();
                                    _syncRefundFromSelection();
                                  });
                                },
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                ),
                                child: const Text('Clear All'),
                              ),
                          ],
                        ),
                        if (selectedEntries.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: selectedEntries.map((e) {
                              final prod = productById[e.key]!;
                              return InputChip(
                                label: Text(
                                  '${e.value}x ${prod.name}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                visualDensity: VisualDensity.compact,
                                onDeleted: () => _setProductQty(e.key, 0),
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: false, label: Text('Retail')),
                            ButtonSegment(
                              value: true,
                              label: Text('Wholesale'),
                            ),
                          ],
                          selected: {_useWholesale},
                          onSelectionChanged: (s) {
                            setState(() {
                              _useWholesale = s.first;
                              _syncRefundFromSelection();
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 150,
                        child: TextField(
                          controller: _refundController,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d*\.?\d{0,2}'),
                            ),
                          ],
                          decoration: const InputDecoration(
                            labelText: 'Total Refund (Rs.)',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (khatas.isNotEmpty) ...[
                    DropdownButtonFormField<KhataAccount?>(
                      initialValue: _selectedKhata,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Khata Shopkeeper (Optional - Jama ke liye)',
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<KhataAccount?>(
                          value: null,
                          child: Text('Walk-in / Cash Customer (No Khata)'),
                        ),
                        ...khatas.map(
                          (k) => DropdownMenuItem<KhataAccount?>(
                            value: k,
                            child: Text(
                              k.displayTitle,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                      onChanged: (k) => setState(() {
                        _selectedKhata = k;
                        if (k != null && !_useWholesale) {
                          _useWholesale = true;
                          _syncRefundFromSelection();
                        }
                      }),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: _noteController,
                    decoration: const InputDecoration(
                      labelText: 'Note / Reason (Optional)',
                      isDense: true,
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Close'),
        ),
        if (!_fromBill)
          FilledButton.icon(
            onPressed: (totalSelectedItems > 0 && !_isSaving)
                ? _submitDirectReturn
                : null,
            icon: const Icon(Icons.assignment_return_rounded, size: 18),
            label: Text(
              totalSelectedItems > 0
                  ? 'Confirm Return ($totalSelectedItems)'
                  : 'Confirm Return',
            ),
          ),
      ],
      ),
    );
  }
}
