import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_info.dart';
import '../../state/shop_controller.dart';
import '../shortcuts/app_shortcuts.dart';
import '../theme/app_theme.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/customer_dialogs.dart';
import '../widgets/keyboard_shortcuts_dialog.dart';
import '../widgets/raheem_logo.dart';
import '../widgets/update_dialog.dart';
import 'analytics_screen.dart';
import 'cart_screen.dart';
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
  final FocusNode _shellFocusNode = FocusNode(debugLabel: 'AppShellRoot');
  AppTab? _lastTab;
  bool _didCheckUpdatesOnStartup = false;
  bool _isCheckingUpdates = false;
  bool _focusRestoreScheduled = false;

  @override
  void initState() {
    super.initState();
    _lastTab = widget.controller.selectedTab;
    widget.controller.addListener(_onControllerChanged);
    FocusManager.instance.addListener(_ensureShellFocus);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeCheckStartupUpdate();
      _restoreShellFocusIfNeeded();
    });
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_ensureShellFocus);
    widget.controller.removeListener(_onControllerChanged);
    _shellFocusNode.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    _maybeCheckStartupUpdate();
    if (_lastTab != widget.controller.selectedTab) {
      _lastTab = widget.controller.selectedTab;
      _scheduleShellFocusRestore();
    }
  }

  void _ensureShellFocus() {
    if (!mounted) return;
    final primary = FocusManager.instance.primaryFocus;
    final isInsideShell = primary != null &&
        (primary == _shellFocusNode ||
            primary.ancestors.contains(_shellFocusNode));
    if (!isInsideShell) {
      _scheduleShellFocusRestore();
    }
  }

  void _scheduleShellFocusRestore() {
    if (_focusRestoreScheduled || !mounted) return;
    _focusRestoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusRestoreScheduled = false;
      _restoreShellFocusIfNeeded();
    });
  }

  void _restoreShellFocusIfNeeded() {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    final primary = FocusManager.instance.primaryFocus;
    final isInsideShell = primary != null &&
        (primary == _shellFocusNode ||
            primary.ancestors.contains(_shellFocusNode));
    if (!isInsideShell && _shellFocusNode.canRequestFocus) {
      _shellFocusNode.requestFocus();
    }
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
              'Your software is up to date (v$kAppVersion).',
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
    widget.controller.setTab(AppTab.cart);
  }

  void _toggleCart() {
    if (widget.controller.selectedTab == AppTab.cart) {
      widget.controller.setTab(AppTab.home);
    } else {
      widget.controller.setTab(AppTab.cart);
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
    final focus = FocusManager.instance.primaryFocus;
    if (focus != null && focus != _shellFocusNode) {
      _shellFocusNode.requestFocus();
      return;
    }
    if (widget.controller.selectedTab == AppTab.cart) {
      widget.controller.setTab(AppTab.home);
    }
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
            focusNode: _shellFocusNode,
            autofocus: true,
            child: Scaffold(
              key: _scaffoldKey,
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
                            final isCompactSidebar = constraints.maxWidth < 760;
                            final sidebarWidth = isCompactSidebar
                                ? 72.0
                                : (constraints.maxWidth < 1020 ? 192.0 : 224.0);
                            return Row(
                              children: [
                                AppSidebar(
                                  selectedTab: widget.controller.selectedTab,
                                  onSelectTab: widget.controller.setTab,
                                  onCheckUpdates: _handleCheckUpdates,
                                  isCheckingUpdates: _isCheckingUpdates,
                                  isDatabaseActive:
                                      widget.controller.errorMessage == null,
                                  cartItemCount:
                                      widget.controller.cartTotalUnits,
                                  compact: isCompactSidebar,
                                  width: sidebarWidth,
                                ),
                                Expanded(
                                  child: switch (widget.controller.selectedTab) {
                                    AppTab.home => HomeScreen(
                                        controller: widget.controller,
                                        onOpenCart: _openCart,
                                        shortcutDispatcher: _shortcutDispatcher,
                                      ),
                                    AppTab.cart => CartScreen(
                                        controller: widget.controller,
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
            'Rahim Electronics',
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
