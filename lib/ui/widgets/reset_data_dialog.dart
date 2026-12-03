import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';

const String _prefsKeyResetPin = 'raheem_electronics_reset_pin';
const String kDefaultResetPin = '1234';

/// Prompts the user for the 4-digit security PIN (default `1234`) and
/// explicit confirmation before resetting all app data.
///
/// Also provides **Forgot PIN?** (restores default `1234` after typing `RESET`)
/// and **Change PIN** flows.
Future<bool> showResetAppDataDialog(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => const _ResetAppDataDialog(),
  );
  return confirmed == true;
}

class _ResetAppDataDialog extends StatefulWidget {
  const _ResetAppDataDialog();

  @override
  State<_ResetAppDataDialog> createState() => _ResetAppDataDialogState();
}

enum _ResetDialogMode { verifyAndReset, forgotPin, changePin }

class _ResetAppDataDialogState extends State<_ResetAppDataDialog> {
  final _pinController = TextEditingController();
  final _recoveryController = TextEditingController();
  final _oldPinController = TextEditingController();
  final _newPinController = TextEditingController();

  _ResetDialogMode _mode = _ResetDialogMode.verifyAndReset;
  String _savedPin = kDefaultResetPin;
  bool _isLoading = true;
  bool _obscurePin = true;
  String? _errorText;
  String? _infoText;

  @override
  void initState() {
    super.initState();
    _loadPin();
  }

