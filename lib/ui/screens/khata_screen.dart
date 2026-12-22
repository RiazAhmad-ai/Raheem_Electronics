import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../domain/models/khata_account.dart';
import '../../domain/models/khata_entry.dart';
import '../../domain/models/product.dart';
import '../../domain/models/sale_receipt.dart';
import '../../services/csv_export_service.dart';
import '../../services/receipt_pdf_service.dart';
import '../../state/shop_controller.dart';
import '../shortcuts/app_shortcuts.dart';
import '../theme/app_theme.dart';
import '../widgets/app_search_field.dart';
import '../widgets/khata_dialogs.dart';
import '../widgets/product_badges.dart';
import '../widgets/product_image.dart';
import '../widgets/receipt_preview_dialog.dart';
import '../widgets/return_items_dialog.dart';
import '../widgets/security_pin_dialog.dart';

enum _KhataDetailTab { ledger, bills }

class KhataScreen extends StatefulWidget {
  const KhataScreen({
    super.key,
    required this.controller,
    this.shortcutDispatcher,
  });

  final ShopController controller;
  final ShortcutDispatcher? shortcutDispatcher;

  @override
  State<KhataScreen> createState() => _KhataScreenState();
}

class _KhataScreenState extends State<KhataScreen> {
  late final TextEditingController _searchController;
  final FocusNode _searchFocusNode = FocusNode();
  bool _narrowShowDetail = false;
  _KhataDetailTab _detailTab = _KhataDetailTab.ledger;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: widget.controller.khataSearchQuery,
    );
    widget.shortcutDispatcher?.register(this, {
      ShortcutAction.focusSearch: _focusSearch,
      ShortcutAction.createNew: _addAccount,
      ShortcutAction.khataDebit: () {
        final selected = widget.controller.selectedKhataAccount;
        if (selected != null) _addEntry(selected, KhataEntryType.debit);
      },
      ShortcutAction.khataCredit: () {
        final selected = widget.controller.selectedKhataAccount;
        if (selected != null) _addEntry(selected, KhataEntryType.credit);
      },
      ShortcutAction.selectPrevious: () => _cycleAccount(-1),
      ShortcutAction.selectNext: () => _cycleAccount(1),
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

  void _cycleAccount(int delta) {
    final accounts = widget.controller.filteredKhataAccounts;
    if (accounts.isEmpty) return;
    final currentId = widget.controller.selectedKhataAccount?.id;
    final idx = accounts.indexWhere((a) => a.id == currentId);
    final nextIdx = idx < 0
        ? 0
        : (idx + delta + accounts.length) % accounts.length;
    widget.controller.selectKhataAccount(accounts[nextIdx].id);
  }

  Future<void> _addAccount() async {
    final result = await showDialog<KhataAccountFormResult>(
      context: context,
      builder: (_) => const KhataAccountFormDialog(),
    );
    if (result == null) return;

    await widget.controller.addKhataAccount(
      ownerName: result.ownerName,
      shopName: result.shopName,
      phone: result.phone,
      address: result.address,
      notes: result.notes,
      openingBalance: result.openingBalance,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Credit account created for "${result.ownerName}".'),
        backgroundColor: AppTheme.primary,
      ),
    );
  }

  Future<void> _editAccount(KhataAccount account) async {
    final result = await showDialog<KhataAccountFormResult>(
      context: context,
      builder: (_) => KhataAccountFormDialog(existingAccount: account),
    );
    if (result == null) return;

    await widget.controller.updateKhataAccount(
      account.copyWith(
        ownerName: result.ownerName,
        shopName: result.shopName,
        phone: result.phone,
        address: result.address,
        notes: result.notes,
      ),
    );
  }

  Future<void> _deleteAccount(KhataAccount account) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Credit Account?'),
        content: Text(
          'Are you sure you want to permanently delete "${account.displayTitle}" and all of its ledger entries?',
        ),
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
    if (confirmed != true || account.id == null) return;
    await widget.controller.deleteKhataAccount(account.id!);
  }

  Future<void> _addEntry(KhataAccount account, KhataEntryType initialType) async {
    final result = await showDialog<KhataEntryFormResult>(
      context: context,
      builder: (_) => KhataEntryFormDialog(
        accountTitle: account.displayTitle,
        initialType: initialType,
      ),
    );
    if (result == null || account.id == null) return;

    await widget.controller.addKhataEntry(
      accountId: account.id!,
      type: result.type,
      amount: result.amount,
      description: result.description,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '${result.type.label} (${formatCurrency(result.amount)}) recorded.',
        ),
        backgroundColor: AppTheme.primary,
      ),
    );
  }

  Future<void> _deleteEntry(KhataEntry entry) async {
    final pinOk = await verifySecurityPin(
      context,
      widget.controller,
      title: 'Cancel / Void Ledger Entry',
      subtitle: 'Verify PIN to void this ledger entry.',
    );
    if (!pinOk || !mounted) return;

    final reasonCtrl = TextEditingController();
    String? errorText;
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Cancel / Void Ledger Entry?'),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Entry "${entry.description}" (${formatCurrency(entry.amount)}) will not be deleted — it will be marked as VOIDED to preserve the audit trail.',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: reasonCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Cancel Reason (Zaroori) *',
                    hintText: 'e.g. Ghalat entry, amount correction',
                    errorText: errorText,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Back'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
              onPressed: () {
                final r = reasonCtrl.text.trim();
                if (r.isEmpty) {
                  setDialogState(() => errorText = 'Please enter a reason.');
                  return;
                }
                Navigator.of(ctx).pop(r);
              },
              child: const Text('Void Entry'),
            ),
          ],
        ),
      ),
    );
    reasonCtrl.dispose();
    if (reason == null || entry.id == null) return;
    await widget.controller.voidKhataEntry(entry.id!, reason);
  }

  Future<void> _openReceiptPreview(SaleReceipt receipt) async {
    await showDialog<void>(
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
            'Return recorded (${formatCurrency(refund)}) • Stock restored & account credited.',
          ),
          backgroundColor: AppTheme.primary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = widget.controller.filteredKhataAccounts;
    final selected = widget.controller.selectedKhataAccount;
    final entries = widget.controller.selectedKhataEntries;

    return Column(
      children: [
        _buildTopHeader(),
        _buildSummaryStrip(),
        Expanded(
          child: widget.controller.allKhataAccounts.isEmpty
              ? _buildEmptyKhataState()
              : LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 680) {
                      if (_narrowShowDetail && selected != null) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              color: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              child: Row(
                                children: [
                                  TextButton.icon(
                                    onPressed: () => setState(
                                      () => _narrowShowDetail = false,
                                    ),
                                    icon: const Icon(
                                      Icons.arrow_back_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('All Credit Accounts'),
                                  ),
                                ],
                              ),
                            ),
                            const Divider(height: 1, color: AppTheme.borderSubtle),
                            Expanded(
                              child: _buildLedgerDetailPane(selected, entries),
                            ),
                          ],
                        );
                      }
                      return _buildAccountsListPane(
                        accounts,
                        selected,
                        openDetailOnTap: true,
                      );
                    }

                    final listPaneWidth =
                        constraints.maxWidth < 860 ? 250.0 : 340.0;
                    return Row(
                      children: [
                        SizedBox(
                          width: listPaneWidth,
                          child: _buildAccountsListPane(accounts, selected),
                        ),
                        const VerticalDivider(
                          width: 1,
                          color: AppTheme.borderSubtle,
                        ),
                        Expanded(
                          child: selected == null
                              ? const Center(
                                  child: Text(
                                    'Select an account to view Credit Ledger',
                                  ),
                                )
                              : _buildLedgerDetailPane(selected, entries),
                        ),
                      ],
                    );
                  },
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 780;
          const titleBlock = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Credit Ledger',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.textPrimary,
                ),
              ),
              Text(
                'Separate credit and payment accounts for each regular shopkeeper or customer',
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
              SizedBox(
                width: constraints.maxWidth < 460
                    ? double.infinity
                    : (isNarrow ? 210 : 250),
                child: AppSearchField(
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  hintText: 'Search shop, owner, phone (Ctrl+F)...',
                  showClear: widget.controller.khataSearchQuery.isNotEmpty,
                  onChanged: widget.controller.setKhataSearchQuery,
                  onClear: () => widget.controller.setKhataSearchQuery(''),
                ),
              ),
              OutlinedButton.icon(
                onPressed: widget.controller.allKhataAccounts.isEmpty
                    ? null
                    : () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final path = await CsvExportService.exportCreditLedger(
                          widget.controller.allKhataAccounts,
                        );
                        if (path != null && mounted) {
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text('Credit Ledger exported to: $path'),
                              backgroundColor: AppTheme.primary,
                            ),
                          );
                        }
                      },
                icon: const Icon(Icons.download_rounded, size: 17),
                label: const Text('Export CSV'),
              ),
              Tooltip(
                message: 'New Credit Account (Ctrl+N)',
                child: FilledButton.icon(
                  onPressed: _addAccount,
                  icon: const Icon(Icons.add_business_rounded, size: 19),
                  label: const Text('New Credit Account'),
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

  Widget _buildSummaryStrip() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppTheme.borderSubtle)),
      ),
      child: Wrap(
        spacing: 24,
        runSpacing: 8,
        children: [
          _SummaryMetric(
            icon: Icons.store_mall_directory_outlined,
            label: 'Total Credit Accounts',
            value: '${widget.controller.allKhataAccounts.length}',
            color: AppTheme.textPrimary,
          ),
          _SummaryMetric(
            icon: Icons.account_balance_wallet_outlined,
            label: 'Total Market Receivable',
            value: formatCurrency(widget.controller.totalKhataReceivable),
            color: const Color(0xFFB45309),
          ),
        ],
      ),
    );
  }

  Widget _buildAccountsListPane(
    List<KhataAccount> accounts,
    KhataAccount? selected, {
    bool openDetailOnTap = false,
  }) {
    if (accounts.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'No matching shopkeepers found.',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
        ),
      );
    }

    return Container(
      color: const Color(0xFFF8FAFC),
      child: ListView.separated(
        padding: const EdgeInsets.all(14),
        itemCount: accounts.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final acc = accounts[index];
          final isSelected = selected?.id == acc.id;
          final bal = acc.balance;

          return Material(
            color: isSelected ? AppTheme.primaryLight : Colors.white,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              onTap: () {
                widget.controller.selectKhataAccount(acc.id);
                if (openDetailOnTap) {
                  setState(() => _narrowShowDetail = true);
                }
              },
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected
                        ? AppTheme.primary
                        : AppTheme.borderSubtle,
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            acc.shopName.isNotEmpty
                                ? acc.shopName
                                : acc.ownerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _BalancePill(balance: bal),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      acc.shopName.isNotEmpty
                          ? 'Owner: ${acc.ownerName}'
                          : 'Regular Customer',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (acc.phone.isNotEmpty || acc.address.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        [
                          if (acc.phone.isNotEmpty) acc.phone,
                          if (acc.address.isNotEmpty) acc.address,
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLedgerDetailPane(
    KhataAccount account,
    List<KhataEntry> entries,
  ) {
    final bal = account.balance;

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: AppTheme.sidebarBg,
                    foregroundColor: Colors.white,
                    child: Text(
                      account.displayTitle.isEmpty
                          ? '?'
                          : account.displayTitle[0].toUpperCase(),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          account.shopName.isNotEmpty
                              ? account.shopName
                              : account.ownerName,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 14,
                          runSpacing: 4,
                          children: [
                            Text(
                              'Owner: ${account.ownerName}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            if (account.phone.isNotEmpty)
                              Text(
                                'Phone: ${account.phone}',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            if (account.address.isNotEmpty)
                              Text(
                                'Address: ${account.address}',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                          ],
                        ),
                        if (account.notes.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Notes: ${account.notes}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Flexible(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.end,
                      children: [
                      FilledButton.tonalIcon(
                        onPressed: () =>
                            widget.controller.startSaleForKhata(account),
                        icon: const Icon(
                          Icons.add_shopping_cart_rounded,
                          size: 17,
                        ),
                        label: const Text('Start Credit Sale'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => ReceiptPdfService.printKhataStatement(
                          account,
                          entries,
                        ),
                        icon: const Icon(Icons.print_rounded, size: 17),
                        label: const Text('Print'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          final uri =
                              await ReceiptPdfService.saveKhataStatementPdf(
                                account,
                                entries,
                              );
                          if (uri != null && mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Saved: ${uri.toFilePath()}'),
                                backgroundColor: AppTheme.primary,
                              ),
                            );
                          }
                        },
                        icon: const Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 17,
                        ),
                        label: const Text('PDF'),
                      ),
                      IconButton(
                        tooltip: 'Edit Credit Account',
                        onPressed: () => _editAccount(account),
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: AppTheme.primary,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete Credit Account',
                        onPressed: () => _deleteAccount(account),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.redAccent,
                        ),
                      ),
                    ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _LedgerStatCard(
                      label: 'Total Credit / Goods',
                      value: formatCurrency(account.totalDebit),
                      color: const Color(0xFFB45309),
                      bgColor: const Color(0xFFFEF3C7),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _LedgerStatCard(
                      label: 'Total Payments Received',
                      value: formatCurrency(account.totalCredit),
                      color: const Color(0xFF15803D),
                      bgColor: const Color(0xFFDCFCE7),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _LedgerStatCard(
                      label: bal >= 0 ? 'Balance Due' : 'Advance Credit',
                      value: formatCurrency(bal.abs()),
                      color: bal > 0
                          ? const Color(0xFFB91C1C)
                          : AppTheme.primary,
                      bgColor: bal > 0
                          ? const Color(0xFFFEE2E2)
                          : AppTheme.primaryLight,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Builder(
                builder: (context) {
                  final accountReceipts = account.id == null
                      ? const <SaleReceipt>[]
                      : widget.controller.khataReceiptsForAccount(account.id!);
                  return Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SegmentedButton<_KhataDetailTab>(
                        showSelectedIcon: false,
                        style: SegmentedButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          textStyle: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        segments: [
                          ButtonSegment<_KhataDetailTab>(
                            value: _KhataDetailTab.ledger,
                            icon: const Icon(
                              Icons.receipt_long_outlined,
                              size: 16,
                            ),
                            label: Text('Ledger (${entries.length})'),
                          ),
                          ButtonSegment<_KhataDetailTab>(
                            value: _KhataDetailTab.bills,
                            icon: const Icon(
                              Icons.shopping_bag_outlined,
                              size: 16,
                            ),
                            label: Text(
                              'Bills & Saman (${accountReceipts.length})',
                            ),
                          ),
                        ],
                        selected: {_detailTab},
                        onSelectionChanged: (sel) {
                          setState(() => _detailTab = sel.first);
                        },
                      ),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        alignment: WrapAlignment.end,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () =>
                                _addEntry(account, KhataEntryType.debit),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFB45309),
                              side: const BorderSide(color: Color(0xFFF59E0B)),
                            ),
                            icon: const Icon(
                              Icons.arrow_upward_rounded,
                              size: 17,
                            ),
                            label: const Text('Add Credit / Goods'),
                          ),
                          FilledButton.icon(
                            onPressed: () =>
                                _addEntry(account, KhataEntryType.credit),
                            icon: const Icon(
                              Icons.arrow_downward_rounded,
                              size: 17,
                            ),
                            label: const Text('Receive Payment'),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppTheme.borderSubtle),
        Expanded(
          child: Builder(
            builder: (context) {
              final accountReceipts = account.id == null
                  ? const <SaleReceipt>[]
                  : widget.controller.khataReceiptsForAccount(account.id!);
              final receiptById = <int, SaleReceipt>{
                for (final r in accountReceipts) r.id: r,
              };
              final receiptByNumber = <String, SaleReceipt>{
                for (final r in accountReceipts) r.receiptNumber: r,
              };

              if (_detailTab == _KhataDetailTab.bills) {
                return _buildAccountBillsList(accountReceipts);
              }

              if (entries.isEmpty) {
                return const Center(
                  child: Text(
                    'No entries yet. Use "Add Credit / Goods" or "Start Credit Sale" to record transactions.',
                    style: TextStyle(color: AppTheme.textSecondary),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: entries.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final e = entries[index];
                  final isDebit = e.type == KhataEntryType.debit;
                  final linkedReceipt =
                      (e.saleId != null ? receiptById[e.saleId!] : null) ??
                      (e.receiptNumber.isNotEmpty
                          ? receiptByNumber[e.receiptNumber]
                          : null);
                  return Card(
                    color: e.isVoided ? const Color(0xFFFEF2F2) : null,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: e.isVoided
                                  ? const Color(0xFFFEE2E2)
                                  : (isDebit
                                        ? const Color(0xFFFEF3C7)
                                        : const Color(0xFFDCFCE7)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              e.isVoided
                                  ? Icons.block_rounded
                                  : (isDebit
                                        ? Icons.arrow_upward_rounded
                                        : Icons.arrow_downward_rounded),
                              color: e.isVoided
                                  ? const Color(0xFFB91C1C)
                                  : (isDebit
                                        ? const Color(0xFFB45309)
                                        : const Color(0xFF15803D)),
                              size: 20,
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
                                      e.description,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5,
                                        decoration: e.isVoided
                                            ? TextDecoration.lineThrough
                                            : null,
                                        color: e.isVoided
                                            ? AppTheme.textSecondary
                                            : AppTheme.textPrimary,
                                      ),
                                    ),
                                    if (e.isVoided)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEE2E2),
                                          borderRadius: BorderRadius.circular(5),
                                        ),
                                        child: const Text(
                                          'CANCELLED',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFFB91C1C),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    e.type.label,
                                    formatDateTime(e.createdAt),
                                    if (e.receiptNumber.isNotEmpty)
                                      e.receiptNumber,
                                  ].join(' • '),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                if (e.isVoided && e.voidReason.isNotEmpty) ...[
                                  const SizedBox(height: 3),
                                  Text(
                                    'Reason: ${e.voidReason}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFFB91C1C),
                                    ),
                                  ),
                                ],
                                if (linkedReceipt != null &&
                                    linkedReceipt.items.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Saman: ${linkedReceipt.items.map((item) => '${item.quantity}x ${item.productName}').join(', ')}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (linkedReceipt != null) ...[
                            IconButton(
                              tooltip: 'View / Print Bill',
                              onPressed: () =>
                                  _openReceiptPreview(linkedReceipt),
                              icon: const Icon(
                                Icons.receipt_long_rounded,
                                size: 19,
                                color: AppTheme.primary,
                              ),
                            ),
                          ],
                          Text(
                            '${isDebit ? '+' : '-'} ${formatCurrency(e.amount)}',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              decoration: e.isVoided
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: e.isVoided
                                  ? AppTheme.textSecondary
                                  : (isDebit
                                        ? const Color(0xFFB45309)
                                        : const Color(0xFF15803D)),
                            ),
                          ),
                          if (!e.isVoided) ...[
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: 'Cancel / Void entry',
                              onPressed: () => _deleteEntry(e),
                              icon: const Icon(
                                Icons.cancel_outlined,
                                size: 19,
                                color: Colors.redAccent,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAccountBillsList(List<SaleReceipt> receipts) {
    if (receipts.isEmpty) {
      return const Center(
        child: Text(
          'No bills or items recorded for this account yet.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
      );
    }

    final productById = <int, Product>{
      for (final p in widget.controller.allProducts)
        if (p.id != null) p.id!: p,
    };

    return ListView.separated(
      padding: const EdgeInsets.all(20),
      itemCount: receipts.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final r = receipts[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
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
                    Expanded(
                      child: Text(
                        '${formatDateTime(r.createdAt)} • ${r.itemCount} items',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                    Text(
                      formatCurrency(r.totalAmount),
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFFB45309),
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
                      const SizedBox(width: 8),
                    ],
                    OutlinedButton.icon(
                      onPressed: () => _openReceiptPreview(r),
                      icon: const Icon(Icons.visibility_outlined, size: 16),
                      label: const Text('View Bill'),
                    ),
                  ],
                ),
                if (r.items.isNotEmpty) ...[
                  const Divider(height: 18, color: AppTheme.borderSubtle),
                  ...r.items.map((line) {
                    final product = line.productId != null
                        ? productById[line.productId!]
                        : null;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 52,
                            height: 52,
                            child: ProductImage(
                              resolvedFilePath: widget.controller
                                  .resolveImageFilePath(
                                    product?.imageRelativePath,
                                  ),
                              productName: line.productName,
                              borderRadius: 8,
                              iconSize: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      line.productName,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                    PriceCodeTag(
                                      code: product?.priceCode ?? line.priceCode,
                                      compact: true,
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.primaryLight,
                                        borderRadius: BorderRadius.circular(5),
                                      ),
                                      child: Text(
                                        'Liya: ${line.quantity} pcs',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.primary,
                                        ),
                                      ),
                                    ),
                                    if (product != null)
                                      QuantityBadge(
                                        quantity: product.quantity,
                                        compact: true,
                                      ),
                                  ],
                                ),
                                if (product != null &&
                                    product.serialNumber.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    'SN: ${product.serialNumber}',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textSecondary,
                                    ),
                                  ),
                                ],
                                if (product != null) ...[
                                  const SizedBox(height: 4),
                                  ProductPriceDisplay(
                                    retailPrice: product.sellingPrice,
                                    wholesalePrice: product.wholesalePrice,
                                    compact: true,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                formatCurrency(line.lineTotal),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${formatCurrency(line.unitPrice)} × ${line.quantity}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ],
                if (r.discount > 0) ...[
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'Discount: -${formatCurrency(r.discount)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyKhataState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.menu_book_rounded,
            size: 60,
            color: Color(0xFF94A3B8),
          ),
          const SizedBox(height: 14),
          const Text(
            'No Credit Accounts Yet',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          const Text(
            'Create a separate credit account for each regular shopkeeper or customer (Shop Name, Owner, Phone, Debit/Credit).',
            style: TextStyle(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _addAccount,
            icon: const Icon(Icons.add_business_rounded),
            label: const Text('Create First Credit Account'),
          ),
        ],
      ),
    );
  }
}

class _BalancePill extends StatelessWidget {
  const _BalancePill({required this.balance});

  final double balance;

  @override
  Widget build(BuildContext context) {
    final bool isDue = balance > 0;
    final bool isAdvance = balance < 0;
    final Color bg = isDue
        ? const Color(0xFFFEE2E2)
        : (isAdvance ? AppTheme.primaryLight : const Color(0xFFDCFCE7));
    final Color fg = isDue
        ? const Color(0xFFB91C1C)
        : (isAdvance ? AppTheme.primary : const Color(0xFF15803D));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        isDue
            ? formatCurrency(balance)
            : (isAdvance ? 'Adv ${formatCurrency(balance.abs())}' : 'Clear'),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}

class _LedgerStatCard extends StatelessWidget {
  const _LedgerStatCard({
    required this.label,
    required this.value,
    required this.color,
    required this.bgColor,
  });

  final String label;
  final String value;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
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
