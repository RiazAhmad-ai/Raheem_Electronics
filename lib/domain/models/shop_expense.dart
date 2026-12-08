class ShopExpense {
  const ShopExpense({
    this.id,
    required this.title,
    this.category = 'General',
    required this.amount,
    this.notes = '',
    required this.createdAt,
  });

  final int? id;
  final String title;
  final String category;
  final double amount;
  final String notes;
  final DateTime createdAt;
}
