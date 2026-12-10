import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/shop_controller.dart';
import '../shortcuts/app_shortcuts.dart';
import '../theme/app_theme.dart';

/// Verifies Owner Master PIN (and Partner PIN if Dual PIN mode is active).
///
/// When [forcePrompt] is `false`, returns `true` immediately if
/// `controller.securitySettings.requirePinForSensitiveActions` is disabled.
Future<bool> verifySecurityPin(
  BuildContext context,
  ShopController controller, {
  required String title,
  String? subtitle,
  bool forcePrompt = false,
}) async {
  final sec = controller.securitySettings;
  if (!forcePrompt && !sec.requirePinForSensitiveActions) {
    return true;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => _SecurityPinDialog(
      controller: controller,
      title: title,
      subtitle: subtitle,
    ),
  );
  return ok == true;
}

class _SecurityPinDialog extends StatefulWidget {
  const _SecurityPinDialog({
    required this.controller,
    required this.title,
    this.subtitle,
  });

  final ShopController controller;
  final String title;
  final String? subtitle;

  @override
  State<_SecurityPinDialog> createState() => _SecurityPinDialogState();
}

class _SecurityPinDialogState extends State<_SecurityPinDialog> {
  final _masterController = TextEditingController();
  final _partnerController = TextEditingController();
  final FocusNode _masterFocus = FocusNode();
  final FocusNode _partnerFocus = FocusNode();
  String? _error;

  @override
  void dispose() {
    _masterController.dispose();
    _partnerController.dispose();
    _masterFocus.dispose();
    _partnerFocus.dispose();
    super.dispose();
  }

  void _verify() {
    final sec = widget.controller.securitySettings;
    final master = _masterController.text.trim();
    final partner = _partnerController.text.trim();
    if (master.length != 4) {
      setState(() => _error = 'Please enter the 4-digit Owner Master PIN.');
      return;
    }
    if (sec.isDualPinActive && partner.length != 4) {
      setState(() => _error = 'Please also enter the 4-digit Partner PIN.');
      return;
    }
    if (!sec.verify(master: master, partner: partner)) {
      setState(
        () => _error = sec.isDualPinActive
            ? 'Incorrect Owner or Partner PIN.'
            : 'Incorrect PIN! Please enter a valid 4-digit PIN.',
      );
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final isDual = widget.controller.securitySettings.isDualPinActive;
    return DialogSubmitShortcuts(
      onSubmit: _verify,
      child: AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.lock_outline_rounded, color: AppTheme.primary),
            const SizedBox(width: 10),
            Expanded(child: Text(widget.title)),
          ],
        ),
        content: SizedBox(
          width: 390,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.subtitle != null) ...[
                Text(
                  widget.subtitle!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
              ],
              ArrowNavigableField(
                nextFocus: isDual ? _partnerFocus : null,
                child: TextField(
                  controller: _masterController,
                  focusNode: _masterFocus,
                  autofocus: true,
                  obscureText: true,
                  maxLength: 4,
                  textInputAction:
                      isDual ? TextInputAction.next : TextInputAction.done,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onSubmitted: (_) {
                    if (isDual) {
                      _partnerFocus.requestFocus();
                    } else {
                      _verify();
                    }
                  },
                  decoration: const InputDecoration(
                    labelText: 'Owner Master PIN (4-digit)',
                    counterText: '',
                    prefixIcon: Icon(Icons.key_rounded),
                  ),
                ),
              ),
              if (isDual) ...[
                const SizedBox(height: 10),
                ArrowNavigableField(
                  previousFocus: _masterFocus,
                  child: TextField(
                    controller: _partnerController,
                    focusNode: _partnerFocus,
                    obscureText: true,
                    maxLength: 4,
                    textInputAction: TextInputAction.done,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onSubmitted: (_) => _verify(),
                    decoration: const InputDecoration(
                      labelText: 'Partner PIN (4-digit)',
                      counterText: '',
                      prefixIcon: Icon(Icons.verified_user_outlined),
                    ),
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.red.shade700,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _verify,
            child: const Text('Verify'),
          ),
        ],
      ),
    );
  }
}
