import 'package:material_ui/material_ui.dart';

import '../../state/shop_controller.dart';
import '../theme/app_theme.dart';

class ProductSortDropdown extends StatefulWidget {
  const ProductSortDropdown({
    super.key,
    required this.value,
    required this.onSelected,
    this.tooltip = 'Sort products',
  });

  final ProductSortOption value;
  final ValueChanged<ProductSortOption> onSelected;
  final String tooltip;

  @override
  State<ProductSortDropdown> createState() => _ProductSortDropdownState();
}

class _ProductSortDropdownState extends State<ProductSortDropdown> {
  bool _hovered = false;

  _SortVisual _visualFor(ProductSortOption option) {
    switch (option) {
      case ProductSortOption.newest:
        return const _SortVisual(
          icon: Icons.auto_awesome_rounded,
          color: Color(0xFF2563EB),
          bg: Color(0xFFEFF6FF),
        );
      case ProductSortOption.nameAsc:
        return const _SortVisual(
          icon: Icons.sort_by_alpha_rounded,
          color: AppTheme.primary,
          bg: AppTheme.primaryLight,
        );
      case ProductSortOption.priceLowHigh:
        return const _SortVisual(
          icon: Icons.trending_up_rounded,
          color: AppTheme.success,
          bg: AppTheme.successBg,
        );
      case ProductSortOption.priceHighLow:
        return const _SortVisual(
          icon: Icons.trending_down_rounded,
          color: Color(0xFF7C3AED),
          bg: Color(0xFFF3E8FF),
        );
      case ProductSortOption.lowStockFirst:
        return const _SortVisual(
          icon: Icons.warning_amber_rounded,
          color: AppTheme.warning,
          bg: AppTheme.warningBg,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _visualFor(widget.value);

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: PopupMenuButton<ProductSortOption>(
          initialValue: widget.value,
          onSelected: widget.onSelected,
          offset: const Offset(0, 42),
          elevation: 10,
          shadowColor: Colors.black.withValues(alpha: 0.16),
          color: Colors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppTheme.borderSubtle),
          ),
          itemBuilder: (_) => ProductSortOption.values.map((opt) {
            final visual = _visualFor(opt);
            final isSelected = widget.value == opt;
            return PopupMenuItem<ProductSortOption>(
              value: opt,
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? visual.bg : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: isSelected
                      ? Border.all(
                          color: visual.color.withValues(alpha: 0.35),
                        )
                      : null,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: isSelected ? visual.color : visual.bg,
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Icon(
                        visual.icon,
                        size: 15,
                        color: isSelected ? Colors.white : visual.color,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        opt.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w600,
                          color: isSelected
                              ? visual.color
                              : AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    if (isSelected) ...[
                      const SizedBox(width: 8),
                      Icon(
                        Icons.check_circle_rounded,
                        size: 17,
                        color: visual.color,
                      ),
                    ],
                  ],
                ),
              ),
            );
          }).toList(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: _hovered
                  ? active.bg
                  : active.bg.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: active.color.withValues(alpha: _hovered ? 0.65 : 0.35),
                width: 1.2,
              ),
              boxShadow: _hovered
                  ? [
                      BoxShadow(
                        color: active.color.withValues(alpha: 0.14),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: active.color,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(
                    active.icon,
                    size: 13.5,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  widget.value.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: active.color,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: active.color,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SortVisual {
  const _SortVisual({
    required this.icon,
    required this.color,
    required this.bg,
  });

  final IconData icon;
  final Color color;
  final Color bg;
}
