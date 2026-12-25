class FirmAccount {
  final String id;
  final String name;
  final String gstin;
  final String defaultBankId;
  final String defaultBankName;
  final DateTime createdAt;

  const FirmAccount({
    required this.id,
    required this.name,
    this.gstin = '',
    this.defaultBankId = '',
    this.defaultBankName = '',
    required this.createdAt,
  });

  static List<FirmAccount> defaultFirms() {
    final now = DateTime(2026, 1, 1);
    return [
      FirmAccount(id: 'firm_jk', name: 'JK', createdAt: now),
      FirmAccount(id: 'firm_om', name: 'OM', createdAt: now),
      FirmAccount(id: 'firm_mk', name: 'MK', createdAt: now),
      FirmAccount(id: 'firm_kk', name: 'KK', createdAt: now),
    ];
  }

  FirmAccount copyWith({
    String? id,
    String? name,
    String? gstin,
    String? defaultBankId,
    String? defaultBankName,
    DateTime? createdAt,
  }) {
    return FirmAccount(
      id: id ?? this.id,
      name: name ?? this.name,
      gstin: gstin ?? this.gstin,
      defaultBankId: defaultBankId ?? this.defaultBankId,
      defaultBankName: defaultBankName ?? this.defaultBankName,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'gstin': gstin,
        'defaultBankId': defaultBankId,
        'defaultBankName': defaultBankName,
        'createdAt': createdAt.toIso8601String(),
      };

  factory FirmAccount.fromJson(Map<String, dynamic> json) {
    return FirmAccount(
      id: (json['id'] as String? ?? '').trim().isNotEmpty
          ? (json['id'] as String).trim()
          : 'firm_${DateTime.now().microsecondsSinceEpoch}',
      name: (json['name'] as String? ?? '').trim(),
      gstin: (json['gstin'] as String? ?? '').trim(),
      defaultBankId: (json['defaultBankId'] as String? ?? '').trim(),
      defaultBankName: (json['defaultBankName'] as String? ?? '').trim(),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

