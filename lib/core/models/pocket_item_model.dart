import 'pocket_model.dart';

/// Item rincian barang / kebutuhan di dalam sebuah Pocket (mis. Monthly Utils:
/// Sabun tiap 2 minggu, Shampoo tiap 1 bulan).
///
/// Seluruh nominal harga murni menggunakan `int` (Rupiah, dilarang `double`).
class PocketItemModel {
  static const int msPerDay = 86400000;

  final String id;
  final String pocketId;
  final String name;
  final int amount;
  final int lifespanValue;
  final String lifespanUnit; // 'DAY' | 'WEEK' | 'MONTH' | 'YEAR'
  final int lastRestockedAt; // Unix timestamp ms
  final int nextDueAt; // Unix timestamp ms
  final bool isDueBilled;
  final int createdAt; // Unix timestamp ms

  const PocketItemModel({
    required this.id,
    required this.pocketId,
    required this.name,
    required this.amount,
    this.lifespanValue = 1,
    this.lifespanUnit = PocketModel.periodUnitMonth,
    required this.lastRestockedAt,
    required this.nextDueAt,
    this.isDueBilled = false,
    required this.createdAt,
  });

  /// Menghitung durasi masa pakai dalam jumlah hari (100% `int` murni).
  static int lifespanToDays(int value, String unit) {
    final safeValue = value < 1 ? 1 : value;
    switch (unit.trim().toUpperCase()) {
      case PocketModel.periodUnitDay:
        return safeValue;
      case PocketModel.periodUnitWeek:
        return safeValue * 7;
      case PocketModel.periodUnitMonth:
        return safeValue * 30;
      case PocketModel.periodUnitYear:
        return safeValue * 365;
      default:
        return safeValue * 30;
    }
  }

  /// Menghitung timestamp jatuh tempo berikutnya (`nextDueAt`) berdasarkan
  /// [fromTimestampMs], [lifespanValue], dan [lifespanUnit] secara deterministik.
  static int computeNextDueAt({
    required int fromTimestampMs,
    required int lifespanValue,
    required String lifespanUnit,
  }) {
    final safeValue = lifespanValue < 1 ? 1 : lifespanValue;
    final unit = lifespanUnit.trim().toUpperCase();
    if (unit == PocketModel.periodUnitMonth ||
        unit == PocketModel.periodUnitYear) {
      final base = DateTime.fromMillisecondsSinceEpoch(fromTimestampMs);
      final targetYear =
          unit == PocketModel.periodUnitYear ? base.year + safeValue : base.year;
      final rawMonth =
          unit == PocketModel.periodUnitMonth ? base.month + safeValue : base.month;
      final normalizedFirst = DateTime(targetYear, rawMonth, 1);
      final maxDay =
          DateTime(normalizedFirst.year, normalizedFirst.month + 1, 0).day;
      final safeDay = base.day > maxDay ? maxDay : base.day;
      return DateTime(
        normalizedFirst.year,
        normalizedFirst.month,
        safeDay,
        base.hour,
        base.minute,
        base.second,
        base.millisecond,
      ).millisecondsSinceEpoch;
    }

    final days = lifespanToDays(safeValue, unit);
    return fromTimestampMs + (days * msPerDay);
  }

  int get lifespanDays => lifespanToDays(lifespanValue, lifespanUnit);

  bool isDueAt(int nowTimestampMs) => isDueBilled || nowTimestampMs >= nextDueAt;

  /// Sisa hari menuju habis masa pakai (`<= 0` berarti sudah jatuh tempo).
  int remainingDaysAt(int nowTimestampMs) {
    final diffMs = nextDueAt - nowTimestampMs;
    if (diffMs <= 0) return 0;
    return (diffMs + msPerDay - 1) ~/ msPerDay;
  }

  PocketItemModel copyWith({
    String? id,
    String? pocketId,
    String? name,
    int? amount,
    int? lifespanValue,
    String? lifespanUnit,
    int? lastRestockedAt,
    int? nextDueAt,
    bool? isDueBilled,
    int? createdAt,
  }) {
    return PocketItemModel(
      id: id ?? this.id,
      pocketId: pocketId ?? this.pocketId,
      name: name ?? this.name,
      amount: amount ?? this.amount,
      lifespanValue: lifespanValue ?? this.lifespanValue,
      lifespanUnit: lifespanUnit ?? this.lifespanUnit,
      lastRestockedAt: lastRestockedAt ?? this.lastRestockedAt,
      nextDueAt: nextDueAt ?? this.nextDueAt,
      isDueBilled: isDueBilled ?? this.isDueBilled,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PocketItemModel &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          pocketId == other.pocketId &&
          name == other.name &&
          amount == other.amount &&
          lifespanValue == other.lifespanValue &&
          lifespanUnit == other.lifespanUnit &&
          lastRestockedAt == other.lastRestockedAt &&
          nextDueAt == other.nextDueAt &&
          isDueBilled == other.isDueBilled &&
          createdAt == other.createdAt;

  @override
  int get hashCode =>
      id.hashCode ^
      pocketId.hashCode ^
      name.hashCode ^
      amount.hashCode ^
      lifespanValue.hashCode ^
      lifespanUnit.hashCode ^
      lastRestockedAt.hashCode ^
      nextDueAt.hashCode ^
      isDueBilled.hashCode ^
      createdAt.hashCode;
}
