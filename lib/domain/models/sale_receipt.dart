class SaleReceiptLine {
  const SaleReceiptLine({
    this.id,
    this.productId,
    required this.productName,
    required this.priceCode,
    required this.unitPrice,
    this.unitCost = 0.0,
    this.warranty = '',
    required this.quantity,
    required this.lineTotal,
    this.returnedQuantity = 0,
  });

  final int? id;
  final int? productId;
  final String productName;
  final String priceCode;
  final double unitPrice;
  final double unitCost;
  final String warranty;
  final int quantity;
  final double lineTotal;
  final int returnedQuantity;

  int get returnableQuantity =>
      quantity > returnedQuantity ? quantity - returnedQuantity : 0;

  int get netSoldQuantity => returnableQuantity;

  double get netProfit =>
      unitCost > 0 ? (unitPrice - unitCost) * netSoldQuantity : 0.0;
}

class SaleReceipt {
  const SaleReceipt({
    required this.id,
    required this.receiptNumber,
    this.customerId,
    required this.customerName,
    this.customerPhone = '',
    required this.subtotal,
    required this.discount,
    required this.totalAmount,
    this.cashReceived,
    required this.changeAmount,
    required this.itemCount,
    required this.createdAt,
    required this.items,
    this.paymentMethod = 'cash',
    this.khataAccountId,
    this.notes = '',
  });

  final int id;
  final String receiptNumber;
  final int? customerId;
  final String customerName;
  final String customerPhone;
  final double subtotal;
  final double discount;
  final double totalAmount;
  final double? cashReceived;
  final double changeAmount;
  final int itemCount;
  final DateTime createdAt;
  final List<SaleReceiptLine> items;
  final String paymentMethod;
  final int? khataAccountId;
  final String notes;

  bool get isKhata => paymentMethod == 'khata';

  bool get hasReturnableItems => items.any((l) => l.returnableQuantity > 0);

  int get totalReturnedUnits =>
      items.fold(0, (sum, l) => sum + l.returnedQuantity);
}
