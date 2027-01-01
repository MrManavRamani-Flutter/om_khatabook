class PaymentReceiveEntry {
  final String id;
  final String paymentMode; // 'cash' or 'cheque'
  final DateTime aavelDate;
  final String aavelChqNo;
  final String aavelBankName;
  final double aavelChqAmount;
  final String partyName;
  final String gstBillNo;
  final double billAmount;
  final double discountPct;
  final double discountAmount;
  final DateTime? gaiDate;
  final String gaiChqNo;
  final String gaiBankName;
  final double gstFivePctAmount;
  final double gstTotalAmount;
  final bool tdsApplied;
  final double tdsAmount;
  final double finalNetAmount;
  final String firmName;
  final String notes;
  final List<String> linkedChallanIds;
  final List<String> linkedChallanNos;
  final Map<String, double> linkedChallanDiscounts;
  final bool isDeleted;
  final DateTime? deletedAt;
  final DateTime createdAt;

  const PaymentReceiveEntry({
    required this.id,
    this.paymentMode = 'cheque',
    required this.aavelDate,
    this.aavelChqNo = '',
    this.aavelBankName = '',
    this.aavelChqAmount = 0.0,
    required this.partyName,
    this.gstBillNo = '',
    required this.billAmount,
    this.discountPct = 5.0,
    required this.discountAmount,
    this.gaiDate,
    this.gaiChqNo = '',
    this.gaiBankName = '',
    required this.gstFivePctAmount,
    required this.gstTotalAmount,
    this.tdsApplied = false,
    this.tdsAmount = 0.0,
    this.finalNetAmount = 0.0,
    this.firmName = '',
    this.notes = '',
    this.linkedChallanIds = const [],
    this.linkedChallanNos = const [],
    this.linkedChallanDiscounts = const {},
    this.isDeleted = false,
    this.deletedAt,
    required this.createdAt,
  });

  bool get isCash => paymentMode.toLowerCase() == 'cash';

  double get effectiveFinalAmount => finalNetAmount > 0
      ? finalNetAmount
      : (gstTotalAmount - tdsAmount).clamp(0.0, double.infinity);

  PaymentReceiveEntry copyWith({
    String? id,
    String? paymentMode,
    DateTime? aavelDate,
    String? aavelChqNo,
    String? aavelBankName,
    double? aavelChqAmount,
    String? partyName,
    String? gstBillNo,
    double? billAmount,
    double? discountPct,
    double? discountAmount,
    DateTime? gaiDate,
    bool clearGaiDate = false,
    String? gaiChqNo,
    String? gaiBankName,
    double? gstFivePctAmount,
    double? gstTotalAmount,
    bool? tdsApplied,
    double? tdsAmount,
    double? finalNetAmount,
    String? firmName,
    String? notes,
    List<String>? linkedChallanIds,
    List<String>? linkedChallanNos,
    Map<String, double>? linkedChallanDiscounts,
    bool? isDeleted,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    DateTime? createdAt,
  }) {
    return PaymentReceiveEntry(
      id: id ?? this.id,
      paymentMode: paymentMode ?? this.paymentMode,
      aavelDate: aavelDate ?? this.aavelDate,
      aavelChqNo: aavelChqNo ?? this.aavelChqNo,
      aavelBankName: aavelBankName ?? this.aavelBankName,
      aavelChqAmount: aavelChqAmount ?? this.aavelChqAmount,
      partyName: partyName ?? this.partyName,
      gstBillNo: gstBillNo ?? this.gstBillNo,
      billAmount: billAmount ?? this.billAmount,
      discountPct: discountPct ?? this.discountPct,
      discountAmount: discountAmount ?? this.discountAmount,
      gaiDate: clearGaiDate ? null : (gaiDate ?? this.gaiDate),
      gaiChqNo: gaiChqNo ?? this.gaiChqNo,
      gaiBankName: gaiBankName ?? this.gaiBankName,
      gstFivePctAmount: gstFivePctAmount ?? this.gstFivePctAmount,
      gstTotalAmount: gstTotalAmount ?? this.gstTotalAmount,
      tdsApplied: tdsApplied ?? this.tdsApplied,
      tdsAmount: tdsAmount ?? this.tdsAmount,
      finalNetAmount: finalNetAmount ?? this.finalNetAmount,
      firmName: firmName ?? this.firmName,
      notes: notes ?? this.notes,
      linkedChallanIds: linkedChallanIds ?? this.linkedChallanIds,
      linkedChallanNos: linkedChallanNos ?? this.linkedChallanNos,
      linkedChallanDiscounts:
          linkedChallanDiscounts ?? this.linkedChallanDiscounts,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'paymentMode': paymentMode,
        'aavelDate': aavelDate.toIso8601String(),
        'aavelChqNo': aavelChqNo,
        'aavelBankName': aavelBankName,
        'aavelChqAmount': aavelChqAmount,
        'partyName': partyName,
        'gstBillNo': gstBillNo,
        'billAmount': billAmount,
        'discountPct': discountPct,
        'discountAmount': discountAmount,
        'gaiDate': gaiDate?.toIso8601String(),
        'gaiChqNo': gaiChqNo,
        'gaiBankName': gaiBankName,
        'gstFivePctAmount': gstFivePctAmount,
        'gstTotalAmount': gstTotalAmount,
        'tdsApplied': tdsApplied,
        'tdsAmount': tdsAmount,
        'finalNetAmount': effectiveFinalAmount,
        'firmName': firmName,
        'notes': notes,
        'linkedChallanIds': linkedChallanIds,
        'linkedChallanNos': linkedChallanNos,
        'linkedChallanDiscounts': linkedChallanDiscounts,
        'isDeleted': isDeleted,
        'deletedAt': deletedAt?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory PaymentReceiveEntry.fromJson(Map<String, dynamic> json) {
    return PaymentReceiveEntry(
      id: (json['id'] ?? '').toString(),
      paymentMode: (json['paymentMode'] as String? ?? 'cheque').toLowerCase(),
      aavelDate: DateTime.tryParse(json['aavelDate']?.toString() ?? '') ??
          DateTime.now(),
      aavelChqNo: json['aavelChqNo']?.toString() ?? '',
      aavelBankName: json['aavelBankName']?.toString() ?? '',
      aavelChqAmount: (json['aavelChqAmount'] as num?)?.toDouble() ?? 0.0,
      partyName: json['partyName']?.toString() ?? '',
      gstBillNo: json['gstBillNo']?.toString() ?? '',
      billAmount: (json['billAmount'] as num?)?.toDouble() ?? 0.0,
      discountPct: (json['discountPct'] as num?)?.toDouble() ?? 5.0,
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0.0,
      gaiDate: json['gaiDate'] != null
          ? DateTime.tryParse(json['gaiDate'].toString())
          : null,
      gaiChqNo: json['gaiChqNo']?.toString() ?? '',
      gaiBankName: json['gaiBankName']?.toString() ?? '',
      gstFivePctAmount: (json['gstFivePctAmount'] as num?)?.toDouble() ?? 0.0,
      gstTotalAmount: (json['gstTotalAmount'] as num?)?.toDouble() ?? 0.0,
      tdsApplied: json['tdsApplied'] == true,
      tdsAmount: (json['tdsAmount'] as num?)?.toDouble() ?? 0.0,
      finalNetAmount: (json['finalNetAmount'] as num?)?.toDouble() ?? 0.0,
      firmName: json['firmName']?.toString() ?? '',
      notes: json['notes']?.toString() ?? '',
      linkedChallanIds: (json['linkedChallanIds'] as List? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      linkedChallanNos: (json['linkedChallanNos'] as List? ?? const [])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(),
      linkedChallanDiscounts: (json['linkedChallanDiscounts'] is Map)
          ? (json['linkedChallanDiscounts'] as Map).map(
              (k, v) => MapEntry(
                k.toString(),
                (v as num?)?.toDouble() ?? 5.0,
              ),
            )
          : const {},
      isDeleted: json['isDeleted'] == true,
      deletedAt: json['deletedAt'] != null
          ? DateTime.tryParse(json['deletedAt'].toString())
          : null,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

