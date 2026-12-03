import 'package:shared_preferences/shared_preferences.dart';

class SecuritySettings {
  const SecuritySettings({
    this.masterPin = '1234',
    this.dualPinEnabled = false,
    this.partnerPin = '',
    this.requirePinForSensitiveActions = false,
  });

  static const _kMasterPin = 'security_master_pin';
  static const _kDualPinEnabled = 'security_dual_pin_enabled';
  static const _kPartnerPin = 'security_partner_pin';
  static const _kRequirePinSensitive = 'security_require_pin_sensitive';

  final String masterPin;
  final bool dualPinEnabled;
  final String partnerPin;
  final bool requirePinForSensitiveActions;

  bool get isDualPinActive => dualPinEnabled && partnerPin.length == 4;

  bool verify({required String master, String partner = ''}) {
    if (master.trim() != masterPin) return false;
    if (isDualPinActive && partner.trim() != partnerPin) return false;
    return true;
  }

  SecuritySettings copyWith({
    String? masterPin,
    bool? dualPinEnabled,
    String? partnerPin,
    bool? requirePinForSensitiveActions,
  }) {
    return SecuritySettings(
      masterPin: masterPin ?? this.masterPin,
      dualPinEnabled: dualPinEnabled ?? this.dualPinEnabled,
      partnerPin: partnerPin ?? this.partnerPin,
      requirePinForSensitiveActions:
          requirePinForSensitiveActions ?? this.requirePinForSensitiveActions,
    );
  }

  static Future<SecuritySettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final master = prefs.getString(_kMasterPin);
      return SecuritySettings(
        masterPin: (master != null && master.length == 4) ? master : '1234',
        dualPinEnabled: prefs.getBool(_kDualPinEnabled) ?? false,
        partnerPin: prefs.getString(_kPartnerPin) ?? '',
        requirePinForSensitiveActions:
            prefs.getBool(_kRequirePinSensitive) ?? false,
      );
    } catch (_) {
      return const SecuritySettings();
    }
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kMasterPin, masterPin);
      await prefs.setBool(_kDualPinEnabled, dualPinEnabled);
      await prefs.setString(_kPartnerPin, partnerPin);
      await prefs.setBool(
        _kRequirePinSensitive,
        requirePinForSensitiveActions,
      );
    } catch (_) {}
  }
}
