/// Bank Account master preset for Cheque deposit tracking in Challan Entry.
class BankAccount {
  final String id;
  final String bankName;
  final String accountName;
  final String accountNumber;
  final String ifscCode;
  final DateTime createdAt;

  const BankAccount({
    required this.id,
    required this.bankName,
    required this.accountName,
    required this.accountNumber,
    this.ifscCode = '',
    required this.createdAt,
  });

  /// Human-readable label saved onto ChequeDetails.bankName so searching by
  /// bank name, account name, or account number matches immediately.
  String get displayLabel {
    final parts = <String>[bankName.trim()];
    if (accountName.trim().isNotEmpty) {
      parts.add(accountName.trim());
    }
    final base = parts.join(' • ');
    final acc = accountNumber.trim();
    return acc.isNotEmpty ? '$base (A/c $acc)' : base;
  }

  BankAccount copyWith({
    String? id,
    String? bankName,
    String? accountName,
    String? accountNumber,
    String? ifscCode,
    DateTime? createdAt,
  }) {
    return BankAccount(
      id: id ?? this.id,
      bankName: bankName ?? this.bankName,
      accountName: accountName ?? this.accountName,
      accountNumber: accountNumber ?? this.accountNumber,
      ifscCode: ifscCode ?? this.ifscCode,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'bankName': bankName,
      'accountName': accountName,
      'accountNumber': accountNumber,
      'ifscCode': ifscCode,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory BankAccount.fromJson(Map<String, dynamic> json) {
    return BankAccount(
      id: (json['id'] ?? '').toString(),
      bankName: (json['bankName'] ?? '').toString(),
      accountName: (json['accountName'] ?? '').toString(),
      accountNumber: (json['accountNumber'] ?? '').toString(),
      ifscCode: (json['ifscCode'] ?? '').toString(),
      createdAt: DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