  Future<void> _loadPin() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_prefsKeyResetPin);
    if (!mounted) return;
    setState(() {
      _savedPin = (stored != null && stored.length == 4)
          ? stored
          : kDefaultResetPin;
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _pinController.dispose();
    _recoveryController.dispose();
    _oldPinController.dispose();
    _newPinController.dispose();
    super.dispose();
  }

  void _confirmReset() {
    final entered = _pinController.text.trim();
    if (entered.length != 4) {
      setState(() => _errorText = 'Please enter 4-digit PIN.');
      return;
    }
    if (entered != _savedPin) {
      setState(() => _errorText = 'Wrong PIN! Default PIN is 1234.');
      return;
    }
    Navigator.of(context).pop(true);
  }

  Future<void> _handleForgotPin() async {
    if (_recoveryController.text.trim().toUpperCase() != 'RESET') {
      setState(() => _errorText = 'Please type RESET to restore default PIN.');
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKeyResetPin, kDefaultResetPin);
    if (!mounted) return;
    setState(() {
      _savedPin = kDefaultResetPin;
      _mode = _ResetDialogMode.verifyAndReset;
      _pinController.clear();
      _recoveryController.clear();
      _errorText = null;
      _infoText = 'PIN restored to default (1234).';
    });
  }

  Future<void> _handleChangePin() async {
    final oldPin = _oldPinController.text.trim();
    final newPin = _newPinController.text.trim();
    if (oldPin != _savedPin) {
      setState(() => _errorText = 'Current PIN is incorrect.');
      return;
    }
    if (newPin.length != 4) {
      setState(() => _errorText = 'New PIN must be exactly 4 digits.');
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKeyResetPin, newPin);
    if (!mounted) return;
    setState(() {
      _savedPin = newPin;
      _mode = _ResetDialogMode.verifyAndReset;
      _oldPinController.clear();
      _newPinController.clear();
      _pinController.clear();
      _errorText = null;
      _infoText = 'PIN updated successfully.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(22, 18, 16, 10),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: const Color(0xFFFEE2E2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _mode == _ResetDialogMode.verifyAndReset
                  ? Icons.warning_amber_rounded
                  : Icons.lock_reset_rounded,
              color: Colors.red.shade700,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              switch (_mode) {
                _ResetDialogMode.verifyAndReset => 'Reset All App Data',
                _ResetDialogMode.forgotPin => 'Forgot Reset PIN',
                _ResetDialogMode.changePin => 'Change 4-Digit PIN',
              },
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(false),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: _isLoading
            ? const SizedBox(
                height: 100,
                child: Center(child: CircularProgressIndicator()),
              )
            : switch (_mode) {
                _ResetDialogMode.verifyAndReset => _buildVerifyContent(),
                _ResetDialogMode.forgotPin => _buildForgotContent(),
                _ResetDialogMode.changePin => _buildChangePinContent(),
              },
      ),
      actions: switch (_mode) {
        _ResetDialogMode.verifyAndReset => [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: _isLoading ? null : _confirmReset,
            icon: const Icon(Icons.delete_forever_rounded, size: 18),
            label: const Text('Reset Everything'),
          ),
        ],
        _ResetDialogMode.forgotPin => [
          TextButton(
            onPressed: () => setState(() {
              _mode = _ResetDialogMode.verifyAndReset;
              _errorText = null;
            }),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: _handleForgotPin,
            child: const Text('Restore Default (1234)'),
          ),
        ],
        _ResetDialogMode.changePin => [
          TextButton(
            onPressed: () => setState(() {
              _mode = _ResetDialogMode.verifyAndReset;
              _errorText = null;
            }),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: _handleChangePin,
            child: const Text('Save New PIN'),
          ),
        ],
      },
    );
  }

  Widget _buildVerifyContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFFECACA)),
          ),
          child: Text(
            'Ye action saare products, images, bills/receipts, saved customers, '
            'aur Khata accounts/entries ko permanently delete kar dega.',
            style: TextStyle(
              fontSize: 12.5,
              color: Colors.red.shade900,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        if (_infoText != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppTheme.primaryLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _infoText!,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.primary,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        TextField(
          controller: _pinController,
          autofocus: true,
          obscureText: _obscurePin,
          maxLength: 4,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: 'Enter 4-Digit Security PIN',
            hintText: 'Default: 1234',
            prefixIcon: const Icon(Icons.pin_outlined),
            errorText: _errorText,
            suffixIcon: IconButton(
              tooltip: _obscurePin ? 'Show PIN' : 'Hide PIN',
              onPressed: () => setState(() => _obscurePin = !_obscurePin),
              icon: Icon(
                _obscurePin
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
          onChanged: (_) {
            if (_errorText != null) setState(() => _errorText = null);
          },
          onSubmitted: (_) => _confirmReset(),
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: () => setState(() {
                _mode = _ResetDialogMode.forgotPin;
                _errorText = null;
                _infoText = null;
              }),
              child: const Text('Forgot PIN?'),
            ),
            TextButton(
              onPressed: () => setState(() {
                _mode = _ResetDialogMode.changePin;
                _errorText = null;
                _infoText = null;
              }),
              child: const Text('Change PIN'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildForgotContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Agar aap apna custom PIN bhool gaye hain to neeche "RESET" likhein. '
          'Is se PIN wapas default (1234) par set ho jayega (app data delete nahi hoga).',
          style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _recoveryController,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            labelText: 'Type RESET to restore default PIN',
            hintText: 'RESET',
            errorText: _errorText,
          ),
          onChanged: (_) {
            if (_errorText != null) setState(() => _errorText = null);
          },
          onSubmitted: (_) => _handleForgotPin(),
        ),
      ],
    );
  }

  Widget _buildChangePinContent() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _oldPinController,
          autofocus: true,
          obscureText: true,
          maxLength: 4,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            labelText: 'Current 4-Digit PIN',
            prefixIcon: Icon(Icons.lock_outline_rounded),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _newPinController,
          obscureText: true,
          maxLength: 4,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: 'New 4-Digit PIN',
            prefixIcon: const Icon(Icons.pin_outlined),
            errorText: _errorText,
          ),
          onChanged: (_) {
            if (_errorText != null) setState(() => _errorText = null);
          },
          onSubmitted: (_) => _handleChangePin(),
        ),
      ],
    );
  }
}
