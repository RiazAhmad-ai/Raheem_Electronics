import 'package:shared_preferences/shared_preferences.dart';

enum BillTemplate {
  modern('Modern Teal', 'Clean teal accent header & modern layout'),
  classic('Classic Boxed', 'Traditional bordered invoice & formal style'),
  compact('Express Minimal', 'Compact dark-slate monochrome receipt');

  const BillTemplate(this.label, this.description);
  final String label;
  final String description;

  static BillTemplate fromName(String? raw) {
    for (final t in values) {
      if (t.name == raw) return t;
    }
    return BillTemplate.modern;
  }
}

class BillSettings {
  const BillSettings({
    this.shopName = 'Rahim Electronics',
    this.tagline = 'Sales, Spares & Electronics',
    this.phone = '',
    this.address = '',
    this.footerNote =
        'Thank you for your business! Goods once sold will be exchanged as per shop policy.',
    this.template = BillTemplate.modern,
    this.showLogo = true,
    this.showPriceCode = true,
    this.customLogoPath = '',
  });

  static const _kShopName = 'bill_shop_name';
  static const _kTagline = 'bill_tagline';
  static const _kPhone = 'bill_phone';
  static const _kAddress = 'bill_address';
  static const _kFooter = 'bill_footer';
  static const _kTemplate = 'bill_template';
  static const _kShowLogo = 'bill_show_logo';
  static const _kShowPriceCode = 'bill_show_price_code';
  static const _kCustomLogoPath = 'bill_custom_logo_path';

  final String shopName;
  final String tagline;
  final String phone;
  final String address;
  final String footerNote;
  final BillTemplate template;
  final bool showLogo;
  final bool showPriceCode;
  final String customLogoPath;

  String get effectiveShopName =>
      shopName.trim().isEmpty ? 'Rahim Electronics' : shopName.trim();

  BillSettings copyWith({
    String? shopName,
    String? tagline,
    String? phone,
    String? address,
    String? footerNote,
    BillTemplate? template,
    bool? showLogo,
    bool? showPriceCode,
    String? customLogoPath,
  }) {
    return BillSettings(
      shopName: shopName ?? this.shopName,
      tagline: tagline ?? this.tagline,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      footerNote: footerNote ?? this.footerNote,
      template: template ?? this.template,
      showLogo: showLogo ?? this.showLogo,
      showPriceCode: showPriceCode ?? this.showPriceCode,
      customLogoPath: customLogoPath ?? this.customLogoPath,
    );
  }

  static Future<BillSettings> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedShopName = prefs.getString(_kShopName);
      final resolvedShopName = (savedShopName == null ||
              savedShopName.trim().isEmpty ||
              savedShopName.trim() == 'Raheem Electronics')
          ? 'Rahim Electronics'
          : savedShopName;
      return BillSettings(
        shopName: resolvedShopName,
        tagline: prefs.getString(_kTagline) ?? 'Sales, Spares & Electronics',
        phone: prefs.getString(_kPhone) ?? '',
        address: prefs.getString(_kAddress) ?? '',
        footerNote:
            prefs.getString(_kFooter) ??
            'Thank you for your business! Goods once sold will be exchanged as per shop policy.',
        template: BillTemplate.fromName(prefs.getString(_kTemplate)),
        showLogo: prefs.getBool(_kShowLogo) ?? true,
        showPriceCode: prefs.getBool(_kShowPriceCode) ?? true,
        customLogoPath: prefs.getString(_kCustomLogoPath) ?? '',
      );
    } catch (_) {
      return const BillSettings();
    }
  }

  Future<void> save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await Future.wait([
        prefs.setString(_kShopName, shopName),
        prefs.setString(_kTagline, tagline),
        prefs.setString(_kPhone, phone),
        prefs.setString(_kAddress, address),
        prefs.setString(_kFooter, footerNote),
        prefs.setString(_kTemplate, template.name),
        prefs.setBool(_kShowLogo, showLogo),
        prefs.setBool(_kShowPriceCode, showPriceCode),
        prefs.setString(_kCustomLogoPath, customLogoPath),
      ]);
    } catch (_) {}
  }
}
