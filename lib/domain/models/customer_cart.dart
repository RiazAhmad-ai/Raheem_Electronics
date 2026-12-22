import 'dart:math' as math;

import 'cart_item.dart';
import 'customer.dart';
import 'khata_account.dart';

class CustomerCart {
  const CustomerCart({
    required this.sessionId,
    required this.label,
    this.phone = '',
    this.address = '',
    this.customer,
    this.khataAccount,
    this.isKhataSale = false,
    this.isWholesale = false,
    this.items = const [],
    this.discount = 0,
    this.cashReceived,
    this.notes = '',
  });

  final String sessionId;
  final String label;
  final String phone;
  final String address;
  final Customer? customer;
  final KhataAccount? khataAccount;
  final bool isKhataSale;
  final bool isWholesale;
  final List<CartItem> items;
  final double discount;
  final double? cashReceived;
  final String notes;

  String get displayName =>
      khataAccount?.displayTitle ?? customer?.name ?? label;

  String get displayPhone =>
      khataAccount?.phone ?? customer?.phone ?? phone;

  int get totalUnits => items.fold(0, (sum, item) => sum + item.quantity);

  double get subtotal => items.fold(0.0, (sum, item) => sum + item.lineTotal);

  double get effectiveDiscount => math.min(math.max(0.0, discount), subtotal);

  double get grandTotal => math.max(0.0, subtotal - effectiveDiscount);

  double get changeDue {
    final cash = cashReceived;
    if (cash == null) return 0;
    return math.max(0.0, cash - grandTotal);
  }

  CustomerCart copyWith({
    String? sessionId,
    String? label,
    String? phone,
    String? address,
    Customer? customer,
    bool clearCustomer = false,
    KhataAccount? khataAccount,
    bool clearKhataAccount = false,
    bool? isKhataSale,
    bool? isWholesale,
    List<CartItem>? items,
    double? discount,
    double? cashReceived,
    bool clearCashReceived = false,
    String? notes,
  }) {
    return CustomerCart(
      sessionId: sessionId ?? this.sessionId,
      label: label ?? this.label,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      customer: clearCustomer ? null : (customer ?? this.customer),
      khataAccount:
          clearKhataAccount ? null : (khataAccount ?? this.khataAccount),
      isKhataSale: isKhataSale ?? this.isKhataSale,
      isWholesale: isWholesale ?? this.isWholesale,
      items: items ?? this.items,
      discount: discount ?? this.discount,
      cashReceived:
          clearCashReceived ? null : (cashReceived ?? this.cashReceived),
      notes: notes ?? this.notes,
    );
  }
}
