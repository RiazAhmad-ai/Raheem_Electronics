import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/formatters.dart';
import '../domain/models/bill_settings.dart';
import '../domain/models/khata_account.dart';
import '../domain/models/khata_entry.dart';
import '../domain/models/product.dart';
import '../domain/models/sale_receipt.dart';

enum ReceiptPaperFormat {
  thermal80mm('80mm Thermal'),
  a4('A4 Invoice');

  const ReceiptPaperFormat(this.label);
  final String label;
}

class ReceiptPdfService {
  static Future<pw.MemoryImage?> _tryLoadLogo({
    String customLogoPath = '',
  }) async {
    try {
      if (customLogoPath.trim().isNotEmpty) {
        final file = File(customLogoPath.trim());
        if (file.existsSync()) {
          return pw.MemoryImage(file.readAsBytesSync());
        }
      }
      final data = await rootBundle.load('assets/images/raheem_logo.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List> buildReceiptPdf(
    SaleReceipt receipt, {
    ReceiptPaperFormat format = ReceiptPaperFormat.thermal80mm,
    BillSettings settings = const BillSettings(),
  }) async {
    final logo = settings.showLogo
        ? await _tryLoadLogo(customLogoPath: settings.customLogoPath)
        : null;
    final doc = pw.Document(
      title: '${settings.effectiveShopName} - ${receipt.receiptNumber}',
      author: settings.effectiveShopName,
    );

    if (format == ReceiptPaperFormat.thermal80mm) {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.roll80,
          margin: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          build: (_) => _buildThermalLayout(receipt, logo, settings),
        ),
      );
    } else {
      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          build: (_) => _buildA4Layout(receipt, logo, settings),
        ),
      );
    }

    return doc.save();
  }

  static Future<bool> printReceipt(
    SaleReceipt receipt, {
    ReceiptPaperFormat format = ReceiptPaperFormat.thermal80mm,
    BillSettings settings = const BillSettings(),
  }) async {
    return Printing.layoutPdf(
      name: '${settings.effectiveShopName.replaceAll(' ', '_')}_${receipt.receiptNumber}',
      format: format == ReceiptPaperFormat.thermal80mm
          ? PdfPageFormat.roll80
          : PdfPageFormat.a4,
      onLayout: (_) =>
          buildReceiptPdf(receipt, format: format, settings: settings),
    );
  }

  static Future<Uri?> saveReceiptPdf(
    SaleReceipt receipt, {
    ReceiptPaperFormat format = ReceiptPaperFormat.a4,
    BillSettings settings = const BillSettings(),
  }) async {
    final bytes = await buildReceiptPdf(
      receipt,
      format: format,
      settings: settings,
    );
    return FilePicker.saveFile(
      fileName: '${receipt.receiptNumber}.pdf',
      bytes: bytes,
      mimeType: 'application/pdf',
      dialogTitle: 'Save Bill Receipt PDF',
    );
  }

  static Future<Uint8List> buildKhataStatementPdf(
    KhataAccount account,
    List<KhataEntry> entries,
  ) async {
    final logo = await _tryLoadLogo();
    final doc = pw.Document(
      title: 'Khata Statement - ${account.displayTitle}',
      author: 'Rahim Electronics',
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (_) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                children: [
                  if (logo != null) ...[
                    pw.Container(width: 46, height: 46, child: pw.Image(logo)),
                    pw.SizedBox(width: 12),
                  ],
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'RAHIM ELECTRONICS',
                        style: pw.TextStyle(
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'Shopkeeper Khata Statement',
                        style: const pw.TextStyle(
                          fontSize: 11,
                          color: PdfColors.grey700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Generated: ${formatDateTime(DateTime.now())}',
                    style: const pw.TextStyle(
                      fontSize: 9.5,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      account.shopName.isNotEmpty
                          ? account.shopName
                          : account.ownerName,
                      style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'Owner: ${account.ownerName}',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                    if (account.phone.isNotEmpty)
                      pw.Text(
                        'Phone: ${account.phone}',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                    if (account.address.isNotEmpty)
                      pw.Text(
                        'Address: ${account.address}',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Total Debit: ${formatCurrency(account.totalDebit)}',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                    pw.Text(
                      'Total Credit: ${formatCurrency(account.totalCredit)}',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Balance: ${formatCurrency(account.balance)}',
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          if (entries.isEmpty)
            pw.Text('No entries recorded yet.')
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 9.5,
              ),
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF0F172A),
              ),
              cellStyle: const pw.TextStyle(fontSize: 9.5),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 6,
              ),
              headers: ['Date', 'Type', 'Description', 'Amount'],
              data: entries
                  .map(
                    (e) => [
                      formatDateTime(e.createdAt),
                      e.type == KhataEntryType.debit ? 'DEBIT' : 'CREDIT',
                      e.description,
                      formatCurrency(e.amount),
                    ],
                  )
                  .toList(),
            ),
        ],
      ),
    );

    return doc.save();
  }

  static Future<bool> printKhataStatement(
    KhataAccount account,
    List<KhataEntry> entries,
  ) {
    return Printing.layoutPdf(
      name: 'Khata_${account.ownerName.replaceAll(' ', '_')}',
      format: PdfPageFormat.a4,
      onLayout: (_) => buildKhataStatementPdf(account, entries),
    );
  }

  static Future<Uri?> saveKhataStatementPdf(
    KhataAccount account,
    List<KhataEntry> entries,
  ) async {
    final bytes = await buildKhataStatementPdf(account, entries);
    final safeName = account.displayTitle.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return FilePicker.saveFile(
      fileName: 'Khata_$safeName.pdf',
      bytes: bytes,
      mimeType: 'application/pdf',
      dialogTitle: 'Save Khata Statement PDF',
    );
  }

  static pw.Widget _buildThermalLayout(
    SaleReceipt receipt,
    pw.MemoryImage? logo,
    BillSettings settings,
  ) {
    final isClassic = settings.template == BillTemplate.classic;
    final isCompact = settings.template == BillTemplate.compact;
    final accent = isCompact
        ? PdfColor.fromInt(0xFF0F172A)
        : (isClassic
              ? PdfColor.fromInt(0xFF1E293B)
              : PdfColor.fromInt(0xFF0F766E));

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        if (isClassic)
          pw.Container(
            padding: const pw.EdgeInsets.all(6),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: accent, width: 1),
            ),
            child: _thermalHeaderContent(logo, settings, accent),
          )
        else
          _thermalHeaderContent(logo, settings, accent),
        pw.SizedBox(height: isCompact ? 4 : 6),
        pw.Divider(thickness: 0.6),
        _metaRow('Receipt #:', receipt.receiptNumber, 8),
        _metaRow('Date:', formatDateTime(receipt.createdAt), 8),
        _metaRow('Payment:', receipt.isKhata ? 'KHATA (CREDIT)' : 'CASH', 8),
        _metaRow('Customer:', receipt.customerName, 8),
        if (receipt.customerPhone.isNotEmpty)
          _metaRow('Phone:', receipt.customerPhone, 8),
        pw.Divider(thickness: 0.6),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(vertical: 3, horizontal: 2),
          color: isCompact ? null : PdfColors.grey200,
          child: pw.Row(
            children: [
              pw.Expanded(
                flex: 4,
                child: pw.Text(
                  'Item',
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(
                width: 24,
                child: pw.Text(
                  'Qty',
                  textAlign: pw.TextAlign.right,
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(
                width: 54,
                child: pw.Text(
                  'Total',
                  textAlign: pw.TextAlign.right,
                  style: pw.TextStyle(
                    fontSize: 8,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 3),
        ...receipt.items.map(
          (line) => pw.Padding(
            padding: pw.EdgeInsets.symmetric(vertical: isCompact ? 1.5 : 2.5),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      flex: 4,
                      child: pw.Text(
                        line.productName,
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ),
                    pw.SizedBox(
                      width: 24,
                      child: pw.Text(
                        '${line.quantity}',
                        textAlign: pw.TextAlign.right,
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ),
                    pw.SizedBox(
                      width: 54,
                      child: pw.Text(
                        formatCurrency(line.lineTotal),
                        textAlign: pw.TextAlign.right,
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ),
                  ],
                ),
                pw.Text(
                  settings.showPriceCode
                      ? '${line.priceCode.isEmpty ? '-' : line.priceCode}  @ ${formatCurrency(line.unitPrice)}'
                      : '@ ${formatCurrency(line.unitPrice)}',
                  style: const pw.TextStyle(
                    fontSize: 6.8,
                    color: PdfColors.grey700,
                  ),
                ),
                if (line.warranty.isNotEmpty)
                  pw.Text(
                    'Warranty: ${line.warranty}',
                    style: pw.TextStyle(
                      fontSize: 6.5,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey800,
                    ),
                  ),
              ],
            ),
          ),
        ),
        pw.Divider(thickness: 0.6),
        _metaRow('Subtotal:', formatCurrency(receipt.subtotal), 8.5),
        if (receipt.discount > 0)
          _metaRow('Discount:', '- ${formatCurrency(receipt.discount)}', 8.5),
        pw.SizedBox(height: 2),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'GRAND TOTAL:',
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: accent,
              ),
            ),
            pw.Text(
              formatCurrency(receipt.totalAmount),
              style: pw.TextStyle(
                fontSize: 10,
                fontWeight: pw.FontWeight.bold,
                color: accent,
              ),
            ),
          ],
        ),
        if (receipt.cashReceived != null) ...[
          pw.SizedBox(height: 2),
          _metaRow('Cash Paid:', formatCurrency(receipt.cashReceived!), 8),
          _metaRow('Change:', formatCurrency(receipt.changeAmount), 8),
        ],
        if (receipt.notes.trim().isNotEmpty) ...[
          pw.SizedBox(height: 4),
          pw.Text(
            'Note: ${receipt.notes.trim()}',
            style: pw.TextStyle(
              fontSize: 7.5,
              fontStyle: pw.FontStyle.italic,
              color: PdfColors.grey800,
            ),
          ),
        ],
        pw.Divider(thickness: 0.6),
        pw.SizedBox(height: 4),
        if (settings.footerNote.trim().isNotEmpty)
          pw.Text(
            settings.footerNote.trim(),
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 7.5),
          ),
      ],
    );
  }

  static pw.Widget _thermalHeaderContent(
    pw.MemoryImage? logo,
    BillSettings settings,
    PdfColor accent,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        if (logo != null) ...[
          pw.Center(
            child: pw.Container(
              width: 38,
              height: 38,
              child: pw.Image(logo),
            ),
          ),
          pw.SizedBox(height: 4),
        ],
        pw.Text(
          settings.effectiveShopName.toUpperCase(),
          textAlign: pw.TextAlign.center,
          style: pw.TextStyle(
            fontSize: 12,
            fontWeight: pw.FontWeight.bold,
            color: accent,
          ),
        ),
        if (settings.tagline.trim().isNotEmpty)
          pw.Text(
            settings.tagline.trim(),
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 7.5),
          ),
        if (settings.phone.trim().isNotEmpty)
          pw.Text(
            'Ph: ${settings.phone.trim()}',
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 7.2),
          ),
        if (settings.address.trim().isNotEmpty)
          pw.Text(
            settings.address.trim(),
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 7.0),
          ),
      ],
    );
  }

  static pw.Widget _buildA4Layout(
    SaleReceipt receipt,
    pw.MemoryImage? logo,
    BillSettings settings,
  ) {
    final isClassic = settings.template == BillTemplate.classic;
    final isCompact = settings.template == BillTemplate.compact;
    final accent = isCompact
        ? PdfColor.fromInt(0xFF0F172A)
        : (isClassic
              ? PdfColor.fromInt(0xFF1E293B)
              : PdfColor.fromInt(0xFF0F766E));

    final headers = settings.showPriceCode
        ? ['Product', 'Code', 'Qty', 'Unit Price', 'Line Total']
        : ['Product', 'Qty', 'Unit Price', 'Line Total'];

    final data = receipt.items
        .map(
          (line) {
            final itemTitle = line.warranty.isNotEmpty
                ? '${line.productName}\n(Warranty: ${line.warranty})'
                : line.productName;
            return settings.showPriceCode
                ? [
                    itemTitle,
                    line.priceCode.isEmpty ? '-' : line.priceCode,
                    '${line.quantity}',
                    formatCurrency(line.unitPrice),
                    formatCurrency(line.lineTotal),
                  ]
                : [
                    itemTitle,
                    '${line.quantity}',
                    formatCurrency(line.unitPrice),
                    formatCurrency(line.lineTotal),
                  ];
          },
        )
        .toList();

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(
          padding: isClassic || !isCompact
              ? const pw.EdgeInsets.all(14)
              : const pw.EdgeInsets.symmetric(vertical: 8),
          decoration: isClassic
              ? pw.BoxDecoration(
                  border: pw.Border.all(color: accent, width: 1.2),
                )
              : (isCompact
                    ? pw.BoxDecoration(
                        border: pw.Border(
                          bottom: pw.BorderSide(color: accent, width: 1.5),
                        ),
                      )
                    : pw.BoxDecoration(
                        color: PdfColor.fromInt(0xFFF0FDFA),
                        borderRadius: pw.BorderRadius.circular(8),
                        border: pw.Border.all(
                          color: PdfColor.fromInt(0xFF99F6E4),
                        ),
                      )),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Row(
                children: [
                  if (logo != null) ...[
                    pw.Container(width: 50, height: 50, child: pw.Image(logo)),
                    pw.SizedBox(width: 14),
                  ],
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        settings.effectiveShopName.toUpperCase(),
                        style: pw.TextStyle(
                          fontSize: 19,
                          fontWeight: pw.FontWeight.bold,
                          color: accent,
                        ),
                      ),
                      if (settings.tagline.trim().isNotEmpty) ...[
                        pw.SizedBox(height: 2),
                        pw.Text(
                          settings.tagline.trim(),
                          style: const pw.TextStyle(
                            fontSize: 10.5,
                            color: PdfColors.grey700,
                          ),
                        ),
                      ],
                      if (settings.phone.trim().isNotEmpty)
                        pw.Text(
                          'Phone: ${settings.phone.trim()}',
                          style: const pw.TextStyle(
                            fontSize: 9.5,
                            color: PdfColors.grey700,
                          ),
                        ),
                      if (settings.address.trim().isNotEmpty)
                        pw.Text(
                          settings.address.trim(),
                          style: const pw.TextStyle(
                            fontSize: 9.5,
                            color: PdfColors.grey700,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    isClassic ? 'INVOICE' : 'RECEIPT',
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                      color: accent,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    receipt.receiptNumber,
                    style: pw.TextStyle(
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    formatDateTime(receipt.createdAt),
                    style: const pw.TextStyle(
                      fontSize: 10,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 18),
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            color: PdfColors.grey100,
            borderRadius: isClassic
                ? pw.BorderRadius.zero
                : pw.BorderRadius.circular(6),
            border: isClassic ? pw.Border.all(color: PdfColors.grey400) : null,
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'BILL TO',
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColors.grey700,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    receipt.customerName,
                    style: pw.TextStyle(
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  if (receipt.customerPhone.isNotEmpty)
                    pw.Text(
                      'Phone: ${receipt.customerPhone}',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Payment: ${receipt.isKhata ? 'KHATA (CREDIT)' : 'CASH'}',
                    style: pw.TextStyle(
                      fontSize: 10.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Total Items: ${receipt.itemCount}',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 16),
        pw.TableHelper.fromTextArray(
          headerStyle: pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
            fontSize: 10,
          ),
          headerDecoration: pw.BoxDecoration(color: accent),
          border: isClassic
              ? pw.TableBorder.all(color: PdfColors.grey400, width: 0.6)
              : null,
          cellStyle: const pw.TextStyle(fontSize: 10),
          cellPadding: pw.EdgeInsets.symmetric(
            horizontal: 8,
            vertical: isCompact ? 5 : 7,
          ),
          cellAlignments: settings.showPriceCode
              ? {
                  0: pw.Alignment.centerLeft,
                  1: pw.Alignment.center,
                  2: pw.Alignment.centerRight,
                  3: pw.Alignment.centerRight,
                  4: pw.Alignment.centerRight,
                }
              : {
                  0: pw.Alignment.centerLeft,
                  1: pw.Alignment.centerRight,
                  2: pw.Alignment.centerRight,
                  3: pw.Alignment.centerRight,
                },
          headers: headers,
          data: data,
        ),
        pw.SizedBox(height: 16),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Container(
            width: 220,
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300),
              borderRadius: isClassic
                  ? pw.BorderRadius.zero
                  : pw.BorderRadius.circular(6),
            ),
            child: pw.Column(
              children: [
                _metaRow('Subtotal:', formatCurrency(receipt.subtotal), 10.5),
                if (receipt.discount > 0) ...[
                  pw.SizedBox(height: 4),
                  _metaRow(
                    'Discount:',
                    '- ${formatCurrency(receipt.discount)}',
                    10.5,
                  ),
                ],
                pw.Divider(),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      'Grand Total:',
                      style: pw.TextStyle(
                        fontSize: 12.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      formatCurrency(receipt.totalAmount),
                      style: pw.TextStyle(
                        fontSize: 12.5,
                        fontWeight: pw.FontWeight.bold,
                        color: accent,
                      ),
                    ),
                  ],
                ),
                if (receipt.cashReceived != null) ...[
                  pw.SizedBox(height: 6),
                  _metaRow(
                    'Cash Paid:',
                    formatCurrency(receipt.cashReceived!),
                    10,
                  ),
                  pw.SizedBox(height: 2),
                  _metaRow(
                    'Change:',
                    formatCurrency(receipt.changeAmount),
                    10,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (receipt.notes.trim().isNotEmpty) ...[
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(8),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(4),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Text(
              'Note: ${receipt.notes.trim()}',
              style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey800),
            ),
          ),
        ],
        pw.Spacer(),
        pw.Divider(color: PdfColors.grey300),
        if (settings.footerNote.trim().isNotEmpty)
          pw.Text(
            settings.footerNote.trim(),
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
      ],
    );
  }

  static Future<Uint8List> buildBarcodeLabelPdf(
    Product product, {
    int copies = 1,
    String shopName = 'Rahim Electronics',
  }) async {
    final doc = pw.Document(
      title: 'Barcode Label - ${product.name}',
      author: shopName,
    );
    final codeValue = product.serialNumber.trim().isNotEmpty
        ? product.serialNumber.trim()
        : (product.priceCode.trim().isNotEmpty
              ? product.priceCode.trim()
              : 'RE-${product.id ?? 0}');
    final safeCopies = copies.clamp(1, 40);

    const labelFormat = PdfPageFormat(
      58 * PdfPageFormat.mm,
      34 * PdfPageFormat.mm,
      marginAll: 3 * PdfPageFormat.mm,
    );

    for (int i = 0; i < safeCopies; i++) {
      doc.addPage(
        pw.Page(
          pageFormat: labelFormat,
          build: (_) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                shopName.toUpperCase(),
                maxLines: 1,
                style: pw.TextStyle(
                  fontSize: 6.5,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.grey700,
                ),
              ),
              pw.Text(
                product.name,
                maxLines: 1,
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.BarcodeWidget(
                barcode: pw.Barcode.code128(),
                data: codeValue,
                width: 46 * PdfPageFormat.mm,
                height: 12 * PdfPageFormat.mm,
                drawText: true,
                textStyle: const pw.TextStyle(fontSize: 6.5),
              ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    product.priceCode.isNotEmpty
                        ? 'Code: ${product.priceCode}'
                        : '',
                    style: const pw.TextStyle(fontSize: 6.5),
                  ),
                  pw.Text(
                    formatCurrency(product.sellingPrice),
                    style: pw.TextStyle(
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return doc.save();
  }

  static Future<void> printBarcodeLabel(
    Product product, {
    int copies = 1,
    String shopName = 'Rahim Electronics',
  }) async {
    final bytes = await buildBarcodeLabelPdf(
      product,
      copies: copies,
      shopName: shopName,
    );
    await Printing.layoutPdf(
      name: 'Barcode_${product.name}',
      onLayout: (_) async => bytes,
    );
  }

  static pw.Widget _metaRow(String label, String value, double fontSize) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(label, style: pw.TextStyle(fontSize: fontSize)),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: fontSize,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      ],
    );
  }
}
