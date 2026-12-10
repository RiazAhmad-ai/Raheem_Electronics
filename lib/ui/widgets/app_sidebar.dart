import 'package:material_ui/material_ui.dart';

import '../../state/shop_controller.dart';
import '../theme/app_theme.dart';
import 'raheem_logo.dart';

class AppSidebar extends StatelessWidget {
  const AppSidebar({
    super.key,
    required this.selectedTab,
    required this.onSelectTab,
    this.onCheckUpdates,
    this.isCheckingUpdates = false,
    this.isDatabaseActive = true,
    this.cartItemCount = 0,
    this.width = 244,
  });

  final AppTab selectedTab;
  final ValueChanged<AppTab> onSelectTab;
  final VoidCallback? onCheckUpdates;
  final bool isCheckingUpdates;
  final bool isDatabaseActive;
  final int cartItemCount;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      decoration: const BoxDecoration(
        color: AppTheme.sidebarBg,
        border: Border(
          right: BorderSide(color: Color(0xFF1E293B)),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.07),
              ),
            ),
            child: const Row(
              children: [
                RaheemLogo(size: 44, borderRadius: 10),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Rahim Electronics',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                          height: 1.2,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'POS & INVENTORY',
                        style: TextStyle(
                          color: Color(0xFF5EEAD4),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Text(
                      'NAVIGATION',
                      style: TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  _SidebarButton(
                    icon: Icons.storefront_rounded,
                    label: 'Home',
                    shortcutHint: 'Ctrl+1',
                    selected: selectedTab == AppTab.home,
                    onTap: () => onSelectTab(AppTab.home),
                  ),
                  const SizedBox(height: 6),
                  _SidebarButton(
                    icon: Icons.shopping_cart_rounded,
                    label: 'Cart / Bill',
                    shortcutHint: 'F4',
                    badgeCount: cartItemCount,
                    selected: selectedTab == AppTab.cart,
                    onTap: () => onSelectTab(AppTab.cart),
                  ),
                  const SizedBox(height: 6),
                  _SidebarButton(
                    icon: Icons.inventory_2_rounded,
                    label: 'Inventory',
                    shortcutHint: 'Ctrl+2',
                    selected: selectedTab == AppTab.inventory,
                    onTap: () => onSelectTab(AppTab.inventory),
                  ),
                  const SizedBox(height: 6),
                  _SidebarButton(
                    icon: Icons.menu_book_rounded,
                    label: 'Credit Ledger',
                    shortcutHint: 'Ctrl+3',
                    selected: selectedTab == AppTab.khata,
                    onTap: () => onSelectTab(AppTab.khata),
                  ),
                  const SizedBox(height: 6),
                  _SidebarButton(
                    icon: Icons.receipt_long_rounded,
                    label: 'Receipts & Customers',
                    shortcutHint: 'Ctrl+4',
                    selected: selectedTab == AppTab.receipts,
                    onTap: () => onSelectTab(AppTab.receipts),
                  ),
                  const SizedBox(height: 6),
                  _SidebarButton(
                    icon: Icons.analytics_rounded,
                    label: 'Analytics',
                    shortcutHint: 'Ctrl+5',
                    selected: selectedTab == AppTab.analytics,
                    onTap: () => onSelectTab(AppTab.analytics),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.sidebarActive,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.06),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: isDatabaseActive
                        ? const Color(0xFF2DD4BF)
                        : Colors.redAccent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isDatabaseActive ? 'Database Active' : 'Database Inactive',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (onCheckUpdates != null) ...[
            _SidebarButton(
              icon: Icons.system_update_alt_rounded,
              label: isCheckingUpdates
                  ? 'Checking Updates...'
                  : 'Check for Updates',
              selected: false,
              onTap: isCheckingUpdates ? () {} : onCheckUpdates!,
            ),
            const SizedBox(height: 6),
          ],
          _SidebarButton(
            icon: Icons.settings_rounded,
            label: 'Settings',
            shortcutHint: 'Ctrl+6',
            selected: selectedTab == AppTab.settings,
            onTap: () => onSelectTab(AppTab.settings),
          ),
        ],
      ),
    );
  }
}

class _SidebarButton extends StatelessWidget {
  const _SidebarButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.shortcutHint,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? shortcutHint;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: shortcutHint != null ? '$label ($shortcutHint)' : label,
      child: Material(
        color: selected ? AppTheme.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        hoverColor: selected ? AppTheme.primary : AppTheme.sidebarActive,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? Colors.white : const Color(0xFF94A3B8),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? Colors.white : const Color(0xFFE2E8F0),
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
              if (badgeCount > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.22)
                        : AppTheme.primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$badgeCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ] else if (selected) ...[
                const SizedBox(width: 6),
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFCD34D),
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
    );
  }
}
