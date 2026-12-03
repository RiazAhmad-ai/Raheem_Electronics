import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class RaheemLogo extends StatelessWidget {
  const RaheemLogo({
    super.key,
    this.size = 42,
    this.borderRadius = 10,
    this.showBorder = true,
  });

  final double size;
  final double borderRadius;
  final bool showBorder;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        border: showBorder
            ? Border.all(
                color: Colors.white.withValues(alpha: 0.16),
                width: 1.2,
              )
            : null,
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.asset(
          'assets/images/raheem_logo.png',
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            color: AppTheme.primary,
            child: Icon(
              Icons.bolt_rounded,
              color: Colors.white,
              size: size * 0.6,
            ),
          ),
        ),
      ),
    );
  }
}
