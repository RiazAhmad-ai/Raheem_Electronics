enum KhataEntryType {
  debit('debit', 'Credit / Goods'),
  credit('credit', 'Payment Received');

  const KhataEntryType(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static KhataEntryType fromDb(String raw) {
    return raw == 'credit' ? KhataEntryType.credit : KhataEntryType.debit;
  }
}

class KhataEntry {
  const KhataEntry({
    this.id,
    required this.accountId,
    required this.type,
    required this.amount,
    this.description = '',
    this.receiptNumber = '',
    this.saleId,
    this.isVoided = false,
    this.voidReason = '',
    this.voidedAt,
    required this.createdAt,
  });

  final int? id;
  final int accountId;
  final KhataEntryType type;
  final double amount;
  final String description;
  final String receiptNumber;
  final int? saleId;
  final bool isVoided;
  final String voidReason;
  final DateTime? voidedAt;
  final DateTime createdAt;
}
