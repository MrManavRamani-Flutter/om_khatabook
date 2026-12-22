enum CashBookType {
  cashIn,
  cashOut,
}

class CashBookEntry {
  static const String defaultSection = 'MAIN CASH';

  final String id;
  final CashBookType type;
  final DateTime date;
  final String description;
  final double amount;
  final String notes;
  final String sectionName;
  final DateTime createdAt;

  const CashBookEntry({
    required this.id,
    required this.type,
    required this.date,
    required this.description,
    required this.amount,
    this.notes = '',
    this.sectionName = defaultSection,
    required this.createdAt,
  });

  bool get isCashIn => type == CashBookType.cashIn;
  bool get isCashOut => type == CashBookType.cashOut;
  String get effectiveSection =>
      sectionName.trim().isEmpty ? defaultSection : sectionName.trim();

  CashBookEntry copyWith({
    String? id,
    CashBookType? type,
    DateTime? date,
    String? description,
    double? amount,
    String? notes,
    String? sectionName,
    DateTime? createdAt,
  }) {
    return CashBookEntry(
      id: id ?? this.id,
      type: type ?? this.type,
      date: date ?? this.date,
      description: description ?? this.description,
      amount: amount ?? this.amount,
      notes: notes ?? this.notes,
      sectionName: sectionName ?? this.sectionName,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type == CashBookType.cashIn ? 'cashIn' : 'cashOut',
      'date': date.toIso8601String(),
      'description': description,
      'amount': amount,
      'notes': notes,
      'sectionName': effectiveSection,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory CashBookEntry.fromJson(Map<String, dynamic> json) {
    final typeRaw = (json['type'] ?? 'cashIn').toString().toLowerCase();
    final isOut = typeRaw == 'cashout' || typeRaw == 'red' || typeRaw == 'out';
    final rawAmt = json['amount'];
    double parsedAmt = 0.0;
    if (rawAmt is num) {
      parsedAmt = rawAmt.toDouble();
    } else if (rawAmt != null) {
      parsedAmt = double.tryParse(rawAmt.toString().replaceAll(',', '').trim()) ?? 0.0;
    }
    final rawSec = (json['sectionName'] ?? '').toString().trim();

    return CashBookEntry(
      id: (json['id'] ?? '').toString(),
      type: isOut ? CashBookType.cashOut : CashBookType.cashIn,
      date: DateTime.tryParse((json['date'] ?? '').toString()) ?? DateTime.now(),
      description: (json['description'] ?? '').toString(),
      amount: parsedAmt,
      notes: (json['notes'] ?? '').toString(),
      sectionName: rawSec.isEmpty ? defaultSection : rawSec,
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}

