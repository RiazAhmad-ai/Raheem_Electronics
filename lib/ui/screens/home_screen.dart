import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/product.dart';
import '../../state/shop_controller.dart';
import '../shortcuts/app_shortcuts.dart';
import '../theme/app_theme.dart';
import '../widgets/app_search_field.dart';
import '../widgets/cart_drawer.dart';
import '../widgets/category_filter_bar.dart';
import '../widgets/customer_dialogs.dart';
import '../widgets/product_badges.dart';
import '../widgets/product_image.dart';
import '../widgets/product_sort_dropdown.dart';
import '../widgets/return_items_dialog.dart';
import '../widgets/view_mode_toggle.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onOpenCart,
    this.shortcutDispatcher,
  });

  final ShopController controller;
  final VoidCallback onOpenCart;
  final ShortcutDispatcher? shortcutDispatcher;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final TextEditingController _searchController;
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: widget.controller.homeSearchQuery,
    );
    widget.shortcutDispatcher?.register(this, {
      ShortcutAction.focusSearch: _focusSearch,
      ShortcutAction.createNew: _openNewCustomerDialog,
      ShortcutAction.toggleView: () =>
          widget.controller.setGridView(!widget.controller.isGridView),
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

  Future<bool> _openNewCustomerDialog() {
    return startNewCustomerBill(context, widget.controller);
  }

  Future<void> _addFirstVisibleToCart() async {
    final products = widget.controller.homeProducts;
    if (products.isEmpty) return;
    await _handleAddToCart(products.first);
  }

  Future<void> _handleAddToCart(Product product) async {
    if (widget.controller.activeCart == null) {
      final created = await _openNewCustomerDialog();
      if (!created || !mounted) return;
    }

    final added = widget.controller.addToCart(product);
    if (!mounted) return;
    if (!added) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            product.quantity <= 0
                ? '"${product.name}" is out of stock.'
                : 'Maximum available stock (${product.quantity}) already in cart.',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.controller.homeProducts;
    final isGrid = widget.controller.isGridView;

    return Column(
      children: [
        _buildTopHeader(products.length, isGrid),
        _buildActiveCustomersBar(),
        if (widget.controller.availableCategories.isNotEmpty)
          _buildCategoryFilterBar(),
        Expanded(
          child: products.isEmpty
              ? _buildEmptyState()
              : isGrid
              ? _buildGridView(products)
              : _buildListView(products),
        ),
      ],
    );
  }

  Widget _buildCategoryFilterBar() {
    return CategoryFilterBar(
      categories: widget.controller.availableCategories,
      selectedCategory: widget.controller.homeCategoryFilter,
      onSelectCategory: widget.controller.setHomeCategoryFilter,
      backgroundColor: Colors.white,
    );
  }

  Widget _buildHeaderSearchField() {
    return AppSearchField(
      controller: _searchController,
      focusNode: _searchFocusNode,
      hintText:
          'Search products by name or alphabetical price code (Ctrl+F)...',
      showClear: widget.controller.homeSearchQuery.isNotEmpty,
      onChanged: widget.controller.setHomeSearchQuery,
      onSubmitted: (_) => _addFirstVisibleToCart(),
      onClear: () => widget.controller.setHomeSearchQuery(''),
    );
  }

  Future<void> _openQuickReturn() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => QuickReturnDialog(controller: widget.controller),
    );
    if (ok == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Return recorded • Stock restored.'),
          backgroundColor: AppTheme.primary,
        ),
      );
    }
  }

  Widget _buildTopHeader(int visibleCount, bool isGrid) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.borderSubtle)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 860;
          final titleBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Home',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                'Showing $visibleCount of ${widget.controller.allProducts.length} product(s)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          );

          final viewToggle = GridListViewToggle(
            isGrid: isGrid,
            cardSize: widget.controller.gridCardSize,
            onChanged: widget.controller.setGridView,
            onSizeChanged: widget.controller.setGridCardSize,
          );

          final sortBtn = ProductSortDropdown(
            value: widget.controller.homeSort,
            onSelected: widget.controller.setHomeSort,
            tooltip: 'Sort products',
          );

          final returnBtn = Tooltip(
            message: 'Product Return',
            child: OutlinedButton.icon(
              onPressed: _openQuickReturn,
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
              ),
              icon: const Icon(Icons.assignment_return_rounded, size: 17),
              label: const Text('Return'),
            ),
          );

          final cartBtn = Tooltip(
            message: 'Open / Close Cart (F4 or Ctrl+B)',
            child: CartIconButton(
              itemCount: widget.controller.cartTotalUnits,
              totalAmount: widget.controller.cartTotalAmount,
              onPressed: widget.onOpenCart,
            ),
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    titleBlock,
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        sortBtn,
                        returnBtn,
                        viewToggle,
                        cartBtn,
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildHeaderSearchField(),
              ],
            );
          }

          return Row(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 140, maxWidth: 210),
                child: titleBlock,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Align(
                  alignment: Alignment.center,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: _buildHeaderSearchField(),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              sortBtn,
              const SizedBox(width: 8),
              returnBtn,
              const SizedBox(width: 8),
              viewToggle,
              const SizedBox(width: 8),
              cartBtn,
            ],
          );
        },
      ),
    );
  }

  Widget _buildActiveCustomersBar() {
    final carts = widget.controller.customerCarts;
    final activeIdx = widget.controller.activeCartIndex;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(bottom: BorderSide(color: AppTheme.borderSubtle)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.groups_2_outlined,
            size: 18,
            color: AppTheme.primary,
          ),
          const SizedBox(width: 8),
          const Text(
            'Active Bills:',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (carts.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: Text(
                        'No active customer',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ),
                  for (int i = 0; i < carts.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: InputChip(
                        selected: i == activeIdx,
                        selectedColor: AppTheme.primaryLight,
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: i == activeIdx
                              ? AppTheme.primary
                              : AppTheme.borderSubtle,
                        ),
                        label: Text(
                          '${carts[i].displayName} (${carts[i].totalUnits})',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: i == activeIdx
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: i == activeIdx
                                ? AppTheme.primary
                                : AppTheme.textPrimary,
                          ),
                        ),
                        onPressed: () =>
                            widget.controller.switchCustomerCart(i),
                        onDeleted: () => widget.controller.closeCustomerCart(i),
                        deleteIconColor: AppTheme.textSecondary,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                  Tooltip(
                    message: 'New Customer Bill (F2 or Ctrl+N)',
                    child: ActionChip(
                      avatar: const Icon(
                        Icons.person_add_alt_1_rounded,
                        size: 16,
                        color: AppTheme.primary,
                      ),
                      label: const Text(
                        'New Customer',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primary,
                        ),
                      ),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppTheme.borderSubtle),
                      visualDensity: VisualDensity.compact,
                      onPressed: _openNewCustomerDialog,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGridView(List<Product> products) {
    final cardSize = widget.controller.gridCardSize;
    final isXS = cardSize == GridCardSize.extraSmall;
    final isSmall = cardSize == GridCardSize.small || isXS;

    return GridView.builder(
      padding: EdgeInsets.all(isXS ? 10 : (isSmall ? 14 : 20)),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: cardSize.maxCrossAxisExtent,
        mainAxisExtent: cardSize.mainAxisExtent,
        crossAxisSpacing: isXS ? 8 : (isSmall ? 12 : 16),
        mainAxisSpacing: isXS ? 8 : (isSmall ? 12 : 16),
      ),
      itemCount: products.length,
      itemBuilder: (context, index) {
        final product = products[index];
        final inCartQty = widget.controller.cartQuantityFor(product.id);
        final availableQty = widget.controller.availableForActiveCart(product);
        final canAdd = product.quantity > 0 && inCartQty < availableQty;

        return _HoverableProductCard(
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
                    iconSize: isXS ? 26 : (isSmall ? 34 : 44),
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
                if (product.serialNumber.isNotEmpty ||
                    product.category.isNotEmpty ||
                    product.warranty.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (product.category.isNotEmpty) product.category,
                      if (product.warranty.isNotEmpty)
                        'Wty: ${product.warranty}',
                      if (product.serialNumber.isNotEmpty)
                        'SN: ${product.serialNumber}',
                    ].join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: isXS ? 10 : 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
                SizedBox(height: isXS ? 4 : (isSmall ? 5 : 8)),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    QuantityBadge(quantity: product.quantity, compact: isSmall),
                    PriceCodeTag(code: product.priceCode, compact: isSmall),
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
                SizedBox(height: isXS ? 5 : (isSmall ? 7 : 10)),
                SizedBox(
                  height: isXS ? 32 : (isSmall ? 34 : 40),
                  child: inCartQty > 0 && product.id != null
                      ? Material(
                          color: AppTheme.primaryLight,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                            side: BorderSide(
                              color: AppTheme.primary.withValues(alpha: 0.4),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Row(
                            children: [
                              InkWell(
                                onTap: () =>
                                    widget.controller.updateCartQuantity(
                                      product.id!,
                                      inCartQty - 1,
                                    ),
                                child: SizedBox(
                                  width: isXS ? 30 : 36,
                                  height: double.infinity,
                                  child: Tooltip(
                                    message: 'Remove 1 from cart',
                                    child: Center(
                                      child: Icon(
                                        Icons.remove_rounded,
                                        size: isXS ? 16 : 18,
                                        color: AppTheme.primary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 3,
                                  ),
                                  child: _HomeCartQuantityField(
                                    quantity: inCartQty,
                                    maxQuantity: availableQty,
                                    compact: isXS,
                                    onCommit: (qty) =>
                                        widget.controller.updateCartQuantity(
                                          product.id!,
                                          qty,
                                        ),
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: canAdd
                                    ? () => widget.controller
                                        .updateCartQuantity(
                                          product.id!,
                                          inCartQty + 1,
                                        )
                                    : null,
                                child: SizedBox(
                                  width: isXS ? 30 : 36,
                                  height: double.infinity,
                                  child: Tooltip(
                                    message: canAdd
                                        ? 'Add 1 more to cart'
                                        : 'Max stock reached',
                                    child: Center(
                                      child: Icon(
                                        Icons.add_rounded,
                                        size: isXS ? 16 : 18,
                                        color: canAdd
                                            ? AppTheme.primary
                                            : AppTheme.textSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      : FilledButton.icon(
                          onPressed:
                              canAdd ? () => _handleAddToCart(product) : null,
                          style: isSmall
                              ? FilledButton.styleFrom(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: isXS ? 6 : 10,
                                  ),
                                )
                              : null,
                          icon: Icon(
                            Icons.add_shopping_cart_rounded,
                            size: isXS ? 13 : (isSmall ? 15 : 17),
                          ),
                          label: Text(
                            product.quantity <= 0
                                ? 'Out of Stock'
                                : 'Add to Cart',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: isXS ? 11.5 : (isSmall ? 12.5 : 13.5),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildListView(List<Product> products) {
    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: products.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final product = products[index];
        final inCartQty = widget.controller.cartQuantityFor(product.id);
        final availableQty = widget.controller.availableForActiveCart(product);
        final canAdd = product.quantity > 0 && inCartQty < availableQty;

        return _HoverableProductCard(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 560;
                final infoSection = Row(
                  children: [
                    ProductImage(
                      resolvedFilePath: widget.controller.resolveImageFilePath(
                        product.imageRelativePath,
                      ),
                      productName: product.name,
                      width: isCompact ? 60 : 74,
                      height: isCompact ? 60 : 74,
                      borderRadius: 10,
                      iconSize: isCompact ? 26 : 30,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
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
                              product.warranty.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              [
                                if (product.category.isNotEmpty)
                                  product.category,
                                if (product.warranty.isNotEmpty)
                                  'Warranty: ${product.warranty}',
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
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              QuantityBadge(
                                quantity: product.quantity,
                                compact: isCompact,
                              ),
                              PriceCodeTag(
                                code: product.priceCode,
                                compact: isCompact,
                              ),
                              ProductPriceDisplay(
                                retailPrice: product.sellingPrice,
                                wholesalePrice: product.wholesalePrice,
                                compact: true,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final actionControl = inCartQty > 0 && product.id != null
                    ? Material(
                        color: AppTheme.primaryLight,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                          side: BorderSide(
                            color: AppTheme.primary.withValues(alpha: 0.4),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: () =>
                                  widget.controller.updateCartQuantity(
                                    product.id!,
                                    inCartQty - 1,
                                  ),
                              child: const SizedBox(
                                width: 34,
                                height: 34,
                                child: Tooltip(
                                  message: 'Remove 1 from cart',
                                  child: Center(
                                    child: Icon(
                                      Icons.remove_rounded,
                                      size: 18,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: SizedBox(
                                width: 56,
                                height: 28,
                                child: _HomeCartQuantityField(
                                  quantity: inCartQty,
                                  maxQuantity: availableQty,
                                  compact: false,
                                  onCommit: (qty) =>
                                      widget.controller.updateCartQuantity(
                                        product.id!,
                                        qty,
                                      ),
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: canAdd
                                  ? () => widget.controller.updateCartQuantity(
                                        product.id!,
                                        inCartQty + 1,
                                      )
                                  : null,
                              child: SizedBox(
                                width: 34,
                                height: 34,
                                child: Tooltip(
                                  message: canAdd
                                      ? 'Add 1 more to cart'
                                      : 'Max stock reached',
                                  child: Center(
                                    child: Icon(
                                      Icons.add_rounded,
                                      size: 18,
                                      color: canAdd
                                          ? AppTheme.primary
                                          : AppTheme.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : FilledButton.icon(
                        onPressed:
                            canAdd ? () => _handleAddToCart(product) : null,
                        icon: const Icon(
                          Icons.add_shopping_cart_rounded,
                          size: 18,
                        ),
                        label: Text(
                          product.quantity <= 0 ? 'Out of Stock' : 'Add to Cart',
                        ),
                      );

                if (isCompact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      infoSection,
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: actionControl,
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: infoSection),
                    const SizedBox(width: 14),
                    actionControl,
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    final hasAnyProducts = widget.controller.allProducts.isNotEmpty;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hasAnyProducts
                  ? Icons.search_off_rounded
                  : Icons.inventory_2_outlined,
              size: 56,
              color: const Color(0xFF94A3B8),
            ),
            const SizedBox(height: 14),
            Text(
              hasAnyProducts
                  ? 'No matching products found'
                  : 'No products in inventory yet',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasAnyProducts
                  ? 'Try changing the search keyword or stock filter.'
                  : 'Go to the Inventory tab to add your first product.',
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.textSecondary,
              ),
            ),
            if (!hasAnyProducts) ...[
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => widget.controller.setTab(AppTab.inventory),
                icon: const Icon(Icons.add_box_outlined),
                label: const Text('Go to Inventory'),
              ),
            ],
          ],
        ),
      ),
    );
  }

}

class _HoverableProductCard extends StatefulWidget {
  const _HoverableProductCard({required this.child});

  final Widget child;

  @override
  State<_HoverableProductCard> createState() => _HoverableProductCardState();
}

class _HoverableProductCardState extends State<_HoverableProductCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: _hovered
                ? AppTheme.primary.withValues(alpha: 0.55)
                : AppTheme.borderSubtle,
            width: _hovered ? 1.4 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: _hovered
                  ? AppTheme.primary.withValues(alpha: 0.09)
                  : Colors.black.withValues(alpha: 0.025),
              blurRadius: _hovered ? 14 : 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: widget.child,
      ),
    );
  }
}

class _HomeCartQuantityField extends StatefulWidget {
  const _HomeCartQuantityField({
    required this.quantity,
    required this.maxQuantity,
    required this.compact,
    required this.onCommit,
  });

  final int quantity;
  final int maxQuantity;
  final bool compact;
  final ValueChanged<int> onCommit;

  @override
  State<_HomeCartQuantityField> createState() => _HomeCartQuantityFieldState();
}

class _HomeCartQuantityFieldState extends State<_HomeCartQuantityField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.quantity}');
    _focusNode = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant _HomeCartQuantityField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.quantity != widget.quantity) {
      _syncText(widget.quantity);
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

  void _syncText(int value) {
    final text = '$value';
    if (_controller.text != text) {
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  void _commit() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null) {
      _syncText(widget.quantity);
      return;
    }
    final clamped = parsed.clamp(0, widget.maxQuantity);
    if (clamped != widget.quantity) {
      widget.onCommit(clamped);
    }
    _syncText(clamped > 0 ? clamped : widget.quantity);
  }

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Type quantity directly (max ${widget.maxQuantity})',
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: AppTheme.primary.withValues(alpha: 0.35),
          ),
        ),
        child: TextField(
          controller: _controller,
          focusNode: _focusNode,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          textAlign: TextAlign.center,
          textAlignVertical: TextAlignVertical.center,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: TextStyle(
            fontSize: widget.compact ? 11.5 : 13,
            fontWeight: FontWeight.w800,
            color: AppTheme.primary,
          ),
          decoration: const InputDecoration(
            isDense: true,
            isCollapsed: true,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
            contentPadding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          ),
          onSubmitted: (_) {
            _commit();
            _focusNode.unfocus();
          },
        ),
      ),
    );
  }
}
