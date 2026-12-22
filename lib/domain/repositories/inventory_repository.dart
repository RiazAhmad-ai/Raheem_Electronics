import '../models/audit_log_entry.dart';
import '../models/cart_item.dart';
import '../models/customer.dart';
import '../models/khata_account.dart';
import '../models/khata_entry.dart';
import '../models/product.dart';
import '../models/sale_receipt.dart';
import '../models/shop_expense.dart';
import '../models/stock_purchase.dart';

/// Abstract storage contract so the UI and business logic remain decoupled
/// from SQLite and can be moved to another database engine in the future.
abstract class InventoryRepository {
  String get dataDirectoryPath;
  String get databaseFilePath;

  Future<void> initialize();
  Future<void> dispose();

  Future<List<Product>> getAllProducts({String? query});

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
  });

  Future<Product> updateProduct(
    Product product, {
    String? newSourceImagePath,
    bool removeImage = false,
  });

  Future<void> deleteProduct(int id);

  Future<void> adjustQuantity(int id, int delta);

  Future<void> setQuantity(int id, int newQuantity);

  Future<List<Customer>> getAllCustomers({String? query});

  Future<Customer> addCustomer({
    required String name,
    String phone = '',
    String address = '',
  });

  Future<Customer> updateCustomer(Customer customer);

  Future<void> deleteCustomer(int id);

  Future<SaleReceipt> completeSale({
    required List<CartItem> items,
    Customer? customer,
    KhataAccount? khataAccount,
    String customerName = 'Walk-in Customer',
    String customerPhone = '',
    double discount = 0,
    double? cashReceived,
    String notes = '',
  });

  Future<List<SaleReceipt>> getAllReceipts({String? query});

  Future<double> returnSaleItems({
    required SaleReceipt receipt,
    required Map<int, int> returnQtyBySaleItemId,
    String notes = '',
  });

  Future<void> recordQuickReturn({
    required Product product,
    required int quantity,
    required double refundAmount,
    KhataAccount? khataAccount,
    String notes = '',
  });

  Future<void> recordQuickReturns({
    required List<({Product product, int quantity})> items,
    required double refundAmount,
    KhataAccount? khataAccount,
    String notes = '',
  });

  Future<List<KhataAccount>> getAllKhataAccounts({String? query});

  Future<KhataAccount> addKhataAccount({
    required String ownerName,
    String shopName = '',
    String phone = '',
    String address = '',
    String notes = '',
    double openingBalance = 0,
  });

  Future<KhataAccount> updateKhataAccount(KhataAccount account);

  Future<void> deleteKhataAccount(int id);

  Future<List<KhataEntry>> getKhataEntries(int accountId);

  Future<KhataEntry> addKhataEntry({
    required int accountId,
    required KhataEntryType type,
    required double amount,
    String description = '',
  });

  Future<void> deleteKhataEntry(int entryId);

  Future<void> voidKhataEntry(int entryId, String reason);

  Future<List<AuditLogEntry>> getAuditLogs({String? category});

  Future<void> logAuditEvent({
    required String category,
    required String action,
    required String summary,
    String details = '',
    double? amount,
  });

  Future<List<DayClosingRecord>> getDayClosings();

  Future<DayClosingRecord> recordDayClosing({
    required String closingDate,
    required double expectedCash,
    required double actualCash,
    required double khataSales,
    required int totalBills,
    String notes = '',
  });

  Future<List<ShopExpense>> getAllExpenses();

  Future<ShopExpense> addExpense({
    required String title,
    String category = 'General',
    required double amount,
    String notes = '',
  });

  Future<void> deleteExpense(int id);

  Future<List<StockPurchase>> getAllStockPurchases();

  Future<StockPurchase> recordStockPurchase({
    required Product product,
    required int quantity,
    required double unitCost,
    String supplierName = '',
    String notes = '',
  });

  Future<String> backupDataToDirectory(String targetParentDir);

  Future<void> restoreDataFromDirectory(String sourceDir);

  String? resolveImageFilePath(String? relativePath);

  Future<void> changeDataDirectory(
    String newDirectoryPath, {
    bool copyExistingData = true,
  });

  Future<void> resetAllData();
}
