class RepeatedDesign {
  final String id;
  final String partyId;
  final String partyName;
  final String designNo;
  final String size; // Optional, e.g., "18 to 40"
  final String description;
  final double fixedRate;
  final bool isDeleted;
  final DateTime? deletedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  const RepeatedDesign({
    required this.id,
    required this.partyId,
    required this.partyName,
    required this.designNo,
    this.size = '',
    required this.description,
    required this.fixedRate,
    this.isDeleted = false,
    this.deletedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  String get identityKey =>
      '${partyName.trim().toUpperCase()}|${designNo.trim().toUpperCase()}|${size.trim().toUpperCase()}';

  RepeatedDesign copyWith({
    String? id,
    String? partyId,
    String? partyName,
    String? designNo,
    String? size,
    String? description,
    double? fixedRate,
    bool? isDeleted,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return RepeatedDesign(
      id: id ?? this.id,
      partyId: partyId ?? this.partyId,
      partyName: partyName ?? this.partyName,
      designNo: designNo ?? this.designNo,
      size: size ?? this.size,
      description: description ?? this.description,
      fixedRate: fixedRate ?? this.fixedRate,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'partyId': partyId,
        'partyName': partyName,
        'designNo': designNo,
        'size': size,
        'description': description,
        'fixedRate': fixedRate,
        'isDeleted': isDeleted,
        'deletedAt': deletedAt?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory RepeatedDesign.fromJson(Map<String, dynamic> json) {
    final created =
        DateTime.tryParse(json['createdAt']?.toString() ?? '') ?? DateTime.now();
    return RepeatedDesign(
      id: (json['id'] ?? '').toString(),
      partyId: (json['partyId'] ?? '').toString(),
      partyName: (json['partyName'] ?? '').toString(),
      designNo: (json['designNo'] ?? '').toString(),
      size: (json['size'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      fixedRate: (json['fixedRate'] as num?)?.toDouble() ?? 0.0,
      isDeleted: json['isDeleted'] == true,
      deletedAt: json['deletedAt'] != null
          ? DateTime.tryParse(json['deletedAt'].toString())
          : null,
      createdAt: created,
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? '') ?? created,
    );
  }
}

