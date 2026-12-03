import 'package:material_ui/material_ui.dart';

import '../../state/shop_controller.dart';
import '../theme/app_theme.dart';

/// Combined Grid (click again to toggle Small / Large cards) and List toggle.
class GridListViewToggle extends StatelessWidget {
  const GridListViewToggle({
    super.key,
    required this.isGrid,
    required this.cardSize,
    required this.onChanged,
    required this.onSizeChanged,
  });

  final bool isGrid;
  final GridCardSize cardSize;
  final ValueChanged<bool> onChanged;
  final ValueChanged<GridCardSize> onSizeChanged;

  void _handleGridTap() {
    if (!isGrid) {
      onChanged(true);
      return;
    }
    final nextSize = switch (cardSize) {
      GridCardSize.medium => GridCardSize.small,
      GridCardSize.small => GridCardSize.extraSmall,
      GridCardSize.extraSmall => GridCardSize.large,
      GridCardSize.large => GridCardSize.small,
    };
    onSizeChanged(nextSize);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: isGrid ? AppTheme.primaryLight : Colors.transparent,
            child: Tooltip(
              message: isGrid
                  ? 'Click to cycle card size (S → XS → L) • Ctrl+G = List'
                  : 'Grid View (Ctrl+G)',
              child: InkWell(
                onTap: _handleGridTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.grid_view_rounded,
                        size: 17,
                        color: isGrid
                            ? AppTheme.primary
                            : AppTheme.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Grid',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              isGrid ? FontWeight.w700 : FontWeight.w500,
                          color: isGrid
                              ? AppTheme.primary
                              : AppTheme.textPrimary,
                        ),
                      ),
                      if (isGrid) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            cardSize.label,
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          Container(width: 1, height: 24, color: AppTheme.borderSubtle),
          Material(
            color: !isGrid ? AppTheme.primaryLight : Colors.transparent,
            child: Tooltip(
              message: 'List View (Ctrl+G)',
              child: InkWell(
                onTap: () => onChanged(false),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.view_list_rounded,
                        size: 17,
                        color: !isGrid
                            ? AppTheme.primary
                            : AppTheme.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'List',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              !isGrid ? FontWeight.w700 : FontWeight.w500,
                          color: !isGrid
                              ? AppTheme.primary
                              : AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
