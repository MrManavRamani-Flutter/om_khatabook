enum CashBookType {
  cashIn,
  cashOut,
}

class CashBookEntry {
  final String id;
  final CashBookType type;
  final DateTime date;
  final String description;
  final double amount;
  final String notes;
  final DateTime createdAt;

  const CashBookEntry({
    required this.id,
    required this.type,
    required this.date,
    required this.description,
    required this.amount,
    this.notes = '',
    required this.createdAt,
  });

  bool get isCashIn => type == CashBookType.cashIn;
  bool get isCashOut => type == CashBookType.cashOut;

  CashBookEntry copyWith({
    String? id,
    CashBookType? type,
    DateTime? date,
    String? description,
    double? amount,
    String? notes,
    DateTime? createdAt,
  }) {
    return CashBookEntry(
      id: id ?? this.id,
      type: type ?? this.type,
      date: date ?? this.date,
      description: description ?? this.description,
      amount: amount ?? this.amount,
      notes: notes ?? this.notes,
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

    return CashBookEntry(
      id: (json['id'] ?? '').toString(),
      type: isOut ? CashBookType.cashOut : CashBookType.cashIn,
      date: DateTime.tryParse((json['date'] ?? '').toString()) ?? DateTime.now(),
      description: (json['description'] ?? '').toString(),
      amount: parsedAmt,
      notes: (json['notes'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ?? DateTime.now(),
    );
  }
}

