import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../core/app_info.dart';
import '../../domain/models/bill_settings.dart';
import '../../domain/models/sale_receipt.dart';
import '../../state/shop_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/keyboard_shortcuts_dialog.dart';
import '../widgets/raheem_logo.dart';
import '../widgets/receipt_preview_dialog.dart';
import '../widgets/reset_data_dialog.dart';
import '../widgets/security_pin_dialog.dart';
import '../widgets/update_dialog.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.controller,
  });

  final ShopController controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _shopNameCtrl;
  late final TextEditingController _taglineCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _footerCtrl;
  late BillTemplate _template;
  late bool _showLogo;
  late bool _showPriceCode;
  late String _customLogoPath;
  bool _isSavingBill = false;
  late final TextEditingController _updateUrlCtrl;
  bool _isCheckingUpdates = false;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.billSettings;
    _shopNameCtrl = TextEditingController(text: s.shopName);
    _taglineCtrl = TextEditingController(text: s.tagline);
    _phoneCtrl = TextEditingController(text: s.phone);
    _addressCtrl = TextEditingController(text: s.address);
    _footerCtrl = TextEditingController(text: s.footerNote);
    _template = s.template;
    _showLogo = s.showLogo;
    _showPriceCode = s.showPriceCode;
    _customLogoPath = s.customLogoPath;
    _updateUrlCtrl = TextEditingController(
      text: widget.controller.updateFeedUrl,
    );
  }

  @override
  void dispose() {
    _shopNameCtrl.dispose();
    _taglineCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _footerCtrl.dispose();
    _updateUrlCtrl.dispose();
    super.dispose();
  }

  BillSettings _draftBillSettings() {
    return BillSettings(
      shopName: _shopNameCtrl.text.trim().isEmpty
          ? 'Raheem Electronics'
          : _shopNameCtrl.text.trim(),
      tagline: _taglineCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      footerNote: _footerCtrl.text.trim(),
      template: _template,
      showLogo: _showLogo,
      showPriceCode: _showPriceCode,
      customLogoPath: _customLogoPath,
    );
  }

  Future<void> _pickCustomLogo() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp', 'bmp'],
      dialogTitle: 'Select Shop Logo for Bill',
    );
    if (picked == null || picked.path == null) return;
    final src = File(picked.path!);
    if (!src.existsSync()) return;

    final ext = p.extension(src.path).toLowerCase();
    final safeExt = ext.isEmpty ? '.png' : ext;
    final destPath = p.join(
      widget.controller.dataDirectoryPath,
      'shop_logo$safeExt',
    );
    await src.copy(destPath);
    if (!mounted) return;
    setState(() {
      _customLogoPath = destPath;
      _showLogo = true;
    });
  }

  Future<void> _saveBillSettings() async {
    setState(() => _isSavingBill = true);
    try {
      await widget.controller.updateBillSettings(_draftBillSettings());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bill design & shop details saved.'),
          backgroundColor: AppTheme.primary,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSavingBill = false);
    }
  }

  void _previewSampleBill() {
    final sample = SaleReceipt(
      id: 0,
      receiptNumber: 'RE-SAMPLE-0001',
      customerName: 'Sample Customer',
      customerPhone: '0300-1234567',
      subtotal: 2500,
      discount: 100,
      totalAmount: 2400,
      cashReceived: 2500,
      changeAmount: 100,
      itemCount: 3,
      createdAt: DateTime.now(),
      items: const [
        SaleReceiptLine(
          productName: 'Soldering Iron 60W',
          priceCode: 'ABC',
          unitPrice: 1200,
          quantity: 1,
          lineTotal: 1200,
        ),
        SaleReceiptLine(
          productName: 'Multimeter DT830D',
          priceCode: 'XYZ',
          unitPrice: 650,
          quantity: 2,
          lineTotal: 1300,
        ),
      ],
    );
    showDialog<void>(
      context: context,
      builder: (_) => ReceiptPreviewDialog(
        receipt: sample,
        settings: _draftBillSettings(),
      ),
    );
  }
  Future<void> _openDataFolder() async {
    final dirPath = widget.controller.dataDirectoryPath;
    if (Platform.isWindows) {
      await Process.run('explorer', [dirPath]);
    }
  }

  Future<void> _changeDataDirectory() async {
    final pickedUri = await FilePicker.pickDirectory(
      dialogTitle: 'Select Portable Database Folder',
    );
    if (pickedUri == null) return;
    final pickedDir = pickedUri.toFilePath();
    if (pickedDir.trim().isEmpty) return;
    if (!mounted) return;

    final copyChoice = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Move / Connect Database Folder'),
        content: Text(
          'New Folder:\n$pickedDir\n\n'
          'Kya mojooda database aur product pictures is naye folder mein copy karni hain?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Use Existing Folder Only'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Copy Data & Switch'),
          ),
        ],
      ),
    );

    if (copyChoice == null) return;

    try {
      await widget.controller.changeDataDirectory(
        pickedDir,
        copyExistingData: copyChoice,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Database folder switched to: $pickedDir'),
          backgroundColor: AppTheme.primary,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to switch database folder: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _resetAllData() async {
    if (widget.controller.securitySettings.isDualPinActive) {
      final dualOk = await verifySecurityPin(
        context,
        widget.controller,
        title: 'Dual PIN Verification',
        subtitle:
            'Reset karne ke liye Owner aur Partner dono ke PIN zaroori hain.',
        forcePrompt: true,
      );
      if (!dualOk || !mounted) return;
    }
    final confirmed = await showResetAppDataDialog(context);
    if (!confirmed || !mounted) return;

    await widget.controller.resetAllData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('All app data has been reset.'),
        backgroundColor: AppTheme.primary,
      ),
    );
  }

  Future<void> _openChangeMasterPinDialog() async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    String? error;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Change Owner Master PIN'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: currentCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Current Master PIN (default 1234)',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'New 4-Digit Master PIN',
                    counterText: '',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final cur = currentCtrl.text.trim();
                final next = newCtrl.text.trim();
                if (cur != widget.controller.securitySettings.masterPin) {
                  setDialogState(() => error = 'Current Master PIN ghalat hai.');
                  return;
                }
                if (next.length != 4) {
                  setDialogState(
                    () => error = 'New PIN 4 digits ka hona chahiye.',
                  );
                  return;
                }
                await widget.controller.updateSecuritySettings(
                  widget.controller.securitySettings.copyWith(masterPin: next),
                );
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              child: const Text('Save PIN'),
            ),
          ],
        ),
      ),
    );
    currentCtrl.dispose();
    newCtrl.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Owner Master PIN updated.'),
          backgroundColor: AppTheme.primary,
        ),
      );
    }
  }

  Future<void> _openPartnerPinDialog() async {
    final ownerOk = await verifySecurityPin(
      context,
      widget.controller,
      title: 'Owner Verification',
      subtitle:
          'Partner PIN set ya change karne ke liye Owner Master PIN darj karein.',
      forcePrompt: true,
    );
    if (!ownerOk || !mounted) return;

    final partnerCtrl = TextEditingController(
      text: widget.controller.securitySettings.partnerPin,
    );
    String? error;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Set Partner 4-Digit PIN'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Dual PIN on hone par koi bhi sensitive kaam (Khata Void, Product Delete, Reset) akele nahi ho sakega — dono PIN lagane honge.',
                  style: TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: partnerCtrl,
                  obscureText: true,
                  maxLength: 4,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Partner 4-Digit PIN',
                    counterText: '',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    error!,
                    style: TextStyle(color: Colors.red.shade700, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final pin = partnerCtrl.text.trim();
                if (pin.length != 4) {
                  setDialogState(
                    () => error = '4-digit Partner PIN darj karein.',
                  );
                  return;
                }
                await widget.controller.updateSecuritySettings(
                  widget.controller.securitySettings.copyWith(
                    partnerPin: pin,
                    dualPinEnabled: true,
                  ),
                );
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              child: const Text('Save & Enable Dual PIN'),
            ),
          ],
        ),
      ),
    );
    partnerCtrl.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dual Partner PIN active ho gaya hai.'),
          backgroundColor: AppTheme.primary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildTopHeader(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildBillDesignCard(),
                    const SizedBox(height: 16),
                    _buildSecurityCard(),
                    const SizedBox(height: 16),
                    _buildDatabaseCard(),
                    const SizedBox(height: 16),
                    _buildAutoUpdaterCard(),
                    const SizedBox(height: 16),
                    _buildHelpShortcutsCard(),
                    const SizedBox(height: 16),
                    _buildResetDataCard(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.borderSubtle)),
      ),
      child: const Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Settings',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  'Database location, keyboard shortcuts, and app reset',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBillDesignCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.receipt_long_rounded,
                    color: AppTheme.primary,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bill Design & Shop Details',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        '3 templates mein se design chunein aur apni shop ki details set karein',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Select Bill Template',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final cardW = constraints.maxWidth < 600
                    ? constraints.maxWidth
                    : (constraints.maxWidth - 20) / 3;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final t in BillTemplate.values)
                      SizedBox(
                        width: cardW,
                        child: _TemplateOptionCard(
                          template: t,
                          selected: _template == t,
                          onTap: () => setState(() => _template = t),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _shopNameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Shop Name',
                      prefixIcon: Icon(Icons.storefront_outlined),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _taglineCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Tagline / Subtitle',
                      prefixIcon: Icon(Icons.short_text_rounded),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _phoneCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Shop Phone',
                      hintText: 'e.g. 0300-1234567',
                      prefixIcon: Icon(Icons.phone_outlined),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _addressCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Shop Address',
                      hintText: 'e.g. Hall Road, Lahore',
                      prefixIcon: Icon(Icons.location_on_outlined),
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _footerCtrl,
              decoration: const InputDecoration(
                labelText: 'Bill Footer Note',
                prefixIcon: Icon(Icons.notes_rounded),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: Row(
                children: [
                  (_customLogoPath.isNotEmpty &&
                          File(_customLogoPath).existsSync())
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            File(_customLogoPath),
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                          ),
                        )
                      : const RaheemLogo(size: 48, borderRadius: 8),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bill Shop Logo',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        Text(
                          'Bill aur PDF invoice par dikhne wala logo',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _pickCustomLogo,
                        icon: const Icon(Icons.image_search_rounded, size: 17),
                        label: const Text('Change Logo'),
                      ),
                      if (_customLogoPath.isNotEmpty)
                        TextButton(
                          onPressed: () => setState(() => _customLogoPath = ''),
                          child: const Text('Reset Default'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: _showLogo,
                      onChanged: (v) => setState(() => _showLogo = v),
                    ),
                    const Text(
                      'Show Logo on Bill',
                      style: TextStyle(fontSize: 13),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Switch(
                      value: _showPriceCode,
                      onChanged: (v) => setState(() => _showPriceCode = v),
                    ),
                    const Text(
                      'Show Price Code',
                      style: TextStyle(fontSize: 13),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                OutlinedButton.icon(
                  onPressed: _previewSampleBill,
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('Preview Sample Bill'),
                ),
                FilledButton.icon(
                  onPressed: _isSavingBill ? null : _saveBillSettings,
                  icon: const Icon(Icons.save_rounded, size: 18),
                  label: const Text('Save Bill Design'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSecurityCard() {
    final sec = widget.controller.securitySettings;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.verified_user_rounded,
                    color: Color(0xFFB45309),
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Security & Anti-Tampering Lock',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        'Owner Master PIN, Dual Partner PIN aur sensitive actions par lock lagayein',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Require PIN for Sensitive Actions',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: const Text(
                'Khata entry cancel/void ya product delete karne par PIN maange ga',
                style: TextStyle(fontSize: 12.5),
              ),
              value: sec.requirePinForSensitiveActions,
              onChanged: (val) async {
                if (!val && sec.requirePinForSensitiveActions) {
                  final ok = await verifySecurityPin(
                    context,
                    widget.controller,
                    title: 'Disable PIN Lock',
                    subtitle: 'Lock hatane ke liye PIN verify karein.',
                    forcePrompt: true,
                  );
                  if (!ok || !mounted) return;
                }
                await widget.controller.updateSecuritySettings(
                  sec.copyWith(requirePinForSensitiveActions: val),
                );
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Dual / Partner PIN Lock',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: Text(
                sec.isDualPinActive
                    ? 'Active: Owner + Partner dono ke PIN zaroori hain'
                    : 'Off: Sirf Owner PIN se verify hota hai',
                style: const TextStyle(fontSize: 12.5),
              ),
              value: sec.isDualPinActive,
              onChanged: (val) async {
                if (val) {
                  await _openPartnerPinDialog();
                } else {
                  final ok = await verifySecurityPin(
                    context,
                    widget.controller,
                    title: 'Disable Dual Partner PIN',
                    subtitle:
                        'Dual PIN band karne ke liye dono PIN darj karein.',
                    forcePrompt: true,
                  );
                  if (!ok || !mounted) return;
                  await widget.controller.updateSecuritySettings(
                    sec.copyWith(dualPinEnabled: false),
                  );
                }
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _openChangeMasterPinDialog,
                  icon: const Icon(Icons.key_rounded, size: 17),
                  label: const Text('Change Owner Master PIN'),
                ),
                OutlinedButton.icon(
                  onPressed: _openPartnerPinDialog,
                  icon: const Icon(Icons.group_rounded, size: 17),
                  label: Text(
                    sec.partnerPin.length == 4
                        ? 'Change Partner PIN'
                        : 'Set Partner PIN',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDatabaseCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.folder_special_outlined,
                    color: AppTheme.primary,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Portable Database Location',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        'Backup, move, or connect a separate SQLite data folder',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.borderSubtle),
              ),
              child: SelectableText(
                widget.controller.databaseFilePath,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (Platform.isWindows)
                  OutlinedButton.icon(
                    onPressed: _openDataFolder,
                    icon: const Icon(Icons.folder_open_rounded, size: 17),
                    label: const Text('Open Folder'),
                  ),
                FilledButton.icon(
                  onPressed: _changeDataDirectory,
                  icon: const Icon(Icons.drive_file_move_outlined, size: 17),
                  label: const Text('Change / Move DB Folder'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveUpdateUrl() async {
    await widget.controller.saveUpdatePreferences(
      feedUrl: _updateUrlCtrl.text.trim(),
      autoCheck: widget.controller.autoCheckUpdates,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Update Feed URL saved.'),
        backgroundColor: AppTheme.primary,
      ),
    );
  }

  Future<void> _checkForUpdatesNow() async {
    setState(() => _isCheckingUpdates = true);
    try {
      await widget.controller.saveUpdatePreferences(
        feedUrl: _updateUrlCtrl.text.trim(),
        autoCheck: widget.controller.autoCheckUpdates,
      );
      final info = await widget.controller.checkForUpdates(silent: false);
      if (!mounted) return;
      if (info == null) return;
      if (info.isNewer) {
        await showAppUpdateDialog(context, info);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Aapka software latest version (v$kAppVersion) par hai.'),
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

  Widget _buildAutoUpdaterCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.system_update_alt_rounded,
                    color: AppTheme.primary,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'App Updates (Built-in Auto-Updater)',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      Text(
                        'Current Version: v$kAppVersion • GitHub Releases ya version.json URL lagayein',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _updateUrlCtrl,
              decoration: const InputDecoration(
                labelText: 'Update Feed URL (version.json ya GitHub Releases API)',
                hintText:
                    'https://api.github.com/repos/username/repo/releases/latest',
                prefixIcon: Icon(Icons.link_rounded),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Auto-check for updates on startup',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: const Text(
                'App khulte waqt internet hone par khud naya update check kare',
                style: TextStyle(fontSize: 12.5),
              ),
              value: widget.controller.autoCheckUpdates,
              onChanged: (val) => widget.controller.saveUpdatePreferences(
                feedUrl: _updateUrlCtrl.text.trim(),
                autoCheck: val,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _saveUpdateUrl,
                  icon: const Icon(Icons.save_outlined, size: 17),
                  label: const Text('Save URL'),
                ),
                FilledButton.icon(
                  onPressed: _isCheckingUpdates ? null : _checkForUpdatesNow,
                  icon: const Icon(Icons.refresh_rounded, size: 17),
                  label: Text(
                    _isCheckingUpdates
                        ? 'Checking...'
                        : 'Check for Updates Now',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHelpShortcutsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF2FF),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.keyboard_alt_outlined,
                color: Color(0xFF4338CA),
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Help & Keyboard Shortcuts',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    'Saare billing, navigation, Khata aur dialog shortcuts dekhein (F1 / Ctrl+/)',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.tonalIcon(
              onPressed: () => showKeyboardShortcutsDialog(context),
              icon: const Icon(Icons.help_outline_rounded, size: 18),
              label: const Text('View Shortcuts'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResetDataCard() {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFFFECACA)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.delete_sweep_outlined,
                color: Colors.red.shade700,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reset App Data',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  Text(
                    'Saare products, images, bills aur Khata clear karein (4-digit PIN: 1234)',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade700,
              ),
              onPressed: _resetAllData,
              icon: const Icon(Icons.delete_forever_rounded, size: 18),
              label: const Text('Reset App Data'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TemplateOptionCard extends StatelessWidget {
  const _TemplateOptionCard({
    required this.template,
    required this.selected,
    required this.onTap,
  });

  final BillTemplate template;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = switch (template) {
      BillTemplate.modern => AppTheme.primary,
      BillTemplate.classic => const Color(0xFF1E293B),
      BillTemplate.compact => const Color(0xFF0F172A),
    };

    return Material(
      color: selected ? accent.withValues(alpha: 0.07) : const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? accent : AppTheme.borderSubtle,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      template.label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: selected ? accent : AppTheme.textPrimary,
                      ),
                    ),
                  ),
                  if (selected)
                    Icon(Icons.check_circle_rounded, size: 17, color: accent),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                template.description,
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
