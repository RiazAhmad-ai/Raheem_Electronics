import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../domain/models/customer.dart';
import '../../domain/models/product.dart';
import '../../domain/models/sale_receipt.dart';
import '../../services/csv_export_service.dart';
import '../../services/receipt_pdf_service.dart';
import '../../state/shop_controller.dart';
import '../shortcuts/app_shortcuts.dart';
import '../theme/app_theme.dart';
import '../widgets/app_search_field.dart';
import '../widgets/customer_dialogs.dart';
import '../widgets/product_badges.dart';
import '../widgets/product_image.dart';
import '../widgets/receipt_preview_dialog.dart';
import '../widgets/return_items_dialog.dart';

enum _ReceiptsSubTab { bills, customers }

enum _ReceiptDateFilter {
  all('All Dates'),
  today('Today'),
  week('Last 7 Days'),
  month('This Month');

  const _ReceiptDateFilter(this.label);
  final String label;
}

enum _ReceiptTypeFilter {
  all('All Types'),
  cash('Cash'),
  credit('Credit'),
  returned('Returned');

  const _ReceiptTypeFilter(this.label);
  final String label;
}

class ReceiptsScreen extends StatefulWidget {
  const ReceiptsScreen({
    super.key,
    required this.controller,
    this.shortcutDispatcher,
  });

  final ShopController controller;
  final ShortcutDispatcher? shortcutDispatcher;

  @override
  State<ReceiptsScreen> createState() => _ReceiptsScreenState();
}

