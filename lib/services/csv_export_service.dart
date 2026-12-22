import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import '../core/formatters.dart';
import '../domain/models/khata_account.dart';
import '../domain/models/product.dart';
import '../domain/models/sale_receipt.dart';
import '../domain/models/shop_expense.dart';

class CsvExportService {
  static String _escape(Object? raw) {
    final text = (raw ?? '').toString();
    if (text.contains(',') ||
        text.contains('"') ||
        text.contains('\n') ||
        text.contains('\r')) {
      return '"${text.replaceAll('"', '""')}"';
    }
    return text;
  }

  static String _toCsv(List<List<Object?>> rows) {
    // Prefix UTF-8 BOM so Excel opens currency & Unicode text cleanly.
    final buffer = StringBuffer('\uFEFF');
    for (final row in rows) {
      buffer.writeln(row.map(_escape).join(','));
    }
    return buffer.toString();
  }

  static Future<String?> _saveCsv({
    required String fileName,
    required String dialogTitle,
    required List<List<Object?>> rows,
  }) async {
    final bytes = Uint8List.fromList(utf8.encode(_toCsv(rows)));
    final savedUri = await FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: 'text/csv',
      dialogTitle: dialogTitle,
    );
    return savedUri?.toFilePath();
  }

  static Future<String?> exportProducts(List<Product> products) {
    final rows = <List<Object?>>[
      [
        'ID',
        'Name',
        'Category',
        'Price Code',
        'Serial / Barcode',
        'Stock Qty',
        'Cost Price',
        'Wholesale Price',
        'Retail Price',
        'Warranty',
      ],
      for (final p in products)
        [
          p.id ?? '',
          p.name,
          p.category,
          p.priceCode,
          p.serialNumber,
          p.quantity,
          p.costPrice,
          p.wholesalePrice,
          p.sellingPrice,
          p.warranty,
        ],
    ];
    return _saveCsv(
      fileName: 'Rahim_Inventory.csv',
      dialogTitle: 'Export Inventory to CSV (Excel)',
      rows: rows,
    );
  }

  static Future<String?> exportReceipts(List<SaleReceipt> receipts) {
    final rows = <List<Object?>>[
      [
        'Receipt #',
        'Date & Time',
        'Customer',
        'Phone',
        'Payment Method',
        'Units',
        'Subtotal',
        'Discount',
        'Total Amount',
        'Cash Paid',
        'Notes',
      ],
      for (final r in receipts)
        [
          r.receiptNumber,
          formatDateTime(r.createdAt),
          r.customerName,
          r.customerPhone,
          r.isKhata ? 'Credit' : 'Cash',
          r.itemCount,
          r.subtotal,
          r.discount,
          r.totalAmount,
          r.cashReceived ?? '',
          r.notes,
        ],
    ];
    return _saveCsv(
      fileName: 'Rahim_Sales_Receipts.csv',
      dialogTitle: 'Export Sales Receipts to CSV (Excel)',
      rows: rows,
    );
  }

  static Future<String?> exportExpenses(List<ShopExpense> expenses) {
    final rows = <List<Object?>>[
      ['Date & Time', 'Title', 'Category', 'Amount', 'Notes'],
      for (final e in expenses)
        [
          formatDateTime(e.createdAt),
          e.title,
          e.category,
          e.amount,
          e.notes,
        ],
    ];
    return _saveCsv(
      fileName: 'Rahim_Shop_Expenses.csv',
      dialogTitle: 'Export Shop Expenses to CSV (Excel)',
      rows: rows,
    );
  }

  static Future<String?> exportCreditLedger(List<KhataAccount> accounts) {
    final rows = <List<Object?>>[
      [
        'Shop Name',
        'Owner Name',
        'Phone',
        'Address',
        'Total Credit/Debit',
        'Total Paid',
        'Balance Due',
      ],
      for (final a in accounts)
        [
          a.shopName,
          a.ownerName,
          a.phone,
          a.address,
          a.totalDebit,
          a.totalCredit,
          a.balance,
        ],
    ];
    return _saveCsv(
      fileName: 'Rahim_Credit_Ledger.csv',
      dialogTitle: 'Export Credit Ledger to CSV (Excel)',
      rows: rows,
    );
  }

  static Future<String?> exportRestockList(List<Product> lowStockProducts) {
    final rows = <List<Object?>>[
      [
        'Name',
        'Category',
        'Price Code',
        'Current Stock',
        'Cost Price',
        'Wholesale Price',
        'Retail Price',
      ],
      for (final p in lowStockProducts)
        [
          p.name,
          p.category,
          p.priceCode,
          p.quantity,
          p.costPrice,
          p.wholesalePrice,
          p.sellingPrice,
        ],
    ];
    return _saveCsv(
      fileName: 'Rahim_Restock_Order_List.csv',
      dialogTitle: 'Export Low-Stock Restock List to CSV',
      rows: rows,
    );
  }
}
