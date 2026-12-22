import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../domain/models/cart_item.dart';
import '../../domain/models/customer_cart.dart';
import '../../domain/models/product.dart';
import '../../state/shop_controller.dart';
import '../shortcuts/app_shortcuts.dart';
import '../theme/app_theme.dart';
import '../widgets/customer_dialogs.dart';
import '../widgets/khata_dialogs.dart';
import '../widgets/product_badges.dart';
import '../widgets/product_form_dialog.dart';
import '../widgets/product_image.dart';
import '../widgets/receipt_preview_dialog.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({
    super.key,
    required this.controller,
    this.shortcutDispatcher,
  });

  final ShopController controller;
  final ShortcutDispatcher? shortcutDispatcher;

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  bool _isSubmitting = false;
  bool _printBillAfterSale = true;
  late final TextEditingController _discountController;
  late final TextEditingController _cashController;
  late final TextEditingController _notesController;
  late final TextEditingController _quickAddController;
  final FocusNode _quickAddFocusNode = FocusNode();
  String _quickAddQuery = '';
  String _lastSyncedSessionKey = '';
  String _lastSyncedPrintSessionKey = '';

  @override
  void initState() {
    super.initState();
    _discountController = TextEditingController();
    _cashController = TextEditingController();
    _notesController = TextEditingController();
    _quickAddController = TextEditingController();
    _syncControllersWithActiveCart();
    widget.shortcutDispatcher?.register(this, {
      ShortcutAction.checkout: _tryCheckoutFromShortcut,
      ShortcutAction.focusSearch: _focusQuickAdd,
    });
  }

  @override
  void dispose() {
    widget.shortcutDispatcher?.unregister(this);
    _discountController.dispose();
    _cashController.dispose();
    _notesController.dispose();
    _quickAddController.dispose();
    _quickAddFocusNode.dispose();
    super.dispose();
  }

  void _focusQuickAdd() {
    _quickAddFocusNode.requestFocus();
    _quickAddController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _quickAddController.text.length,
    );
  }

  List<Product> _matchingQuickAddProducts() {
    final q = _quickAddQuery.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final results = <Product>[];
    for (final p in widget.controller.allProducts) {
      if (p.name.toLowerCase().contains(q) ||
          p.priceCode.toLowerCase().contains(q) ||
          p.serialNumber.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q)) {
        results.add(p);
        if (results.length >= 6) break;
      }
    }
    return results;
  }

  void _quickAddProduct(Product product) {
    final added = widget.controller.addToCart(product);
    if (!mounted) return;
    if (added) {
      _quickAddController.clear();
      setState(() => _quickAddQuery = '');
      _quickAddFocusNode.requestFocus();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No more stock available for "${product.name}".'),
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _tryCheckoutFromShortcut() {
    final activeCart = widget.controller.activeCart;
    if (_isSubmitting || activeCart == null || activeCart.items.isEmpty) {
      return;
    }
    if (activeCart.isKhataSale && activeCart.khataAccount == null) {
      return;
    }
    if (!activeCart.isKhataSale &&
        activeCart.cashReceived != null &&
        activeCart.cashReceived! + 0.001 < activeCart.grandTotal) {
      return;
    }
    _handleCheckout();
  }

  void _syncControllersWithActiveCart() {
    final active = widget.controller.activeCart;
    if (active == null) {
      if (_lastSyncedSessionKey != 'none') {
        _lastSyncedSessionKey = 'none';
        _lastSyncedPrintSessionKey = 'none';
        _discountController.clear();
        _cashController.clear();
        _notesController.clear();
      }
      return;
    }
    final printKey = '${active.sessionId}:${active.isKhataSale}';
    if (_lastSyncedPrintSessionKey != printKey) {
      _lastSyncedPrintSessionKey = printKey;
      _printBillAfterSale = !active.isKhataSale;
    }
    final key =
        '${active.sessionId}:${active.discount}:${active.cashReceived}:${active.notes}';
    if (_lastSyncedSessionKey == key) return;
    _lastSyncedSessionKey = key;

    final discText = active.discount > 0
        ? (active.discount == active.discount.roundToDouble()
              ? active.discount.toInt().toString()
              : active.discount.toStringAsFixed(2))
        : '';
    if (_discountController.text != discText) {
      _discountController.text = discText;
    }

    final cash = active.cashReceived;
    final cashText = cash != null
        ? (cash == cash.roundToDouble()
              ? cash.toInt().toString()
              : cash.toStringAsFixed(2))
        : '';
    if (_cashController.text != cashText) {
      _cashController.text = cashText;
    }

    if (_notesController.text != active.notes) {
      _notesController.text = active.notes;
    }
  }

  Future<void> _openNewCustomerCard() async {
    final result = await showDialog<NewCustomerCardResult>(
      context: context,
      builder: (_) => const NewCustomerCardDialog(),
    );
    if (result == null) return;
    await widget.controller.createCustomerSessionFromCard(
      name: result.name,
      phone: result.phone,
      address: result.address,
      isWholesale: result.isWholesale,
    );
  }

  Future<void> _pickCustomer() async {
    await showDialog<void>(
      context: context,
      builder: (_) => CustomerPickerDialog(controller: widget.controller),
    );
  }

  Future<void> _pickKhataAccount() async {
    await showDialog<void>(
      context: context,
      builder: (_) => KhataAccountPickerDialog(controller: widget.controller),
    );
  }

  Future<void> _openCustomItemDialog({String initialName = ''}) async {
    final result = await showDialog<ProductFormResult>(
      context: context,
      builder: (_) => ProductFormDialog(
        isCustomCartItemMode: true,
        initialName: initialName,
      ),
    );
    if (result == null) return;
    final added = await widget.controller.addCustomItemToCart(
      name: result.name,
      unitPrice: result.sellingPrice,
      quantity: result.quantity <= 0 ? 1 : result.quantity,
      priceCode: result.priceCode,
      wholesalePrice: result.wholesalePrice,
      costPrice: result.costPrice,
      category: result.category,
      warranty: result.warranty,
      serialNumber: result.serialNumber,
      sourceImagePath: result.newSourceImagePath,
      saveToInventory: result.saveToInventory,
    );
    if (!mounted) return;
    if (added) {
      if (_quickAddQuery.isNotEmpty) {
        _quickAddController.clear();
        setState(() => _quickAddQuery = '');
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.saveToInventory
                ? 'Added "${result.name}" to bill & saved to Inventory.'
                : 'Added "${result.name}" to this bill.',
          ),
          backgroundColor: AppTheme.primary,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _handleCheckout() async {
    setState(() => _isSubmitting = true);

    try {
      final receipt = await widget.controller.completeSale();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);

      if (_printBillAfterSale) {
        await showDialog<void>(
          context: context,
          builder: (_) => ReceiptPreviewDialog(
            receipt: receipt,
            settings: widget.controller.billSettings,
          ),
        );
      } else {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Sale ${receipt.receiptNumber} completed (${formatCurrency(receipt.totalAmount)}).',
            ),
            backgroundColor: AppTheme.primary,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Checkout failed: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        _syncControllersWithActiveCart();
        final carts = widget.controller.customerCarts;
        final activeIdx = widget.controller.activeCartIndex;
        final activeCart = widget.controller.activeCart;
        final items = activeCart?.items ?? const <CartItem>[];

        return ColoredBox(
          color: const Color(0xFFF1F5F9),
          child: Column(
            children: [
              _buildHeader(carts, activeIdx, activeCart, items),
              if (activeCart == null)
                Expanded(child: _buildNoCustomerState())
              else
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 860;
                      if (isWide) {
                        return Padding(
                          padding: const EdgeInsets.all(20),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _buildItemsPanel(activeCart, items),
                              ),
                              const SizedBox(width: 20),
                              SizedBox(
                                width: 390,
                                child: SingleChildScrollView(
                                  child: Column(
                                    children: [
                                      _buildCustomerCard(activeCart),
                                      const SizedBox(height: 16),
                                      _buildCheckoutPanel(activeCart, items),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return SingleChildScrollView(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildCustomerCard(activeCart),
                            const SizedBox(height: 14),
                            _buildItemsPanel(
                              activeCart,
                              items,
                              shrinkWrap: true,
                            ),
                            const SizedBox(height: 16),
                            _buildCheckoutPanel(activeCart, items),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(
    List<CustomerCart> carts,
    int activeIdx,
    CustomerCart? activeCart,
    List<CartItem> items,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: AppTheme.borderSubtle),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxWidth < 680;
              final titleRow = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.shopping_cart_rounded,
                      color: AppTheme.primary,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text(
                              'Selling Cart',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            if (activeCart != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: activeCart.isWholesale
                                      ? const Color(0xFFFEF3C7)
                                      : AppTheme.primaryLight,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: activeCart.isWholesale
                                        ? const Color(0xFFF59E0B)
                                        : AppTheme.primary
                                              .withValues(alpha: 0.4),
                                    width: 0.9,
                                  ),
                                ),
                                child: Text(
                                  activeCart.isWholesale
                                      ? 'WHOLESALE'
                                      : 'RETAIL',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: activeCart.isWholesale
                                        ? const Color(0xFFB45309)
                                        : AppTheme.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          activeCart == null
                              ? 'No active customer bill'
                              : '${activeCart.displayName} • ${activeCart.totalUnits} unit(s) • Click any item price to customize',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );

              final actions = Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => widget.controller.setTab(AppTab.home),
                    icon: const Icon(Icons.add_shopping_cart_rounded, size: 17),
                    label: const Text('Add Products'),
                  ),
                  if (activeCart != null)
                    FilledButton.tonalIcon(
                      onPressed: () => _openCustomItemDialog(),
                      icon: const Icon(Icons.add_box_outlined, size: 17),
                      label: const Text('Custom Item'),
                    ),
                  if (items.isNotEmpty)
                    TextButton.icon(
                      onPressed:
                          _isSubmitting ? null : widget.controller.clearCart,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.red.shade700,
                        backgroundColor: const Color(0xFFFEF2F2),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                      label: const Text(
                        'Clear Cart',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              );

              if (isCompact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    titleRow,
                    const SizedBox(height: 10),
                    actions,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: titleRow),
                  const SizedBox(width: 12),
                  actions,
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int i = 0; i < carts.length; i++) ...[
                  InputChip(
                    label: Text(
                      '${carts[i].displayName} (${carts[i].totalUnits})',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: i == activeIdx
                            ? Colors.white
                            : AppTheme.textPrimary,
                      ),
                    ),
                    selected: i == activeIdx,
                    showCheckmark: false,
                    selectedColor: AppTheme.primary,
                    backgroundColor: const Color(0xFFF8FAFC),
                    side: BorderSide(
                      color: i == activeIdx
                          ? AppTheme.primary
                          : AppTheme.borderSubtle,
                    ),
                    deleteIconColor: i == activeIdx
                        ? Colors.white70
                        : AppTheme.textSecondary,
                    visualDensity: VisualDensity.compact,
                    onPressed: () =>
                        widget.controller.switchCustomerCart(i),
                    onDeleted: () => widget.controller.closeCustomerCart(i),
                  ),
                  const SizedBox(width: 8),
                ],
                ActionChip(
                  avatar: const Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: AppTheme.primary,
                  ),
                  label: const Text(
                    'New Customer',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  backgroundColor:
                      AppTheme.primaryLight.withValues(alpha: 0.55),
                  side: BorderSide(
                    color: AppTheme.primary.withValues(alpha: 0.3),
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: _openNewCustomerCard,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoCustomerState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderSubtle),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.person_add_alt_1_outlined,
                size: 52,
                color: Color(0xFF94A3B8),
              ),
              const SizedBox(height: 14),
              const Text(
                'No active customer',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Add a New Customer or add products from Home to start a bill.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: _openNewCustomerCard,
                    icon: const Icon(Icons.person_add_alt_1_rounded),
                    label: const Text('New Customer'),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: () => widget.controller.setTab(AppTab.home),
                    icon: const Icon(Icons.storefront_rounded),
                    label: const Text('Go to Home'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickAddBar(CustomerCart activeCart) {
    final matches = _matchingQuickAddProducts();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _quickAddController,
          focusNode: _quickAddFocusNode,
          decoration: InputDecoration(
            hintText:
                'Quick add product by name, code, category or serial (Enter to add)...',
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            suffixIcon: _quickAddQuery.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear search',
                    onPressed: () {
                      _quickAddController.clear();
                      setState(() => _quickAddQuery = '');
                    },
                    icon: const Icon(Icons.close_rounded, size: 18),
                  )
                : null,
            isDense: true,
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 11,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppTheme.borderSubtle),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppTheme.borderSubtle),
            ),
          ),
          onChanged: (val) => setState(() => _quickAddQuery = val),
          onSubmitted: (_) {
            final firstAvailable = matches
                .where(
                  (p) =>
                      widget.controller.availableForActiveCart(p) >
                      widget.controller.cartQuantityFor(p.id),
                )
                .firstOrNull;
            if (firstAvailable != null) {
              _quickAddProduct(firstAvailable);
            }
          },
        ),
        if (_quickAddQuery.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppTheme.primary.withValues(alpha: 0.3),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (matches.isEmpty)
                  const Padding(
                    padding: EdgeInsets.fromLTRB(14, 12, 14, 8),
                    child: Text(
                      'No matching product found in Inventory.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 300),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: matches.length,
                      separatorBuilder: (_, _) => const Divider(
                        height: 1,
                        color: AppTheme.borderSubtle,
                      ),
                      itemBuilder: (context, i) {
                        final p = matches[i];
                        final avail =
                            widget.controller.availableForActiveCart(p);
                        final inCart =
                            widget.controller.cartQuantityFor(p.id);
                        final canAdd = avail > inCart;
                        final isWholesaleRate =
                            activeCart.isWholesale && p.wholesalePrice > 0;
                        final displayPrice = isWholesaleRate
                            ? p.wholesalePrice
                            : p.sellingPrice;

                        return InkWell(
                          onTap: canAdd ? () => _quickAddProduct(p) : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                ProductImage(
                                  resolvedFilePath: widget.controller
                                      .resolveImageFilePath(
                                        p.imageRelativePath,
                                      ),
                                  productName: p.name,
                                  width: 50,
                                  height: 50,
                                  borderRadius: 9,
                                  iconSize: 22,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          if (p.priceCode.isNotEmpty)
                                            PriceCodeTag(
                                              code: p.priceCode,
                                              compact: true,
                                            ),
                                          if (p.category.isNotEmpty)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 1.5,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFF1F5F9),
                                                borderRadius:
                                                    BorderRadius.circular(5),
                                                border: Border.all(
                                                  color: AppTheme.borderSubtle,
                                                ),
                                              ),
                                              child: Text(
                                                p.category,
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppTheme.textSecondary,
                                                ),
                                              ),
                                            ),
                                          if (p.warranty.isNotEmpty)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 6,
                                                    vertical: 1.5,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: AppTheme.primaryLight
                                                    .withValues(alpha: 0.5),
                                                borderRadius:
                                                    BorderRadius.circular(5),
                                              ),
                                              child: Text(
                                                'Warranty: ${p.warranty}',
                                                style: const TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppTheme.primary,
                                                ),
                                              ),
                                            ),
                                          if (p.serialNumber.isNotEmpty)
                                            Text(
                                              'S/N: ${p.serialNumber}',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: AppTheme.textSecondary,
                                              ),
                                            ),
                                          Text(
                                            'Stock: $avail${inCart > 0 ? ' ($inCart in cart)' : ''}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: avail <= 0
                                                  ? Colors.red.shade700
                                                  : (avail <= 3
                                                        ? const Color(
                                                            0xFFC2410C,
                                                          )
                                                        : const Color(
                                                            0xFF15803D,
                                                          )),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      formatCurrency(displayPrice),
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: isWholesaleRate
                                            ? const Color(0xFFB45309)
                                            : AppTheme.primary,
                                      ),
                                    ),
                                    if (p.wholesalePrice > 0)
                                      Text(
                                        isWholesaleRate
                                            ? 'Retail: ${formatCurrency(p.sellingPrice)}'
                                            : 'W/S: ${formatCurrency(p.wholesalePrice)}',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(width: 10),
                                FilledButton.tonalIcon(
                                  onPressed: canAdd
                                      ? () => _quickAddProduct(p)
                                      : null,
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 8,
                                    ),
                                  ),
                                  icon: Icon(
                                    canAdd
                                        ? Icons.add_shopping_cart_rounded
                                        : Icons.block_rounded,
                                    size: 15,
                                  ),
                                  label: Text(canAdd ? 'Add' : 'Max'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                const Divider(height: 1, color: AppTheme.borderSubtle),
                InkWell(
                  onTap: () => _openCustomItemDialog(
                    initialName: _quickAddQuery.trim(),
                  ),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(10),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    color: AppTheme.primaryLight.withValues(alpha: 0.3),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.add_circle_outline_rounded,
                          size: 18,
                          color: AppTheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Add "${_quickAddQuery.trim()}" as Custom Bill Item (Not in Inventory)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildItemsPanel(
    CustomerCart activeCart,
    List<CartItem> items, {
    bool shrinkWrap = false,
  }) {
    final bodyWidget = items.isEmpty
        ? (shrinkWrap
              ? SizedBox(height: 240, child: _buildEmptyCartBody())
              : _buildEmptyCartBody())
        : _buildItemsList(items, shrinkWrap: shrinkWrap);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        mainAxisSize: shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Bill Items (${items.length} ${items.length == 1 ? 'item' : 'items'} • ${activeCart.totalUnits} ${activeCart.totalUnits == 1 ? 'unit' : 'units'})',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'Click price to edit for this bill',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () => _openCustomItemDialog(),
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                          ),
                          icon: const Icon(Icons.add_box_outlined, size: 16),
                          label: const Text('Custom Item'),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildQuickAddBar(activeCart),
              ],
            ),
          ),
          const Divider(height: 1, color: AppTheme.borderSubtle),
          if (shrinkWrap) bodyWidget else Expanded(child: bodyWidget),
        ],
      ),
    );
  }

  Widget _buildEmptyCartBody() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.remove_shopping_cart_outlined,
              size: 52,
              color: Color(0xFF94A3B8),
            ),
            const SizedBox(height: 12),
            const Text(
              'Cart is empty',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Use the Quick Add search above or browse products on Home.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: () => widget.controller.setTab(AppTab.home),
                  icon: const Icon(Icons.storefront_rounded),
                  label: const Text('Browse Products'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _openCustomItemDialog(),
                  icon: const Icon(Icons.add_box_outlined),
                  label: const Text('Add Custom Item'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemsList(List<CartItem> items, {bool shrinkWrap = false}) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) => _buildCartItemCard(items[index]),
    );
  }

  Widget _buildCartItemCard(CartItem item) {
    final product = item.product;
    final itemKey = item.itemKey;
    final maxAllowed = widget.controller.availableForActiveCart(product);
    final canIncrement = item.isCustomItem || item.quantity < maxAllowed;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompactRow = constraints.maxWidth < 520;
          final productInfo = Row(
            children: [
              ProductImage(
                resolvedFilePath: item.isCustomItem
                    ? product.imageRelativePath
                    : widget.controller
                          .resolveImageFilePath(product.imageRelativePath),
                productName: product.name,
                width: 52,
                height: 52,
                borderRadius: 10,
                iconSize: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        if (item.isCustomItem) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEDE9FE),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: const Color(0xFFC4B5FD),
                              ),
                            ),
                            child: const Text(
                              'Custom',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF6D28D9),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        if (product.priceCode.isNotEmpty)
                          PriceCodeTag(
                            code: product.priceCode,
                            compact: true,
                          ),
                        _CartPriceField(
                          unitPrice: item.unitPrice,
                          isCustomPrice: item.hasCustomPrice,
                          isWholesale: item.useWholesalePrice,
                          onCommit: (price) => widget.controller
                              .updateCartItemPriceByKey(itemKey, price),
                        ),
                        if (item.hasCustomPrice) ...[
                          Text(
                            formatCurrency(item.defaultUnitPrice),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.textSecondary,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                          Tooltip(
                            message:
                                'Reset to default (${formatCurrency(item.defaultUnitPrice)})',
                            child: InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () => widget.controller
                                  .updateCartItemPriceByKey(itemKey, null),
                              child: const Padding(
                                padding: EdgeInsets.all(3),
                                child: Icon(
                                  Icons.restart_alt_rounded,
                                  size: 16,
                                  color: AppTheme.primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (product.warranty.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  AppTheme.primaryLight.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              'Warranty: ${product.warranty}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );

          final qtyWidget = Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _QtyStepButton(
                  icon: Icons.remove,
                  onPressed: () => widget.controller.updateCartQuantityByKey(
                    itemKey,
                    item.quantity - 1,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: _CartQuantityField(
                    quantity: item.quantity,
                    onCommit: (qty) => widget.controller
                        .updateCartQuantityByKey(itemKey, qty),
                  ),
                ),
                _QtyStepButton(
                  icon: Icons.add,
                  onPressed: canIncrement
                      ? () => widget.controller.updateCartQuantityByKey(
                          itemKey,
                          item.quantity + 1,
                        )
                      : null,
                ),
              ],
            ),
          );

          final totalWidget = Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                formatCurrency(item.lineTotal),
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.primary,
                ),
              ),
            ),
          );

          final deleteBtn = IconButton(
            tooltip: 'Remove item',
            onPressed: () => widget.controller.removeCartItemByKey(itemKey),
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 20,
              color: Colors.redAccent,
            ),
          );

          if (isCompactRow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                productInfo,
                const SizedBox(height: 10),
                Row(
                  children: [
                    qtyWidget,
                    const SizedBox(width: 10),
                    Expanded(child: totalWidget),
                    const SizedBox(width: 4),
                    deleteBtn,
                  ],
                ),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: productInfo),
              const SizedBox(width: 12),
              qtyWidget,
              const SizedBox(width: 14),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 96, maxWidth: 136),
                child: totalWidget,
              ),
              const SizedBox(width: 6),
              deleteBtn,
            ],
          );
        },
      ),
    );
  }

  Widget _buildCustomerCard(CustomerCart activeCart) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: activeCart.isKhataSale
                    ? const Color(0xFFFEF3C7)
                    : AppTheme.primaryLight,
                child: Icon(
                  activeCart.isKhataSale
                      ? Icons.menu_book_rounded
                      : Icons.person_outline_rounded,
                  size: 18,
                  color: activeCart.isKhataSale
                      ? const Color(0xFFB45309)
                      : AppTheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activeCart.isKhataSale && activeCart.khataAccount == null
                          ? 'Select Credit Account'
                          : activeCart.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: activeCart.isKhataSale &&
                                activeCart.khataAccount == null
                            ? Colors.red.shade700
                            : AppTheme.textPrimary,
                      ),
                    ),
                    if (activeCart.isKhataSale &&
                        activeCart.khataAccount != null)
                      Text(
                        'Balance Due: ${formatCurrency(activeCart.khataAccount!.balance)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFB45309),
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else if (activeCart.displayPhone.isNotEmpty)
                      Text(
                        activeCart.displayPhone,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed:
                    activeCart.isKhataSale ? _pickKhataAccount : _pickCustomer,
                style: OutlinedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
                icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                label: Text(
                  activeCart.isKhataSale ? 'Account' : 'Change',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              visualDensity: VisualDensity.compact,
            ),
            segments: const [
              ButtonSegment(
                value: false,
                icon: Icon(Icons.payments_outlined, size: 15),
                label: Text('Cash Bill', style: TextStyle(fontSize: 12)),
              ),
              ButtonSegment(
                value: true,
                icon: Icon(Icons.menu_book_rounded, size: 15),
                label: Text('Credit Bill', style: TextStyle(fontSize: 12)),
              ),
            ],
            selected: {activeCart.isKhataSale},
            onSelectionChanged: (sel) {
              final wantKhata = sel.first;
              widget.controller.setActiveCartKhataMode(wantKhata);
              if (wantKhata &&
                  widget.controller.activeCart?.khataAccount == null) {
                _pickKhataAccount();
              }
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.store_mall_directory_outlined,
                size: 16,
                color: AppTheme.textSecondary,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Wholesale Rates (Bill-wide)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              Switch(
                value: activeCart.isWholesale,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: (v) =>
                    widget.controller.setActiveCartWholesaleMode(v),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCheckoutPanel(CustomerCart activeCart, List<CartItem> items) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _discountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d{0,2}'),
                    ),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Discount',
                    prefixText: 'Rs. ',
                    isDense: true,
                  ),
                  onChanged: (val) {
                    final parsed = double.tryParse(val.trim()) ?? 0.0;
                    widget.controller.setActiveCartDiscount(parsed);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _cashController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d{0,2}'),
                    ),
                  ],
                  decoration: InputDecoration(
                    labelText: activeCart.isKhataSale
                        ? 'Paid Now (Optional)'
                        : 'Cash Received',
                    prefixText: 'Rs. ',
                    isDense: true,
                  ),
                  onSubmitted: (_) => _tryCheckoutFromShortcut(),
                  onChanged: (val) {
                    final trimmed = val.trim();
                    widget.controller.setActiveCartCashReceived(
                      trimmed.isEmpty ? null : double.tryParse(trimmed),
                    );
                  },
                ),
              ),
            ],
          ),
          if (!activeCart.isKhataSale && activeCart.grandTotal > 0) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('Exact', style: TextStyle(fontSize: 11.5)),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  onPressed: () => widget.controller
                      .setActiveCartCashReceived(activeCart.grandTotal),
                ),
                for (final amount in const [500.0, 1000.0, 5000.0])
                  ActionChip(
                    label: Text(
                      '+${amount.toInt()}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    onPressed: () => widget.controller.setActiveCartCashReceived(
                      (activeCart.cashReceived ?? 0) + amount,
                    ),
                  ),
                if (activeCart.cashReceived != null)
                  ActionChip(
                    label: const Text(
                      'Clear',
                      style: TextStyle(fontSize: 11.5, color: Colors.redAccent),
                    ),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    onPressed: () =>
                        widget.controller.setActiveCartCashReceived(null),
                  ),
              ],
            ),
          ],
          if (activeCart.discount > activeCart.subtotal &&
              activeCart.subtotal > 0) ...[
            const SizedBox(height: 6),
            Text(
              'Discount capped at subtotal (${formatCurrency(activeCart.subtotal)}).',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFFB45309),
              ),
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            controller: _notesController,
            decoration: const InputDecoration(
              labelText: 'Bill Note / Remarks (Optional)',
              hintText: 'e.g. Checked OK, delivered via Ali',
              prefixIcon: Icon(Icons.note_alt_outlined, size: 18),
              isDense: true,
            ),
            onChanged: widget.controller.setActiveCartNotes,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderSubtle),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppTheme.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total Items',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${items.length}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppTheme.borderSubtle),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total Units',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppTheme.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${activeCart.totalUnits} pcs',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Subtotal',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    Text(
                      formatCurrency(activeCart.subtotal),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (activeCart.effectiveDiscount > 0) ...[
                  const SizedBox(height: 5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Discount',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      Text(
                        '- ${formatCurrency(activeCart.effectiveDiscount)}',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.red.shade700,
                        ),
                      ),
                    ],
                  ),
                ],
                if (!activeCart.isKhataSale &&
                    activeCart.cashReceived != null) ...[
                  const SizedBox(height: 5),
                  Builder(
                    builder: (context) {
                      final cash = activeCart.cashReceived!;
                      final isShort = cash + 0.001 < activeCart.grandTotal;
                      final shortBy = activeCart.grandTotal - cash;
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isShort ? 'Cash Short By' : 'Change Return',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: isShort
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              color: isShort
                                  ? Colors.red.shade700
                                  : AppTheme.textSecondary,
                            ),
                          ),
                          Text(
                            formatCurrency(
                              isShort ? shortBy : activeCart.changeDue,
                            ),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: isShort
                                  ? Colors.red.shade700
                                  : const Color(0xFF15803D),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ],
                const Divider(height: 18, color: AppTheme.borderSubtle),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      activeCart.isKhataSale
                          ? 'Add to Credit Ledger'
                          : 'Total Bill',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          formatCurrency(activeCart.grandTotal),
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: activeCart.isKhataSale
                                ? const Color(0xFFB45309)
                                : AppTheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: () =>
                setState(() => _printBillAfterSale = !_printBillAfterSale),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                children: [
                  Checkbox(
                    value: _printBillAfterSale,
                    visualDensity: VisualDensity.compact,
                    onChanged: (v) =>
                        setState(() => _printBillAfterSale = v ?? true),
                  ),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Text(
                      'Print / Preview Bill after sale',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Builder(
            builder: (context) {
              final isUnderpaidCash = !activeCart.isKhataSale &&
                  activeCart.cashReceived != null &&
                  activeCart.cashReceived! + 0.001 < activeCart.grandTotal;
              final disabled = items.isEmpty ||
                  _isSubmitting ||
                  isUnderpaidCash ||
                  (activeCart.isKhataSale && activeCart.khataAccount == null);

              return SizedBox(
                height: 48,
                child: Tooltip(
                  message: isUnderpaidCash
                      ? 'Cash received is less than the total bill'
                      : 'Complete Sale & Print Bill (Ctrl+Enter or F12)',
                  child: FilledButton.icon(
                    onPressed: disabled ? null : _handleCheckout,
                    icon: _isSubmitting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            _printBillAfterSale
                                ? Icons.receipt_long_rounded
                                : Icons.check_circle_outline_rounded,
                          ),
                    label: Text(
                      _isSubmitting
                          ? 'Completing Sale...'
                          : (isUnderpaidCash
                                ? 'Insufficient Cash Received'
                                : (activeCart.isKhataSale
                                      ? (_printBillAfterSale
                                            ? 'Post to Credit Ledger & Print'
                                            : 'Post to Credit Ledger')
                                      : (_printBillAfterSale
                                            ? 'Complete Sale & Print Bill'
                                            : 'Complete Sale'))),
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CartPriceField extends StatefulWidget {
  const _CartPriceField({
    required this.unitPrice,
    required this.isCustomPrice,
    required this.isWholesale,
    required this.onCommit,
  });

  final double unitPrice;
  final bool isCustomPrice;
  final bool isWholesale;
  final ValueChanged<double> onCommit;

  @override
  State<_CartPriceField> createState() => _CartPriceFieldState();
}

class _CartPriceFieldState extends State<_CartPriceField> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();
  bool _isEditing = false;

  String _formatPriceText(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(2);
  }

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _formatPriceText(widget.unitPrice));
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant _CartPriceField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_isEditing && oldWidget.unitPrice != widget.unitPrice) {
      _controller.text = _formatPriceText(widget.unitPrice);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _startEditing() {
    setState(() {
      _isEditing = true;
      _controller.text = _formatPriceText(widget.unitPrice);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focusNode.requestFocus();
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    });
  }

  void _onFocusChange() {
    if (!_focusNode.hasFocus && _isEditing) {
      _commit();
    }
  }

  void _commit() {
    final parsed = double.tryParse(_controller.text.trim());
    if (mounted) {
      setState(() => _isEditing = false);
    }
    if (parsed == null || parsed < 0) {
      _controller.text = _formatPriceText(widget.unitPrice);
      return;
    }
    if ((parsed - widget.unitPrice).abs() >= 0.001) {
      widget.onCommit(parsed);
    } else {
      _controller.text = _formatPriceText(widget.unitPrice);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isEditing) {
      final priceColor = widget.isCustomPrice
          ? AppTheme.primary
          : (widget.isWholesale
                ? const Color(0xFFB45309)
                : AppTheme.textPrimary);

      return Tooltip(
        message: 'Click to change price for this bill',
        child: Material(
          color: widget.isCustomPrice
              ? AppTheme.primaryLight.withValues(alpha: 0.5)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          child: InkWell(
            onTap: _startEditing,
            borderRadius: BorderRadius.circular(6),
            hoverColor: const Color(0xFFE2E8F0).withValues(alpha: 0.6),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: widget.isCustomPrice ? 6 : 4,
                vertical: 2,
              ),
              decoration: widget.isCustomPrice
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: AppTheme.primary.withValues(alpha: 0.25),
                      ),
                    )
                  : null,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    formatCurrency(widget.unitPrice),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: priceColor,
                    ),
                  ),
                  Text(
                    ' / unit',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: widget.isCustomPrice
                          ? AppTheme.primary.withValues(alpha: 0.8)
                          : AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.edit_outlined,
                    size: 12,
                    color: widget.isCustomPrice
                        ? AppTheme.primary
                        : AppTheme.textSecondary.withValues(alpha: 0.7),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: 124,
      height: 28,
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        textAlign: TextAlign.right,
        textAlignVertical: TextAlignVertical.center,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
        ],
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 12.5,
          color: AppTheme.primary,
        ),
        decoration: const InputDecoration(
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          prefixText: 'Rs ',
          prefixStyle: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.textSecondary,
          ),
          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(6)),
            borderSide: BorderSide(color: AppTheme.primary),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(6)),
            borderSide: BorderSide(color: AppTheme.primary, width: 1.3),
          ),
        ),
        onSubmitted: (_) => _commit(),
      ),
    );
  }
}

