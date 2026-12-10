import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:raheem_electronics/data/database/app_database.dart';
import 'package:raheem_electronics/data/repositories/sqlite_inventory_repository.dart';
import 'package:raheem_electronics/domain/models/khata_entry.dart';
import 'package:raheem_electronics/main.dart';
import 'package:raheem_electronics/services/receipt_pdf_service.dart';
import 'package:raheem_electronics/state/shop_controller.dart';
import 'package:raheem_electronics/ui/widgets/cart_drawer.dart';
import 'package:raheem_electronics/ui/widgets/customer_dialogs.dart';
import 'package:raheem_electronics/ui/widgets/keyboard_shortcuts_dialog.dart';
import 'package:raheem_electronics/ui/widgets/raheem_logo.dart';
import 'package:raheem_electronics/ui/widgets/receipt_preview_dialog.dart';

void main() {
  group('Portable SQLite Inventory, Multi-Customer & Receipts', () {
    late Directory tempRoot;
    late Directory dbDirA;
    late Directory dbDirB;
    late AppDatabase appDb;
    late SqliteInventoryRepository repository;
    late ShopController controller;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('raheem_test_');
      dbDirA = Directory(p.join(tempRoot.path, 'data_a'));
      dbDirB = Directory(p.join(tempRoot.path, 'data_b'));
      appDb = AppDatabase(overrideDataDirectoryPath: dbDirA.path);
      repository = SqliteInventoryRepository(appDb);
      controller = ShopController(repository);
      await controller.initialize();
    });

    tearDown(() async {
      controller.dispose();
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test('handles multi-customer carts, generates receipt PDF, and moves DB folder',
        () async {
      final sampleImg = File(p.join(tempRoot.path, 'sample.png'));
      await sampleImg.writeAsBytes([137, 80, 78, 71, 13, 10, 26, 10]);

      await controller.addProduct(
        name: 'Soldering Iron 60W',
        quantity: 5,
        priceCode: 'rkm',
        sellingPrice: 1500,
        sourceImagePath: sampleImg.path,
      );

      final added = controller.allProducts.first;
      expect(added.priceCode, 'RKM');

      // By default, no customer is active
      expect(controller.customerCarts, isEmpty);
      expect(controller.activeCart, isNull);

      // Create Customer 1 via card flow
      await controller.createCustomerSessionFromCard(
        name: 'Ali Electronics',
        phone: '0300-1112233',
      );
      expect(controller.customerCarts.length, 1);
      expect(controller.addToCart(added), isTrue);
      expect(controller.addToCart(added), isTrue);
      expect(controller.addToCart(added), isTrue);
      expect(controller.cartTotalUnits, 3);

      // Create Customer 2 (Walk-in): only 2 units remain unreserved
      await controller.createCustomerSessionFromCard(name: 'Walk-in');
      expect(controller.availableForActiveCart(added), 2);
      expect(controller.addToCart(added), isTrue);
      expect(controller.addToCart(added), isTrue);
      expect(controller.addToCart(added), isFalse); // cannot exceed stock

      // Switch back to Customer 1, apply discount & cash, complete sale
      controller.switchCustomerCart(0);
      controller.setActiveCartDiscount(500);
      controller.setActiveCartCashReceived(5000);
      final receipt = await controller.completeSale();

      expect(receipt.receiptNumber, startsWith('RE-'));
      expect(receipt.customerName, 'Ali Electronics');
      expect(receipt.subtotal, 4500);
      expect(receipt.discount, 500);
      expect(receipt.totalAmount, 4000);
      expect(receipt.cashReceived, 5000);
      expect(receipt.changeAmount, 1000);

      // Inventory reduced from 5 -> 2, and Customer 2 still holds 2 items
      expect(controller.allProducts.first.quantity, 2);
      expect(controller.customerCarts.length, 1);
      expect(controller.cartTotalUnits, 2);
      expect(controller.allReceipts.length, 1);

      // Verify PDF generation for both 80mm thermal and A4 formats
      final thermalPdf = await ReceiptPdfService.buildReceiptPdf(
        receipt,
        format: ReceiptPaperFormat.thermal80mm,
      );
      final a4Pdf = await ReceiptPdfService.buildReceiptPdf(
        receipt,
        format: ReceiptPaperFormat.a4,
      );
      expect(thermalPdf.length, greaterThan(100));
      expect(a4Pdf.length, greaterThan(100));

      // Move portable database folder to data_b
      await controller.changeDataDirectory(dbDirB.path, copyExistingData: true);
      expect(File(p.join(dbDirB.path, AppDatabase.databaseFileName)).existsSync(), isTrue);
      expect(controller.allProducts.first.quantity, 2);
      expect(controller.allReceipts.length, 1);
      expect(controller.allCustomers.length, 1);
    });

    test('maintains separate Khata ledgers per shopkeeper and posts Khata sales',
        () async {
      await controller.addProduct(
        name: 'Wire Roll 100m',
        quantity: 10,
        priceCode: 'WRL',
        sellingPrice: 2000,
      );
      final wire = controller.allProducts.first;

      final tariq = await controller.addKhataAccount(
        ownerName: 'Haji Tariq',
        shopName: 'Tariq Electronics',
        phone: '0300-9998877',
        address: 'Hall Road',
        openingBalance: 1000,
      );
      final bilal = await controller.addKhataAccount(
        ownerName: 'Bilal',
        shopName: 'Bilal Traders',
        phone: '0321-5554433',
      );

      expect(controller.allKhataAccounts.length, 2);
      expect(controller.totalKhataReceivable, 1000);

      // Start Khata sale for Tariq Electronics (2x 2000 = 4000, paid 1500 now -> +2500 balance)
      controller.startSaleForKhata(tariq);
      expect(controller.addToCart(wire), isTrue);
      expect(controller.addToCart(wire), isTrue);
      controller.setActiveCartCashReceived(1500);
      final receipt = await controller.completeSale();

      expect(receipt.isKhata, isTrue);
      expect(controller.allProducts.first.quantity, 8);

      final updatedTariq = controller.allKhataAccounts
          .firstWhere((a) => a.id == tariq.id);
      final updatedBilal = controller.allKhataAccounts
          .firstWhere((a) => a.id == bilal.id);

      // Opening 1000 + Bill 4000 - Paid 1500 = 3500
      expect(updatedTariq.totalDebit, 5000);
      expect(updatedTariq.totalCredit, 1500);
      expect(updatedTariq.balance, 3500);

      // Bilal Traders remains completely separate (0)
      expect(updatedBilal.balance, 0);

      // Add manual Udhar to Bilal Traders
      await controller.addKhataEntry(
        accountId: bilal.id!,
        type: KhataEntryType.debit,
        amount: 750,
        description: 'Manual parts udhar',
      );
      final bilalAfter = controller.allKhataAccounts
          .firstWhere((a) => a.id == bilal.id);
      expect(bilalAfter.balance, 750);
      expect(controller.totalKhataReceivable, 4250);

      await controller.selectKhataAccount(tariq.id);
      final statementPdf = await ReceiptPdfService.buildKhataStatementPdf(
        updatedTariq,
        controller.selectedKhataEntries,
      );
      expect(statementPdf.length, greaterThan(100));
    });
  });

  group('Desktop UI, Multi-Customer & Bill Receipt Flow', () {
    late Directory tempRoot;
    late ShopController controller;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('raheem_ui_');
      final db = AppDatabase(overrideDataDirectoryPath: tempRoot.path);
      final repo = SqliteInventoryRepository(db);
      controller = ShopController(repo);
      await controller.initialize();
      await controller.addProduct(
        name: 'Multimeter DT830D',
        quantity: 4,
        priceCode: 'ABC',
        sellingPrice: 1200,
      );
      await controller.addProduct(
        name: 'LED Strip 5M',
        quantity: 10,
        priceCode: 'XYZ',
        sellingPrice: 850,
      );
    });

    tearDown(() async {
      controller.dispose();
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    testWidgets(
        'sidebar, multi-customer tabs, default grid, list toggle, bottom search, and receipt checkout',
        (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(RaheemElectronicsApp(controller: controller));
      await tester.pumpAndSettle();

      // Sidebar branding, logo & buttons
      expect(find.byType(RaheemLogo), findsOneWidget);
      expect(find.text('Rahim Electronics'), findsOneWidget);
      expect(find.text('Home'), findsWidgets);
      expect(find.text('Inventory'), findsOneWidget);
      expect(find.text('Credit Ledger'), findsOneWidget);
      expect(find.text('Receipts & Customers'), findsOneWidget);

      // Verify Credit Ledger appears directly below Inventory in sidebar
      final invTop = tester.getTopLeft(find.text('Inventory')).dy;
      final khataTop = tester.getTopLeft(find.text('Credit Ledger')).dy;
      final receiptsTop =
          tester.getTopLeft(find.text('Receipts & Customers')).dy;
      expect(khataTop, greaterThan(invTop));
      expect(receiptsTop, greaterThan(khataTop));

      // By default no customer is active and Assign Customer is removed
      expect(controller.customerCarts, isEmpty);
      expect(find.text('No active customer'), findsOneWidget);
      expect(find.text('Assign Customer'), findsNothing);

      // Default view is GridView
      expect(find.byType(GridView), findsOneWidget);
      expect(find.byType(ListView), findsNothing);

      // Switch to List view
      await tester.tap(find.text('List'));
      await tester.pumpAndSettle();
      expect(find.byType(ListView), findsOneWidget);

      // Tap New Customer -> opens NewCustomerCardDialog
      await tester.tap(find.text('New Customer'));
      await tester.pumpAndSettle();
      expect(find.byType(NewCustomerCardDialog), findsOneWidget);

      // Tap Retail Customer -> fills Retail Customer & sets Retail mode
      await tester.tap(find.text('Retail Customer'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Start Bill'));
      await tester.pumpAndSettle();
      expect(controller.customerCarts.length, 1);
      expect(controller.activeCart?.displayName, 'Retail Customer');
      expect(controller.activeCart?.isWholesale, isFalse);

      // Bottom search filters by alphabetical price code
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.decoration?.hintText?.contains('alphabetical price code') == true,
        ),
        'ABC',
      );
      await tester.pumpAndSettle();
      expect(find.text('Multimeter DT830D'), findsOneWidget);
      expect(find.text('LED Strip 5M'), findsNothing);

      // Add to cart for Customer 2 & checkout
      await tester.tap(find.text('Add to Cart'));
      await tester.pumpAndSettle();
      expect(controller.cartTotalUnits, 1);

      await tester.tap(find.byType(CartIconButton));
      await tester.pumpAndSettle();
      expect(find.text('Selling Cart'), findsOneWidget);

      await tester.tap(find.text('Complete Sale & Print Bill'));
      await tester.pumpAndSettle();

      // Receipt preview dialog opens with Print & Save PDF actions
      expect(find.byType(ReceiptPreviewDialog), findsOneWidget);
      expect(find.text('Print Receipt'), findsOneWidget);
      expect(find.text('Save PDF'), findsOneWidget);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Stock updated & receipt saved in Receipts & Customers screen
      expect(find.text('Qty: 3'), findsOneWidget);
      await tester.tap(find.text('Receipts & Customers'));
      await tester.pumpAndSettle();
      expect(find.textContaining('RE-'), findsOneWidget);

      // Open Khata screen from sidebar and verify clean layout
      await controller.addKhataAccount(
        ownerName: 'Haji Tariq',
        shopName: 'Tariq Electronics',
        phone: '0300-1234567',
        openingBalance: 500,
      );
      await tester.tap(find.text('Credit Ledger'));
      await tester.pumpAndSettle();
      expect(find.text('Credit Ledger'), findsWidgets);
      expect(find.text('Tariq Electronics'), findsWidgets);
    });

    testWidgets('sidebar Help button and keyboard shortcuts work', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(RaheemElectronicsApp(controller: controller));
      await tester.pumpAndSettle();

      // Sidebar bottom Settings button -> View Shortcuts opens KeyboardShortcutsDialog
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(controller.selectedTab, AppTab.settings);
      expect(find.text('Portable Database Location'), findsOneWidget);

      await tester.ensureVisible(find.text('View Shortcuts'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View Shortcuts'));
      await tester.pumpAndSettle();
      expect(find.byType(KeyboardShortcutsDialog), findsOneWidget);
      expect(find.text('Keyboard Shortcuts'), findsOneWidget);

      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.byType(KeyboardShortcutsDialog), findsNothing);

      // Ctrl+2 switches to Inventory, Ctrl+3 to Khata, Ctrl+4 to Receipts, Ctrl+1 to Home
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(controller.selectedTab, AppTab.inventory);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(controller.selectedTab, AppTab.khata);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit4);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(controller.selectedTab, AppTab.receipts);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(controller.selectedTab, AppTab.home);

      // F1 opens KeyboardShortcutsDialog & search filters shortcuts
      await tester.sendKeyEvent(LogicalKeyboardKey.f1);
      await tester.pumpAndSettle();
      expect(find.byType(KeyboardShortcutsDialog), findsOneWidget);
      await tester.enterText(
        find.byWidgetPredicate(
          (w) =>
              w is TextField &&
              w.decoration?.hintText?.contains('Search shortcut') == true,
        ),
        'Khata',
      );
      await tester.pumpAndSettle();
      expect(find.text('KHATA SCREEN'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();

      // F4 toggles CartDrawer open and Esc closes it
      await tester.sendKeyEvent(LogicalKeyboardKey.f4);
      await tester.pumpAndSettle();
      expect(find.text('Selling Cart'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Selling Cart'), findsNothing);

      // Ctrl+G toggles Grid / List on Home
      expect(controller.isGridView, isTrue);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(controller.isGridView, isFalse);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyG);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(controller.isGridView, isTrue);

      // F2 opens NewCustomerCardDialog & Esc closes it
      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pumpAndSettle();
      expect(find.byType(NewCustomerCardDialog), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(NewCustomerCardDialog), findsNothing);
    });

    testWidgets('Reset App Data with 4-digit PIN (1234) clears all data', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      await controller.addCustomer(name: 'Test Customer');
      await controller.addKhataAccount(ownerName: 'Test Khata');

      await tester.pumpWidget(RaheemElectronicsApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(controller.allProducts.length, 2);

      await tester.ensureVisible(find.text('Reset App Data').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset App Data').last);
      await tester.pumpAndSettle();
      expect(find.text('Reset All App Data'), findsOneWidget);

      // Wrong PIN shows error
      await tester.enterText(find.byType(TextField).last, '9999');
      await tester.tap(find.text('Reset Everything'));
      await tester.pumpAndSettle();
      expect(find.text('Wrong PIN! Default PIN is 1234.'), findsOneWidget);

      // Default PIN 1234 resets everything
      await tester.enterText(find.byType(TextField).last, '1234');
      await tester.tap(find.text('Reset Everything'));
      await tester.pumpAndSettle();

      expect(controller.allProducts, isEmpty);
      expect(controller.allCustomers, isEmpty);
      expect(controller.allKhataAccounts, isEmpty);
      expect(controller.allReceipts, isEmpty);
    });

    testWidgets(
      'Settings bill templates & shop details + Cart print-bill toggle',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        SharedPreferences.setMockInitialValues({});

        await tester.pumpWidget(RaheemElectronicsApp(controller: controller));
        await tester.pumpAndSettle();

        // Go to Settings and customize Bill Design
        await tester.tap(find.text('Settings'));
        await tester.pumpAndSettle();
        expect(find.text('Bill Design & Shop Details'), findsOneWidget);
        expect(find.text('Modern Teal'), findsOneWidget);
        expect(find.text('Classic Boxed'), findsOneWidget);
        expect(find.text('Express Minimal'), findsOneWidget);

        await tester.tap(find.text('Classic Boxed'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextField, 'Shop Name'),
          'Al-Noor Electronics',
        );
        await tester.tap(find.text('Save Bill Design'));
        await tester.pumpAndSettle();
        expect(controller.billSettings.shopName, 'Al-Noor Electronics');

        // Preview Sample Bill shows updated shop name & logo
        await tester.tap(find.text('Preview Sample Bill'));
        await tester.pumpAndSettle();
        expect(find.text('AL-NOOR ELECTRONICS'), findsOneWidget);
        expect(find.byType(RaheemLogo), findsWidgets);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        // Go to Inventory -> Add Product -> Generate Random Serial Number via barcode icon
        await tester.tap(find.text('Inventory'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add Product'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Product Name *'),
          'Capacitor 100uF',
        );
        await tester.tap(find.byIcon(Icons.qr_code_2_rounded));
        await tester.pumpAndSettle();
        expect(find.text('Generate Serial / Barcode'), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('10'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('0-9 Only'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Use Serial'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.widgetWithText(
            TextFormField,
            'Alphabetical Code Price Tag (Optional)',
          ),
          'CAP',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Retail Price (Rs.) *'),
          '120',
        );
        await tester.tap(find.text('Save Product'));
        await tester.pumpAndSettle();

        final created = controller.allProducts.firstWhere(
          (p) => p.name == 'Capacitor 100uF',
        );
        expect(created.serialNumber, startsWith('RE-'));
        expect(created.serialNumber.length, 13); // 'RE-' + 10 digits

        // Go to Home, add item to cart, uncheck Print / Preview Bill, and checkout
        await tester.tap(find.text('Home'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add to Cart').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Start Bill'));
        await tester.pumpAndSettle();

        await tester.tap(find.textContaining('Cart •'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Print / Preview Bill after sale'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Complete Sale'));
        await tester.pumpAndSettle();

        // ReceiptPreviewDialog did NOT open, and sale was recorded
        expect(find.byType(ReceiptPreviewDialog), findsNothing);
        expect(controller.allReceipts.length, 1);
      },
    );

    testWidgets(
      'wholesale price always visible, wholesale customer bill uses wholesale price, inventory filters & responsive 800x600',
      (tester) async {
        tester.view.physicalSize = const Size(800, 600);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await controller.addProduct(
          name: 'Inverter 1200W',
          quantity: 10,
          priceCode: 'INV',
          sellingPrice: 15000,
          wholesalePrice: 12500,
        );
        await controller.addProduct(
          name: 'Soldering Wire',
          quantity: 2,
          priceCode: 'SW',
          sellingPrice: 500,
          wholesalePrice: 350,
        );
        await controller.addProduct(
          name: 'Dead Fuse',
          quantity: 0,
          priceCode: 'DF',
          sellingPrice: 50,
          wholesalePrice: 20,
        );

        await tester.pumpWidget(RaheemElectronicsApp(controller: controller));
        await tester.pumpAndSettle();

        // Sidebar shows Database Active
        expect(find.text('Database Active'), findsOneWidget);

        // Home shows both Retail & Wholesale prices always visible (no eye toggle)
        expect(find.text('Wholesale: Rs. 20'), findsOneWidget);
        expect(find.text('Wholesale: Rs. 350'), findsOneWidget);
        expect(find.byIcon(Icons.visibility_outlined), findsNothing);

        // Start a Wholesale Customer bill with empty name (optional) using Right/Left arrow keys
        await tester.ensureVisible(find.text('New Customer'));
        await tester.tap(find.text('New Customer'));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Start Bill'));
        await tester.pumpAndSettle();
        expect(controller.activeCart?.isWholesale, isTrue);
        expect(controller.activeCart?.displayName, 'Wholesale Customer');

        // Default grid size is XS; clicking Grid cycles XS -> L -> S -> XS
        expect(controller.gridCardSize, GridCardSize.extraSmall);
        await tester.tap(find.text('Grid'));
        await tester.pumpAndSettle();
        expect(controller.gridCardSize, GridCardSize.large);
        await tester.tap(find.text('Grid'));
        await tester.pumpAndSettle();
        expect(controller.gridCardSize, GridCardSize.small);
        await tester.tap(find.text('Grid'));
        await tester.pumpAndSettle();
        expect(controller.gridCardSize, GridCardSize.extraSmall);

        // Add Soldering Wire (Retail 500, Wholesale 350) -> cart total should be 350
        await tester.ensureVisible(find.text('Add to Cart').first);
        await tester.tap(find.text('Add to Cart').first);
        await tester.pumpAndSettle();
        expect(controller.cartTotalAmount, 350);

        // Switch to Inventory and test Low Stock / Out of Stock filters & Grid toggle
        await tester.tap(find.text('Inventory'));
        await tester.pumpAndSettle();

        await tester.tap(find.textContaining('Low Stock'));
        await tester.pumpAndSettle();
        expect(find.text('Soldering Wire'), findsOneWidget);
        expect(find.text('Inverter 1200W'), findsNothing);

        await tester.tap(find.textContaining('Out of Stock'));
        await tester.pumpAndSettle();
        expect(find.text('Dead Fuse'), findsOneWidget);
        expect(find.text('Soldering Wire'), findsNothing);

        await tester.tap(find.textContaining('Total Products'));
        await tester.pumpAndSettle();
        expect(controller.inventoryProducts.length, 5);
        expect(find.text('Dead Fuse'), findsOneWidget);

        // Toggle Inventory to Grid view
        await tester.tap(find.text('Grid'));
        await tester.pumpAndSettle();
        expect(controller.isInventoryGridView, isTrue);
      },
    );

    test(
      'allows overriding product price in cart for a specific bill only',
      () async {
        final tempRoot = await Directory.systemTemp.createTemp('raheem_price_');
        addTearDown(() async {
          if (await tempRoot.exists()) {
            await tempRoot.delete(recursive: true);
          }
        });
        final appDb = AppDatabase(
          overrideDataDirectoryPath: p.join(tempRoot.path, 'data'),
        );
        final repository = SqliteInventoryRepository(appDb);
        final controller = ShopController(repository);
        addTearDown(controller.dispose);
        await controller.initialize();

        await controller.addProduct(
          name: 'LED Bulb 12W',
          quantity: 10,
          priceCode: 'LB12',
          sellingPrice: 500,
          wholesalePrice: 400,
        );
        final product = controller.allProducts.first;

        // Bill 1: override unit price to 450 for 2 units
        await controller.createCustomerSessionFromCard(name: 'Bill 1');
        expect(controller.addToCart(product), isTrue);
        controller.updateCartQuantity(product.id!, 2);
        controller.updateCartItemPrice(product.id!, 450);

        expect(controller.cartItems.first.hasCustomPrice, isTrue);
        expect(controller.cartItems.first.unitPrice, 450);
        expect(controller.cartTotalAmount, 900);

        // Bill 2: still uses default sellingPrice (500)
        await controller.createCustomerSessionFromCard(name: 'Bill 2');
        expect(controller.addToCart(product), isTrue);
        expect(controller.cartItems.first.hasCustomPrice, isFalse);
        expect(controller.cartItems.first.unitPrice, 500);
        expect(controller.cartTotalAmount, 500);

        // Complete Bill 1 -> receipt uses custom price 450, master product stays 500
        controller.switchCustomerCart(0);
        final receipt1 = await controller.completeSale();
        expect(receipt1.items.first.unitPrice, 450);
        expect(receipt1.items.first.lineTotal, 900);
        expect(receipt1.totalAmount, 900);
        expect(controller.allProducts.first.sellingPrice, 500);

        // Reset custom price test on Bill 2
        controller.updateCartItemPrice(product.id!, 420);
        expect(controller.cartItems.first.unitPrice, 420);
        controller.updateCartItemPrice(product.id!, null);
        expect(controller.cartItems.first.hasCustomPrice, isFalse);
        expect(controller.cartItems.first.unitPrice, 500);
      },
    );

    test(
      'allows adding real-time custom non-inventory items to cart and billing them',
      () async {
        final tempRoot = await Directory.systemTemp.createTemp('raheem_custom_');
        addTearDown(() async {
          if (await tempRoot.exists()) {
            await tempRoot.delete(recursive: true);
          }
        });
        final appDb = AppDatabase(
          overrideDataDirectoryPath: p.join(tempRoot.path, 'data'),
        );
        final repository = SqliteInventoryRepository(appDb);
        final controller = ShopController(repository);
        addTearDown(controller.dispose);
        await controller.initialize();

        await controller.createCustomerSessionFromCard(name: 'Urgent Buyer');
        final added = await controller.addCustomItemToCart(
          name: 'Extension Cord 5m',
          unitPrice: 750,
          quantity: 2,
          warranty: '3 Months',
          saveToInventory: false,
        );
        expect(added, isTrue);
        expect(controller.allProducts, isEmpty);
        expect(controller.cartItems.length, 1);
        final customItem = controller.cartItems.first;
        expect(customItem.isCustomItem, isTrue);
        expect(customItem.lineTotal, 1500);

        controller.updateCartQuantityByKey(customItem.itemKey, 3);
        controller.updateCartItemPriceByKey(customItem.itemKey, 700);
        expect(controller.cartTotalAmount, 2100);

        final receipt = await controller.completeSale();
        expect(receipt.items.length, 1);
        expect(receipt.items.first.productId, isNull);
        expect(receipt.items.first.productName, 'Extension Cord 5m');
        expect(receipt.items.first.warranty, '3 Months');
        expect(receipt.items.first.unitPrice, 700);
        expect(receipt.items.first.quantity, 3);
        expect(receipt.totalAmount, 2100);
        expect(controller.allProducts, isEmpty);

        // Returning a custom item works cleanly without touching inventory
        final refund = await controller.returnSaleItems(
          receipt: receipt,
          returnQtyBySaleItemId: {receipt.items.first.id!: 1},
        );
        expect(refund, 700);

        // Custom item with saveToInventory: true persists in inventory
        await controller.createCustomerSessionFromCard(name: 'Buyer 2');
        await controller.addCustomItemToCart(
          name: 'New Switch Socket',
          unitPrice: 350,
          quantity: 2,
          saveToInventory: true,
        );
        expect(controller.allProducts.length, 1);
        expect(controller.allProducts.first.name, 'New Switch Socket');
        final receipt2 = await controller.completeSale();
        expect(receipt2.totalAmount, 700);
        expect(controller.allProducts.first.quantity, 0);
      },
    );
  });
}
