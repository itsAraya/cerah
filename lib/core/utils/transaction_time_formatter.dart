/// Helper murni (Pure Dart) untuk memformat timestamp Unix (ms) transaksi
/// ke label tanggal & jam dwibahasa (ID/EN) secara deterministik.
class TransactionTimeFormatter {
  const TransactionTimeFormatter._();

  static const List<String> _shortMonthsId = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static const List<String> _shortMonthsEn = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String _shortMonthName(int month, {required bool isEn}) {
    final index = (month - 1).clamp(0, 11);
    return isEn ? _shortMonthsEn[index] : _shortMonthsId[index];
  }

  static String _formatHourMinute(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  /// Memformat waktu transaksi relatif terhadap [nowTimestampMs] untuk daftar riwayat:
  /// - Hari sama: `Hari ini • HH:mm` (ID) / `Today • HH:mm` (EN)
  /// - Kemarin: `Kemarin • HH:mm` (ID) / `Yesterday • HH:mm` (EN)
  /// - Tahun sama: `22 Nov • HH:mm`
  /// - Tahun berbeda: `22 Nov 2025 • HH:mm`
  static String formatTransactionTimestamp({
    required int timestampMs,
    required int nowTimestampMs,
    required bool isEn,
  }) {
    final tx = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final now = DateTime.fromMillisecondsSinceEpoch(nowTimestampMs);

    final txDate = DateTime(tx.year, tx.month, tx.day);
    final todayDate = DateTime(now.year, now.month, now.day);
    final yesterdayDate = DateTime(now.year, now.month, now.day - 1);
    final hhmm = _formatHourMinute(tx);

    if (txDate == todayDate) {
      return isEn ? 'Today • $hhmm' : 'Hari ini • $hhmm';
    }
    if (txDate == yesterdayDate) {
      return isEn ? 'Yesterday • $hhmm' : 'Kemarin • $hhmm';
    }

    final month = _shortMonthName(tx.month, isEn: isEn);
    if (tx.year == now.year) {
      return '${tx.day} $month • $hhmm';
    }
    return '${tx.day} $month ${tx.year} • $hhmm';
  }

  /// Memformat jam saja (`HH:mm`) untuk item transaksi di dalam grup tanggal.
  static String formatTimeOnly(int timestampMs) {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    return _formatHourMinute(dt);
  }

  /// Memformat header grup tanggal untuk halaman Riwayat Transaksi:
  /// - Hari sama: `Hari ini` (ID) / `Today` (EN)
  /// - Kemarin: `Kemarin` (ID) / `Yesterday` (EN)
  /// - Tanggal lainnya: tanggal lengkap (`21 Nov 2026`)
  static String formatDateGroupHeader({
    required int timestampMs,
    required int nowTimestampMs,
    required bool isEn,
  }) {
    final tx = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final now = DateTime.fromMillisecondsSinceEpoch(nowTimestampMs);

    final txDate = DateTime(tx.year, tx.month, tx.day);
    final todayDate = DateTime(now.year, now.month, now.day);
    final yesterdayDate = DateTime(now.year, now.month, now.day - 1);

    if (txDate == todayDate) {
      return isEn ? 'Today' : 'Hari ini';
    }
    if (txDate == yesterdayDate) {
      return isEn ? 'Yesterday' : 'Kemarin';
    }

    final month = _shortMonthName(tx.month, isEn: isEn);
    return '${tx.day} $month ${tx.year}';
  }

  /// Format ringkas tanggal & jam untuk tombol pemilih waktu di Quick-Add
  /// (misal `22 Nov, 04:02`, atau menyertakan tahun `22 Nov 2025, 04:02` bila
  /// [nowTimestampMs] diberikan dan tahunnya berbeda).
  static String formatPickerDateTime({
    required int timestampMs,
    required bool isEn,
    int? nowTimestampMs,
  }) {
    final dt = DateTime.fromMillisecondsSinceEpoch(timestampMs);
    final month = _shortMonthName(dt.month, isEn: isEn);
    final hhmm = _formatHourMinute(dt);

    if (nowTimestampMs != null) {
      final now = DateTime.fromMillisecondsSinceEpoch(nowTimestampMs);
      if (dt.year != now.year) {
        return '${dt.day} $month ${dt.year}, $hhmm';
      }
    }
    return '${dt.day} $month, $hhmm';
  }
}
