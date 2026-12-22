import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqlite3/sqlite3.dart';

/// Manages the standalone, portable SQLite database and media directory.
///
/// The database file (`rahim_electronics.db`) and `images/` folder live in
/// a separate folder outside the application binary so the user can easily
/// back up or move the entire data folder to another location or PC.
class AppDatabase {
  AppDatabase({this.overrideDataDirectoryPath});

  static const String _prefsKeyDataDir = 'raheem_electronics_data_dir';
  static const String databaseFileName = 'rahim_electronics.db';
  static const String imagesFolderName = 'images';
  static const String defaultFolderName = 'RahimElectronicsData';

  final String? overrideDataDirectoryPath;

  Database? _db;
  late String _dataDirectoryPath;

  String get dataDirectoryPath => _dataDirectoryPath;
  String get databaseFilePath => p.join(_dataDirectoryPath, databaseFileName);
  String get imagesDirectoryPath => p.join(_dataDirectoryPath, imagesFolderName);

  Database get db {
    final instance = _db;
    if (instance == null) {
      throw StateError('AppDatabase is not initialized. Call initialize() first.');
    }
    return instance;
  }

  Future<void> initialize() async {
    _dataDirectoryPath = await _resolveDataDirectoryPath();
    await _ensureDirectoriesExist(_dataDirectoryPath);
    _openAndMigrate(databaseFilePath);
  }

  Future<String> _resolveDataDirectoryPath() async {
    if (overrideDataDirectoryPath != null &&
        overrideDataDirectoryPath!.trim().isNotEmpty) {
      return overrideDataDirectoryPath!;
    }

    final prefs = await SharedPreferences.getInstance();
    final savedPath = prefs.getString(_prefsKeyDataDir);
    if (savedPath != null && savedPath.trim().isNotEmpty) {
      return savedPath;
    }

    final docsDir = await getApplicationDocumentsDirectory();
    return p.join(docsDir.path, defaultFolderName);
  }

  Future<void> _ensureDirectoriesExist(String basePath) async {
    final baseDir = Directory(basePath);
    if (!await baseDir.exists()) {
      await baseDir.create(recursive: true);
    }
    final imgDir = Directory(p.join(basePath, imagesFolderName));
    if (!await imgDir.exists()) {
      await imgDir.create(recursive: true);
    }
  }

  void _openAndMigrate(String dbPath) {
    _db?.close();
    final database = sqlite3.open(dbPath);
    // Use DELETE journal mode so the .db file stays a single self-contained file
    // when users copy or move their portable data folder.
    database.execute('PRAGMA journal_mode = DELETE;');
    database.execute('PRAGMA synchronous = NORMAL;');
    database.execute('PRAGMA temp_store = MEMORY;');
    database.execute('PRAGMA cache_size = -8000;');
    database.execute('PRAGMA foreign_keys = ON;');

    database.execute('''
      CREATE TABLE IF NOT EXISTS products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 0,
        price_code TEXT NOT NULL DEFAULT '',
        selling_price REAL NOT NULL DEFAULT 0,
        wholesale_price REAL NOT NULL DEFAULT 0,
        cost_price REAL NOT NULL DEFAULT 0,
        category TEXT NOT NULL DEFAULT '',
        warranty TEXT NOT NULL DEFAULT '',
        serial_number TEXT NOT NULL DEFAULT '',
        image_path TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      );
    ''');

    _ensureProductsColumns(database);

    database.execute('''
      CREATE TABLE IF NOT EXISTS customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      );
    ''');

    database.execute('''
      CREATE TABLE IF NOT EXISTS sales (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        receipt_number TEXT NOT NULL DEFAULT '',
        customer_id INTEGER,
        customer_name TEXT NOT NULL DEFAULT 'Walk-in Customer',
        customer_phone TEXT NOT NULL DEFAULT '',
        subtotal REAL NOT NULL DEFAULT 0,
        discount REAL NOT NULL DEFAULT 0,
        total_amount REAL NOT NULL,
        cash_received REAL,
        change_amount REAL NOT NULL DEFAULT 0,
        payment_method TEXT NOT NULL DEFAULT 'cash',
        khata_account_id INTEGER,
        item_count INTEGER NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      );
    ''');

    _ensureSalesColumns(database);

    database.execute('''
      CREATE TABLE IF NOT EXISTS khata_accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        owner_name TEXT NOT NULL,
        shop_name TEXT NOT NULL DEFAULT '',
        phone TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      );
    ''');

    database.execute('''
      CREATE TABLE IF NOT EXISTS khata_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL,
        entry_type TEXT NOT NULL,
        amount REAL NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        receipt_number TEXT NOT NULL DEFAULT '',
        sale_id INTEGER,
        is_voided INTEGER NOT NULL DEFAULT 0,
        void_reason TEXT NOT NULL DEFAULT '',
        voided_at TEXT,
        created_at TEXT NOT NULL,
        FOREIGN KEY (account_id) REFERENCES khata_accounts(id) ON DELETE CASCADE
      );
    ''');

    _ensureKhataEntriesColumns(database);

    database.execute('''
      CREATE INDEX IF NOT EXISTS idx_khata_entries_account
      ON khata_entries(account_id);
    ''');

    database.execute('''
      CREATE TABLE IF NOT EXISTS audit_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category TEXT NOT NULL,
        action TEXT NOT NULL,
        summary TEXT NOT NULL,
        details TEXT NOT NULL DEFAULT '',
        amount REAL,
        created_at TEXT NOT NULL
      );
    ''');

    database.execute('''
      CREATE TABLE IF NOT EXISTS day_closings (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        closing_date TEXT NOT NULL,
        expected_cash REAL NOT NULL,
        actual_cash REAL NOT NULL,
        difference REAL NOT NULL,
        khata_sales REAL NOT NULL DEFAULT 0,
        total_bills INTEGER NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      );
    ''');

    database.execute('''
      CREATE TABLE IF NOT EXISTS expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        category TEXT NOT NULL DEFAULT 'General',
        amount REAL NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      );
    ''');

    database.execute('''
      CREATE TABLE IF NOT EXISTS stock_purchases (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        product_id INTEGER,
        product_name TEXT NOT NULL,
        supplier_name TEXT NOT NULL DEFAULT '',
        quantity INTEGER NOT NULL,
        unit_cost REAL NOT NULL DEFAULT 0,
        total_cost REAL NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      );
    ''');

    database.execute('''
      CREATE TABLE IF NOT EXISTS sale_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        sale_id INTEGER NOT NULL,
        product_id INTEGER,
        product_name TEXT NOT NULL,
        price_code TEXT NOT NULL,
        unit_price REAL NOT NULL,
        unit_cost REAL NOT NULL DEFAULT 0,
        warranty TEXT NOT NULL DEFAULT '',
        quantity INTEGER NOT NULL,
        line_total REAL NOT NULL,
        returned_quantity INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (sale_id) REFERENCES sales(id) ON DELETE CASCADE
      );
    ''');

    _ensureSaleItemsColumns(database);

    database.execute('''
      CREATE INDEX IF NOT EXISTS idx_products_name
      ON products(name);
    ''');

    database.execute('''
      CREATE INDEX IF NOT EXISTS idx_products_price_code
      ON products(price_code);
    ''');

    database.execute('''
      CREATE INDEX IF NOT EXISTS idx_sales_receipt_number
      ON sales(receipt_number);
    ''');

    database.execute('''
      CREATE INDEX IF NOT EXISTS idx_sale_items_sale_id
      ON sale_items(sale_id);
    ''');

    _db = database;
  }

