class KhataAccount {
  const KhataAccount({
    this.id,
    required this.ownerName,
    this.shopName = '',
    this.phone = '',
    this.address = '',
    this.notes = '',
    this.totalDebit = 0,
    this.totalCredit = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String ownerName;
  final String shopName;
  final String phone;
  final String address;
  final String notes;
  final double totalDebit;
  final double totalCredit;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Positive = shopkeeper owes Raheem Electronics (Baqaya).
  double get balance => totalDebit - totalCredit;

  String get displayTitle =>
      shopName.trim().isNotEmpty ? '$shopName ($ownerName)' : ownerName;

  KhataAccount copyWith({
    int? id,
    String? ownerName,
    String? shopName,
    String? phone,
    String? address,
    String? notes,
    double? totalDebit,
    double? totalCredit,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return KhataAccount(
      id: id ?? this.id,
      ownerName: ownerName ?? this.ownerName,
      shopName: shopName ?? this.shopName,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      notes: notes ?? this.notes,
      totalDebit: totalDebit ?? this.totalDebit,
      totalCredit: totalCredit ?? this.totalCredit,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
