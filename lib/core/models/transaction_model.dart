class TransactionModel {
  static const String balanceAdjustmentIdPrefix = 'tx_adj_';

  final String id;
  final String type; // 'INCOME' | 'EXPENSE' | 'TRANSFER'
  final int amount;
  final String accountId;
  final String? destinationAccountId;
  final String? pocketId;
  final String categoryId;
  final String? merchantOrNote;
  final String? note;
  final String? location;
  final bool isPrimaryIncome;
  final int timestamp; // Unix timestamp ms

  const TransactionModel({
    required this.id,
    required this.type,
    required this.amount,
    required this.accountId,
    this.destinationAccountId,
    this.pocketId,
    required this.categoryId,
    this.merchantOrNote,
    this.note,
    this.location,
    this.isPrimaryIncome = false,
    required this.timestamp,
  });

  /// True jika transaksi ini dibuat oleh fitur Penyesuaian Saldo (Reconcile).
  bool get isBalanceAdjustment => id.startsWith(balanceAdjustmentIdPrefix);

  TransactionModel copyWith({
    String? id,
    String? type,
    int? amount,
    String? accountId,
    String? destinationAccountId,
    bool clearDestinationAccountId = false,
    String? pocketId,
    bool clearPocketId = false,
    String? categoryId,
    String? merchantOrNote,
    bool clearMerchantOrNote = false,
    String? note,
    bool clearNote = false,
    String? location,
    bool clearLocation = false,
    bool? isPrimaryIncome,
    int? timestamp,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      accountId: accountId ?? this.accountId,
      destinationAccountId: clearDestinationAccountId
          ? null
          : (destinationAccountId ?? this.destinationAccountId),
      pocketId: clearPocketId ? null : (pocketId ?? this.pocketId),
      categoryId: categoryId ?? this.categoryId,
      merchantOrNote: clearMerchantOrNote
          ? null
          : (merchantOrNote ?? this.merchantOrNote),
      note: clearNote ? null : (note ?? this.note),
      location: clearLocation ? null : (location ?? this.location),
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
          destinationAccountId == other.destinationAccountId &&
          pocketId == other.pocketId &&
          categoryId == other.categoryId &&
          merchantOrNote == other.merchantOrNote &&
          note == other.note &&
          location == other.location &&
          isPrimaryIncome == other.isPrimaryIncome &&
          timestamp == other.timestamp;

  @override
  int get hashCode =>
      id.hashCode ^
      type.hashCode ^
      amount.hashCode ^
      accountId.hashCode ^
      destinationAccountId.hashCode ^
      pocketId.hashCode ^
      categoryId.hashCode ^
      merchantOrNote.hashCode ^
      note.hashCode ^
      location.hashCode ^
      isPrimaryIncome.hashCode ^
      timestamp.hashCode;
}
