import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/customer.dart';
import '../../state/shop_controller.dart';
import '../shortcuts/app_shortcuts.dart';
import '../theme/app_theme.dart';

/// Opens the "New Customer" card and, if confirmed, starts a new bill session.
/// Returns `true` when a bill was created.
Future<bool> startNewCustomerBill(
  BuildContext context,
  ShopController controller,
) async {
  final result = await showDialog<NewCustomerCardResult>(
    context: context,
    builder: (_) => const NewCustomerCardDialog(),
  );
  if (result == null) return false;

  await controller.createCustomerSessionFromCard(
    name: result.name,
    phone: result.phone,
    address: result.address,
    isWholesale: result.isWholesale,
  );
  return true;
}

class NewCustomerCardResult {
  const NewCustomerCardResult({
    required this.name,
    required this.phone,
    required this.address,
    this.isWholesale = false,
  });

  final String name;
  final String phone;
  final String address;
  final bool isWholesale;
}

class NewCustomerCardDialog extends StatefulWidget {
  const NewCustomerCardDialog({super.key});

  @override
  State<NewCustomerCardDialog> createState() => _NewCustomerCardDialogState();
}

class _NewCustomerCardDialogState extends State<NewCustomerCardDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _nameFocus = FocusNode();
  final _phoneFocus = FocusNode();
  final _addressFocus = FocusNode();
  bool _isWholesale = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _nameFocus.dispose();
    _phoneFocus.dispose();
    _addressFocus.dispose();
    super.dispose();
  }

  void _selectCustomerType(bool wholesale) {
    setState(() {
      _isWholesale = wholesale;
    });
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final enteredName = _nameController.text.trim();
    final resolvedName = enteredName.isNotEmpty
        ? enteredName
        : (_isWholesale ? 'Wholesale Customer' : 'Retail Customer');
    Navigator.of(context).pop(
      NewCustomerCardResult(
        name: resolvedName,
        phone: _phoneController.text.trim(),
        address: _addressController.text.trim(),
        isWholesale: _isWholesale,
      ),
    );
  }

  bool _focusedFieldIsEmpty() {
    if (_nameFocus.hasFocus) return _nameController.text.isEmpty;
    if (_phoneFocus.hasFocus) return _phoneController.text.isEmpty;
    if (_addressFocus.hasFocus) return _addressController.text.isEmpty;
    return true;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight) {
      if (HardwareKeyboard.instance.isControlPressed || _focusedFieldIsEmpty()) {
        _selectCustomerType(key == LogicalKeyboardKey.arrowRight);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.enter, control: true): _submit,
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): _submit,
      },
      child: Focus(
        onKeyEvent: _handleKeyEvent,
        child: _buildDialog(context),
      ),
    );
  }

  Widget _buildDialog(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Card(
          elevation: 6,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppTheme.borderSubtle),
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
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
                          Icons.person_add_alt_1_rounded,
                          color: AppTheme.primary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'New Customer',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            Text(
                              'Select Retail or Wholesale customer & enter details',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _CustomerTypeButton(
                          label: 'Retail Customer',
                          icon: Icons.person_outline_rounded,
                          selected: !_isWholesale,
                          activeColor: AppTheme.primary,
                          onTap: () => _selectCustomerType(false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _CustomerTypeButton(
                          label: 'Wholesale Customer',
                          icon: Icons.storefront_outlined,
                          selected: _isWholesale,
                          activeColor: const Color(0xFFB45309),
                          onTap: () => _selectCustomerType(true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ArrowNavigableField(
                    nextFocus: _phoneFocus,
                    child: TextFormField(
                      controller: _nameController,
                      focusNode: _nameFocus,
                      autofocus: true,
                      textInputAction: TextInputAction.next,
                      onFieldSubmitted: (_) => _phoneFocus.requestFocus(),
                      decoration: InputDecoration(
                        labelText: 'Customer Name (Optional)',
                        hintText: _isWholesale
                            ? '"Wholesale Customer"'
                            : '"Retail Customer"',
                        prefixIcon: const Icon(Icons.person_outline_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ArrowNavigableField(
                    previousFocus: _nameFocus,
                    nextFocus: _addressFocus,
                    child: TextFormField(
                      controller: _phoneController,
                      focusNode: _phoneFocus,
                      textInputAction: TextInputAction.next,
                      onFieldSubmitted: (_) => _addressFocus.requestFocus(),
                      decoration: const InputDecoration(
                        labelText: 'Phone Number (Optional)',
                        hintText: 'e.g. 0300-1234567',
                        prefixIcon: Icon(Icons.phone_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ArrowNavigableField(
                    previousFocus: _phoneFocus,
                    child: TextFormField(
                      controller: _addressController,
                      focusNode: _addressFocus,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(
                        labelText: 'Address / Details (Optional)',
                        hintText: 'Optional address or notes',
                        prefixIcon: Icon(Icons.location_on_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Tooltip(
                        message: 'Cancel (Esc)',
                        child: TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Tooltip(
                        message: 'Start Bill (Enter / Ctrl+Enter)',
                        child: FilledButton.icon(
                          onPressed: _submit,
                          icon: const Icon(Icons.check_rounded, size: 18),
                          label: const Text('Start Bill'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomerTypeButton extends StatelessWidget {
  const _CustomerTypeButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? activeColor.withValues(alpha: 0.1)
          : const Color(0xFFF8FAFC),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? activeColor : AppTheme.borderSubtle,
              width: selected ? 1.6 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? activeColor : AppTheme.textSecondary,
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: selected ? activeColor : AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CustomerFormResult {
  const CustomerFormResult({
    required this.name,
    required this.phone,
    required this.address,
  });

  final String name;
  final String phone;
  final String address;
}

class CustomerFormDialog extends StatefulWidget {
  const CustomerFormDialog({super.key, this.existingCustomer});

  final Customer? existingCustomer;

  @override
  State<CustomerFormDialog> createState() => _CustomerFormDialogState();
}

class _CustomerFormDialogState extends State<CustomerFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;

  final FocusNode _nameFocus = FocusNode();
  final FocusNode _phoneFocus = FocusNode();
  final FocusNode _addressFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.existingCustomer?.name ?? '',
    );
    _phoneController = TextEditingController(
      text: widget.existingCustomer?.phone ?? '',
    );
    _addressController = TextEditingController(
      text: widget.existingCustomer?.address ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _nameFocus.dispose();
    _phoneFocus.dispose();
    _addressFocus.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      CustomerFormResult(
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
        address: _addressController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingCustomer != null;
    return DialogSubmitShortcuts(
      onSubmit: _submit,
      child: _buildDialog(isEditing),
    );
  }

  Widget _buildDialog(bool isEditing) {
    return AlertDialog(
      title: Text(isEditing ? 'Edit Customer' : 'Add Customer'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ArrowNavigableField(
                nextFocus: _phoneFocus,
                child: TextFormField(
                  controller: _nameController,
                  focusNode: _nameFocus,
                  autofocus: true,
                  textInputAction: TextInputAction.next,
                  onFieldSubmitted: (_) => _phoneFocus.requestFocus(),
                  decoration: const InputDecoration(
                    labelText: 'Customer Name *',
                    hintText: 'e.g. Ali Electronics / Bilal',
                    prefixIcon: Icon(Icons.person_outline_rounded),
                  ),
                  validator: (val) => (val == null || val.trim().isEmpty)
                      ? 'Customer name is required'
                      : null,
                ),
              ),
              const SizedBox(height: 12),
              ArrowNavigableField(
                previousFocus: _nameFocus,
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
                child: TextFormField(
                  controller: _addressController,
                  focusNode: _addressFocus,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    labelText: 'Address / Notes',
                    hintText: 'Optional shop or city address',
                    prefixIcon: Icon(Icons.location_on_outlined),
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
          icon: const Icon(Icons.save_rounded, size: 18),
          label: Text(isEditing ? 'Update' : 'Save Customer'),
        ),
      ],
    );
  }
}

class CustomerPickerDialog extends StatefulWidget {
  const CustomerPickerDialog({super.key, required this.controller});

  final ShopController controller;

  @override
  State<CustomerPickerDialog> createState() => _CustomerPickerDialogState();
}

class _CustomerPickerDialogState extends State<CustomerPickerDialog> {
  String _search = '';
  late final TextEditingController _walkInLabelController;

  @override
  void initState() {
    super.initState();
    final active = widget.controller.activeCart;
    _walkInLabelController = TextEditingController(
      text: active?.customer == null ? (active?.label ?? 'Walk-in') : 'Walk-in',
    );
  }

  @override
  void dispose() {
    _walkInLabelController.dispose();
    super.dispose();
  }

  Future<void> _addAndSelectCustomer() async {
    final result = await showDialog<CustomerFormResult>(
      context: context,
      builder: (_) => const CustomerFormDialog(),
    );
    if (result == null) return;

    final created = await widget.controller.addCustomer(
      name: result.name,
      phone: result.phone,
      address: result.address,
    );
    widget.controller.assignCustomerToActiveCart(created);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final customers = widget.controller.allCustomers.where((c) {
      final q = _search.trim().toLowerCase();
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.phone.toLowerCase().contains(q);
    }).toList();

    return AlertDialog(
      title: const Text('Assign Customer to Bill'),
      content: SizedBox(
        width: 480,
        height: 430,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _walkInLabelController,
                    decoration: const InputDecoration(
                      labelText: 'Walk-in / Quick Counter Label',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () {
                    widget.controller.assignCustomerToActiveCart(
                      null,
                      customLabel: _walkInLabelController.text,
                    );
                    Navigator.of(context).pop();
                  },
                  child: const Text('Use Walk-in'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    autofocus: true,
                    onChanged: (v) => setState(() => _search = v),
                    onSubmitted: (_) {
                      if (customers.isEmpty) return;
                      widget.controller.assignCustomerToActiveCart(
                        customers.first,
                      );
                      Navigator.of(context).pop();
                    },
                    decoration: const InputDecoration(
                      hintText: 'Search saved customers... (Enter = pehla)',
                      prefixIcon: Icon(Icons.search_rounded, size: 19),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _addAndSelectCustomer,
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: const Text('New'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: customers.isEmpty
                  ? const Center(
                      child: Text(
                        'No saved customers found.\nClick "New" to add a customer.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    )
                  : ListView.separated(
                      itemCount: customers.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final c = customers[index];
                        final isSelected =
                            widget.controller.activeCart?.customer?.id == c.id;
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
                            backgroundColor: AppTheme.primary,
                            foregroundColor: Colors.white,
                            child: Text(
                              c.name.isEmpty ? '?' : c.name[0].toUpperCase(),
                            ),
                          ),
                          title: Text(
                            c.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: c.phone.isEmpty && c.address.isEmpty
                              ? null
                              : Text(
                                  [
                                    if (c.phone.isNotEmpty) c.phone,
                                    if (c.address.isNotEmpty) c.address,
                                  ].join(' • '),
                                ),
                          trailing: isSelected
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppTheme.primary,
                                )
                              : const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            widget.controller.assignCustomerToActiveCart(c);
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