  void _ensureProductsColumns(Database database) {
    final existingCols = database
        .select('PRAGMA table_info(products)')
        .map((row) => row['name'] as String)
        .toSet();

    if (!existingCols.contains('wholesale_price')) {
      database.execute(
        'ALTER TABLE products ADD COLUMN wholesale_price REAL NOT NULL DEFAULT 0;',
      );
    }
    if (!existingCols.contains('serial_number')) {
      database.execute(
        "ALTER TABLE products ADD COLUMN serial_number TEXT NOT NULL DEFAULT '';",
      );
    }
    if (!existingCols.contains('cost_price')) {
      database.execute(
        'ALTER TABLE products ADD COLUMN cost_price REAL NOT NULL DEFAULT 0;',
      );
    }
    if (!existingCols.contains('category')) {
      database.execute(
        "ALTER TABLE products ADD COLUMN category TEXT NOT NULL DEFAULT '';",
      );
    }
    if (!existingCols.contains('warranty')) {
      database.execute(
        "ALTER TABLE products ADD COLUMN warranty TEXT NOT NULL DEFAULT '';",
      );
    }
  }

  void _ensureKhataEntriesColumns(Database database) {
    final existingCols = database
        .select('PRAGMA table_info(khata_entries)')
        .map((row) => row['name'] as String)
        .toSet();
    const migrations = <String, String>{
      'is_voided': 'INTEGER NOT NULL DEFAULT 0',
      'void_reason': "TEXT NOT NULL DEFAULT ''",
      'voided_at': 'TEXT',
    };
    for (final entry in migrations.entries) {
      if (!existingCols.contains(entry.key)) {
        database.execute(
          'ALTER TABLE khata_entries ADD COLUMN ${entry.key} ${entry.value};',
        );
      }
    }
  }

  void _ensureSaleItemsColumns(Database database) {
    final existingCols = database
        .select('PRAGMA table_info(sale_items)')
        .map((row) => row['name'] as String)
        .toSet();
    if (!existingCols.contains('returned_quantity')) {
      database.execute(
        'ALTER TABLE sale_items ADD COLUMN returned_quantity INTEGER NOT NULL DEFAULT 0;',
      );
    }
    if (!existingCols.contains('unit_cost')) {
      database.execute(
        'ALTER TABLE sale_items ADD COLUMN unit_cost REAL NOT NULL DEFAULT 0;',
      );
    }
    if (!existingCols.contains('warranty')) {
      database.execute(
        "ALTER TABLE sale_items ADD COLUMN warranty TEXT NOT NULL DEFAULT '';",
      );
    }
  }

