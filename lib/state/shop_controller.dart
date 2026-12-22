import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_info.dart';
import '../domain/models/audit_log_entry.dart';
import '../domain/models/bill_settings.dart';
import '../domain/models/cart_item.dart';
import '../domain/models/customer.dart';
import '../domain/models/customer_cart.dart';
import '../domain/models/khata_account.dart';
import '../domain/models/khata_entry.dart';
import '../domain/models/product.dart';
import '../domain/models/sale_receipt.dart';
import '../domain/models/security_settings.dart';
import '../domain/models/shop_expense.dart';
import '../domain/models/stock_purchase.dart';
import '../domain/repositories/inventory_repository.dart';
import '../services/update_service.dart';

enum AppTab { home, cart, inventory, khata, receipts, analytics, settings }

enum HomeStockFilter { all, inStock, lowOrOut }

enum InventoryStockFilter { all, lowStock, outOfStock }

enum ProductSortOption {
  newest('Newest'),
  nameAsc('Name (A–Z)'),
  priceLowHigh('Price: Low → High'),
  priceHighLow('Price: High → Low'),
  lowStockFirst('Low Stock First');

  const ProductSortOption(this.label);
  final String label;
}

enum GridCardSize {
  extraSmall('XS', 162, 294),
  small('S', 195, 352),
  medium('M', 248, 392),
  large('L', 305, 438);

  const GridCardSize(this.label, this.maxCrossAxisExtent, this.mainAxisExtent);
  final String label;
  final double maxCrossAxisExtent;
  final double mainAxisExtent;
}

class ShopController extends ChangeNotifier {
  ShopController(this._repository);

  final InventoryRepository _repository;

  AppTab _selectedTab = AppTab.home;
  bool _isGridView = true;
  bool _isInventoryGridView = false;
  GridCardSize _gridCardSize = GridCardSize.extraSmall;
  HomeStockFilter _homeStockFilter = HomeStockFilter.all;
  InventoryStockFilter _inventoryStockFilter = InventoryStockFilter.all;
  ProductSortOption _homeSort = ProductSortOption.newest;
  ProductSortOption _inventorySort = ProductSortOption.newest;
  bool _isLoading = false;
  String? _errorMessage;

  String _homeSearchQuery = '';
  String _inventorySearchQuery = '';
  String _homeCategoryFilter = '';
  String _inventoryCategoryFilter = '';
  String _receiptsSearchQuery = '';
  String _customersSearchQuery = '';
  String _khataSearchQuery = '';

  List<Product> _allProducts = [];
  List<String> _cachedCategories = const [];
  List<Product> _cachedHomeProducts = const [];
  List<Product> _cachedInventoryProducts = const [];
  int _cachedTotalStockUnits = 0;
  int _cachedInStockCount = 0;
  int _cachedLowStockCount = 0;
  int _cachedOutOfStockCount = 0;
  List<Customer> _customers = [];
  List<SaleReceipt> _receipts = [];
  List<KhataAccount> _khataAccounts = [];
  int? _selectedKhataAccountId;
  List<KhataEntry> _selectedKhataEntries = [];
  List<AuditLogEntry> _auditLogs = [];
  List<DayClosingRecord> _dayClosings = [];
  List<ShopExpense> _expenses = [];
  List<StockPurchase> _stockPurchases = [];
  BillSettings _billSettings = const BillSettings();
  SecuritySettings _securitySettings = const SecuritySettings();
  String _updateFeedUrl = kDefaultUpdateFeedUrl;
  bool _autoCheckUpdates = true;
  AppUpdateInfo? _availableUpdate;

  int _nextSessionCounter = 1;
  int _activeCartIndex = -1;
  final List<CustomerCart> _customerCarts = [];
  bool _cartPersistenceReady = false;
  String _lastSavedCartsJson = '';

  AppTab get selectedTab => _selectedTab;
  bool get isGridView => _isGridView;
  bool get isInventoryGridView => _isInventoryGridView;
  GridCardSize get gridCardSize => _gridCardSize;
  HomeStockFilter get homeStockFilter => _homeStockFilter;
  InventoryStockFilter get inventoryStockFilter => _inventoryStockFilter;
  ProductSortOption get homeSort => _homeSort;
  ProductSortOption get inventorySort => _inventorySort;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  String get homeSearchQuery => _homeSearchQuery;
  String get inventorySearchQuery => _inventorySearchQuery;
  String get homeCategoryFilter => _homeCategoryFilter;
  String get inventoryCategoryFilter => _inventoryCategoryFilter;
  List<String> get availableCategories => _cachedCategories;
  String get receiptsSearchQuery => _receiptsSearchQuery;
  String get customersSearchQuery => _customersSearchQuery;
  String get khataSearchQuery => _khataSearchQuery;

  String get dataDirectoryPath => _repository.dataDirectoryPath;
  String get databaseFilePath => _repository.databaseFilePath;

  List<Product> get allProducts => List.unmodifiable(_allProducts);
  List<Customer> get allCustomers => List.unmodifiable(_customers);
  List<SaleReceipt> get allReceipts => List.unmodifiable(_receipts);
  List<KhataAccount> get allKhataAccounts => List.unmodifiable(_khataAccounts);
  List<KhataEntry> get selectedKhataEntries =>
      List.unmodifiable(_selectedKhataEntries);
  List<AuditLogEntry> get auditLogs => List.unmodifiable(_auditLogs);
  List<DayClosingRecord> get dayClosings => List.unmodifiable(_dayClosings);
  List<ShopExpense> get allExpenses => List.unmodifiable(_expenses);
  List<StockPurchase> get allStockPurchases =>
      List.unmodifiable(_stockPurchases);
  BillSettings get billSettings => _billSettings;
  SecuritySettings get securitySettings => _securitySettings;
  String get updateFeedUrl => _updateFeedUrl;
  bool get autoCheckUpdates => _autoCheckUpdates;
  AppUpdateInfo? get availableUpdate => _availableUpdate;

  List<SaleReceipt> khataReceiptsForAccount(int accountId) {
    return _receipts
        .where((r) => r.khataAccountId == accountId)
        .toList(growable: false);
  }

  KhataAccount? get selectedKhataAccount {
    final id = _selectedKhataAccountId;
    if (id == null) return _khataAccounts.isEmpty ? null : _khataAccounts.first;
    for (final acc in _khataAccounts) {
      if (acc.id == id) return acc;
    }
    return _khataAccounts.isEmpty ? null : _khataAccounts.first;
  }

  double get totalKhataReceivable => _khataAccounts.fold(
        0.0,
        (sum, acc) => sum + (acc.balance > 0 ? acc.balance : 0.0),
      );

