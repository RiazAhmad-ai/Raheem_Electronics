import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../domain/models/khata_account.dart';
import '../../domain/models/khata_entry.dart';
import '../../state/shop_controller.dart';
import '../shortcuts/app_shortcuts.dart';
import '../theme/app_theme.dart';

class KhataAccountFormResult {
  const KhataAccountFormResult({
    required this.ownerName,
    required this.shopName,
    required this.phone,
    required this.address,
    required this.notes,
    this.openingBalance = 0,
  });

  final String ownerName;
  final String shopName;
  final String phone;
  final String address;
  final String notes;
  final double openingBalance;
}

class KhataAccountFormDialog extends StatefulWidget {
  const KhataAccountFormDialog({super.key, this.existingAccount});

  final KhataAccount? existingAccount;

  @override
  State<KhataAccountFormDialog> createState() => _KhataAccountFormDialogState();
}

class _KhataAccountFormDialogState extends State<KhataAccountFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _ownerController;
  late final TextEditingController _shopController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  late final TextEditingController _notesController;
  late final TextEditingController _openingController;

  final FocusNode _shopFocus = FocusNode();
  final FocusNode _ownerFocus = FocusNode();
  final FocusNode _phoneFocus = FocusNode();
  final FocusNode _addressFocus = FocusNode();
  final FocusNode _notesFocus = FocusNode();
  final FocusNode _openingFocus = FocusNode();

  bool get _isEditing => widget.existingAccount != null;

  @override
  void initState() {
    super.initState();
    final acc = widget.existingAccount;
    _ownerController = TextEditingController(text: acc?.ownerName ?? '');
    _shopController = TextEditingController(text: acc?.shopName ?? '');
    _phoneController = TextEditingController(text: acc?.phone ?? '');
    _addressController = TextEditingController(text: acc?.address ?? '');
    _notesController = TextEditingController(text: acc?.notes ?? '');
    _openingController = TextEditingController(text: '0');
  }

  @override
  void dispose() {
    _ownerController.dispose();
    _shopController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _notesController.dispose();
    _openingController.dispose();
    _shopFocus.dispose();
    _ownerFocus.dispose();
    _phoneFocus.dispose();
    _addressFocus.dispose();
    _notesFocus.dispose();
    _openingFocus.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final opening = double.tryParse(_openingController.text.trim()) ?? 0.0;
    Navigator.of(context).pop(
      KhataAccountFormResult(
        ownerName: _ownerController.text.trim(),
        shopName: _shopController.text.trim(),
        phone: _phoneController.text.trim(),
        address: _addressController.text.trim(),
        notes: _notesController.text.trim(),
        openingBalance: opening < 0 ? 0 : opening,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DialogSubmitShortcuts(
      onSubmit: _submit,
      child: _buildDialog(context),
    );
  }

  Widget _buildDialog(BuildContext context) {
    return AlertDialog(
      title: Text(
        _isEditing ? 'Edit Shopkeeper Khata' : 'New Shopkeeper Khata',
      ),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ArrowNavigableField(
                  nextFocus: _ownerFocus,
                  child: TextFormField(
                    controller: _shopController,
                    focusNode: _shopFocus,
                    autofocus: true,
                    textInputAction: TextInputAction.next,
                    onFieldSubmitted: (_) => _ownerFocus.requestFocus(),
                    decoration: const InputDecoration(
                      labelText: 'Shop Name',
                      hintText: 'e.g. Tariq Electronics / Bismillah Traders',
                      prefixIcon: Icon(Icons.store_outlined),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ArrowNavigableField(
                  previousFocus: _shopFocus,
                  nextFocus: _phoneFocus,
                  child: TextFormField(
                    controller: _ownerController,
                    focusNode: _ownerFocus,
                    textInputAction: TextInputAction.next,
                    onFieldSubmitted: (_) => _phoneFocus.requestFocus(),
                    decoration: const InputDecoration(
                      labelText: 'Shopkeeper / Customer Name *',
                      hintText: 'e.g. Haji Tariq',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                    validator: (val) => (val == null || val.trim().isEmpty)
                        ? 'Shopkeeper name is required'
                        : null,
                  ),
                ),
                const SizedBox(height: 12),
                ArrowNavigableField(
                  previousFocus: _ownerFocus,
                  nextFocus: _addressFocus,
                  child: TextFormField(
                    controller: _phoneController,
                    focusNode: _phoneFocus,
                    textInputAction: TextInputAction.next,
                    onFieldSubmitted: (_) => _addressFocus.requestFocus(),
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      hintText: 'e.g. 0300-1234567',
                      prefixIcon: Icon(Icons.phone_outlined),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ArrowNavigableField(
                  previousFocus: _phoneFocus,
                  nextFocus: _notesFocus,
                  child: TextFormField(
                    controller: _addressController,
                    focusNode: _addressFocus,
                    textInputAction: TextInputAction.next,
                    onFieldSubmitted: (_) => _notesFocus.requestFocus(),
                    decoration: const InputDecoration(
                      labelText: 'Shop Address / Market / City',
                      hintText: 'e.g. Hall Road, Shop #14',
                      prefixIcon: Icon(Icons.location_on_outlined),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ArrowNavigableField(
                  previousFocus: _addressFocus,
                  nextFocus: _isEditing ? null : _openingFocus,
                  child: TextFormField(
                    controller: _notesController,
                    focusNode: _notesFocus,
                    textInputAction: _isEditing
                        ? TextInputAction.done
                        : TextInputAction.next,
                    onFieldSubmitted: (_) {
                      if (_isEditing) {
                        _submit();
                      } else {
                        _openingFocus.requestFocus();
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: 'Notes / Details',
                      hintText: 'Optional credit limit or remarks',
                      prefixIcon: Icon(Icons.notes_rounded),
                    ),
                  ),
                ),
                if (!_isEditing) ...[
                  const SizedBox(height: 12),
                  ArrowNavigableField(
                    previousFocus: _notesFocus,
                    child: TextFormField(
                      controller: _openingController,
                      focusNode: _openingFocus,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'^\d*\.?\d{0,2}'),
                        ),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Purana Baqaya / Opening Balance (Rs.)',
                        prefixText: 'Rs. ',
                        helperText: 'Agar pehle ka udhar baqi hai to likhein',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.save_rounded, size: 18),
          label: Text(_isEditing ? 'Update Khata' : 'Create Khata'),
        ),
      ],
    );
  }
}

class KhataEntryFormResult {
  const KhataEntryFormResult({
    required this.type,
    required this.amount,
    required this.description,
  });

  final KhataEntryType type;
  final double amount;
  final String description;
}

class KhataEntryFormDialog extends StatefulWidget {
  const KhataEntryFormDialog({
    super.key,
    required this.accountTitle,
    this.initialType = KhataEntryType.debit,
  });

  final String accountTitle;
  final KhataEntryType initialType;

  @override
  State<KhataEntryFormDialog> createState() => _KhataEntryFormDialogState();
}

class _KhataEntryFormDialogState extends State<KhataEntryFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late KhataEntryType _type;
  late final TextEditingController _amountController;
  late final TextEditingController _descController;
  final FocusNode _amountFocus = FocusNode();
  final FocusNode _descFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _amountController = TextEditingController();
    _descController = TextEditingController();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descController.dispose();
    _amountFocus.dispose();
    _descFocus.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    Navigator.of(context).pop(
      KhataEntryFormResult(
        type: _type,
        amount: amount,
        description: _descController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DialogSubmitShortcuts(
      onSubmit: _submit,
      child: _buildDialog(context),
    );
  }

  Widget _buildDialog(BuildContext context) {
    return AlertDialog(
      title: Text(
        _type == KhataEntryType.debit
            ? 'Add Udhar / Saman'
            : 'Receive Payment / Jama',
      ),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.accountTitle,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppTheme.primary,
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<KhataEntryType>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: KhataEntryType.debit,
                    icon: Icon(Icons.arrow_upward_rounded, size: 17),
                    label: Text('Udhar / Saman'),
                  ),
                  ButtonSegment(
                    value: KhataEntryType.credit,
                    icon: Icon(Icons.arrow_downward_rounded, size: 17),
                    label: Text('Payment / Jama'),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (sel) => setState(() => _type = sel.first),
              ),
              const SizedBox(height: 14),
              ArrowNavigableField(
                nextFocus: _descFocus,
                child: TextFormField(
                  controller: _amountController,
                  focusNode: _amountFocus,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  onFieldSubmitted: (_) => _descFocus.requestFocus(),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d*\.?\d{0,2}'),
                    ),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Amount (Rs.) *',
                    prefixText: 'Rs. ',
                  ),
                  validator: (val) {
                    final parsed = double.tryParse(val?.trim() ?? '');
                    if (parsed == null || parsed <= 0) {
                      return 'Enter amount greater than 0';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(height: 12),
              ArrowNavigableField(
                previousFocus: _amountFocus,
                child: TextFormField(
                  controller: _descController,
                  focusNode: _descFocus,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: _type == KhataEntryType.debit
                        ? 'Saman / Item Details'
                        : 'Payment Method / Details',
                    hintText: _type == KhataEntryType.debit
                        ? 'e.g. 5x Soldering Iron + Wire Roll'
                        : 'e.g. Cash received / JazzCash',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _submit,
          icon: const Icon(Icons.check_rounded, size: 18),
          label: const Text('Save Entry'),
        ),
      ],
    );
  }
}

class KhataAccountPickerDialog extends StatefulWidget {
  const KhataAccountPickerDialog({super.key, required this.controller});

  final ShopController controller;

  @override
  State<KhataAccountPickerDialog> createState() =>
      _KhataAccountPickerDialogState();
}

class _KhataAccountPickerDialogState extends State<KhataAccountPickerDialog> {
  String _search = '';

  Future<void> _createAndSelect() async {
    final result = await showDialog<KhataAccountFormResult>(
      context: context,
      builder: (_) => const KhataAccountFormDialog(),
    );
    if (result == null) return;

    final created = await widget.controller.addKhataAccount(
      ownerName: result.ownerName,
      shopName: result.shopName,
      phone: result.phone,
      address: result.address,
      notes: result.notes,
      openingBalance: result.openingBalance,
    );
    widget.controller.setActiveCartKhataMode(true, account: created);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final accounts = widget.controller.allKhataAccounts.where((a) {
      final q = _search.trim().toLowerCase();
      if (q.isEmpty) return true;
      return a.ownerName.toLowerCase().contains(q) ||
          a.shopName.toLowerCase().contains(q) ||
          a.phone.toLowerCase().contains(q);
    }).toList();

    return AlertDialog(
      title: const Text('Select Khata Shopkeeper'),
      content: SizedBox(
        width: 480,
        height: 410,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    autofocus: true,
                    onChanged: (v) => setState(() => _search = v),
                    onSubmitted: (_) {
                      if (accounts.isEmpty) return;
                      widget.controller.setActiveCartKhataMode(
                        true,
                        account: accounts.first,
                      );
                      Navigator.of(context).pop();
                    },
                    decoration: const InputDecoration(
                      hintText: 'Search shop, owner, phone... (Enter = pehla)',
                      prefixIcon: Icon(Icons.search_rounded, size: 19),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _createAndSelect,
                  icon: const Icon(Icons.add_business_rounded, size: 18),
                  label: const Text('New Khata'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: accounts.isEmpty
                  ? const Center(
                      child: Text(
                        'No Khata accounts yet.\nClick "New Khata" to create one.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      itemCount: accounts.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final acc = accounts[index];
                        final isSelected =
                            widget.controller.activeCart?.khataAccount?.id ==
                            acc.id;
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(
                              color: isSelected
                                  ? AppTheme.primary
                                  : AppTheme.borderSubtle,
                            ),
                          ),
                          tileColor: isSelected
                              ? AppTheme.primaryLight.withValues(alpha: 0.45)
                              : const Color(0xFFF8FAFC),
                          leading: CircleAvatar(
                            backgroundColor: AppTheme.sidebarBg,
                            foregroundColor: Colors.white,
                            child: Text(
                              acc.displayTitle.isEmpty
                                  ? '?'
                                  : acc.displayTitle[0].toUpperCase(),
                            ),
                          ),
                          title: Text(
                            acc.displayTitle,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            [
                              if (acc.phone.isNotEmpty) acc.phone,
                              'Baqaya: ${formatCurrency(acc.balance)}',
                            ].join(' • '),
                          ),
                          trailing: isSelected
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppTheme.primary,
                                )
                              : const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            widget.controller.setActiveCartKhataMode(
                              true,
                              account: acc,
                            );
                            Navigator.of(context).pop();
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