  void _ensureSalesColumns(Database database) {
    final existingCols = database
        .select('PRAGMA table_info(sales)')
        .map((row) => row['name'] as String)
        .toSet();

    const migrations = <String, String>{
      'receipt_number': "TEXT NOT NULL DEFAULT ''",
      'customer_id': 'INTEGER',
      'customer_name': "TEXT NOT NULL DEFAULT 'Walk-in Customer'",
      'customer_phone': "TEXT NOT NULL DEFAULT ''",
      'subtotal': 'REAL NOT NULL DEFAULT 0',
      'discount': 'REAL NOT NULL DEFAULT 0',
      'cash_received': 'REAL',
      'change_amount': 'REAL NOT NULL DEFAULT 0',
      'payment_method': "TEXT NOT NULL DEFAULT 'cash'",
      'khata_account_id': 'INTEGER',
      'notes': "TEXT NOT NULL DEFAULT ''",
    };

    for (final entry in migrations.entries) {
      if (!existingCols.contains(entry.key)) {
        database.execute(
          'ALTER TABLE sales ADD COLUMN ${entry.key} ${entry.value};',
        );
      }
    }
  }

  Future<void> changeDataDirectory(
    String newDirectoryPath, {
    bool copyExistingData = true,
  }) async {
    final normalizedNew = p.normalize(newDirectoryPath.trim());
    final normalizedOld = p.normalize(_dataDirectoryPath);
    if (normalizedNew == normalizedOld) {
      return;
    }

    final oldDbPath = databaseFilePath;
    final oldImagesDir = Directory(imagesDirectoryPath);

    // Close existing SQLite handle before copying or switching so Windows
    // releases any file locks cleanly.
    _db?.close();
    _db = null;

    await _ensureDirectoriesExist(normalizedNew);

    final newDbPath = p.join(normalizedNew, databaseFileName);
    if (copyExistingData) {
      final oldDbFile = File(oldDbPath);
      if (await oldDbFile.exists() && !await File(newDbPath).exists()) {
        await oldDbFile.copy(newDbPath);
      }

      if (await oldImagesDir.exists()) {
        final newImagesDir = Directory(p.join(normalizedNew, imagesFolderName));
        await for (final entity in oldImagesDir.list()) {
          if (entity is File) {
            final destFile = File(
              p.join(newImagesDir.path, p.basename(entity.path)),
            );
            if (!await destFile.exists()) {
              await entity.copy(destFile.path);
            }
          }
        }
      }
    }

    if (overrideDataDirectoryPath == null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKeyDataDir, normalizedNew);
    }

    _dataDirectoryPath = normalizedNew;
    _openAndMigrate(databaseFilePath);
  }

  Future<String> backupDataToDirectory(String targetParentDir) async {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final folderName =
        'RahimElectronics_Backup_${now.year}-${two(now.month)}-${two(now.day)}_${two(now.hour)}-${two(now.minute)}';
    final backupDirPath = p.join(targetParentDir.trim(), folderName);

    _db?.close();
    _db = null;
    try {
      await _ensureDirectoriesExist(backupDirPath);
      final srcDb = File(databaseFilePath);
      if (await srcDb.exists()) {
        await srcDb.copy(p.join(backupDirPath, databaseFileName));
      }
      final srcImages = Directory(imagesDirectoryPath);
      if (await srcImages.exists()) {
        final dstImages = Directory(p.join(backupDirPath, imagesFolderName));
        await for (final entity in srcImages.list()) {
          if (entity is File) {
            await entity.copy(p.join(dstImages.path, p.basename(entity.path)));
          }
        }
      }
      return backupDirPath;
    } finally {
      _openAndMigrate(databaseFilePath);
    }
  }

  Future<void> restoreDataFromDirectory(String sourceDir) async {
    final cleanSrc = sourceDir.trim();
    var srcDb = File(p.join(cleanSrc, databaseFileName));
    if (!await srcDb.exists()) {
      final legacyDb = File(p.join(cleanSrc, 'raheem_electronics.db'));
      if (await legacyDb.exists()) {
        srcDb = legacyDb;
      } else {
        throw StateError(
          'No database file (rahim_electronics.db) found in the selected backup folder.',
        );
      }
    }

    _db?.close();
    _db = null;
    try {
      await _ensureDirectoriesExist(_dataDirectoryPath);
      await srcDb.copy(databaseFilePath);

      final srcImages = Directory(p.join(cleanSrc, imagesFolderName));
      if (await srcImages.exists()) {
        final dstImages = Directory(imagesDirectoryPath);
        await for (final entity in srcImages.list()) {
          if (entity is File) {
            await entity.copy(p.join(dstImages.path, p.basename(entity.path)));
          }
        }
      }
    } finally {
      _openAndMigrate(databaseFilePath);
    }
  }

  Future<void> dispose() async {
    _db?.close();
    _db = null;
  }
}
