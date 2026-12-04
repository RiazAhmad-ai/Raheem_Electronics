import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../state/shop_controller.dart';
import '../shortcuts/app_shortcuts.dart';
import '../theme/app_theme.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/cart_drawer.dart';
import '../widgets/customer_dialogs.dart';
import '../widgets/keyboard_shortcuts_dialog.dart';
import '../widgets/raheem_logo.dart';
import '../widgets/update_dialog.dart';
import 'analytics_screen.dart';
import 'home_screen.dart';
import 'inventory_screen.dart';
import 'khata_screen.dart';
import 'receipts_screen.dart';
import 'settings_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller});

  final ShopController controller;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ShortcutDispatcher _shortcutDispatcher = ShortcutDispatcher();
  bool _didCheckUpdatesOnStartup = false;
  bool _isCheckingUpdates = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_maybeCheckStartupUpdate);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeCheckStartupUpdate());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_maybeCheckStartupUpdate);
    super.dispose();
  }

  Future<void> _maybeCheckStartupUpdate() async {
    if (_didCheckUpdatesOnStartup || widget.controller.isLoading) return;
    _didCheckUpdatesOnStartup = true;
    if (!widget.controller.autoCheckUpdates ||
        widget.controller.updateFeedUrl.trim().isEmpty) {
      return;
    }
    final info = await widget.controller.checkForUpdates(silent: true);
    if (info != null && info.isNewer && mounted) {
      await showAppUpdateDialog(context, info);
    }
  }

  Future<void> _handleCheckUpdates() async {
    if (_isCheckingUpdates) return;
    setState(() => _isCheckingUpdates = true);
    try {
      final info = await widget.controller.checkForUpdates(silent: false);
      if (!mounted) return;
      if (info == null) return;
      if (info.isNewer) {
        await showAppUpdateDialog(context, info);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Aapka software latest version (v$kAppVersion) par hai.',
            ),
            backgroundColor: AppTheme.primary,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Update check failed: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isCheckingUpdates = false);
    }
  }

  void _openCart() {
    _scaffoldKey.currentState?.openEndDrawer();
  }

  void _toggleCart() {
    final scaffold = _scaffoldKey.currentState;
    if (scaffold == null) return;
    if (scaffold.isEndDrawerOpen) {
      Navigator.of(context).pop();
    } else {
      scaffold.openEndDrawer();
    }
  }

  void _cycleCart(int delta) {
    final count = widget.controller.customerCarts.length;
    if (count == 0) return;
    final current = widget.controller.activeCartIndex;
    final next = current < 0 ? 0 : (current + delta) % count;
    widget.controller.switchCustomerCart(next < 0 ? next + count : next);
  }

  void _closeCurrentCart() {
    final idx = widget.controller.activeCartIndex;
    if (idx < 0) return;
    widget.controller.closeCustomerCart(idx);
  }

  Future<void> _refreshAll() async {
    await widget.controller.refreshAll();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Database refreshed.'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  void _handleEscape() {
    final scaffold = _scaffoldKey.currentState;
    if (scaffold?.isEndDrawerOpen == true) {
      Navigator.of(context).pop();
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
  }

  void _showHelp() {
    showKeyboardShortcutsDialog(context);
  }

  Map<ShortcutActivator, VoidCallback> _buildShortcutBindings() {
    return {
      // Navigation
      const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
          widget.controller.setTab(AppTab.home),
      const SingleActivator(LogicalKeyboardKey.numpad1, control: true): () =>
          widget.controller.setTab(AppTab.home),
      const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
          widget.controller.setTab(AppTab.inventory),
      const SingleActivator(LogicalKeyboardKey.numpad2, control: true): () =>
          widget.controller.setTab(AppTab.inventory),
      const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
          widget.controller.setTab(AppTab.khata),
      const SingleActivator(LogicalKeyboardKey.numpad3, control: true): () =>
          widget.controller.setTab(AppTab.khata),
      const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
          widget.controller.setTab(AppTab.receipts),
      const SingleActivator(LogicalKeyboardKey.numpad4, control: true): () =>
          widget.controller.setTab(AppTab.receipts),
      const SingleActivator(LogicalKeyboardKey.digit5, control: true): () =>
          widget.controller.setTab(AppTab.analytics),
      const SingleActivator(LogicalKeyboardKey.numpad5, control: true): () =>
          widget.controller.setTab(AppTab.analytics),
      const SingleActivator(LogicalKeyboardKey.digit6, control: true): () =>
          widget.controller.setTab(AppTab.settings),
      const SingleActivator(LogicalKeyboardKey.numpad6, control: true): () =>
          widget.controller.setTab(AppTab.settings),
      const SingleActivator(LogicalKeyboardKey.f1): _showHelp,
      const SingleActivator(LogicalKeyboardKey.slash, control: true): _showHelp,
      const SingleActivator(LogicalKeyboardKey.f5): _refreshAll,

      // Billing / Cart
      const SingleActivator(LogicalKeyboardKey.f2): () =>
          startNewCustomerBill(context, widget.controller),
      const SingleActivator(LogicalKeyboardKey.f4): _toggleCart,
      const SingleActivator(LogicalKeyboardKey.keyB, control: true):
          _toggleCart,
      const SingleActivator(LogicalKeyboardKey.tab, control: true): () =>
          _cycleCart(1),
      const SingleActivator(LogicalKeyboardKey.pageDown, control: true): () =>
          _cycleCart(1),
      const SingleActivator(
        LogicalKeyboardKey.tab,
        control: true,
        shift: true,
      ): () => _cycleCart(-1),
      const SingleActivator(LogicalKeyboardKey.pageUp, control: true): () =>
          _cycleCart(-1),
      const SingleActivator(LogicalKeyboardKey.keyW, control: true):
          _closeCurrentCart,
      const SingleActivator(LogicalKeyboardKey.escape): _handleEscape,
      const SingleActivator(LogicalKeyboardKey.enter, control: true): () =>
          _shortcutDispatcher.invoke(ShortcutAction.checkout),
      const SingleActivator(LogicalKeyboardKey.numpadEnter, control: true):
          () => _shortcutDispatcher.invoke(ShortcutAction.checkout),
      const SingleActivator(LogicalKeyboardKey.f12): () =>
          _shortcutDispatcher.invoke(ShortcutAction.checkout),

      // Screen-level actions
      const SingleActivator(LogicalKeyboardKey.keyF, control: true): () =>
          _shortcutDispatcher.invoke(ShortcutAction.focusSearch),
      const SingleActivator(LogicalKeyboardKey.f3): () =>
          _shortcutDispatcher.invoke(ShortcutAction.focusSearch),
      const SingleActivator(LogicalKeyboardKey.keyN, control: true): () =>
          _shortcutDispatcher.invoke(ShortcutAction.createNew),
      const SingleActivator(LogicalKeyboardKey.keyG, control: true): () =>
          _shortcutDispatcher.invoke(ShortcutAction.toggleView),
      const SingleActivator(LogicalKeyboardKey.keyU, control: true): () =>
          _shortcutDispatcher.invoke(ShortcutAction.khataDebit),
      const SingleActivator(LogicalKeyboardKey.keyJ, control: true): () =>
          _shortcutDispatcher.invoke(ShortcutAction.khataCredit),
      const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): () =>
          _shortcutDispatcher.invoke(ShortcutAction.selectPrevious),
      const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true): () =>
          _shortcutDispatcher.invoke(ShortcutAction.selectNext),
    };
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        return CallbackShortcuts(
          bindings: _buildShortcutBindings(),
          child: Focus(
            autofocus: true,
            child: Scaffold(
              key: _scaffoldKey,
              endDrawer: CartDrawer(
                controller: widget.controller,
                shortcutDispatcher: _shortcutDispatcher,
              ),
              body: widget.controller.isLoading
                  ? const _BrandedLoadingView()
                  : widget.controller.errorMessage != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.error_outline_rounded,
                                  size: 48,
                                  color: Colors.redAccent,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Database Error:\n${widget.controller.errorMessage}',
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 16),
                                FilledButton(
                                  onPressed: widget.controller.initialize,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final sidebarWidth =
                                constraints.maxWidth < 960 ? 208.0 : 244.0;
                            return Row(
                              children: [
                                AppSidebar(
                                  selectedTab: widget.controller.selectedTab,
                                  onSelectTab: widget.controller.setTab,
                                  onCheckUpdates: _handleCheckUpdates,
                                  isCheckingUpdates: _isCheckingUpdates,
                                  isDatabaseActive:
                                      widget.controller.errorMessage == null,
                                  width: sidebarWidth,
                                ),
                                Expanded(
                                  child: switch (widget.controller.selectedTab) {
                                    AppTab.home => HomeScreen(
                                        controller: widget.controller,
                                        onOpenCart: _openCart,
                                        shortcutDispatcher: _shortcutDispatcher,
                                      ),
                                    AppTab.inventory => InventoryScreen(
                                        controller: widget.controller,
                                        shortcutDispatcher: _shortcutDispatcher,
                                      ),
                                    AppTab.khata => KhataScreen(
                                        controller: widget.controller,
                                        shortcutDispatcher: _shortcutDispatcher,
                                      ),
                                    AppTab.receipts => ReceiptsScreen(
                                        controller: widget.controller,
                                        shortcutDispatcher: _shortcutDispatcher,
                                      ),
                                    AppTab.analytics => AnalyticsScreen(
                                        controller: widget.controller,
                                      ),
                                    AppTab.settings => SettingsScreen(
                                        controller: widget.controller,
                                      ),
                                  },
                                ),
                              ],
                            );
                          },
                        ),
            ),
          ),
        );
      },
    );
  }
}

class _BrandedLoadingView extends StatelessWidget {
  const _BrandedLoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RaheemLogo(size: 72, borderRadius: 16),
          SizedBox(height: 16),
          Text(
            'Raheem Electronics',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Initializing portable database...',
            style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
          ),
          SizedBox(height: 18),
          SizedBox(
            width: 180,
            child: LinearProgressIndicator(minHeight: 3),
          ),
        ],
      ),
    );
  }
}