class _CartQuantityField extends StatefulWidget {
  const _CartQuantityField({
    required this.quantity,
    required this.onCommit,
  });

  final int quantity;
  final ValueChanged<int> onCommit;

  @override
  State<_CartQuantityField> createState() => _CartQuantityFieldState();
}

class _CartQuantityFieldState extends State<_CartQuantityField> {
  late final TextEditingController _controller;
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.quantity}');
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant _CartQuantityField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusNode.hasFocus && oldWidget.quantity != widget.quantity) {
      _controller.text = '${widget.quantity}';
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus) {
      _controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _controller.text.length,
      );
    } else {
      _commit();
    }
  }

  void _commit() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null) {
      _controller.text = '${widget.quantity}';
      return;
    }
    if (parsed != widget.quantity) {
      widget.onCommit(parsed);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 42,
      height: 28,
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
        decoration: const InputDecoration(
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 5),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(6)),
            borderSide: BorderSide(color: AppTheme.borderSubtle),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(6)),
            borderSide: BorderSide(color: AppTheme.borderSubtle),
          ),
        ),
        onSubmitted: (_) => _commit(),
      ),
    );
  }
}

class _QtyStepButton extends StatelessWidget {
  const _QtyStepButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 28,
      height: 28,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          side: const BorderSide(color: AppTheme.borderSubtle),
        ),
        child: Icon(icon, size: 15),
      ),
    );
  }
}
