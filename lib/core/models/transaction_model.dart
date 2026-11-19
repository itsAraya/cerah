class TransactionModel {
  final String id;
  final String type; // 'INCOME' | 'EXPENSE' | 'TRANSFER'
  final int amount;
  final String accountId;
  final String? pocketId;
  final String categoryId;
  final String? merchantOrNote;
  final bool isPrimaryIncome;
  final int timestamp; // Unix timestamp ms

  const TransactionModel({
    required this.id,
    required this.type,
    required this.amount,
    required this.accountId,
    this.pocketId,
    required this.categoryId,
    this.merchantOrNote,
    this.isPrimaryIncome = false,
    required this.timestamp,
  });

  TransactionModel copyWith({
    String? id,
    String? type,
    int? amount,
    String? accountId,
    String? pocketId,
    String? categoryId,
    String? merchantOrNote,
    bool? isPrimaryIncome,
    int? timestamp,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      accountId: accountId ?? this.accountId,
      pocketId: pocketId ?? this.pocketId,
      categoryId: categoryId ?? this.categoryId,
      merchantOrNote: merchantOrNote ?? this.merchantOrNote,
      isPrimaryIncome: isPrimaryIncome ?? this.isPrimaryIncome,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TransactionModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          type == other.type &&
          amount == other.amount &&
          accountId == other.accountId &&
          pocketId == other.pocketId &&
          categoryId == other.categoryId &&
          merchantOrNote == other.merchantOrNote &&
          isPrimaryIncome == other.isPrimaryIncome &&
          timestamp == other.timestamp;

  @override
  int get hashCode =>
      id.hashCode ^
      type.hashCode ^
      amount.hashCode ^
      accountId.hashCode ^
      pocketId.hashCode ^
      categoryId.hashCode ^
      merchantOrNote.hashCode ^
      isPrimaryIncome.hashCode ^
      timestamp.hashCode;
}
