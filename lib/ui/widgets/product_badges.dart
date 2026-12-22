import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../theme/app_theme.dart';

class QuantityBadge extends StatelessWidget {
  const QuantityBadge({
    super.key,
    required this.quantity,
    this.compact = false,
  });

  final int quantity;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bool isOut = quantity <= 0;
    final bool isLow = quantity > 0 && quantity <= 3;

    final Color bg = isOut
        ? const Color(0xFFFEE2E2)
        : (isLow ? const Color(0xFFFFEDD5) : const Color(0xFFDCFCE7));
    final Color fg = isOut
        ? const Color(0xFFB91C1C)
        : (isLow ? const Color(0xFFC2410C) : const Color(0xFF15803D));
    final Color dot = isOut
        ? const Color(0xFFEF4444)
        : (isLow ? const Color(0xFFF97316) : const Color(0xFF22C55E));

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              isOut ? 'Out of Stock' : 'Qty: $quantity',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 11 : 12,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PriceCodeTag extends StatelessWidget {
  const PriceCodeTag({
    super.key,
    required this.code,
    this.compact = false,
  });

  final String code;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final display = code.trim().isEmpty ? 'N/A' : code.trim().toUpperCase();
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: AppTheme.codeTagBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.codeTagBorder.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.sell_outlined,
            size: compact ? 11 : 12.5,
            color: AppTheme.codeTagText,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              display,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 10.5 : 12,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: AppTheme.codeTagText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows both Retail Price and Wholesale Price in a clean POS price box.
class ProductPriceDisplay extends StatelessWidget {
  const ProductPriceDisplay({
    super.key,
    required this.retailPrice,
    required this.wholesalePrice,
    this.compact = false,
  });

  final double retailPrice;
  final double wholesalePrice;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final retailText = formatCurrency(retailPrice);
    final wholesaleText = formatCurrency(wholesalePrice);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 11,
        vertical: compact ? 5 : 8,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Tooltip(
            message: 'Retail: $retailText',
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Retail: ',
                      style: TextStyle(
                        fontSize: compact ? 11 : 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                    Text(
                      retailText,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: compact ? 13.5 : 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Tooltip(
            message: 'Wholesale: $wholesaleText',
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  '${compact ? 'W/S' : 'Wholesale'}: $wholesaleText',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: compact ? 11 : 12,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFB45309),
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
