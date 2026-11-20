import 'dart:math';

class ReceivableParticipantModel {
  final String id;
  final String pocketId;
  final String name;
  final int shareAmount;
  final int paidAmount;
  final bool isMe;
  final String? itemSummary;
  final int createdAt;

  const ReceivableParticipantModel({
    required this.id,
    required this.pocketId,
    required this.name,
    required this.shareAmount,
    this.paidAmount = 0,
    this.isMe = false,
    this.itemSummary,
    required this.createdAt,
  });

  int get remainingAmount => max(0, shareAmount - paidAmount);

  bool get isSettled => isMe || remainingAmount <= 0;

  bool get isPartiallyPaid => !isMe && paidAmount > 0 && remainingAmount > 0;

  ReceivableParticipantModel copyWith({
    String? id,
    String? pocketId,
    String? name,
    int? shareAmount,
    int? paidAmount,
    bool? isMe,
    String? itemSummary,
    bool clearItemSummary = false,
    int? createdAt,
  }) {
    return ReceivableParticipantModel(
      id: id ?? this.id,
      pocketId: pocketId ?? this.pocketId,
      name: name ?? this.name,
      shareAmount: shareAmount ?? this.shareAmount,
      paidAmount: paidAmount ?? this.paidAmount,
      isMe: isMe ?? this.isMe,
      itemSummary:
          clearItemSummary ? null : (itemSummary ?? this.itemSummary),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReceivableParticipantModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          pocketId == other.pocketId &&
          name == other.name &&
          shareAmount == other.shareAmount &&
          paidAmount == other.paidAmount &&
          isMe == other.isMe &&
          itemSummary == other.itemSummary &&
          createdAt == other.createdAt;

  @override
  int get hashCode =>
      id.hashCode ^
      pocketId.hashCode ^
      name.hashCode ^
      shareAmount.hashCode ^
      paidAmount.hashCode ^
      isMe.hashCode ^
      itemSummary.hashCode ^
      createdAt.hashCode;
}