  List<KhataAccount> get filteredKhataAccounts {
    final q = _khataSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return List.unmodifiable(_khataAccounts);
    return _khataAccounts.where((a) {
      return a.ownerName.toLowerCase().contains(q) ||
          a.shopName.toLowerCase().contains(q) ||
          a.phone.toLowerCase().contains(q) ||
          a.address.toLowerCase().contains(q);
    }).toList();
  }

  int get totalStockUnits => _cachedTotalStockUnits;

  int get inStockCount => _cachedInStockCount;

  int get lowStockCount => _cachedLowStockCount;

  int get outOfStockCount => _cachedOutOfStockCount;

  double get totalSalesRevenue =>
      _receipts.fold(0.0, (sum, r) => sum + r.totalAmount);

  List<Product> get homeProducts => _cachedHomeProducts;

  List<Product> get inventoryProducts => _cachedInventoryProducts;

  void _recomputeProductStats() {
    int units = 0;
    int inStock = 0;
    int lowStock = 0;
    int outOfStock = 0;
    final categories = <String>{};
    for (final p in _allProducts) {
      units += p.quantity;
      if (p.category.trim().isNotEmpty) {
        categories.add(p.category.trim());
      }
      if (p.quantity > 0) {
        inStock++;
        if (p.quantity <= 3) lowStock++;
      } else {
        outOfStock++;
      }
    }
    _cachedCategories = categories.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    if (_homeCategoryFilter.isNotEmpty &&
        !_cachedCategories.contains(_homeCategoryFilter)) {
      _homeCategoryFilter = '';
    }
    if (_inventoryCategoryFilter.isNotEmpty &&
        !_cachedCategories.contains(_inventoryCategoryFilter)) {
      _inventoryCategoryFilter = '';
    }
    _cachedTotalStockUnits = units;
    _cachedInStockCount = inStock;
    _cachedLowStockCount = lowStock;
    _cachedOutOfStockCount = outOfStock;
  }

  List<Product> _sortProducts(List<Product> list, ProductSortOption option) {
    final sorted = List<Product>.from(list);
    switch (option) {
      case ProductSortOption.newest:
        return sorted;
      case ProductSortOption.nameAsc:
        sorted.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
        return sorted;
      case ProductSortOption.priceLowHigh:
        sorted.sort((a, b) => a.sellingPrice.compareTo(b.sellingPrice));
        return sorted;
      case ProductSortOption.priceHighLow:
        sorted.sort((a, b) => b.sellingPrice.compareTo(a.sellingPrice));
        return sorted;
      case ProductSortOption.lowStockFirst:
        sorted.sort((a, b) => a.quantity.compareTo(b.quantity));
        return sorted;
    }
  }

  void _recomputeHomeProducts() {
    var searched = _filterProducts(_homeSearchQuery);
    if (_homeCategoryFilter.isNotEmpty) {
      searched = searched
          .where((p) => p.category.trim() == _homeCategoryFilter)
          .toList();
    }
    final filtered = switch (_homeStockFilter) {
      HomeStockFilter.all => searched,
      HomeStockFilter.inStock => searched.where((p) => p.quantity > 0).toList(),
      HomeStockFilter.lowOrOut =>
        searched.where((p) => p.quantity <= 3).toList(),
    };
    _cachedHomeProducts = _sortProducts(filtered, _homeSort);
  }

  void _recomputeInventoryProducts() {
    var searched = _filterProducts(_inventorySearchQuery);
    if (_inventoryCategoryFilter.isNotEmpty) {
      searched = searched
          .where((p) => p.category.trim() == _inventoryCategoryFilter)
          .toList();
    }
    final filtered = switch (_inventoryStockFilter) {
      InventoryStockFilter.all => searched,
      InventoryStockFilter.lowStock =>
        searched.where((p) => p.quantity > 0 && p.quantity <= 3).toList(),
      InventoryStockFilter.outOfStock =>
        searched.where((p) => p.quantity <= 0).toList(),
    };
    _cachedInventoryProducts = _sortProducts(filtered, _inventorySort);
  }

  List<SaleReceipt> get filteredReceipts {
    final q = _receiptsSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return List.unmodifiable(_receipts);
    return _receipts.where((r) {
      return r.receiptNumber.toLowerCase().contains(q) ||
          r.customerName.toLowerCase().contains(q) ||
          r.customerPhone.toLowerCase().contains(q);
    }).toList();
  }

  List<Customer> get filteredCustomers {
    final q = _customersSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return List.unmodifiable(_customers);
    return _customers.where((c) {
      return c.name.toLowerCase().contains(q) ||
          c.phone.toLowerCase().contains(q) ||
          c.address.toLowerCase().contains(q);
    }).toList();
  }

  List<CustomerCart> get customerCarts => List.unmodifiable(_customerCarts);
  int get activeCartIndex => _activeCartIndex;
  CustomerCart? get activeCart =>
      (_activeCartIndex >= 0 && _activeCartIndex < _customerCarts.length)
          ? _customerCarts[_activeCartIndex]
          : null;

  List<CartItem> get cartItems =>
      List.unmodifiable(activeCart?.items ?? const []);
  int get cartTotalUnits => activeCart?.totalUnits ?? 0;
  double get cartSubtotal => activeCart?.subtotal ?? 0.0;
  double get cartTotalAmount => activeCart?.grandTotal ?? 0.0;

