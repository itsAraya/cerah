import 'package:cerah/core/utils/transaction_time_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TransactionTimeFormatter — formatTransactionTimestamp', () {
    final now = DateTime(2026, 11, 22, 14, 30);
    final nowMs = now.millisecondsSinceEpoch;

    test('Hari yang sama -> Hari ini • HH:mm (ID) & Today • HH:mm (EN)', () {
      final sameDayMorning = DateTime(2026, 11, 22, 4, 2).millisecondsSinceEpoch;

      expect(
        TransactionTimeFormatter.formatTransactionTimestamp(
          timestampMs: sameDayMorning,
          nowTimestampMs: nowMs,
          isEn: false,
        ),
        equals('Hari ini • 04:02'),
      );
      expect(
        TransactionTimeFormatter.formatTransactionTimestamp(
          timestampMs: sameDayMorning,
          nowTimestampMs: nowMs,
          isEn: true,
        ),
        equals('Today • 04:02'),
      );
    });

    test('Kemarin -> Kemarin • HH:mm (ID) & Yesterday • HH:mm (EN), termasuk lintas tahun', () {
      final yesterday = DateTime(2026, 11, 21, 19, 45).millisecondsSinceEpoch;

      expect(
        TransactionTimeFormatter.formatTransactionTimestamp(
          timestampMs: yesterday,
          nowTimestampMs: nowMs,
          isEn: false,
        ),
        equals('Kemarin • 19:45'),
      );
      expect(
        TransactionTimeFormatter.formatTransactionTimestamp(
          timestampMs: yesterday,
          nowTimestampMs: nowMs,
          isEn: true,
        ),
        equals('Yesterday • 19:45'),
      );

      // Lintas tahun: 1 Jan 2026 vs 31 Des 2025 -> tetap Kemarin / Yesterday
      final janFirst = DateTime(2026, 1, 1, 8, 0).millisecondsSinceEpoch;
      final decLast = DateTime(2025, 12, 31, 23, 59).millisecondsSinceEpoch;
      expect(
        TransactionTimeFormatter.formatTransactionTimestamp(
          timestampMs: decLast,
          nowTimestampMs: janFirst,
          isEn: false,
        ),
        equals('Kemarin • 23:59'),
      );
      expect(
        TransactionTimeFormatter.formatTransactionTimestamp(
          timestampMs: decLast,
          nowTimestampMs: janFirst,
          isEn: true,
        ),
        equals('Yesterday • 23:59'),
      );
    });

    test('Tanggal lain di tahun sama -> d MMM • HH:mm sesuai nama bulan singkat ID/EN', () {
      final mayDate = DateTime(2026, 5, 10, 9, 5).millisecondsSinceEpoch;
      final augDate = DateTime(2026, 8, 17, 16, 20).millisecondsSinceEpoch;
      final octDate = DateTime(2026, 10, 3, 21, 0).millisecondsSinceEpoch;

      expect(
        TransactionTimeFormatter.formatTransactionTimestamp(
          timestampMs: mayDate,
          nowTimestampMs: nowMs,
          isEn: false,
        ),
        equals('10 Mei • 09:05'),
      );
      expect(
        TransactionTimeFormatter.formatTransactionTimestamp(
          timestampMs: mayDate,
          nowTimestampMs: nowMs,
          isEn: true,
        ),
        equals('10 May • 09:05'),
      );

      expect(
        TransactionTimeFormatter.formatTransactionTimestamp(
          timestampMs: augDate,
          nowTimestampMs: nowMs,
          isEn: false,
        ),
        equals('17 Agu • 16:20'),
      );
      expect(
        TransactionTimeFormatter.formatTransactionTimestamp(
          timestampMs: augDate,
          nowTimestampMs: nowMs,
          isEn: true,
        ),
        equals('17 Aug • 16:20'),
      );

      expect(
        TransactionTimeFormatter.formatTransactionTimestamp(
          timestampMs: octDate,
          nowTimestampMs: nowMs,
          isEn: false,
        ),
        equals('3 Okt • 21:00'),
      );
      expect(
        TransactionTimeFormatter.formatTransactionTimestamp(
          timestampMs: octDate,
          nowTimestampMs: nowMs,
          isEn: true,
        ),
        equals('3 Oct • 21:00'),
      );
    });

    test('Tahun berbeda -> d MMM yyyy • HH:mm (ID & EN)', () {
      final prevYearDec = DateTime(2025, 12, 22, 4, 2).millisecondsSinceEpoch;

      expect(
        TransactionTimeFormatter.formatTransactionTimestamp(
          timestampMs: prevYearDec,
          nowTimestampMs: nowMs,
          isEn: false,
        ),
        equals('22 Des 2025 • 04:02'),
      );
      expect(
        TransactionTimeFormatter.formatTransactionTimestamp(
          timestampMs: prevYearDec,
          nowTimestampMs: nowMs,
          isEn: true,
        ),
        equals('22 Dec 2025 • 04:02'),
      );
    });
  });

  group('TransactionTimeFormatter — formatPickerDateTime', () {
    test('Memformat tanggal & jam ringkas untuk tombol pemilih waktu (ID & EN)', () {
      final dt = DateTime(2026, 11, 22, 4, 2).millisecondsSinceEpoch;
      expect(
        TransactionTimeFormatter.formatPickerDateTime(
          timestampMs: dt,
          isEn: false,
        ),
        equals('22 Nov, 04:02'),
      );
      expect(
        TransactionTimeFormatter.formatPickerDateTime(
          timestampMs: dt,
          isEn: true,
        ),
        equals('22 Nov, 04:02'),
      );

      final mayDt = DateTime(2025, 5, 8, 13, 7).millisecondsSinceEpoch;
      final now2026 = DateTime(2026, 11, 22, 4, 2).millisecondsSinceEpoch;
      expect(
        TransactionTimeFormatter.formatPickerDateTime(
          timestampMs: mayDt,
          isEn: false,
          nowTimestampMs: now2026,
        ),
        equals('8 Mei 2025, 13:07'),
      );
      expect(
        TransactionTimeFormatter.formatPickerDateTime(
          timestampMs: mayDt,
          isEn: true,
          nowTimestampMs: now2026,
        ),
        equals('8 May 2025, 13:07'),
      );
    });
  });
}
