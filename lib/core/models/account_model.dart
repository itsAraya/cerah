class AccountModel {
  final String id;
  final String name;
  final String type; // 'LIQUID' | 'LIABILITY'
  final int balance;
  final bool isDefaultPayment;

  const AccountModel({
    required this.id,
    required this.name,
    required this.type,
    this.balance = 0,
    this.isDefaultPayment = false,
  });

  AccountModel copyWith({
    String? id,
    String? name,
    String? type,
    int? balance,
    bool? isDefaultPayment,
  }) {
    return AccountModel(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      balance: balance ?? this.balance,
      isDefaultPayment: isDefaultPayment ?? this.isDefaultPayment,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AccountModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          type == other.type &&
          balance == other.balance &&
          isDefaultPayment == other.isDefaultPayment;

  @override
  int get hashCode =>
      id.hashCode ^
      name.hashCode ^
      type.hashCode ^
      balance.hashCode ^
      isDefaultPayment.hashCode;
}