class _ReceiptsScreenState extends State<ReceiptsScreen> {
  _ReceiptsSubTab _subTab = _ReceiptsSubTab.bills;
  _ReceiptDateFilter _dateFilter = _ReceiptDateFilter.all;
  _ReceiptTypeFilter _typeFilter = _ReceiptTypeFilter.all;
  int? _selectedCustomerId;
  late final TextEditingController _searchController;
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: widget.controller.receiptsSearchQuery,
    );
    widget.shortcutDispatcher?.register(this, {
      ShortcutAction.focusSearch: _focusSearch,
      ShortcutAction.createNew: _addCustomer,
      ShortcutAction.toggleView: () => _switchSubTab(
        _subTab == _ReceiptsSubTab.bills
            ? _ReceiptsSubTab.customers
            : _ReceiptsSubTab.bills,
      ),
    });
  }

  @override
  void dispose() {
    widget.shortcutDispatcher?.unregister(this);
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _focusSearch() {
    _searchFocusNode.requestFocus();
    _searchController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _searchController.text.length,
    );
  }

  void _onSearchChanged(String val) {
    if (_subTab == _ReceiptsSubTab.bills) {
      widget.controller.setReceiptsSearchQuery(val);
    } else {
      widget.controller.setCustomersSearchQuery(val);
    }
  }

  void _switchSubTab(_ReceiptsSubTab tab) {
    setState(() {
      _subTab = tab;
      _searchController.text = tab == _ReceiptsSubTab.bills
          ? widget.controller.receiptsSearchQuery
          : widget.controller.customersSearchQuery;
    });
  }

  Future<void> _addCustomer() async {
    final result = await showDialog<CustomerFormResult>(
      context: context,
      builder: (_) => const CustomerFormDialog(),
    );
    if (result == null) return;
    await widget.controller.addCustomer(
      name: result.name,
      phone: result.phone,
      address: result.address,
    );
  }

  Future<void> _editCustomer(Customer customer) async {
    final result = await showDialog<CustomerFormResult>(
      context: context,
      builder: (_) => CustomerFormDialog(existingCustomer: customer),
    );
    if (result == null) return;
    await widget.controller.updateCustomer(
      customer.copyWith(
        name: result.name,
        phone: result.phone,
        address: result.address,
      ),
    );
  }

  Future<void> _deleteCustomer(Customer customer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Customer?'),
        content: Text('Delete "${customer.name}" from saved customers?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || customer.id == null) return;
    await widget.controller.deleteCustomer(customer.id!);
  }

  void _openReceipt(SaleReceipt receipt) {
    showDialog<void>(
      context: context,
      builder: (_) => ReceiptPreviewDialog(
        receipt: receipt,
        settings: widget.controller.billSettings,
      ),
    );
  }

  Future<void> _returnFromReceipt(SaleReceipt receipt) async {
    final refund = await showDialog<double>(
      context: context,
      builder: (_) => ReturnBillItemsDialog(
        receipt: receipt,
        controller: widget.controller,
      ),
    );
    if (refund != null && refund > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Return recorded (${formatCurrency(refund)}) • Stock restored.',
          ),
          backgroundColor: AppTheme.primary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final receipts = widget.controller.filteredReceipts;
    final customers = widget.controller.filteredCustomers;

    return Column(
      children: [
        _buildHeader(),
        _buildSummaryStrip(),
        Expanded(
          child: _subTab == _ReceiptsSubTab.bills
              ? _buildReceiptsList(receipts)
              : _buildCustomersList(customers),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.borderSubtle)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 820;
          const titleBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Receipts & Customers',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                'View & print bill receipts or manage shop customers',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
              ),
            ],
          );

          final controls = Wrap(
            spacing: 10,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Tooltip(
                message: 'Switch Bill Receipts / Customers (Ctrl+G)',
                child: SegmentedButton<_ReceiptsSubTab>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(
                      value: _ReceiptsSubTab.bills,
                      icon: Icon(Icons.receipt_long_rounded, size: 18),
                      label: Text('Bill Receipts'),
                    ),
                    ButtonSegment(
                      value: _ReceiptsSubTab.customers,
                      icon: Icon(Icons.people_alt_outlined, size: 18),
                      label: Text('Customers'),
                    ),
                  ],
                  selected: {_subTab},
                  onSelectionChanged: (sel) => _switchSubTab(sel.first),
                ),
              ),
              SizedBox(
                width: constraints.maxWidth < 460
                    ? double.infinity
                    : (isNarrow ? 200 : 230),
                child: AppSearchField(
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  hintText: _subTab == _ReceiptsSubTab.bills
                      ? 'Search receipt # or customer (Ctrl+F)...'
                      : 'Search customer name or phone (Ctrl+F)...',
                  showClear: (_subTab == _ReceiptsSubTab.bills
                          ? widget.controller.receiptsSearchQuery
                          : widget.controller.customersSearchQuery)
                      .isNotEmpty,
                  onChanged: _onSearchChanged,
                  onClear: () => _onSearchChanged(''),
                ),
              ),
              if (_subTab == _ReceiptsSubTab.customers)
                Tooltip(
                  message: 'Add Customer (Ctrl+N)',
                  child: FilledButton.icon(
                    onPressed: _addCustomer,
                    icon: const Icon(
                      Icons.person_add_alt_1_rounded,
                      size: 18,
                    ),
                    label: const Text('Add Customer'),
                  ),
                ),
            ],
          );

          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                titleBlock,
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerRight, child: controls),
              ],
            );
          }

          return Row(
            children: [
              const Expanded(child: titleBlock),
              const SizedBox(width: 16),
              controls,
            ],
          );
        },
      ),
    );
  }

  List<SaleReceipt> _applyReceiptFilters(List<SaleReceipt> base) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final weekStart = todayStart.subtract(const Duration(days: 6));
    final monthStart = DateTime(now.year, now.month, 1);

    return base.where((r) {
      final dateOk = switch (_dateFilter) {
        _ReceiptDateFilter.all => true,
        _ReceiptDateFilter.today => !r.createdAt.isBefore(todayStart),
        _ReceiptDateFilter.week => !r.createdAt.isBefore(weekStart),
        _ReceiptDateFilter.month => !r.createdAt.isBefore(monthStart),
      };
      if (!dateOk) return false;
      return switch (_typeFilter) {
        _ReceiptTypeFilter.all => true,
        _ReceiptTypeFilter.cash => !r.isKhata,
        _ReceiptTypeFilter.credit => r.isKhata,
        _ReceiptTypeFilter.returned => r.totalReturnedUnits > 0,
      };
    }).toList();
  }

  Future<void> _exportReceiptsCsv(List<SaleReceipt> list) async {
    final path = await CsvExportService.exportReceipts(list);
    if (path != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Receipts exported to: $path'),
          backgroundColor: AppTheme.primary,
        ),
      );
    }
  }

  Widget _buildSummaryStrip() {
    final filteredBills = _applyReceiptFilters(widget.controller.filteredReceipts);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.borderSubtle)),
      ),
      child: Wrap(
        spacing: 18,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: [
          Wrap(
            spacing: 20,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _Metric(
                icon: Icons.receipt_outlined,
                label: 'Showing Bills',
                value:
                    '${filteredBills.length} / ${widget.controller.allReceipts.length}',
                color: AppTheme.textPrimary,
              ),
              _Metric(
                icon: Icons.people_outline_rounded,
                label: 'Saved Customers',
                value: '${widget.controller.allCustomers.length}',
                color: const Color(0xFF4338CA),
              ),
            ],
          ),
          if (_subTab == _ReceiptsSubTab.bills)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final df in _ReceiptDateFilter.values)
                  ChoiceChip(
                    label: Text(df.label, style: const TextStyle(fontSize: 11.5)),
                    selected: _dateFilter == df,
                    selectedColor: AppTheme.primaryLight,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _dateFilter = df),
                  ),
                const SizedBox(width: 4),
                for (final tf in _ReceiptTypeFilter.values)
                  ChoiceChip(
                    label: Text(tf.label, style: const TextStyle(fontSize: 11.5)),
                    selected: _typeFilter == tf,
                    selectedColor: const Color(0xFFFEF3C7),
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) => setState(() => _typeFilter = tf),
                  ),
                const SizedBox(width: 4),
                OutlinedButton.icon(
                  onPressed: filteredBills.isEmpty
                      ? null
                      : () => _exportReceiptsCsv(filteredBills),
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                  ),
                  icon: const Icon(Icons.download_rounded, size: 16),
                  label: const Text('Export CSV'),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildReceiptsList(List<SaleReceipt> rawReceipts) {
    final receipts = _applyReceiptFilters(rawReceipts);
    if (receipts.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 56,
              color: Color(0xFF94A3B8),
            ),
            SizedBox(height: 12),
            Text(
              'No bill receipts yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 4),
            Text(
              'Completed sales from the Home/Cart screen will appear here.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: receipts.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final r = receipts[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isCompact = constraints.maxWidth < 640;
                final leftInfo = Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.receipt_long_rounded,
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                r.receiptNumber,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              if (r.isKhata)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: const Text(
                                    'CREDIT',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFB45309),
                                    ),
                                  ),
                                ),
                              Text(
                                formatDateTime(r.createdAt),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${r.customerName}${r.customerPhone.isNotEmpty ? ' • ${r.customerPhone}' : ''} • ${r.itemCount} unit(s)${r.notes.isNotEmpty ? ' • ${r.notes}' : ''}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final amountBlock = Column(
                  crossAxisAlignment: isCompact
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatCurrency(r.totalAmount),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primary,
                      ),
                    ),
                    if (r.discount > 0)
                      Text(
                        'Disc: ${formatCurrency(r.discount)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                  ],
                );

                final actionButtons = Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (r.hasReturnableItems)
                      OutlinedButton.icon(
                        onPressed: () => _returnFromReceipt(r),
                        icon: const Icon(
                          Icons.assignment_return_rounded,
                          size: 16,
                        ),
                        label: const Text('Return'),
                      )
                    else if (r.totalReturnedUnits > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEE2E2),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Returned',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFB91C1C),
                          ),
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => _openReceipt(r),
                      icon: const Icon(Icons.visibility_outlined, size: 16),
                      label: const Text('View'),
                    ),
                    FilledButton.icon(
                      onPressed: () => ReceiptPdfService.printReceipt(
                        r,
                        settings: widget.controller.billSettings,
                      ),
                      icon: const Icon(Icons.print_rounded, size: 16),
                      label: const Text('Print'),
                    ),
                  ],
                );

                if (isCompact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      leftInfo,
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          amountBlock,
                          actionButtons,
                        ],
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: leftInfo),
                    const SizedBox(width: 14),
                    amountBlock,
                    const SizedBox(width: 14),
                    actionButtons,
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  List<SaleReceipt> _receiptsForCustomer(Customer customer) {
    final cId = customer.id;
    final cPhone = customer.phone.trim();
    final cName = customer.name.trim().toLowerCase();
    return widget.controller.allReceipts.where((r) {
      if (r.isKhata) return false;
      if (cId != null && r.customerId == cId) return true;
      if (r.customerId == null) {
        if (cPhone.isNotEmpty && r.customerPhone.trim() == cPhone) {
          return true;
        }
        if (cName.isNotEmpty && r.customerName.trim().toLowerCase() == cName) {
          return true;
        }
      }
      return false;
    }).toList(growable: false);
  }

  Widget _buildCustomersList(List<Customer> customers) {
    if (customers.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.people_outline_rounded,
              size: 56,
              color: Color(0xFF94A3B8),
            ),
            const SizedBox(height: 12),
            const Text(
              'No saved customers yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Save regular customers for faster billing and receipt history.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _addCustomer,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Add First Customer'),
            ),
          ],
        ),
      );
    }

    Customer selected = customers.first;
    if (_selectedCustomerId != null) {
      for (final c in customers) {
        if (c.id == _selectedCustomerId) {
          selected = c;
          break;
        }
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final listPaneWidth = constraints.maxWidth < 860 ? 235.0 : 300.0;
        return Row(
          children: [
            SizedBox(
              width: listPaneWidth,
              child: ListView.separated(
                padding: const EdgeInsets.all(14),
                itemCount: customers.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final c = customers[index];
                  final isSelected = c.id == selected.id;
                  final billsCount = _receiptsForCustomer(c).length;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _selectedCustomerId = c.id),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppTheme.primaryLight
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? AppTheme.primary
                              : AppTheme.borderSubtle,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 19,
                            backgroundColor: isSelected
                                ? AppTheme.primary
                                : const Color(0xFF4338CA),
                            foregroundColor: Colors.white,
                            child: Text(
                              c.name.isEmpty ? '?' : c.name[0].toUpperCase(),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                if (c.phone.isNotEmpty)
                                  Text(
                                    c.phone,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.white
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '$billsCount',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const VerticalDivider(width: 1, color: AppTheme.borderSubtle),
            Expanded(child: _buildCustomerDetailPane(selected)),
          ],
        );
      },
    );
  }

  Widget _buildCustomerDetailPane(Customer customer) {
    final customerReceipts = _receiptsForCustomer(customer);
    final totalSpent = customerReceipts.fold<double>(
      0,
      (sum, r) => sum + r.totalAmount,
    );
    final totalUnits = customerReceipts.fold<int>(
      0,
      (sum, r) => sum + r.itemCount,
    );
    final productById = <int, Product>{
      for (final p in widget.controller.allProducts)
        if (p.id != null) p.id!: p,
    };

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: AppTheme.primary,
                        foregroundColor: Colors.white,
                        child: Text(
                          customer.name.isEmpty
                              ? '?'
                              : customer.name[0].toUpperCase(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            customer.name,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          if (customer.phone.isNotEmpty ||
                              customer.address.isNotEmpty)
                            Text(
                              [
                                if (customer.phone.isNotEmpty) customer.phone,
                                if (customer.address.isNotEmpty)
                                  customer.address,
                              ].join(' • '),
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () =>
                            widget.controller.startSaleForCustomer(customer),
                        icon: const Icon(
                          Icons.add_shopping_cart_rounded,
                          size: 17,
                        ),
                        label: const Text('Start Sale'),
                      ),
                      IconButton(
                        tooltip: 'Edit customer',
                        onPressed: () => _editCustomer(customer),
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: AppTheme.primary,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete customer',
                        onPressed: () => _deleteCustomer(customer),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.redAccent,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 20,
                runSpacing: 8,
                children: [
                  _Metric(
                    icon: Icons.receipt_long_outlined,
                    label: 'Total Bills',
                    value: '${customerReceipts.length}',
                    color: AppTheme.textPrimary,
                  ),
                  _Metric(
                    icon: Icons.payments_outlined,
                    label: 'Total Purchases',
                    value: formatCurrency(totalSpent),
                    color: AppTheme.primary,
                  ),
                  _Metric(
                    icon: Icons.shopping_bag_outlined,
                    label: 'Items Bought',
                    value: '$totalUnits pcs',
                    color: const Color(0xFF4338CA),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppTheme.borderSubtle),
        Expanded(
          child: customerReceipts.isEmpty
              ? const Center(
                  child: Text(
                    'No bills or purchase records for this customer yet.',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(20),
                  itemCount: customerReceipts.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final r = customerReceipts[index];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.primaryLight,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        r.receiptNumber,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12.5,
                                          color: AppTheme.primary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      '${formatDateTime(r.createdAt)} • ${r.itemCount} items',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      formatCurrency(r.totalAmount),
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.primary,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (r.hasReturnableItems) ...[
                                      OutlinedButton.icon(
                                        onPressed: () => _returnFromReceipt(r),
                                        icon: const Icon(
                                          Icons.assignment_return_rounded,
                                          size: 16,
                                        ),
                                        label: const Text('Return'),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    OutlinedButton.icon(
                                      onPressed: () => _openReceipt(r),
                                      icon: const Icon(
                                        Icons.visibility_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('View Bill'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            if (r.items.isNotEmpty) ...[
                              const Divider(
                                height: 18,
                                color: AppTheme.borderSubtle,
                              ),
                              ...r.items.map((line) {
                                final product = line.productId != null
                                    ? productById[line.productId!]
                                    : null;
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 5,
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 44,
                                        height: 44,
                                        child: ProductImage(
                                          resolvedFilePath: widget.controller
                                              .resolveImageFilePath(
                                                product?.imageRelativePath,
                                              ),
                                          productName: line.productName,
                                          borderRadius: 8,
                                          iconSize: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Wrap(
                                              spacing: 6,
                                              runSpacing: 2,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                Text(
                                                  '${line.quantity}x ${line.productName}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13.5,
                                                  ),
                                                ),
                                                PriceCodeTag(
                                                  code:
                                                      product?.priceCode ??
                                                      line.priceCode,
                                                  compact: true,
                                                ),
                                              ],
                                            ),
                                            if (product != null &&
                                                product.serialNumber.isNotEmpty)
                                              Text(
                                                'SN: ${product.serialNumber}',
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: AppTheme.textSecondary,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '${formatCurrency(line.unitPrice)} × ${line.quantity} = ${formatCurrency(line.lineTotal)}',
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}