  Future<void> initialize() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.initialize();
      _billSettings = await BillSettings.load();
      _securitySettings = await SecuritySettings.load();
      await _loadUpdatePreferences();
      await Future.wait([
        reloadProducts(notify: false),
        reloadCustomers(notify: false),
        reloadReceipts(notify: false),
        reloadKhataAccounts(notify: false),
        reloadAuditLogs(notify: false),
        reloadDayClosings(notify: false),
        reloadExpenses(notify: false),
        reloadStockPurchases(notify: false),
      ]);
      await _restorePendingCarts();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadUpdatePreferences() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('app_update_feed_url')?.trim() ?? '';
      if (saved.isEmpty || saved.contains('api.github.com/')) {
        _updateFeedUrl = kDefaultUpdateFeedUrl;
        if (saved.contains('api.github.com/')) {
          await prefs.setString('app_update_feed_url', kDefaultUpdateFeedUrl);
        }
      } else {
        _updateFeedUrl = saved;
      }
      _autoCheckUpdates = prefs.getBool('app_auto_check_updates') ?? true;
    } catch (_) {}
  }

  Future<void> saveUpdatePreferences({
    required String feedUrl,
    required bool autoCheck,
  }) async {
    _updateFeedUrl = feedUrl.trim();
    _autoCheckUpdates = autoCheck;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('app_update_feed_url', _updateFeedUrl);
      await prefs.setBool('app_auto_check_updates', _autoCheckUpdates);
    } catch (_) {}
    notifyListeners();
  }

  Future<AppUpdateInfo?> checkForUpdates({bool silent = true}) async {
    if (_updateFeedUrl.trim().isEmpty) {
      if (!silent) {
        throw StateError('Please save an Update Feed URL first.');
      }
      return null;
    }
    try {
      final info = await UpdateService.checkForUpdate(_updateFeedUrl);
      _availableUpdate = info.isNewer ? info : null;
      notifyListeners();
      return info;
    } catch (_) {
      if (!silent) rethrow;
      return null;
    }
  }

  Future<void> updateBillSettings(BillSettings settings) async {
    _billSettings = settings;
    await settings.save();
    notifyListeners();
  }

  Future<void> updateSecuritySettings(SecuritySettings settings) async {
    final pinChanged = settings.masterPin != _securitySettings.masterPin;
    final dualChanged =
        settings.dualPinEnabled != _securitySettings.dualPinEnabled ||
        settings.partnerPin != _securitySettings.partnerPin;
    _securitySettings = settings;
    await settings.save();
    if (pinChanged || dualChanged) {
      await _repository.logAuditEvent(
        category: 'security',
        action: 'SECURITY_UPDATED',
        summary:
            'Security settings updated (${pinChanged ? 'Master PIN changed' : 'PIN lock / Dual PIN updated'})',
      );
      await reloadAuditLogs(notify: false);
    }
    notifyListeners();
  }

  Future<void> refreshAll() async {
    await Future.wait([
      reloadProducts(notify: false),
      reloadCustomers(notify: false),
      reloadReceipts(notify: false),
      reloadKhataAccounts(notify: false),
      reloadAuditLogs(notify: false),
      reloadDayClosings(notify: false),
      reloadExpenses(notify: false),
      reloadStockPurchases(notify: false),
    ]);
    notifyListeners();
  }

  Future<void> reloadStockPurchases({bool notify = true}) async {
    _stockPurchases = await _repository.getAllStockPurchases();
    if (notify) notifyListeners();
  }

  Future<StockPurchase> recordStockPurchase({
    required Product product,
    required int quantity,
    required double unitCost,
    String supplierName = '',
    String notes = '',
  }) async {
    final created = await _repository.recordStockPurchase(
      product: product,
      quantity: quantity,
      unitCost: unitCost,
      supplierName: supplierName,
      notes: notes,
    );
    await Future.wait([
      reloadProducts(notify: false),
      reloadStockPurchases(notify: false),
      reloadAuditLogs(notify: false),
    ]);
    notifyListeners();
    return created;
  }

  Future<String> backupDataToDirectory(String targetParentDir) {
    return _repository.backupDataToDirectory(targetParentDir);
  }

  Future<void> restoreDataFromDirectory(String sourceDir) async {
    await _repository.restoreDataFromDirectory(sourceDir);
    _customerCarts.clear();
    _activeCartIndex = -1;
    _savePendingCarts();
    await refreshAll();
  }

  Future<void> reloadExpenses({bool notify = true}) async {
    _expenses = await _repository.getAllExpenses();
    if (notify) notifyListeners();
  }

  Future<void> addExpense({
    required String title,
    String category = 'General',
    required double amount,
    String notes = '',
  }) async {
    await _repository.addExpense(
      title: title,
      category: category,
      amount: amount,
      notes: notes,
    );
    await Future.wait([
      reloadExpenses(notify: false),
      reloadAuditLogs(notify: false),
    ]);
    notifyListeners();
  }

  Future<void> deleteExpense(int id) async {
    await _repository.deleteExpense(id);
    await Future.wait([
      reloadExpenses(notify: false),
      reloadAuditLogs(notify: false),
    ]);
    notifyListeners();
  }

  Future<void> reloadAuditLogs({bool notify = true}) async {
    _auditLogs = await _repository.getAuditLogs();
    if (notify) notifyListeners();
  }

  Future<void> reloadDayClosings({bool notify = true}) async {
    _dayClosings = await _repository.getDayClosings();
    if (notify) notifyListeners();
  }

  Future<void> reloadProducts({bool notify = true}) async {
    _allProducts = await _repository.getAllProducts();
    _recomputeProductStats();
    _recomputeHomeProducts();
    _recomputeInventoryProducts();
    _syncAllCartsWithInventory();
    await reloadAuditLogs(notify: false);
    if (notify) notifyListeners();
  }

  Future<void> reloadCustomers({bool notify = true}) async {
    _customers = await _repository.getAllCustomers();
    if (notify) notifyListeners();
  }

  Future<void> reloadReceipts({bool notify = true}) async {
    _receipts = await _repository.getAllReceipts();
    if (notify) notifyListeners();
  }

  Future<void> reloadKhataAccounts({bool notify = true}) async {
    _khataAccounts = await _repository.getAllKhataAccounts();
    final selected = selectedKhataAccount;
    if (selected != null && selected.id != null) {
      _selectedKhataAccountId = selected.id;
      _selectedKhataEntries = await _repository.getKhataEntries(selected.id!);
    } else {
      _selectedKhataAccountId = null;
      _selectedKhataEntries = [];
    }
    if (notify) notifyListeners();
  }

  Future<void> selectKhataAccount(int? accountId) async {
    _selectedKhataAccountId = accountId;
    if (accountId == null) {
      _selectedKhataEntries = [];
    } else {
      _selectedKhataEntries = await _repository.getKhataEntries(accountId);
    }
    notifyListeners();
  }

  void setKhataSearchQuery(String query) {
    if (_khataSearchQuery == query) return;
    _khataSearchQuery = query;
    notifyListeners();
  }

  void setTab(AppTab tab) {
    if (_selectedTab == tab) return;
    _selectedTab = tab;
    notifyListeners();
  }

  void setGridView(bool grid) {
    if (_isGridView == grid) return;
    _isGridView = grid;
    notifyListeners();
  }

  void setInventoryGridView(bool grid) {
    if (_isInventoryGridView == grid) return;
    _isInventoryGridView = grid;
    notifyListeners();
  }

  void setGridCardSize(GridCardSize size) {
    if (_gridCardSize == size) return;
    _gridCardSize = size;
    notifyListeners();
  }

  void setInventoryStockFilter(InventoryStockFilter filter) {
    if (_inventoryStockFilter == filter) return;
    _inventoryStockFilter = filter;
    _recomputeInventoryProducts();
    notifyListeners();
  }

  void setHomeStockFilter(HomeStockFilter filter) {
    if (_homeStockFilter == filter) return;
    _homeStockFilter = filter;
    _recomputeHomeProducts();
    notifyListeners();
  }

  void setHomeSort(ProductSortOption sort) {
    if (_homeSort == sort) return;
    _homeSort = sort;
    _recomputeHomeProducts();
    notifyListeners();
  }

  void setInventorySort(ProductSortOption sort) {
    if (_inventorySort == sort) return;
    _inventorySort = sort;
    _recomputeInventoryProducts();
    notifyListeners();
  }

  void setHomeCategoryFilter(String category) {
    if (_homeCategoryFilter == category) return;
    _homeCategoryFilter = category;
    _recomputeHomeProducts();
    notifyListeners();
  }

  void setInventoryCategoryFilter(String category) {
    if (_inventoryCategoryFilter == category) return;
    _inventoryCategoryFilter = category;
    _recomputeInventoryProducts();
    notifyListeners();
  }

  void setHomeSearchQuery(String query) {
    if (_homeSearchQuery == query) return;
    _homeSearchQuery = query;
    _recomputeHomeProducts();
    notifyListeners();
  }

  void setInventorySearchQuery(String query) {
    if (_inventorySearchQuery == query) return;
    _inventorySearchQuery = query;
    _recomputeInventoryProducts();
    notifyListeners();
  }

  void setReceiptsSearchQuery(String query) {
    if (_receiptsSearchQuery == query) return;
    _receiptsSearchQuery = query;
    notifyListeners();
  }

  void setCustomersSearchQuery(String query) {
    if (_customersSearchQuery == query) return;
    _customersSearchQuery = query;
    notifyListeners();
  }

  String? resolveImageFilePath(String? relativePath) {
    return _repository.resolveImageFilePath(relativePath);
  }

  // --- Multi-Customer Cart Management ---

  void createNewCustomerCart({
    Customer? customer,
    String? label,
    String phone = '',
    String address = '',
    bool isWholesale = false,
  }) {
    final sessionNum = _nextSessionCounter++;
    final newCart = CustomerCart(
      sessionId: 'cust_$sessionNum',
      label: label?.trim().isNotEmpty == true
          ? label!.trim()
          : 'Customer $sessionNum',
      phone: phone.trim(),
      address: address.trim(),
      customer: customer,
      isWholesale: isWholesale,
    );
    _customerCarts.add(newCart);
    _activeCartIndex = _customerCarts.length - 1;
    notifyListeners();
  }

  Future<void> createCustomerSessionFromCard({
    required String name,
    String phone = '',
    String address = '',
    bool isWholesale = false,
  }) async {
    final trimmedName = name.trim();
    final trimmedPhone = phone.trim();
    final trimmedAddress = address.trim();
    final isWalkIn = trimmedName.isEmpty ||
        trimmedName.toLowerCase() == 'walk-in' ||
        trimmedName.toLowerCase() == 'walk-in customer' ||
        trimmedName.toLowerCase() == 'retail customer' ||
        trimmedName.toLowerCase() == 'wholesale customer';

    if (isWalkIn) {
      final fallbackLabel = trimmedName.isEmpty
          ? (isWholesale ? 'Wholesale Customer' : 'Retail Customer')
          : trimmedName;
      createNewCustomerCart(label: fallbackLabel, isWholesale: isWholesale);
      return;
    }

    final savedCustomer = await addCustomer(
      name: trimmedName,
      phone: trimmedPhone,
      address: trimmedAddress,
    );
    createNewCustomerCart(
      customer: savedCustomer,
      label: savedCustomer.name,
      phone: savedCustomer.phone,
      address: savedCustomer.address,
      isWholesale: isWholesale,
    );
  }

  void setActiveCartWholesaleMode(bool isWholesale) {
    final current = activeCart;
    if (current == null || current.isWholesale == isWholesale) return;
    final updatedItems = current.items
        .map((item) => item.copyWith(useWholesalePrice: isWholesale))
        .toList();
    _customerCarts[_activeCartIndex] = current.copyWith(
      isWholesale: isWholesale,
      items: updatedItems,
    );
    notifyListeners();
  }

  void switchCustomerCart(int index) {
    if (index < 0 || index >= _customerCarts.length) return;
    if (_activeCartIndex == index) return;
    _activeCartIndex = index;
    notifyListeners();
  }

  void closeCustomerCart(int index) {
    if (index < 0 || index >= _customerCarts.length) return;

    _customerCarts.removeAt(index);
    if (_customerCarts.isEmpty) {
      _activeCartIndex = -1;
    } else if (_activeCartIndex >= _customerCarts.length) {
      _activeCartIndex = _customerCarts.length - 1;
    } else if (_activeCartIndex > index) {
      _activeCartIndex--;
    }
    notifyListeners();
  }

  void assignCustomerToActiveCart(Customer? customer, {String? customLabel}) {
    final current = activeCart;
    if (current == null) return;
    if (customer == null) {
      _customerCarts[_activeCartIndex] = current.copyWith(
        clearCustomer: true,
        clearKhataAccount: true,
        isKhataSale: false,
        label: customLabel?.trim().isNotEmpty == true
            ? customLabel!.trim()
            : current.label,
      );
    } else {
      _customerCarts[_activeCartIndex] = current.copyWith(
        customer: customer,
        clearKhataAccount: true,
        isKhataSale: false,
        label: customer.name,
      );
    }
    notifyListeners();
  }

  void setActiveCartKhataMode(bool isKhata, {KhataAccount? account}) {
    final current = activeCart;
    if (current == null) return;
    if (!isKhata) {
      _customerCarts[_activeCartIndex] = current.copyWith(
        isKhataSale: false,
        clearKhataAccount: true,
      );
    } else {
      final chosen = account ?? current.khataAccount;
      final updatedItems = current.items
          .map((item) => item.copyWith(useWholesalePrice: true))
          .toList(growable: false);
      _customerCarts[_activeCartIndex] = current.copyWith(
        isKhataSale: true,
        isWholesale: true,
        khataAccount: chosen,
        clearCustomer: chosen != null,
        items: updatedItems,
        label: chosen?.displayTitle ?? current.label,
      );
    }
    notifyListeners();
  }

  void startSaleForKhata(KhataAccount account) {
    final existingIdx = _customerCarts.indexWhere(
      (c) => c.khataAccount?.id != null && c.khataAccount?.id == account.id,
    );
    final current = activeCart;
    if (existingIdx != -1) {
      _activeCartIndex = existingIdx;
    } else if (current != null &&
        current.items.isEmpty &&
        current.customer == null &&
        current.khataAccount == null) {
      _customerCarts[_activeCartIndex] = current.copyWith(
        khataAccount: account,
        isKhataSale: true,
        isWholesale: true,
        label: account.displayTitle,
      );
    } else {
      final sessionNum = _nextSessionCounter++;
      _customerCarts.add(
        CustomerCart(
          sessionId: 'cust_$sessionNum',
          label: account.displayTitle,
          khataAccount: account,
          isKhataSale: true,
          isWholesale: true,
        ),
      );
      _activeCartIndex = _customerCarts.length - 1;
    }
    _selectedTab = AppTab.home;
    notifyListeners();
  }

  void setActiveCartDiscount(double discount) {
    final current = activeCart;
    if (current == null) return;
    _customerCarts[_activeCartIndex] = current.copyWith(
      discount: discount < 0 ? 0 : discount,
    );
    notifyListeners();
  }

  void setActiveCartCashReceived(double? cash) {
    final current = activeCart;
    if (current == null) return;
    _customerCarts[_activeCartIndex] = current.copyWith(
      cashReceived: cash,
      clearCashReceived: cash == null,
    );
    notifyListeners();
  }

  void setActiveCartNotes(String notes) {
    final current = activeCart;
    if (current == null || current.notes == notes) return;
    _customerCarts[_activeCartIndex] = current.copyWith(notes: notes);
    notifyListeners();
  }

  void startSaleForCustomer(Customer customer) {
    final existingIdx = _customerCarts.indexWhere(
      (c) => c.customer?.id != null && c.customer?.id == customer.id,
    );
    final current = activeCart;
    if (existingIdx != -1) {
      _activeCartIndex = existingIdx;
    } else if (current != null &&
        current.items.isEmpty &&
        current.customer == null &&
        current.khataAccount == null) {
      _customerCarts[_activeCartIndex] = current.copyWith(
        customer: customer,
        label: customer.name,
        phone: customer.phone,
        address: customer.address,
      );
    } else {
      createNewCustomerCart(
        customer: customer,
        label: customer.name,
        phone: customer.phone,
        address: customer.address,
      );
    }
    _selectedTab = AppTab.home;
    notifyListeners();
  }

  int cartQuantityFor(int? productId) {
    final current = activeCart;
    if (productId == null || current == null) return 0;
    for (final item in current.items) {
      if (item.product.id == productId) return item.quantity;
    }
    return 0;
  }

  int reservedInOtherCarts(int productId) {
    int total = 0;
    for (int i = 0; i < _customerCarts.length; i++) {
      if (i == _activeCartIndex) continue;
      for (final item in _customerCarts[i].items) {
        if (item.product.id == productId) {
          total += item.quantity;
        }
      }
    }
    return total;
  }

  int availableForActiveCart(Product product) {
    final id = product.id;
    if (id == null) return product.quantity;
    final rem = product.quantity - reservedInOtherCarts(id);
    return rem < 0 ? 0 : rem;
  }

  bool addToCart(Product product) {
    final current = activeCart;
    final productId = product.id;
    if (current == null || productId == null || product.quantity <= 0) {
      return false;
    }

    final maxAllowed = availableForActiveCart(product);
    final items = List<CartItem>.from(current.items);
    final index = items.indexWhere((c) => c.product.id == productId);

    if (index == -1) {
      if (maxAllowed <= 0) return false;
      items.add(
        CartItem(
          product: product,
          quantity: 1,
          useWholesalePrice: current.isWholesale,
        ),
      );
      _customerCarts[_activeCartIndex] = current.copyWith(items: items);
      notifyListeners();
      return true;
    }

    final existing = items[index];
    if (existing.quantity >= maxAllowed) {
      return false;
    }

    items[index] = existing.copyWith(
      product: product,
      quantity: existing.quantity + 1,
      useWholesalePrice: current.isWholesale,
    );
    _customerCarts[_activeCartIndex] = current.copyWith(items: items);
    notifyListeners();
    return true;
  }

  Future<bool> addCustomItemToCart({
    required String name,
    required double unitPrice,
    int quantity = 1,
    String priceCode = '',
    double wholesalePrice = 0,
    double costPrice = 0,
    String category = '',
    String warranty = '',
    String serialNumber = '',
    String? sourceImagePath,
    bool saveToInventory = false,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty ||
        unitPrice.isNaN ||
        unitPrice.isInfinite ||
        unitPrice < 0 ||
        quantity <= 0) {
      return false;
    }

    var current = activeCart;
    if (current == null) {
      await createCustomerSessionFromCard(name: 'Walk-in Customer');
      current = activeCart;
      if (current == null) return false;
    }

    if (saveToInventory) {
      final created = await _repository.addProduct(
        name: cleanName,
        quantity: quantity,
        priceCode: priceCode.trim().toUpperCase(),
        sellingPrice: unitPrice,
        wholesalePrice: wholesalePrice < 0 ? 0 : wholesalePrice,
        costPrice: costPrice < 0 ? 0 : costPrice,
        category: category.trim(),
        warranty: warranty.trim(),
        serialNumber: serialNumber.trim(),
        sourceImagePath: sourceImagePath,
      );
      await reloadProducts(notify: false);
      current = activeCart;
      if (current == null) return false;
      final items = List<CartItem>.from(current.items)
        ..add(
          CartItem(
            product: created,
            quantity: quantity,
            useWholesalePrice: current.isWholesale,
          ),
        );
      _customerCarts[_activeCartIndex] = current.copyWith(items: items);
      notifyListeners();
      return true;
    }

    final now = DateTime.now();
    final customId = 'c_${now.microsecondsSinceEpoch}';
    final customProduct = Product(
      name: cleanName,
      quantity: quantity,
      priceCode: priceCode.trim().toUpperCase(),
      sellingPrice: unitPrice,
      wholesalePrice: wholesalePrice < 0 ? 0 : wholesalePrice,
      costPrice: costPrice < 0 ? 0 : costPrice,
      category: category.trim(),
      warranty: warranty.trim(),
      serialNumber: serialNumber.trim(),
      imageRelativePath: sourceImagePath,
      createdAt: now,
      updatedAt: now,
    );
    final items = List<CartItem>.from(current.items)
      ..add(
        CartItem(
          product: customProduct,
          quantity: quantity,
          useWholesalePrice: current.isWholesale,
          customId: customId,
        ),
      );
    _customerCarts[_activeCartIndex] = current.copyWith(items: items);
    notifyListeners();
    return true;
  }

  void updateCartQuantity(int productId, int newQuantity) {
    updateCartQuantityByKey('p_$productId', newQuantity);
  }

  void updateCartQuantityByKey(String itemKey, int newQuantity) {
    final current = activeCart;
    if (current == null) return;
    final items = List<CartItem>.from(current.items);
    final index = items.indexWhere((c) => c.itemKey == itemKey);
    if (index == -1) return;

    if (newQuantity <= 0) {
      items.removeAt(index);
      _customerCarts[_activeCartIndex] = current.copyWith(items: items);
      notifyListeners();
      return;
    }

    final existing = items[index];
    if (existing.isCustomItem) {
      items[index] = existing.copyWith(quantity: newQuantity);
    } else {
      final maxAllowed = availableForActiveCart(existing.product);
      final clamped = newQuantity > maxAllowed ? maxAllowed : newQuantity;
      if (clamped <= 0) {
        items.removeAt(index);
      } else {
        items[index] = existing.copyWith(quantity: clamped);
      }
    }
    _customerCarts[_activeCartIndex] = current.copyWith(items: items);
    notifyListeners();
  }

  void updateCartItemPrice(int productId, double? newPrice) {
    updateCartItemPriceByKey('p_$productId', newPrice);
  }

  void updateCartItemPriceByKey(String itemKey, double? newPrice) {
    final current = activeCart;
    if (current == null) return;
    if (newPrice != null &&
        (newPrice.isNaN || newPrice.isInfinite || newPrice < 0)) {
      return;
    }

    final items = List<CartItem>.from(current.items);
    final index = items.indexWhere((c) => c.itemKey == itemKey);
    if (index == -1) return;

    final existing = items[index];
    if (newPrice == null ||
        (newPrice - existing.defaultUnitPrice).abs() < 0.001) {
      if (!existing.hasCustomPrice) return;
      items[index] = existing.copyWith(clearCustomPrice: true);
    } else {
      if (existing.customPrice != null &&
          (existing.customPrice! - newPrice).abs() < 0.001) {
        return;
      }
      items[index] = existing.copyWith(customPrice: newPrice);
    }

    _customerCarts[_activeCartIndex] = current.copyWith(items: items);
    notifyListeners();
  }

  void removeFromCart(int productId) {
    removeCartItemByKey('p_$productId');
  }

  void removeCartItemByKey(String itemKey) {
    final current = activeCart;
    if (current == null) return;
    final items = List<CartItem>.from(current.items)
      ..removeWhere((c) => c.itemKey == itemKey);
    _customerCarts[_activeCartIndex] = current.copyWith(items: items);
    notifyListeners();
  }

  void clearCart() {
    final current = activeCart;
    if (current == null) return;
    if (current.items.isEmpty &&
        current.discount == 0 &&
        current.cashReceived == null) {
      return;
    }
    _customerCarts[_activeCartIndex] = current.copyWith(
      items: const [],
      discount: 0,
      clearCashReceived: true,
    );
    notifyListeners();
  }

  Future<SaleReceipt> completeSale() async {
    final cart = activeCart;
    if (cart == null || cart.items.isEmpty) {
      throw StateError('Cart is empty.');
    }
    if (cart.isKhataSale && cart.khataAccount == null) {
      throw StateError('Please select a Khata shopkeeper account.');
    }

    final receipt = await _repository.completeSale(
      items: cart.items,
      customer: cart.customer,
      khataAccount: cart.isKhataSale ? cart.khataAccount : null,
      customerName: cart.displayName,
      customerPhone: cart.displayPhone,
      discount: cart.effectiveDiscount,
      cashReceived: cart.cashReceived,
      notes: cart.notes,
    );

    closeCustomerCart(_activeCartIndex);

    await Future.wait([
      reloadProducts(notify: false),
      reloadReceipts(notify: false),
      reloadKhataAccounts(notify: false),
    ]);
    notifyListeners();
    return receipt;
  }

  Future<double> returnSaleItems({
    required SaleReceipt receipt,
    required Map<int, int> returnQtyBySaleItemId,
    String notes = '',
  }) async {
    final refundAmount = await _repository.returnSaleItems(
      receipt: receipt,
      returnQtyBySaleItemId: returnQtyBySaleItemId,
      notes: notes,
    );
    await Future.wait([
      reloadProducts(notify: false),
      reloadReceipts(notify: false),
      reloadKhataAccounts(notify: false),
    ]);
    notifyListeners();
    return refundAmount;
  }

  Future<void> recordQuickReturn({
    required Product product,
    required int quantity,
    required double refundAmount,
    KhataAccount? khataAccount,
    String notes = '',
  }) async {
    await recordQuickReturns(
      items: [(product: product, quantity: quantity)],
      refundAmount: refundAmount,
      khataAccount: khataAccount,
      notes: notes,
    );
  }

  Future<void> recordQuickReturns({
    required List<({Product product, int quantity})> items,
    required double refundAmount,
    KhataAccount? khataAccount,
    String notes = '',
  }) async {
    await _repository.recordQuickReturns(
      items: items,
      refundAmount: refundAmount,
      khataAccount: khataAccount,
      notes: notes,
    );
    await Future.wait([
      reloadProducts(notify: false),
      reloadKhataAccounts(notify: false),
    ]);
    notifyListeners();
  }

  // --- Khata Accounts & Entries ---

  Future<KhataAccount> addKhataAccount({
    required String ownerName,
    String shopName = '',
    String phone = '',
    String address = '',
    String notes = '',
    double openingBalance = 0,
  }) async {
    final created = await _repository.addKhataAccount(
      ownerName: ownerName,
      shopName: shopName,
      phone: phone,
      address: address,
      notes: notes,
      openingBalance: openingBalance,
    );
    _selectedKhataAccountId = created.id;
    await reloadKhataAccounts();
    return created;
  }

  Future<void> updateKhataAccount(KhataAccount account) async {
    final updated = await _repository.updateKhataAccount(account);
    for (int i = 0; i < _customerCarts.length; i++) {
      if (_customerCarts[i].khataAccount?.id == updated.id) {
        _customerCarts[i] = _customerCarts[i].copyWith(
          khataAccount: updated,
          label: updated.displayTitle,
        );
      }
    }
    await reloadKhataAccounts();
  }

  Future<void> deleteKhataAccount(int id) async {
    await _repository.deleteKhataAccount(id);
    if (_selectedKhataAccountId == id) {
      _selectedKhataAccountId = null;
    }
    for (int i = 0; i < _customerCarts.length; i++) {
      if (_customerCarts[i].khataAccount?.id == id) {
        _customerCarts[i] = _customerCarts[i].copyWith(
          clearKhataAccount: true,
          isKhataSale: false,
        );
      }
    }
    await reloadKhataAccounts();
  }

  Future<void> addKhataEntry({
    required int accountId,
    required KhataEntryType type,
    required double amount,
    String description = '',
  }) async {
    await _repository.addKhataEntry(
      accountId: accountId,
      type: type,
      amount: amount,
      description: description,
    );
    _selectedKhataAccountId = accountId;
    await reloadKhataAccounts();
  }

  Future<void> voidKhataEntry(int entryId, String reason) async {
    await _repository.voidKhataEntry(entryId, reason);
    await Future.wait([
      reloadKhataAccounts(notify: false),
      reloadAuditLogs(notify: false),
    ]);
    notifyListeners();
  }

  Future<DayClosingRecord> recordDayClosing({
    required double actualCash,
    String notes = '',
  }) async {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final closingDate =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    double expectedCash = 0;
    double khataSales = 0;
    int totalBills = 0;
    for (final r in _receipts) {
      if (!r.createdAt.isBefore(todayStart)) {
        totalBills++;
        if (r.isKhata) {
          khataSales += r.totalAmount;
        } else {
          expectedCash += r.totalAmount;
        }
      }
    }

    final record = await _repository.recordDayClosing(
      closingDate: closingDate,
      expectedCash: expectedCash,
      actualCash: actualCash,
      khataSales: khataSales,
      totalBills: totalBills,
      notes: notes,
    );
    await Future.wait([
      reloadDayClosings(notify: false),
      reloadAuditLogs(notify: false),
    ]);
    notifyListeners();
    return record;
  }

  Future<void> deleteKhataEntry(int entryId) async {
    await _repository.deleteKhataEntry(entryId);
    await reloadKhataAccounts();
  }

  // --- Customer CRUD ---

  Future<Customer> addCustomer({
    required String name,
    String phone = '',
    String address = '',
  }) async {
    final created = await _repository.addCustomer(
      name: name,
      phone: phone,
      address: address,
    );
    await reloadCustomers();
    return created;
  }

  Future<void> updateCustomer(Customer customer) async {
    final updated = await _repository.updateCustomer(customer);
    for (int i = 0; i < _customerCarts.length; i++) {
      if (_customerCarts[i].customer?.id == updated.id) {
        _customerCarts[i] = _customerCarts[i].copyWith(
          customer: updated,
          label: updated.name,
        );
      }
    }
    await reloadCustomers();
  }

  Future<void> deleteCustomer(int id) async {
    await _repository.deleteCustomer(id);
    for (int i = 0; i < _customerCarts.length; i++) {
      if (_customerCarts[i].customer?.id == id) {
        _customerCarts[i] = _customerCarts[i].copyWith(clearCustomer: true);
      }
    }
    await reloadCustomers();
  }

  // --- Product CRUD ---

  Future<void> addProduct({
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
    await _repository.addProduct(
      name: name,
      quantity: quantity,
      priceCode: priceCode,
      sellingPrice: sellingPrice,
      wholesalePrice: wholesalePrice,
      costPrice: costPrice,
      category: category,
      warranty: warranty,
      serialNumber: serialNumber,
      sourceImagePath: sourceImagePath,
    );
    await reloadProducts();
  }

  Future<void> updateProduct(
    Product product, {
    String? newSourceImagePath,
    bool removeImage = false,
  }) async {
    await _repository.updateProduct(
      product,
      newSourceImagePath: newSourceImagePath,
      removeImage: removeImage,
    );
    await reloadProducts();
  }

  Future<void> deleteProduct(int id) async {
    await _repository.deleteProduct(id);
    await reloadProducts();
  }

  Future<void> adjustStock(int id, int delta) async {
    await _repository.adjustQuantity(id, delta);
    await reloadProducts();
  }

  Future<void> setStockQuantity(int id, int newQuantity) async {
    await _repository.setQuantity(id, newQuantity);
    await reloadProducts();
  }

  Future<void> changeDataDirectory(
    String newDirectoryPath, {
    bool copyExistingData = true,
  }) async {
    await _repository.changeDataDirectory(
      newDirectoryPath,
      copyExistingData: copyExistingData,
    );
    _customerCarts.clear();
    _activeCartIndex = -1;
    await Future.wait([
      reloadProducts(notify: false),
      reloadCustomers(notify: false),
      reloadReceipts(notify: false),
      reloadKhataAccounts(notify: false),
    ]);
    notifyListeners();
  }

  Future<void> resetAllData() async {
    await _repository.resetAllData();
    _customerCarts.clear();
    _activeCartIndex = -1;
    _nextSessionCounter = 1;
    _selectedKhataAccountId = null;
    _selectedKhataEntries = [];
    _homeSearchQuery = '';
    _inventorySearchQuery = '';
    _homeCategoryFilter = '';
    _inventoryCategoryFilter = '';
    _receiptsSearchQuery = '';
    _customersSearchQuery = '';
    _khataSearchQuery = '';
    _inventoryStockFilter = InventoryStockFilter.all;
    _savePendingCarts();
    await refreshAll();
  }

  List<Product> _filterProducts(String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return List.unmodifiable(_allProducts);

    return _allProducts.where((p) {
      return p.name.toLowerCase().contains(q) ||
          p.priceCode.toLowerCase().contains(q) ||
          p.serialNumber.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
    }).toList();
  }

  void _syncAllCartsWithInventory() {
    final byId = <int, Product>{
      for (final p in _allProducts)
        if (p.id != null) p.id!: p,
    };

    final allocated = <int, int>{};
    for (int i = 0; i < _customerCarts.length; i++) {
      final updatedItems = <CartItem>[];
      for (final item in _customerCarts[i].items) {
        if (item.isCustomItem) {
          updatedItems.add(item);
          continue;
        }
        final id = item.product.id;
        if (id == null) continue;
        final latest = byId[id];
        if (latest == null || latest.quantity <= 0) continue;

        final alreadyUsed = allocated[id] ?? 0;
        final remaining = latest.quantity - alreadyUsed;
        if (remaining <= 0) continue;

        final clampedQty =
            item.quantity > remaining ? remaining : item.quantity;
        allocated[id] = alreadyUsed + clampedQty;
        updatedItems.add(
          CartItem(
            product: latest,
            quantity: clampedQty,
            useWholesalePrice: _customerCarts[i].isWholesale,
            customPrice: item.customPrice,
          ),
        );
      }
      _customerCarts[i] = _customerCarts[i].copyWith(items: updatedItems);
    }
  }

  String _pendingCartsFilePath() =>
      p.join(_repository.dataDirectoryPath, 'pending_carts.json');

  String _encodePendingCarts() {
    if (_customerCarts.isEmpty) return '';
    return jsonEncode({
      'activeCartIndex': _activeCartIndex,
      'nextSessionCounter': _nextSessionCounter,
      'carts': _customerCarts.map((cart) {
        return {
          'sessionId': cart.sessionId,
          'label': cart.label,
          'phone': cart.phone,
          'address': cart.address,
          'customerId': cart.customer?.id,
          'khataAccountId': cart.khataAccount?.id,
          'isKhataSale': cart.isKhataSale,
          'isWholesale': cart.isWholesale,
          'discount': cart.discount,
          'cashReceived': cart.cashReceived,
          'notes': cart.notes,
          'items': cart.items
              .where((item) => item.isCustomItem || item.product.id != null)
              .map(
                (item) => item.isCustomItem
                    ? {
                        'isCustomItem': true,
                        'customId': item.itemKey,
                        'name': item.product.name,
                        'priceCode': item.product.priceCode,
                        'sellingPrice': item.product.sellingPrice,
                        'wholesalePrice': item.product.wholesalePrice,
                        'costPrice': item.product.costPrice,
                        'category': item.product.category,
                        'warranty': item.product.warranty,
                        'serialNumber': item.product.serialNumber,
                        'imageRelativePath': item.product.imageRelativePath,
                        'quantity': item.quantity,
                        'useWholesalePrice': item.useWholesalePrice,
                        'customPrice': item.customPrice,
                      }
                    : {
                        'productId': item.product.id,
                        'quantity': item.quantity,
                        'useWholesalePrice': item.useWholesalePrice,
                        'customPrice': item.customPrice,
                      },
              )
              .toList(),
        };
      }).toList(),
    });
  }

  void _savePendingCarts() {
    if (!_cartPersistenceReady) return;
    try {
      final encoded = _encodePendingCarts();
      if (encoded == _lastSavedCartsJson) return;
      _lastSavedCartsJson = encoded;
      final file = File(_pendingCartsFilePath());
      if (encoded.isEmpty) {
        if (file.existsSync()) {
          file.deleteSync();
        }
      } else {
        file.writeAsStringSync(encoded, flush: true);
      }
    } catch (_) {
      // Ignore persistence errors so POS flow is never interrupted.
    }
  }

  Future<void> _restorePendingCarts() async {
    try {
      final file = File(_pendingCartsFilePath());
      if (!await file.exists()) {
        _cartPersistenceReady = true;
        _lastSavedCartsJson = '';
        return;
      }
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        _cartPersistenceReady = true;
        _lastSavedCartsJson = '';
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        _cartPersistenceReady = true;
        return;
      }

      final productsById = <int, Product>{
        for (final p in _allProducts)
          if (p.id != null) p.id!: p,
      };
      final customersById = <int, Customer>{
        for (final c in _customers)
          if (c.id != null) c.id!: c,
      };
      final khataById = <int, KhataAccount>{
        for (final k in _khataAccounts)
          if (k.id != null) k.id!: k,
      };

      final rawCarts = decoded['carts'];
      if (rawCarts is List) {
        _customerCarts.clear();
        for (final entry in rawCarts) {
          if (entry is! Map<String, dynamic>) continue;
          final rawItems = entry['items'];
          final restoredItems = <CartItem>[];
          if (rawItems is List) {
            for (final itemMap in rawItems) {
              if (itemMap is! Map<String, dynamic>) continue;
              final qty = itemMap['quantity'] as int? ?? 1;
              if (qty <= 0) continue;
              if (itemMap['isCustomItem'] == true) {
                final name = (itemMap['name'] as String? ?? '').trim();
                if (name.isEmpty) continue;
                final now = DateTime.now();
                final customId = (itemMap['customId'] as String?) ??
                    'c_${now.microsecondsSinceEpoch}';
                final price =
                    (itemMap['sellingPrice'] as num?)?.toDouble() ?? 0.0;
                final wholesale =
                    (itemMap['wholesalePrice'] as num?)?.toDouble() ?? 0.0;
                final cost = (itemMap['costPrice'] as num?)?.toDouble() ?? 0.0;
                final priceCode = (itemMap['priceCode'] as String?) ?? '';
                final category = (itemMap['category'] as String?) ?? '';
                final warranty = (itemMap['warranty'] as String?) ?? '';
                final serial = (itemMap['serialNumber'] as String?) ?? '';
                final imgPath = itemMap['imageRelativePath'] as String?;
                restoredItems.add(
                  CartItem(
                    product: Product(
                      name: name,
                      quantity: qty,
                      priceCode: priceCode,
                      sellingPrice: price,
                      wholesalePrice: wholesale,
                      costPrice: cost,
                      category: category,
                      warranty: warranty,
                      serialNumber: serial,
                      imageRelativePath: imgPath,
                      createdAt: now,
                      updatedAt: now,
                    ),
                    quantity: qty,
                    useWholesalePrice:
                        itemMap['useWholesalePrice'] as bool? ?? false,
                    customPrice: (itemMap['customPrice'] as num?)?.toDouble(),
                    customId: customId,
                  ),
                );
                continue;
              }
              final pid = itemMap['productId'] as int?;
              if (pid == null) continue;
              final product = productsById[pid];
              if (product == null || product.quantity <= 0) continue;
              restoredItems.add(
                CartItem(
                  product: product,
                  quantity: qty,
                  useWholesalePrice:
                      itemMap['useWholesalePrice'] as bool? ?? false,
                  customPrice: (itemMap['customPrice'] as num?)?.toDouble(),
                ),
              );
            }
          }

          final custId = entry['customerId'] as int?;
          final khataId = entry['khataAccountId'] as int?;
          _customerCarts.add(
            CustomerCart(
              sessionId: (entry['sessionId'] as String?) ??
                  'cust_${_nextSessionCounter++}',
              label: (entry['label'] as String?) ?? 'Customer',
              phone: (entry['phone'] as String?) ?? '',
              address: (entry['address'] as String?) ?? '',
              customer: custId != null ? customersById[custId] : null,
              khataAccount: khataId != null ? khataById[khataId] : null,
              isKhataSale: entry['isKhataSale'] as bool? ?? false,
              isWholesale: entry['isWholesale'] as bool? ?? false,
              items: restoredItems,
              discount: (entry['discount'] as num?)?.toDouble() ?? 0.0,
              cashReceived: (entry['cashReceived'] as num?)?.toDouble(),
              notes: (entry['notes'] as String?) ?? '',
            ),
          );
        }

        final savedNext = decoded['nextSessionCounter'] as int?;
        if (savedNext != null && savedNext > _nextSessionCounter) {
          _nextSessionCounter = savedNext;
        }
        final savedIdx = decoded['activeCartIndex'] as int? ?? 0;
        if (_customerCarts.isEmpty) {
          _activeCartIndex = -1;
        } else {
          _activeCartIndex = savedIdx.clamp(0, _customerCarts.length - 1);
        }
        _syncAllCartsWithInventory();
      }
      _cartPersistenceReady = true;
      _lastSavedCartsJson = _encodePendingCarts();
    } catch (_) {
      _cartPersistenceReady = true;
    }
  }

  @override
  void notifyListeners() {
    _savePendingCarts();
    super.notifyListeners();
  }

  @override
  void dispose() {
    _repository.dispose();
    super.dispose();
  }
}
