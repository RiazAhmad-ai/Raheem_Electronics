class AuditLogEntry {
  const AuditLogEntry({
    this.id,
    required this.category,
    required this.action,
    required this.summary,
    this.details = '',
    this.amount,
    required this.createdAt,
  });

  final int? id;
  final String category;
  final String action;
  final String summary;
  final String details;
  final double? amount;
  final DateTime createdAt;
}

class DayClosingRecord {
  const DayClosingRecord({
    this.id,
    required this.closingDate,
    required this.expectedCash,
    required this.actualCash,
    required this.difference,
    this.khataSales = 0,
    this.totalBills = 0,
    this.notes = '',
    required this.createdAt,
  });

  final int? id;
  final String closingDate;
  final double expectedCash;
  final double actualCash;
  final double difference;
  final double khataSales;
  final int totalBills;
  final String notes;
  final DateTime createdAt;
}
