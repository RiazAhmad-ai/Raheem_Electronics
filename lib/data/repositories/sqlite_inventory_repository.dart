import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../../domain/models/audit_log_entry.dart';
import '../../domain/models/cart_item.dart';
import '../../domain/models/customer.dart';
import '../../domain/models/khata_account.dart';
import '../../domain/models/khata_entry.dart';
import '../../domain/models/product.dart';
import '../../domain/models/sale_receipt.dart';
import '../../domain/models/shop_expense.dart';
import '../../domain/models/stock_purchase.dart';
import '../../domain/repositories/inventory_repository.dart';
import '../database/app_database.dart';

class SqliteInventoryRepository implements InventoryRepository {
  SqliteInventoryRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  @override
  String get dataDirectoryPath => _appDatabase.dataDirectoryPath;

  @override
  String get databaseFilePath => _appDatabase.databaseFilePath;

  @override
  Future<void> initialize() => _appDatabase.initialize();

  @override
  Future<void> dispose() => _appDatabase.dispose();

  @override
  Future<List<Product>> getAllProducts({String? query}) async {
    final db = _appDatabase.db;
    final trimmed = query?.trim() ?? '';

    final ResultSet rows;
    if (trimmed.isEmpty) {
      rows = db.select('SELECT * FROM products ORDER BY id DESC');
    } else {
      final pattern = '%$trimmed%';
      rows = db.select(
        '''
        SELECT * FROM products
        WHERE name LIKE ? COLLATE NOCASE
           OR price_code LIKE ? COLLATE NOCASE
           OR serial_number LIKE ? COLLATE NOCASE
           OR category LIKE ? COLLATE NOCASE
        ORDER BY id DESC
        ''',
        [pattern, pattern, pattern, pattern],
      );
    }

    return rows.map(_rowToProduct).toList();
  }

