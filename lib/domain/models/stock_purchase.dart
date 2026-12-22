class StockPurchase {
  const StockPurchase({
    this.id,
    this.productId,
    required this.productName,
    this.supplierName = '',
    required this.quantity,
    required this.unitCost,
    required this.totalCost,
    this.notes = '',
    required this.createdAt,
  });

  final int? id;
  final int? productId;
  final String productName;
  final String supplierName;
  final int quantity;
  final double unitCost;
  final double totalCost;
  final String notes;
  final DateTime createdAt;
}
