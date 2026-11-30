class PocketModel {
  static const String behaviorFixedCommitment = 'FIXED_COMMITMENT';
  static const String behaviorInstallmentReserve = 'INSTALLMENT_RESERVE';
  static const String behaviorSinkingFund = 'SINKING_FUND';
  static const String behaviorSpendingCap = 'SPENDING_CAP';
  static const String behaviorDebtPayable = 'DEBT_PAYABLE';
  static const String behaviorDebtReceivable = 'DEBT_RECEIVABLE';

  static const String periodUnitDay = 'DAY';
  static const String periodUnitWeek = 'WEEK';
  static const String periodUnitMonth = 'MONTH';
  static const String periodUnitYear = 'YEAR';

  final String id;
  final String name;
  final String icon;
  final String behaviorType; // 'FIXED_COMMITMENT' | 'INSTALLMENT_RESERVE' | 'SINKING_FUND' | 'SPENDING_CAP' | 'DEBT_PAYABLE' | 'DEBT_RECEIVABLE'
  final int targetAmount;
  final int allocatedAmount;
  final String allocationRule; // 'AUTO_BY_CYCLE' | 'CUSTOM_PERCENTAGE' | 'FIXED_PER_INCOME'
  final int customSplitValue;
  final bool isActive;
  final int billingPeriodValue;
  final String billingPeriodUnit; // 'DAY' | 'WEEK' | 'MONTH' | 'YEAR'
  final bool isRecurring;
  final bool isHidden;
  final bool isCompleted;

  const PocketModel({
    required this.id,
    required this.name,
    required this.icon,
    required this.behaviorType,
    this.targetAmount = 0,
    this.allocatedAmount = 0,
    this.allocationRule = 'AUTO_BY_CYCLE',
    this.customSplitValue = 0,
    this.isActive = true,
    this.billingPeriodValue = 1,
    this.billingPeriodUnit = periodUnitMonth,
    this.isRecurring = true,
    this.isHidden = false,
    this.isCompleted = false,
  });

  PocketModel copyWith({
    String? id,
    String? name,
    String? icon,
    String? behaviorType,
    int? targetAmount,
    int? allocatedAmount,
    String? allocationRule,
    int? customSplitValue,
    bool? isActive,
    int? billingPeriodValue,
    String? billingPeriodUnit,
    bool? isRecurring,
    bool? isHidden,
    bool? isCompleted,
  }) {
    return PocketModel(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      behaviorType: behaviorType ?? this.behaviorType,
      targetAmount: targetAmount ?? this.targetAmount,
      allocatedAmount: allocatedAmount ?? this.allocatedAmount,
      allocationRule: allocationRule ?? this.allocationRule,
      customSplitValue: customSplitValue ?? this.customSplitValue,
      isActive: isActive ?? this.isActive,
      billingPeriodValue: billingPeriodValue ?? this.billingPeriodValue,
      billingPeriodUnit: billingPeriodUnit ?? this.billingPeriodUnit,
      isRecurring: isRecurring ?? this.isRecurring,
      isHidden: isHidden ?? this.isHidden,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PocketModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          icon == other.icon &&
          behaviorType == other.behaviorType &&
          targetAmount == other.targetAmount &&
          allocatedAmount == other.allocatedAmount &&
          allocationRule == other.allocationRule &&
          customSplitValue == other.customSplitValue &&
          isActive == other.isActive &&
          billingPeriodValue == other.billingPeriodValue &&
          billingPeriodUnit == other.billingPeriodUnit &&
          isRecurring == other.isRecurring &&
          isHidden == other.isHidden &&
          isCompleted == other.isCompleted;

  @override
  int get hashCode =>
      id.hashCode ^
      name.hashCode ^
      icon.hashCode ^
      behaviorType.hashCode ^
      targetAmount.hashCode ^
      allocatedAmount.hashCode ^
      allocationRule.hashCode ^
      customSplitValue.hashCode ^
      isActive.hashCode ^
      billingPeriodValue.hashCode ^
      billingPeriodUnit.hashCode ^
      isRecurring.hashCode ^
      isHidden.hashCode ^
      isCompleted.hashCode;
}