  @override
  Future<Product> addProduct({
    required String name,
    required int quantity,
    required String priceCode,
    required double sellingPrice,
    double wholesalePrice = 0,
    double costPrice = 0,
    String category = '',
    String warranty = '',
    String serialNumber = '',
    String? sourceImagePath,
  }) async {
    final now = DateTime.now().toIso8601String();
    final relativeImagePath = await _copyImageIntoDataFolder(sourceImagePath);

    final db = _appDatabase.db;
    db.execute(
      '''
      INSERT INTO products (
        name, quantity, price_code, selling_price, wholesale_price, cost_price, category, warranty, serial_number, image_path, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      [
        name.trim(),
        quantity,
        priceCode.trim().toUpperCase(),
        sellingPrice,
        wholesalePrice,
        costPrice,
        category.trim(),
        warranty.trim(),
        serialNumber.trim(),
        relativeImagePath,
        now,
        now,
      ],
    );

    final insertedId = db.lastInsertRowId;
    final rows = db.select('SELECT * FROM products WHERE id = ?', [insertedId]);
    return _rowToProduct(rows.first);
  }

  @override
  Future<Product> updateProduct(
    Product product, {
    String? newSourceImagePath,
    bool removeImage = false,
  }) async {
    final productId = product.id;
    if (productId == null) {
      throw ArgumentError('Cannot update a product without an id.');
    }

    String? finalImagePath = product.imageRelativePath;
    if (removeImage) {
      await _deleteManagedImage(product.imageRelativePath);
      finalImagePath = null;
    } else if (newSourceImagePath != null && newSourceImagePath.isNotEmpty) {
      await _deleteManagedImage(product.imageRelativePath);
      finalImagePath = await _copyImageIntoDataFolder(newSourceImagePath);
    }

    final now = DateTime.now().toIso8601String();
    final db = _appDatabase.db;
    final beforeRows = db.select(
      'SELECT name, quantity, selling_price, wholesale_price FROM products WHERE id = ?',
      [productId],
    );

    db.execute(
      '''
      UPDATE products
      SET name = ?,
          quantity = ?,
          price_code = ?,
          selling_price = ?,
          wholesale_price = ?,
          cost_price = ?,
          category = ?,
          warranty = ?,
          serial_number = ?,
          image_path = ?,
          updated_at = ?
      WHERE id = ?
      ''',
      [
        product.name.trim(),
        product.quantity,
        product.priceCode.trim().toUpperCase(),
        product.sellingPrice,
        product.wholesalePrice,
        product.costPrice,
        product.category.trim(),
        product.warranty.trim(),
        product.serialNumber.trim(),
        finalImagePath,
        now,
        productId,
      ],
    );

    if (beforeRows.isNotEmpty) {
      final b = beforeRows.first;
      final oldQty = b['quantity'] as int;
      final oldRetail = (b['selling_price'] as num).toDouble();
      final oldWholesale = (b['wholesale_price'] as num?)?.toDouble() ?? 0.0;
      final changes = <String>[];
      if (oldQty != product.quantity) {
        changes.add('Stock: $oldQty -> ${product.quantity}');
      }
      if (oldRetail != product.sellingPrice) {
        changes.add(
          'Retail: ${oldRetail.toStringAsFixed(0)} -> ${product.sellingPrice.toStringAsFixed(0)}',
        );
      }
      if (oldWholesale != product.wholesalePrice) {
        changes.add(
          'Wholesale: ${oldWholesale.toStringAsFixed(0)} -> ${product.wholesalePrice.toStringAsFixed(0)}',
        );
      }
      if (changes.isNotEmpty) {
        _insertAuditLog(
          db,
          category: 'stock',
          action: 'PRODUCT_UPDATE',
          summary: 'Updated "${product.name.trim()}" (${changes.join(', ')})',
        );
      }
    }

    final rows = db.select('SELECT * FROM products WHERE id = ?', [productId]);
    return _rowToProduct(rows.first);
  }

  @override
  Future<void> deleteProduct(int id) async {
    final db = _appDatabase.db;
    final existing = db.select(
      'SELECT name, quantity, selling_price, image_path FROM products WHERE id = ?',
      [id],
    );
    if (existing.isNotEmpty) {
      final row = existing.first;
      final imagePath = row['image_path'] as String?;
      await _deleteManagedImage(imagePath);
      _insertAuditLog(
        db,
        category: 'stock',
        action: 'PRODUCT_DELETE',
        summary:
            'Deleted "${row['name']}" (Stock was ${row['quantity']} pcs, Retail Rs. ${(row['selling_price'] as num).toStringAsFixed(0)})',
      );
    }

    db.execute('DELETE FROM products WHERE id = ?', [id]);
  }

  @override
  Future<void> adjustQuantity(int id, int delta) async {
    final db = _appDatabase.db;
    final now = DateTime.now().toIso8601String();
    final before = db.select(
      'SELECT name, quantity FROM products WHERE id = ?',
      [id],
    );
    db.execute(
      '''
      UPDATE products
      SET quantity = MAX(0, quantity + ?),
          updated_at = ?
      WHERE id = ?
      ''',
      [delta, now, id],
    );
    if (before.isNotEmpty) {
      final row = before.first;
      final oldQty = row['quantity'] as int;
      final newQty = math.max(0, oldQty + delta);
      if (newQty != oldQty) {
        _insertAuditLog(
          db,
          category: 'stock',
          action: 'STOCK_ADJUST',
          summary:
              '${row['name']}: Stock ${delta >= 0 ? '+$delta' : '$delta'} ($oldQty -> $newQty)',
        );
      }
    }
  }

  @override
  Future<void> setQuantity(int id, int newQuantity) async {
    final db = _appDatabase.db;
    final now = DateTime.now().toIso8601String();
    final clamped = newQuantity < 0 ? 0 : newQuantity;
    final before = db.select(
      'SELECT name, quantity FROM products WHERE id = ?',
      [id],
    );
    db.execute(
      '''
      UPDATE products
      SET quantity = ?,
          updated_at = ?
      WHERE id = ?
      ''',
      [clamped, now, id],
    );
    if (before.isNotEmpty) {
      final row = before.first;
      final oldQty = row['quantity'] as int;
      if (oldQty != clamped) {
        _insertAuditLog(
          db,
          category: 'stock',
          action: 'STOCK_EDIT',
          summary: '${row['name']}: Direct stock edit ($oldQty -> $clamped)',
        );
      }
    }
  }

  @override
  Future<List<Customer>> getAllCustomers({String? query}) async {
    final db = _appDatabase.db;
    final trimmed = query?.trim() ?? '';

    final ResultSet rows;
    if (trimmed.isEmpty) {
      rows = db.select('SELECT * FROM customers ORDER BY id DESC');
    } else {
      final pattern = '%$trimmed%';
      rows = db.select(
        '''
        SELECT * FROM customers
        WHERE name LIKE ? COLLATE NOCASE
           OR phone LIKE ? COLLATE NOCASE
        ORDER BY id DESC
        ''',
        [pattern, pattern],
      );
    }

    return rows.map(_rowToCustomer).toList();
  }

  @override
  Future<Customer> addCustomer({
    required String name,
    String phone = '',
    String address = '',
  }) async {
    final now = DateTime.now().toIso8601String();
    final db = _appDatabase.db;
    db.execute(
      '''
      INSERT INTO customers (name, phone, address, created_at)
      VALUES (?, ?, ?, ?)
      ''',
      [name.trim(), phone.trim(), address.trim(), now],
    );

    final id = db.lastInsertRowId;
    final rows = db.select('SELECT * FROM customers WHERE id = ?', [id]);
    return _rowToCustomer(rows.first);
  }

  @override
  Future<Customer> updateCustomer(Customer customer) async {
    final customerId = customer.id;
    if (customerId == null) {
      throw ArgumentError('Cannot update a customer without an id.');
    }

    final db = _appDatabase.db;
    db.execute(
      '''
      UPDATE customers
      SET name = ?, phone = ?, address = ?
      WHERE id = ?
      ''',
      [
        customer.name.trim(),
        customer.phone.trim(),
        customer.address.trim(),
        customerId,
      ],
    );

    final rows = db.select(
      'SELECT * FROM customers WHERE id = ?',
      [customerId],
    );
    return _rowToCustomer(rows.first);
  }

  @override
  Future<void> deleteCustomer(int id) async {
    _appDatabase.db.execute('DELETE FROM customers WHERE id = ?', [id]);
  }

  @override
  Future<SaleReceipt> completeSale({
    required List<CartItem> items,
    Customer? customer,
    KhataAccount? khataAccount,
    String customerName = 'Walk-in Customer',
    String customerPhone = '',
    double discount = 0,
    double? cashReceived,
    String notes = '',
  }) async {
    if (items.isEmpty) {
      throw ArgumentError('Cart is empty.');
    }

    final db = _appDatabase.db;
    final now = DateTime.now();
    final nowIso = now.toIso8601String();
    final isKhata = khataAccount != null;
    final paymentMethod = isKhata ? 'khata' : 'cash';
    final resolvedName = khataAccount?.displayTitle ??
        customer?.name ??
        (customerName.trim().isEmpty ? 'Walk-in Customer' : customerName.trim());
    final resolvedPhone = khataAccount?.phone ??
        customer?.phone ??
        customerPhone.trim();

    db.execute('BEGIN IMMEDIATE');
    try {
      double subtotal = 0;
      int totalItems = 0;

      for (final item in items) {
        if (item.isCustomItem) {
          subtotal += item.lineTotal;
          totalItems += item.quantity;
          continue;
        }
        final productId = item.product.id;
        if (productId == null) {
          throw StateError('Invalid product in cart: ${item.product.name}');
        }

        final rows = db.select(
          'SELECT id, name, quantity FROM products WHERE id = ?',
          [productId],
        );
        if (rows.isEmpty) {
          throw StateError('Product "${item.product.name}" no longer exists.');
        }

        final row = rows.first;
        final availableQty = row['quantity'] as int;
        if (availableQty < item.quantity) {
          throw StateError(
            'Insufficient stock for "${row['name']}". Available: $availableQty, Requested: ${item.quantity}',
          );
        }

        subtotal += item.lineTotal;
        totalItems += item.quantity;
      }

      final effectiveDiscount = math.min(math.max(0.0, discount), subtotal);
      final totalAmount = math.max(0.0, subtotal - effectiveDiscount);
      final changeAmount = (!isKhata && cashReceived != null)
          ? math.max(0.0, cashReceived - totalAmount)
          : 0.0;

      db.execute(
        '''
        INSERT INTO sales (
          receipt_number, customer_id, customer_name, customer_phone,
          subtotal, discount, total_amount, cash_received, change_amount,
          payment_method, khata_account_id, item_count, notes, created_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          '',
          customer?.id,
          resolvedName,
          resolvedPhone,
          subtotal,
          effectiveDiscount,
          totalAmount,
          cashReceived,
          changeAmount,
          paymentMethod,
          khataAccount?.id,
          totalItems,
          notes.trim(),
          nowIso,
        ],
      );
      final saleId = db.lastInsertRowId;
      final receiptNumber = _formatReceiptNumber(now, saleId);
      db.execute(
        'UPDATE sales SET receipt_number = ? WHERE id = ?',
        [receiptNumber, saleId],
      );

      final receiptLines = <SaleReceiptLine>[];
      for (final item in items) {
        final productId = item.isCustomItem ? null : item.product.id;
        if (productId != null) {
          db.execute(
            '''
            UPDATE products
            SET quantity = quantity - ?,
                updated_at = ?
            WHERE id = ?
            ''',
            [item.quantity, nowIso, productId],
          );
        }

        db.execute(
          '''
          INSERT INTO sale_items (
            sale_id, product_id, product_name, price_code, unit_price, unit_cost, warranty, quantity, line_total
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          [
            saleId,
            productId,
            item.product.name,
            item.product.priceCode,
            item.unitPrice,
            item.product.costPrice,
            item.product.warranty,
            item.quantity,
            item.lineTotal,
          ],
        );

        final saleItemId = db.lastInsertRowId;

        receiptLines.add(
          SaleReceiptLine(
            id: saleItemId,
            productId: productId,
            productName: item.product.name,
            priceCode: item.product.priceCode,
            unitPrice: item.unitPrice,
            unitCost: item.product.costPrice,
            warranty: item.product.warranty,
            quantity: item.quantity,
            lineTotal: item.lineTotal,
          ),
        );
      }

      if (khataAccount != null && khataAccount.id != null) {
        final summaryItems = items
            .take(3)
            .map((e) => '${e.product.name} x${e.quantity}')
            .join(', ');
        final moreSuffix = items.length > 3 ? ' +${items.length - 3} more' : '';
        final desc = 'Bill $receiptNumber ($summaryItems$moreSuffix)';

        db.execute(
          '''
          INSERT INTO khata_entries (
            account_id, entry_type, amount, description, receipt_number, sale_id, created_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?)
          ''',
          [
            khataAccount.id,
            KhataEntryType.debit.dbValue,
            totalAmount,
            desc,
            receiptNumber,
            saleId,
            nowIso,
          ],
        );

        // If partial cash was paid on a khata bill, also record a credit entry.
        if (cashReceived != null && cashReceived > 0) {
          final paidApplied = math.min(cashReceived, totalAmount);
          db.execute(
            '''
            INSERT INTO khata_entries (
              account_id, entry_type, amount, description, receipt_number, sale_id, created_at
            ) VALUES (?, ?, ?, ?, ?, ?, ?)
            ''',
            [
              khataAccount.id,
              KhataEntryType.credit.dbValue,
              paidApplied,
              'Cash paid on Bill $receiptNumber',
              receiptNumber,
              saleId,
              nowIso,
            ],
          );
        }

        db.execute(
          'UPDATE khata_accounts SET updated_at = ? WHERE id = ?',
          [nowIso, khataAccount.id],
        );
      }

      if (effectiveDiscount > 0) {
        _insertAuditLog(
          db,
          category: 'sale',
          action: 'BILL_DISCOUNT',
          summary:
              'Discount given on $receiptNumber ($resolvedName): Rs. ${effectiveDiscount.toStringAsFixed(0)}',
          amount: effectiveDiscount,
        );
      }

      db.execute('COMMIT');

      return SaleReceipt(
        id: saleId,
        receiptNumber: receiptNumber,
        customerId: customer?.id,
        customerName: resolvedName,
        customerPhone: resolvedPhone,
        subtotal: subtotal,
        discount: effectiveDiscount,
        totalAmount: totalAmount,
        cashReceived: cashReceived,
        changeAmount: changeAmount,
        itemCount: totalItems,
        createdAt: now,
        items: receiptLines,
        paymentMethod: paymentMethod,
        khataAccountId: khataAccount?.id,
        notes: notes.trim(),
      );
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Future<double> returnSaleItems({
    required SaleReceipt receipt,
    required Map<int, int> returnQtyBySaleItemId,
    String notes = '',
  }) async {
    final db = _appDatabase.db;
    final nowIso = DateTime.now().toIso8601String();
    final validEntries = returnQtyBySaleItemId.entries
        .where((e) => e.value > 0)
        .toList();
    if (validEntries.isEmpty) return 0;

    db.execute('BEGIN IMMEDIATE');
    try {
      double refundAmount = 0;
      final summaryParts = <String>[];

      for (final entry in validEntries) {
        final saleItemId = entry.key;
        final returnQty = entry.value;
        final rows = db.select(
          'SELECT id, product_id, product_name, unit_price, quantity, returned_quantity FROM sale_items WHERE id = ? AND sale_id = ?',
          [saleItemId, receipt.id],
        );
        if (rows.isEmpty) {
          throw StateError('Sale item #$saleItemId not found on bill.');
        }
        final row = rows.first;
        final boughtQty = row['quantity'] as int;
        final alreadyReturned = (row['returned_quantity'] as int?) ?? 0;
        final returnable = boughtQty - alreadyReturned;
        if (returnQty > returnable) {
          throw StateError(
            'Cannot return $returnQty of "${row['product_name']}". Remaining returnable: $returnable.',
          );
        }

        db.execute(
          'UPDATE sale_items SET returned_quantity = returned_quantity + ? WHERE id = ?',
          [returnQty, saleItemId],
        );

        final productId = row['product_id'] as int?;
        if (productId != null) {
          db.execute(
            'UPDATE products SET quantity = quantity + ?, updated_at = ? WHERE id = ?',
            [returnQty, nowIso, productId],
          );
        }

        final unitPrice = (row['unit_price'] as num).toDouble();
        refundAmount += unitPrice * returnQty;
        summaryParts.add('${returnQty}x ${row['product_name']}');
      }

      if (receipt.isKhata && receipt.khataAccountId != null && refundAmount > 0) {
        final noteSuffix = notes.trim().isNotEmpty ? ' - ${notes.trim()}' : '';
        final desc =
            'Return: ${summaryParts.join(', ')} (${receipt.receiptNumber})$noteSuffix';
        db.execute(
          '''
          INSERT INTO khata_entries (
            account_id, entry_type, amount, description, receipt_number, sale_id, created_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?)
          ''',
          [
            receipt.khataAccountId,
            KhataEntryType.credit.dbValue,
            refundAmount,
            desc,
            receipt.receiptNumber,
            receipt.id,
            nowIso,
          ],
        );
        db.execute(
          'UPDATE khata_accounts SET updated_at = ? WHERE id = ?',
          [nowIso, receipt.khataAccountId],
        );
      }

      _insertAuditLog(
        db,
        category: 'return',
        action: 'RETURN_BILL',
        summary:
            'Bill Return (${receipt.receiptNumber}): ${summaryParts.join(', ')}',
        details: notes.trim(),
        amount: refundAmount,
      );

      db.execute('COMMIT');
      return refundAmount;
    } catch (e) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Future<void> recordQuickReturn({
    required Product product,
    required int quantity,
    required double refundAmount,
    KhataAccount? khataAccount,
    String notes = '',
  }) {
    return recordQuickReturns(
      items: [(product: product, quantity: quantity)],
      refundAmount: refundAmount,
      khataAccount: khataAccount,
      notes: notes,
    );
  }

  @override
  Future<void> recordQuickReturns({
    required List<({Product product, int quantity})> items,
    required double refundAmount,
    KhataAccount? khataAccount,
    String notes = '',
  }) async {
    final validItems = items
        .where((i) => i.product.id != null && i.quantity > 0)
        .toList();
    if (validItems.isEmpty) return;

    final db = _appDatabase.db;
    final nowIso = DateTime.now().toIso8601String();

    db.execute('BEGIN IMMEDIATE');
    try {
      final summaryParts = <String>[];
      for (final item in validItems) {
        final productId = item.product.id!;
        db.execute(
          'UPDATE products SET quantity = quantity + ?, updated_at = ? WHERE id = ?',
          [item.quantity, nowIso, productId],
        );
        summaryParts.add('${item.quantity}x ${item.product.name}');
      }

      if (khataAccount != null && khataAccount.id != null && refundAmount > 0) {
        final noteSuffix = notes.trim().isNotEmpty ? ' (${notes.trim()})' : '';
        final desc = 'Return: ${summaryParts.join(', ')}$noteSuffix';
        db.execute(
          '''
          INSERT INTO khata_entries (
            account_id, entry_type, amount, description, receipt_number, sale_id, created_at
          ) VALUES (?, ?, ?, ?, ?, ?, ?)
          ''',
          [
            khataAccount.id,
            KhataEntryType.credit.dbValue,
            refundAmount,
            desc,
            '',
            null,
            nowIso,
          ],
        );
        db.execute(
          'UPDATE khata_accounts SET updated_at = ? WHERE id = ?',
          [nowIso, khataAccount.id],
        );
      }

      _insertAuditLog(
        db,
        category: 'return',
        action: 'RETURN_QUICK',
        summary:
            'Direct Return: ${summaryParts.join(', ')}${khataAccount != null ? ' (Khata: ${khataAccount.displayTitle})' : ''}',
        details: notes.trim(),
        amount: refundAmount,
      );

      db.execute('COMMIT');
    } catch (e) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Future<List<SaleReceipt>> getAllReceipts({String? query}) async {
    final db = _appDatabase.db;
    final trimmed = query?.trim() ?? '';

    final ResultSet saleRows;
    if (trimmed.isEmpty) {
      saleRows = db.select('SELECT * FROM sales ORDER BY id DESC');
    } else {
      final pattern = '%$trimmed%';
      saleRows = db.select(
        '''
        SELECT * FROM sales
        WHERE receipt_number LIKE ? COLLATE NOCASE
           OR customer_name LIKE ? COLLATE NOCASE
           OR customer_phone LIKE ? COLLATE NOCASE
        ORDER BY id DESC
        ''',
        [pattern, pattern, pattern],
      );
    }

    if (saleRows.isEmpty) return [];

    final allItems = db.select('SELECT * FROM sale_items ORDER BY id ASC');
    final itemsBySaleId = <int, List<SaleReceiptLine>>{};
    for (final row in allItems) {
      final saleId = row['sale_id'] as int;
      itemsBySaleId.putIfAbsent(saleId, () => []).add(
            SaleReceiptLine(
              id: row['id'] as int?,
              productId: row['product_id'] as int?,
              productName: row['product_name'] as String,
              priceCode: (row['price_code'] as String?) ?? '',
              unitPrice: (row['unit_price'] as num).toDouble(),
              unitCost: (row['unit_cost'] as num?)?.toDouble() ?? 0.0,
              warranty: (row['warranty'] as String?) ?? '',
              quantity: row['quantity'] as int,
              lineTotal: (row['line_total'] as num).toDouble(),
              returnedQuantity: (row['returned_quantity'] as int?) ?? 0,
            ),
          );
    }

    return saleRows.map((row) {
      final id = row['id'] as int;
      final createdAt =
          DateTime.tryParse(row['created_at'] as String) ?? DateTime.now();
      final totalAmount = (row['total_amount'] as num).toDouble();
      final rawSubtotal = (row['subtotal'] as num?)?.toDouble() ?? 0.0;
      final rawReceiptNo = (row['receipt_number'] as String?) ?? '';

      return SaleReceipt(
        id: id,
        receiptNumber: rawReceiptNo.isEmpty
            ? _formatReceiptNumber(createdAt, id)
            : rawReceiptNo,
        customerId: row['customer_id'] as int?,
        customerName:
            (row['customer_name'] as String?) ?? 'Walk-in Customer',
        customerPhone: (row['customer_phone'] as String?) ?? '',
        subtotal: rawSubtotal > 0 ? rawSubtotal : totalAmount,
        discount: (row['discount'] as num?)?.toDouble() ?? 0.0,
        totalAmount: totalAmount,
        cashReceived: (row['cash_received'] as num?)?.toDouble(),
        changeAmount: (row['change_amount'] as num?)?.toDouble() ?? 0.0,
        itemCount: row['item_count'] as int,
        createdAt: createdAt,
        items: itemsBySaleId[id] ?? const [],
        paymentMethod: (row['payment_method'] as String?) ?? 'cash',
        khataAccountId: row['khata_account_id'] as int?,
        notes: (row['notes'] as String?) ?? '',
      );
    }).toList();
  }

  @override
  Future<List<KhataAccount>> getAllKhataAccounts({String? query}) async {
    final db = _appDatabase.db;
    final trimmed = query?.trim() ?? '';

    const baseSelect = '''
      SELECT a.*,
        COALESCE(SUM(CASE WHEN e.entry_type = 'debit' AND COALESCE(e.is_voided, 0) = 0 THEN e.amount ELSE 0 END), 0) AS total_debit,
        COALESCE(SUM(CASE WHEN e.entry_type = 'credit' AND COALESCE(e.is_voided, 0) = 0 THEN e.amount ELSE 0 END), 0) AS total_credit
      FROM khata_accounts a
      LEFT JOIN khata_entries e ON e.account_id = a.id
    ''';

    final ResultSet rows;
    if (trimmed.isEmpty) {
      rows = db.select(
        '$baseSelect GROUP BY a.id ORDER BY a.updated_at DESC, a.id DESC',
      );
    } else {
      final pattern = '%$trimmed%';
      rows = db.select(
        '''
        $baseSelect
        WHERE a.owner_name LIKE ? COLLATE NOCASE
           OR a.shop_name LIKE ? COLLATE NOCASE
           OR a.phone LIKE ? COLLATE NOCASE
           OR a.address LIKE ? COLLATE NOCASE
        GROUP BY a.id
        ORDER BY a.updated_at DESC, a.id DESC
        ''',
        [pattern, pattern, pattern, pattern],
      );
    }

    return rows.map(_rowToKhataAccount).toList();
  }

  @override
  Future<KhataAccount> addKhataAccount({
    required String ownerName,
    String shopName = '',
    String phone = '',
    String address = '',
    String notes = '',
    double openingBalance = 0,
  }) async {
    final db = _appDatabase.db;
    final now = DateTime.now().toIso8601String();

    db.execute('BEGIN IMMEDIATE');
    try {
      db.execute(
        '''
        INSERT INTO khata_accounts (
          owner_name, shop_name, phone, address, notes, created_at, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          ownerName.trim(),
          shopName.trim(),
          phone.trim(),
          address.trim(),
          notes.trim(),
          now,
          now,
        ],
      );

      final accountId = db.lastInsertRowId;
      if (openingBalance > 0) {
        db.execute(
          '''
          INSERT INTO khata_entries (
            account_id, entry_type, amount, description, receipt_number, created_at
          ) VALUES (?, ?, ?, ?, ?, ?)
          ''',
          [
            accountId,
            KhataEntryType.debit.dbValue,
            openingBalance,
            'Opening Balance',
            '',
            now,
          ],
        );
      }

      db.execute('COMMIT');

      final accounts = await getAllKhataAccounts();
      return accounts.firstWhere((a) => a.id == accountId);
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Future<KhataAccount> updateKhataAccount(KhataAccount account) async {
    final id = account.id;
    if (id == null) {
      throw ArgumentError('Cannot update a khata account without an id.');
    }

    final db = _appDatabase.db;
    final now = DateTime.now().toIso8601String();
    db.execute(
      '''
      UPDATE khata_accounts
      SET owner_name = ?,
          shop_name = ?,
          phone = ?,
          address = ?,
          notes = ?,
          updated_at = ?
      WHERE id = ?
      ''',
      [
        account.ownerName.trim(),
        account.shopName.trim(),
        account.phone.trim(),
        account.address.trim(),
        account.notes.trim(),
        now,
        id,
      ],
    );

    final accounts = await getAllKhataAccounts();
    return accounts.firstWhere((a) => a.id == id);
  }

  @override
  Future<void> deleteKhataAccount(int id) async {
    _appDatabase.db.execute('DELETE FROM khata_accounts WHERE id = ?', [id]);
  }

  @override
  Future<List<KhataEntry>> getKhataEntries(int accountId) async {
    final rows = _appDatabase.db.select(
      '''
      SELECT * FROM khata_entries
      WHERE account_id = ?
      ORDER BY created_at DESC, id DESC
      ''',
      [accountId],
    );
    return rows.map(_rowToKhataEntry).toList();
  }

  @override
  Future<KhataEntry> addKhataEntry({
    required int accountId,
    required KhataEntryType type,
    required double amount,
    String description = '',
  }) async {
    if (amount <= 0) {
      throw ArgumentError('Entry amount must be greater than zero.');
    }

    final db = _appDatabase.db;
    final now = DateTime.now().toIso8601String();

    db.execute('BEGIN IMMEDIATE');
    try {
      db.execute(
        '''
        INSERT INTO khata_entries (
          account_id, entry_type, amount, description, receipt_number, created_at
        ) VALUES (?, ?, ?, ?, ?, ?)
        ''',
        [
          accountId,
          type.dbValue,
          amount,
          description.trim().isEmpty ? type.label : description.trim(),
          '',
          now,
        ],
      );
      final entryId = db.lastInsertRowId;

      db.execute(
        'UPDATE khata_accounts SET updated_at = ? WHERE id = ?',
        [now, accountId],
      );

      db.execute('COMMIT');

      final rows = db.select(
        'SELECT * FROM khata_entries WHERE id = ?',
        [entryId],
      );
      return _rowToKhataEntry(rows.first);
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Future<void> deleteKhataEntry(int entryId) async {
    final db = _appDatabase.db;
    final existing = db.select(
      'SELECT account_id FROM khata_entries WHERE id = ?',
      [entryId],
    );
    if (existing.isEmpty) return;
    final accountId = existing.first['account_id'] as int;
    final now = DateTime.now().toIso8601String();

    db.execute('BEGIN IMMEDIATE');
    try {
      db.execute('DELETE FROM khata_entries WHERE id = ?', [entryId]);
      db.execute(
        'UPDATE khata_accounts SET updated_at = ? WHERE id = ?',
        [now, accountId],
      );
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Future<void> voidKhataEntry(int entryId, String reason) async {
    final db = _appDatabase.db;
    final existing = db.select(
      'SELECT account_id, entry_type, amount, description, is_voided FROM khata_entries WHERE id = ?',
      [entryId],
    );
    if (existing.isEmpty) return;
    final row = existing.first;
    if ((row['is_voided'] as int? ?? 0) == 1) return;
    final accountId = row['account_id'] as int;
    final amount = (row['amount'] as num).toDouble();
    final desc = (row['description'] as String?) ?? '';
    final cleanReason = reason.trim().isEmpty
        ? 'Cancelled by operator'
        : reason.trim();
    final now = DateTime.now().toIso8601String();

    db.execute('BEGIN IMMEDIATE');
    try {
      db.execute(
        '''
        UPDATE khata_entries
        SET is_voided = 1,
            void_reason = ?,
            voided_at = ?
        WHERE id = ?
        ''',
        [cleanReason, now, entryId],
      );
      db.execute(
        'UPDATE khata_accounts SET updated_at = ? WHERE id = ?',
        [now, accountId],
      );
      _insertAuditLog(
        db,
        category: 'khata',
        action: 'KHATA_VOID',
        summary: 'Voided Khata entry "$desc" (Rs. ${amount.toStringAsFixed(0)})',
        details: cleanReason,
        amount: amount,
      );
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Future<List<AuditLogEntry>> getAuditLogs({String? category}) async {
    final db = _appDatabase.db;
    final cat = category?.trim() ?? '';
    final ResultSet rows;
    if (cat.isEmpty || cat == 'all') {
      rows = db.select('SELECT * FROM audit_logs ORDER BY id DESC LIMIT 300');
    } else {
      rows = db.select(
        'SELECT * FROM audit_logs WHERE category = ? ORDER BY id DESC LIMIT 300',
        [cat],
      );
    }
    return rows.map((row) {
      return AuditLogEntry(
        id: row['id'] as int,
        category: (row['category'] as String?) ?? '',
        action: (row['action'] as String?) ?? '',
        summary: (row['summary'] as String?) ?? '',
        details: (row['details'] as String?) ?? '',
        amount: (row['amount'] as num?)?.toDouble(),
        createdAt:
            DateTime.tryParse(row['created_at'] as String) ?? DateTime.now(),
      );
    }).toList();
  }

  @override
  Future<void> logAuditEvent({
    required String category,
    required String action,
    required String summary,
    String details = '',
    double? amount,
  }) async {
    _insertAuditLog(
      _appDatabase.db,
      category: category,
      action: action,
      summary: summary,
      details: details,
      amount: amount,
    );
  }

  @override
  Future<List<DayClosingRecord>> getDayClosings() async {
    final rows = _appDatabase.db.select(
      'SELECT * FROM day_closings ORDER BY id DESC LIMIT 90',
    );
    return rows.map((row) {
      return DayClosingRecord(
        id: row['id'] as int,
        closingDate: (row['closing_date'] as String?) ?? '',
        expectedCash: (row['expected_cash'] as num).toDouble(),
        actualCash: (row['actual_cash'] as num).toDouble(),
        difference: (row['difference'] as num).toDouble(),
        khataSales: (row['khata_sales'] as num?)?.toDouble() ?? 0,
        totalBills: (row['total_bills'] as int?) ?? 0,
        notes: (row['notes'] as String?) ?? '',
        createdAt:
            DateTime.tryParse(row['created_at'] as String) ?? DateTime.now(),
      );
    }).toList();
  }

  @override
  Future<DayClosingRecord> recordDayClosing({
    required String closingDate,
    required double expectedCash,
    required double actualCash,
    required double khataSales,
    required int totalBills,
    String notes = '',
  }) async {
    final db = _appDatabase.db;
    final now = DateTime.now();
    final nowIso = now.toIso8601String();
    final diff = actualCash - expectedCash;

    db.execute('BEGIN IMMEDIATE');
    try {
      db.execute(
        '''
        INSERT INTO day_closings (
          closing_date, expected_cash, actual_cash, difference, khata_sales, total_bills, notes, created_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          closingDate,
          expectedCash,
          actualCash,
          diff,
          khataSales,
          totalBills,
          notes.trim(),
          nowIso,
        ],
      );
      final id = db.lastInsertRowId;
      _insertAuditLog(
        db,
        category: 'closing',
        action: 'DAY_CLOSING',
        summary:
            'Day Closing ($closingDate): Expected Rs. ${expectedCash.toStringAsFixed(0)}, Actual Rs. ${actualCash.toStringAsFixed(0)}, Diff ${diff >= 0 ? '+' : ''}${diff.toStringAsFixed(0)}',
        details: notes.trim(),
        amount: diff,
      );
      db.execute('COMMIT');
      return DayClosingRecord(
        id: id,
        closingDate: closingDate,
        expectedCash: expectedCash,
        actualCash: actualCash,
        difference: diff,
        khataSales: khataSales,
        totalBills: totalBills,
        notes: notes.trim(),
        createdAt: now,
      );
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  void _insertAuditLog(
    Database db, {
    required String category,
    required String action,
    required String summary,
    String details = '',
    double? amount,
  }) {
    db.execute(
      '''
      INSERT INTO audit_logs (category, action, summary, details, amount, created_at)
      VALUES (?, ?, ?, ?, ?, ?)
      ''',
      [
        category,
        action,
        summary,
        details,
        amount,
        DateTime.now().toIso8601String(),
      ],
    );
  }

  @override
  String? resolveImageFilePath(String? relativePath) {
    if (relativePath == null || relativePath.trim().isEmpty) {
      return null;
    }
    final segments =
        relativePath.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty);
    return p.joinAll([_appDatabase.dataDirectoryPath, ...segments]);
  }

  @override
  Future<void> changeDataDirectory(
    String newDirectoryPath, {
    bool copyExistingData = true,
  }) {
    return _appDatabase.changeDataDirectory(
      newDirectoryPath,
      copyExistingData: copyExistingData,
    );
  }

  @override
  Future<void> resetAllData() async {
    final db = _appDatabase.db;
    db.execute('BEGIN IMMEDIATE');
    try {
      db.execute('DELETE FROM sale_items');
      db.execute('DELETE FROM sales');
      db.execute('DELETE FROM khata_entries');
      db.execute('DELETE FROM khata_accounts');
      db.execute('DELETE FROM customers');
      db.execute('DELETE FROM products');
      db.execute('DELETE FROM expenses');
      db.execute('DELETE FROM stock_purchases');
      final seqCheck = db.select(
        "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'sqlite_sequence'",
      );
      if (seqCheck.isNotEmpty) {
        db.execute('DELETE FROM sqlite_sequence');
      }
      _insertAuditLog(
        db,
        category: 'security',
        action: 'APP_RESET',
        summary: 'All operational shop data was reset after PIN verification',
      );
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }

    final imagesDir = Directory(_appDatabase.imagesDirectoryPath);
    if (imagesDir.existsSync()) {
      for (final entity in imagesDir.listSync()) {
        if (entity is File) {
          try {
            entity.deleteSync();
          } catch (_) {}
        }
      }
    }
  }

  String _formatReceiptNumber(DateTime dt, int id) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final seq = id.toString().padLeft(4, '0');
    return 'RE-$y$m$d-$seq';
  }

  Future<String?> _copyImageIntoDataFolder(String? sourceImagePath) async {
    if (sourceImagePath == null || sourceImagePath.trim().isEmpty) {
      return null;
    }

    final sourceFile = File(sourceImagePath);
    if (!await sourceFile.exists()) {
      return null;
    }

    final ext = p.extension(sourceImagePath).toLowerCase();
    final safeExt = ext.isEmpty ? '.png' : ext;
    final fileName = 'item_${DateTime.now().microsecondsSinceEpoch}$safeExt';
    final destFile = File(p.join(_appDatabase.imagesDirectoryPath, fileName));
    await sourceFile.copy(destFile.path);

    return '${AppDatabase.imagesFolderName}/$fileName';
  }

  Future<void> _deleteManagedImage(String? relativePath) async {
    final fullPath = resolveImageFilePath(relativePath);
    if (fullPath == null) return;
    final file = File(fullPath);
    if (await file.exists()) {
      try {
        await file.delete();
      } catch (_) {
        // Ignore deletion errors if file is locked externally.
      }
    }
  }

  @override
  Future<List<ShopExpense>> getAllExpenses() async {
    final db = _appDatabase.db;
    final rows = db.select('SELECT * FROM expenses ORDER BY id DESC');
    return rows
        .map(
          (row) => ShopExpense(
            id: row['id'] as int,
            title: row['title'] as String,
            category: (row['category'] as String?) ?? 'General',
            amount: (row['amount'] as num).toDouble(),
            notes: (row['notes'] as String?) ?? '',
            createdAt:
                DateTime.tryParse(row['created_at'] as String) ?? DateTime.now(),
          ),
        )
        .toList();
  }

  @override
  Future<ShopExpense> addExpense({
    required String title,
    String category = 'General',
    required double amount,
    String notes = '',
  }) async {
    final db = _appDatabase.db;
    final now = DateTime.now();
    final nowIso = now.toIso8601String();
    final cleanTitle = title.trim();
    final cleanCategory = category.trim().isEmpty ? 'General' : category.trim();
    db.execute(
      '''
      INSERT INTO expenses (title, category, amount, notes, created_at)
      VALUES (?, ?, ?, ?, ?)
      ''',
      [cleanTitle, cleanCategory, amount, notes.trim(), nowIso],
    );
    final id = db.lastInsertRowId;
    _insertAuditLog(
      db,
      category: 'expense',
      action: 'EXPENSE_ADD',
      summary: 'Expense "$cleanTitle" ($cleanCategory)',
      details: notes.trim(),
      amount: amount,
    );
    return ShopExpense(
      id: id,
      title: cleanTitle,
      category: cleanCategory,
      amount: amount,
      notes: notes.trim(),
      createdAt: now,
    );
  }

  @override
  Future<void> deleteExpense(int id) async {
    final db = _appDatabase.db;
    final rows = db.select('SELECT title, amount FROM expenses WHERE id = ?', [id]);
    if (rows.isNotEmpty) {
      final row = rows.first;
      _insertAuditLog(
        db,
        category: 'expense',
        action: 'EXPENSE_DELETE',
        summary: 'Deleted expense "${row['title']}"',
        amount: (row['amount'] as num?)?.toDouble(),
      );
    }
    db.execute('DELETE FROM expenses WHERE id = ?', [id]);
  }

  @override
  Future<List<StockPurchase>> getAllStockPurchases() async {
    final db = _appDatabase.db;
    final rows = db.select('SELECT * FROM stock_purchases ORDER BY id DESC');
    return rows
        .map(
          (row) => StockPurchase(
            id: row['id'] as int,
            productId: row['product_id'] as int?,
            productName: row['product_name'] as String,
            supplierName: (row['supplier_name'] as String?) ?? '',
            quantity: row['quantity'] as int,
            unitCost: (row['unit_cost'] as num?)?.toDouble() ?? 0.0,
            totalCost: (row['total_cost'] as num?)?.toDouble() ?? 0.0,
            notes: (row['notes'] as String?) ?? '',
            createdAt:
                DateTime.tryParse(row['created_at'] as String) ?? DateTime.now(),
          ),
        )
        .toList();
  }

  @override
  Future<StockPurchase> recordStockPurchase({
    required Product product,
    required int quantity,
    required double unitCost,
    String supplierName = '',
    String notes = '',
  }) async {
    final productId = product.id;
    if (productId == null) {
      throw ArgumentError('Product must have an id.');
    }
    if (quantity <= 0) {
      throw ArgumentError('Purchase quantity must be greater than zero.');
    }

    final db = _appDatabase.db;
    final now = DateTime.now();
    final nowIso = now.toIso8601String();
    final cleanSupplier = supplierName.trim();
    final cleanNotes = notes.trim();
    final safeUnitCost = unitCost < 0 ? 0.0 : unitCost;
    final totalCost = safeUnitCost * quantity;

    db.execute('BEGIN IMMEDIATE');
    try {
      if (safeUnitCost > 0) {
        db.execute(
          '''
          UPDATE products
          SET quantity = quantity + ?,
              cost_price = ?,
              updated_at = ?
          WHERE id = ?
          ''',
          [quantity, safeUnitCost, nowIso, productId],
        );
      } else {
        db.execute(
          '''
          UPDATE products
          SET quantity = quantity + ?,
              updated_at = ?
          WHERE id = ?
          ''',
          [quantity, nowIso, productId],
        );
      }

      db.execute(
        '''
        INSERT INTO stock_purchases (
          product_id, product_name, supplier_name, quantity, unit_cost, total_cost, notes, created_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          productId,
          product.name,
          cleanSupplier,
          quantity,
          safeUnitCost,
          totalCost,
          cleanNotes,
          nowIso,
        ],
      );
      final id = db.lastInsertRowId;

      _insertAuditLog(
        db,
        category: 'stock',
        action: 'STOCK_PURCHASE',
        summary:
            'Stock-In: +$quantity x "${product.name}"${cleanSupplier.isNotEmpty ? ' from $cleanSupplier' : ''}',
        details: cleanNotes,
        amount: totalCost > 0 ? totalCost : null,
      );

      db.execute('COMMIT');
      return StockPurchase(
        id: id,
        productId: productId,
        productName: product.name,
        supplierName: cleanSupplier,
        quantity: quantity,
        unitCost: safeUnitCost,
        totalCost: totalCost,
        notes: cleanNotes,
        createdAt: now,
      );
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Future<String> backupDataToDirectory(String targetParentDir) =>
      _appDatabase.backupDataToDirectory(targetParentDir);

  @override
  Future<void> restoreDataFromDirectory(String sourceDir) =>
      _appDatabase.restoreDataFromDirectory(sourceDir);

  Product _rowToProduct(Row row) {
    return Product(
      id: row['id'] as int,
      name: row['name'] as String,
      quantity: row['quantity'] as int,
      priceCode: (row['price_code'] as String?) ?? '',
      sellingPrice: (row['selling_price'] as num).toDouble(),
      wholesalePrice: (row['wholesale_price'] as num?)?.toDouble() ?? 0.0,
      costPrice: (row['cost_price'] as num?)?.toDouble() ?? 0.0,
      category: (row['category'] as String?) ?? '',
      warranty: (row['warranty'] as String?) ?? '',
      serialNumber: (row['serial_number'] as String?) ?? '',
      imageRelativePath: row['image_path'] as String?,
      createdAt:
          DateTime.tryParse(row['created_at'] as String) ?? DateTime.now(),
      updatedAt:
          DateTime.tryParse(row['updated_at'] as String) ?? DateTime.now(),
    );
  }

  Customer _rowToCustomer(Row row) {
    return Customer(
      id: row['id'] as int,
      name: row['name'] as String,
      phone: (row['phone'] as String?) ?? '',
      address: (row['address'] as String?) ?? '',
      createdAt:
          DateTime.tryParse(row['created_at'] as String) ?? DateTime.now(),
    );
  }

  KhataAccount _rowToKhataAccount(Row row) {
    return KhataAccount(
      id: row['id'] as int,
      ownerName: row['owner_name'] as String,
      shopName: (row['shop_name'] as String?) ?? '',
      phone: (row['phone'] as String?) ?? '',
      address: (row['address'] as String?) ?? '',
      notes: (row['notes'] as String?) ?? '',
      totalDebit: (row['total_debit'] as num?)?.toDouble() ?? 0.0,
      totalCredit: (row['total_credit'] as num?)?.toDouble() ?? 0.0,
      createdAt:
          DateTime.tryParse(row['created_at'] as String) ?? DateTime.now(),
      updatedAt:
          DateTime.tryParse(row['updated_at'] as String) ?? DateTime.now(),
    );
  }

  KhataEntry _rowToKhataEntry(Row row) {
    return KhataEntry(
      id: row['id'] as int,
      accountId: row['account_id'] as int,
      type: KhataEntryType.fromDb((row['entry_type'] as String?) ?? 'debit'),
      amount: (row['amount'] as num).toDouble(),
      description: (row['description'] as String?) ?? '',
      receiptNumber: (row['receipt_number'] as String?) ?? '',
      saleId: row['sale_id'] as int?,
      isVoided: (row['is_voided'] as int? ?? 0) == 1,
      voidReason: (row['void_reason'] as String?) ?? '',
      voidedAt: row['voided_at'] != null
          ? DateTime.tryParse(row['voided_at'] as String)
          : null,
      createdAt:
          DateTime.tryParse(row['created_at'] as String) ?? DateTime.now(),
    );
  }
}
