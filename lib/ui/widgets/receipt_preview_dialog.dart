import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formatters.dart';
import '../../domain/models/bill_settings.dart';
import '../../domain/models/sale_receipt.dart';
import '../../services/receipt_pdf_service.dart';
import '../theme/app_theme.dart';
import 'raheem_logo.dart';

class ReceiptPreviewDialog extends StatefulWidget {
  const ReceiptPreviewDialog({
    super.key,
    required this.receipt,
    this.settings = const BillSettings(),
  });

  final SaleReceipt receipt;
  final BillSettings settings;

  @override
  State<ReceiptPreviewDialog> createState() => _ReceiptPreviewDialogState();
}

class _ReceiptPreviewDialogState extends State<ReceiptPreviewDialog> {
  ReceiptPaperFormat _format = ReceiptPaperFormat.thermal80mm;
  bool _isBusy = false;

  Future<void> _copyForWhatsApp() async {
    final r = widget.receipt;
    final s = widget.settings;
    final buf = StringBuffer()
      ..writeln('*${s.effectiveShopName}*')
      ..writeln('Receipt: *${r.receiptNumber}*')
      ..writeln('Date: ${formatDateTime(r.createdAt)}')
      ..writeln('Customer: ${r.customerName}')
      ..writeln('Type: ${r.isKhata ? 'Credit Bill' : 'Cash Bill'}')
      ..writeln('-----------------------');
    for (final line in r.items) {
      final warrantyPart =
          line.warranty.isNotEmpty ? ' (Warranty: ${line.warranty})' : '';
      buf.writeln(
        '• ${line.productName}$warrantyPart × ${line.quantity} = ${formatCurrency(line.lineTotal)}',
      );
    }
    buf.writeln('-----------------------');
    if (r.discount > 0) {
      buf
        ..writeln('Subtotal: ${formatCurrency(r.subtotal)}')
        ..writeln('Discount: -${formatCurrency(r.discount)}');
    }
    buf.writeln('*Grand Total: ${formatCurrency(r.totalAmount)}*');
    if (r.cashReceived != null) {
      buf.writeln('Paid: ${formatCurrency(r.cashReceived!)}');
    }
    if (r.notes.trim().isNotEmpty) {
      buf.writeln('Note: ${r.notes.trim()}');
    }
    if (s.footerNote.trim().isNotEmpty) {
      buf.writeln('\n${s.footerNote.trim()}');
    }

    await Clipboard.setData(ClipboardData(text: buf.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Bill summary copied — ready to paste in WhatsApp!'),
        backgroundColor: AppTheme.primary,
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _handlePrint() async {
    setState(() => _isBusy = true);
    try {
      await ReceiptPdfService.printReceipt(
        widget.receipt,
        format: _format,
        settings: widget.settings,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Print error: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _handleSavePdf() async {
    setState(() => _isBusy = true);
    try {
      final savedUri = await ReceiptPdfService.saveReceiptPdf(
        widget.receipt,
        format: _format,
        settings: widget.settings,
      );
      if (!mounted) return;
      if (savedUri != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Receipt saved: ${savedUri.toFilePath()}'),
            backgroundColor: AppTheme.primary,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Save PDF error: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.receipt;
    final s = widget.settings;
    final isClassic = s.template == BillTemplate.classic;
    final isCompact = s.template == BillTemplate.compact;
    final accent = isCompact
        ? const Color(0xFF0F172A)
        : (isClassic ? const Color(0xFF1E293B) : AppTheme.primary);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyP, control: true): () {
          if (!_isBusy) _handlePrint();
        },
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () {
          if (!_isBusy) _handleSavePdf();
        },
      },
      child: Focus(
        autofocus: true,
        child: AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(24, 18, 16, 10),
      title: Row(
        children: [
          if (s.showLogo) ...[
            const RaheemLogo(size: 36, borderRadius: 8),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Bill Receipt',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                Text(
                  r.receiptNumber,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          SegmentedButton<ReceiptPaperFormat>(
            showSelectedIcon: false,
            segments: ReceiptPaperFormat.values
                .map(
                  (f) => ButtonSegment(
                    value: f,
                    label: Text(f.label, style: const TextStyle(fontSize: 12)),
                  ),
                )
                .toList(),
            selected: {_format},
            onSelectionChanged: (sel) => setState(() => _format = sel.first),
          ),
        ],
      ),
      content: SizedBox(
        width: 500,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isCompact ? Colors.white : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(isClassic ? 4 : 12),
            border: Border.all(
              color: isClassic ? accent : AppTheme.borderSubtle,
              width: isClassic ? 1.4 : 1,
            ),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: isClassic || !isCompact
                      ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
                      : EdgeInsets.zero,
                  decoration: isClassic
                      ? BoxDecoration(
                          border: Border.all(color: accent, width: 1),
                        )
                      : (isCompact
                            ? null
                            : BoxDecoration(
                                color: AppTheme.primaryLight
                                    .withValues(alpha: 0.45),
                                borderRadius: BorderRadius.circular(8),
                              )),
                  child: Column(
                    children: [
                      if (s.showLogo) ...[
                        _BillLogoWidget(customLogoPath: s.customLogoPath),
                        const SizedBox(height: 6),
                      ],
                      Text(
                        s.effectiveShopName.toUpperCase(),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: accent,
                        ),
                      ),
                      if (s.tagline.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          s.tagline.trim(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                      if (s.phone.trim().isNotEmpty ||
                          s.address.trim().isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (s.phone.trim().isNotEmpty)
                              'Ph: ${s.phone.trim()}',
                            if (s.address.trim().isNotEmpty) s.address.trim(),
                          ].join(' • '),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 3),
                      Text(
                        formatDateTime(r.createdAt),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Customer: ${r.customerName}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (r.isKhata)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: const Text(
                          'KHATA',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      )
                    else if (r.customerPhone.isNotEmpty)
                      Text(
                        r.customerPhone,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                  ],
                ),
                const Divider(height: 20),
                const Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text(
                        'Item',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      child: Text(
                        'Qty',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 96,
                      child: Text(
                        'Total',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ...r.items.map(
                  (line) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                line.productName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                ),
                              ),
                              Text(
                                s.showPriceCode
                                    ? '${line.priceCode.isEmpty ? '-' : line.priceCode} • ${formatCurrency(line.unitPrice)}'
                                    : formatCurrency(line.unitPrice),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                              if (line.warranty.isNotEmpty)
                                Text(
                                  'Warranty: ${line.warranty}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.primary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        SizedBox(
                          width: 44,
                          child: Text(
                            '${line.quantity}',
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        SizedBox(
                          width: 96,
                          child: Text(
                            formatCurrency(line.lineTotal),
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 22),
                _totalRow('Subtotal', formatCurrency(r.subtotal)),
                if (r.discount > 0)
                  _totalRow('Discount', '- ${formatCurrency(r.discount)}'),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Grand Total',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      formatCurrency(r.totalAmount),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
                if (r.cashReceived != null) ...[
                  const SizedBox(height: 6),
                  _totalRow('Cash Paid', formatCurrency(r.cashReceived!)),
                  _totalRow('Change', formatCurrency(r.changeAmount)),
                ],
                if (r.notes.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.borderSubtle),
                    ),
                    child: Text(
                      'Note: ${r.notes.trim()}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textSecondary,
                        fontStyle: FontStyle.italic,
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
        Tooltip(
          message: 'Close (Esc)',
          child: TextButton(
            onPressed: _isBusy ? null : () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ),
        Tooltip(
          message: 'Copy formatted bill summary for WhatsApp',
          child: OutlinedButton.icon(
            onPressed: _isBusy ? null : _copyForWhatsApp,
            icon: const Icon(Icons.copy_rounded, size: 17),
            label: const Text('Copy for WhatsApp'),
          ),
        ),
        Tooltip(
          message: 'Save PDF (Ctrl+S)',
          child: OutlinedButton.icon(
            onPressed: _isBusy ? null : _handleSavePdf,
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('Save PDF'),
          ),
        ),
        Tooltip(
          message: 'Print Receipt (Ctrl+P)',
          child: FilledButton.icon(
            onPressed: _isBusy ? null : _handlePrint,
            icon: const Icon(Icons.print_rounded, size: 18),
            label: const Text('Print Receipt'),
          ),
        ),
      ],
    ),
    ),
    );
  }

  Widget _totalRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _BillLogoWidget extends StatelessWidget {
  const _BillLogoWidget({required this.customLogoPath});

  final String customLogoPath;

  @override
  Widget build(BuildContext context) {
    final trimmed = customLogoPath.trim();
    if (trimmed.isNotEmpty && File(trimmed).existsSync()) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.file(
          File(trimmed),
          width: 44,
          height: 44,
          fit: BoxFit.cover,
        ),
      );
    }
    return const RaheemLogo(size: 44, borderRadius: 8);
  }
}
