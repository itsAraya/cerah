class CycleSettingsModel {
  final int id;
  final int cycleDurationDays;
  final String triggerMode; // 'EVENT_DRIVEN' | 'FIXED_DATE'
  final int? fixedDayOfMonth;
  final int activeCycleStart; // Unix timestamp ms
  final int activeCycleEnd; // Unix timestamp ms

  const CycleSettingsModel({
    required this.id,
    this.cycleDurationDays = 14,
    this.triggerMode = 'EVENT_DRIVEN',
    this.fixedDayOfMonth,
    required this.activeCycleStart,
    required this.activeCycleEnd,
  });

  CycleSettingsModel copyWith({
    int? id,
    int? cycleDurationDays,
    String? triggerMode,
    int? fixedDayOfMonth,
    bool clearFixedDayOfMonth = false,
    int? activeCycleStart,
    int? activeCycleEnd,
  }) {
    return CycleSettingsModel(
      id: id ?? this.id,
      cycleDurationDays: cycleDurationDays ?? this.cycleDurationDays,
      triggerMode: triggerMode ?? this.triggerMode,
      fixedDayOfMonth: clearFixedDayOfMonth
          ? null
          : (fixedDayOfMonth ?? this.fixedDayOfMonth),
      activeCycleStart: activeCycleStart ?? this.activeCycleStart,
      activeCycleEnd: activeCycleEnd ?? this.activeCycleEnd,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CycleSettingsModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          cycleDurationDays == other.cycleDurationDays &&
          triggerMode == other.triggerMode &&
          fixedDayOfMonth == other.fixedDayOfMonth &&
          activeCycleStart == other.activeCycleStart &&
          activeCycleEnd == other.activeCycleEnd;

  @override
  int get hashCode =>
      id.hashCode ^
      cycleDurationDays.hashCode ^
      triggerMode.hashCode ^
      fixedDayOfMonth.hashCode ^
      activeCycleStart.hashCode ^
      activeCycleEnd.hashCode;
}
