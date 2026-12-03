import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Screen-level actions that the global keyboard handler in `AppShell` can
/// forward to whichever screen / panel is currently visible.
enum ShortcutAction {
  focusSearch,
  createNew,
  toggleView,
  khataDebit,
  khataCredit,
  selectPrevious,
  selectNext,
  checkout,
}

/// Small registry that lets the currently mounted screen (and the cart drawer)
/// expose callbacks for keyboard shortcuts.
///
/// Each widget registers itself as the [owner] of the handlers it provides and
/// unregisters in `dispose`. Only handlers still owned by the disposing widget
/// are removed, so a newly mounted screen is never wiped out by an old one.
class ShortcutDispatcher {
  final Map<ShortcutAction, ({Object owner, VoidCallback callback})>
      _handlers = {};

  void register(Object owner, Map<ShortcutAction, VoidCallback> handlers) {
    handlers.forEach((action, callback) {
      _handlers[action] = (owner: owner, callback: callback);
    });
  }

  void unregister(Object owner) {
    _handlers.removeWhere((_, entry) => identical(entry.owner, owner));
  }

  bool canInvoke(ShortcutAction action) => _handlers.containsKey(action);

  /// Runs the handler for [action]. Returns `false` if nothing is registered.
  bool invoke(ShortcutAction action) {
    final entry = _handlers[action];
    if (entry == null) return false;
    entry.callback();
    return true;
  }
}

/// A single row in the keyboard shortcut help dialog.
class ShortcutInfo {
  const ShortcutInfo(this.keys, this.description, {this.altKeys});

  /// Key caps, e.g. `['Ctrl', 'F']`.
  final List<String> keys;

  /// Optional alternative key combination shown after "or".
  final List<String>? altKeys;
  final String description;
}

class ShortcutGroup {
  const ShortcutGroup({
    required this.title,
    required this.icon,
    required this.items,
  });

  final String title;
  final IconData icon;
  final List<ShortcutInfo> items;
}

/// Single source of truth for the help dialog. Keep in sync with the bindings
/// in `AppShell` and the per-dialog shortcuts.
const List<ShortcutGroup> kShortcutGroups = [
  ShortcutGroup(
    title: 'Navigation',
    icon: Icons.explore_outlined,
    items: [
      ShortcutInfo(['Ctrl', '1'], 'Home (Selling screen)'),
      ShortcutInfo(['Ctrl', '2'], 'Inventory'),
      ShortcutInfo(['Ctrl', '3'], 'Khata (Shopkeeper Ledger)'),
      ShortcutInfo(['Ctrl', '4'], 'Receipts & Customers'),
      ShortcutInfo(['Ctrl', '5'], 'Settings'),
      ShortcutInfo(['F1'], 'Ye shortcuts help kholein', altKeys: ['Ctrl', '/']),
      ShortcutInfo(['F5'], 'Database se data refresh karein'),
    ],
  ),
  ShortcutGroup(
    title: 'Billing / Cart',
    icon: Icons.point_of_sale_rounded,
    items: [
      ShortcutInfo(['F2'], 'Naya customer bill shuru karein'),
      ShortcutInfo(['F4'], 'Cart kholein / band karein', altKeys: ['Ctrl', 'B']),
      ShortcutInfo(
        ['Ctrl', 'Enter'],
        'Sale complete karein (cart khula ho)',
        altKeys: ['F12'],
      ),
      ShortcutInfo(
        ['Ctrl', 'Tab'],
        'Agla active bill',
        altKeys: ['Ctrl', 'PgDn'],
      ),
      ShortcutInfo(
        ['Ctrl', 'Shift', 'Tab'],
        'Pichla active bill',
        altKeys: ['Ctrl', 'PgUp'],
      ),
      ShortcutInfo(['Ctrl', 'W'], 'Current bill band karein'),
      ShortcutInfo(['Esc'], 'Cart band karein / search se bahar aayein'),
    ],
  ),
  ShortcutGroup(
    title: 'Search & Screen Actions',
    icon: Icons.bolt_rounded,
    items: [
      ShortcutInfo(['Ctrl', 'F'], 'Current screen ki search par jayein',
          altKeys: ['F3']),
      ShortcutInfo(
        ['Ctrl', 'N'],
        'Naya item (Home: customer, Inventory: product, '
            'Khata: account, Receipts: customer)',
      ),
      ShortcutInfo(['Enter'], 'Home search mein: pehla product cart mein add'),
      ShortcutInfo(['Ctrl', 'G'],
          'Grid / List toggle • Receipts: Bills / Customers toggle'),
    ],
  ),
  ShortcutGroup(
    title: 'Khata Screen',
    icon: Icons.menu_book_rounded,
    items: [
      ShortcutInfo(['Ctrl', 'U'], 'Selected account par Udhar / Saman entry'),
      ShortcutInfo(['Ctrl', 'J'], 'Selected account par Payment / Jama entry'),
      ShortcutInfo(['Alt', '↑'], 'Pichla khata account select karein'),
      ShortcutInfo(['Alt', '↓'], 'Agla khata account select karein'),
    ],
  ),
  ShortcutGroup(
    title: 'Dialogs & Forms',
    icon: Icons.edit_note_rounded,
    items: [
      ShortcutInfo(['Ctrl', 'Enter'], 'Form save / submit karein',
          altKeys: ['Ctrl', 'S']),
      ShortcutInfo(['Enter'], 'New Customer card: next field / start bill'),
      ShortcutInfo(['←', '→'], 'New Customer card: Retail ↔ Wholesale switch'),
      ShortcutInfo(['↑', '↓'], 'Form fields ke darmiyan upar / neeche jump'),
      ShortcutInfo(['Ctrl', 'P'], 'Receipt preview: print karein'),
      ShortcutInfo(['Ctrl', 'S'], 'Receipt preview: PDF save karein'),
      ShortcutInfo(['Esc'], 'Dialog band karein'),
    ],
  ),
];

/// Wraps a form dialog so `Ctrl+Enter` and `Ctrl+S` trigger [onSubmit].
///
/// The dialog must have a focused descendant (e.g. an `autofocus` field) for
/// key events to reach this widget.
class DialogSubmitShortcuts extends StatelessWidget {
  const DialogSubmitShortcuts({
    super.key,
    required this.onSubmit,
    required this.child,
  });

  final VoidCallback onSubmit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter, control: true):
            onSubmit,
        const SingleActivator(LogicalKeyboardKey.numpadEnter, control: true):
            onSubmit,
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): onSubmit,
      },
      child: child,
    );
  }
}

/// Wraps a form field so `ArrowUp` and `ArrowDown` move focus between fields.
class ArrowNavigableField extends StatelessWidget {
  const ArrowNavigableField({
    super.key,
    this.previousFocus,
    this.nextFocus,
    required this.child,
  });

  final FocusNode? previousFocus;
  final FocusNode? nextFocus;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        if (previousFocus != null)
          const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
              previousFocus!.requestFocus(),
        if (nextFocus != null)
          const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
              nextFocus!.requestFocus(),
      },
      child: child,
    );
  }
}
