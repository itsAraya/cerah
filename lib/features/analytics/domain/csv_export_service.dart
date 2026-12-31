import '../../../core/models/account_model.dart';
import '../../../core/models/category_model.dart';
import '../../../core/models/pocket_model.dart';
import '../../../core/models/transaction_model.dart';

enum CsvExportPeriod {
  weekly(label: '1 Minggu', fileSlug: 'mingguan', days: 7),
  monthly(label: '1 Bulan', fileSlug: 'bulanan', days: 30),
  yearly(label: '1 Tahun', fileSlug: 'tahunan', days: 365),
  all(label: 'Semua Data', fileSlug: 'semua', days: null);

  final String label;
  final String fileSlug;
  final int? days;

  const CsvExportPeriod({
    required this.label,
    required this.fileSlug,
    required this.days,
  });
}

class CsvExportService {
  static const int msPerDay = 86400000;

  static const String csvHeader =
      'date,time,type,amount_idr,signed_cashflow_idr,category,account,account_type,destination_account,pocket,is_primary_income,merchant_or_note,note,location';

  const CsvExportService();

  /// Escape field teks mengikuti standar RFC 4180:
  /// Jika mengandung koma (`,`), tanda kutip (`"`), atau baris baru (`\n`/`\r`),
  /// gandakan tanda kutip menjadi `""` dan bungkus seluruh string dengan `"..."`.
  static String escapeCsvField(String value) {
    final needsQuotes = value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r');
    if (!needsQuotes) {
      return value;
    }
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }

  /// Menyaring transaksi berdasarkan [period] dan [nowTimestamp],
  /// lalu mengurutkannya secara kronologis (tertua -> terbaru).
  List<TransactionModel> filterTransactions({
    required List<TransactionModel> transactions,
    required CsvExportPeriod period,
    required int nowTimestamp,
  }) {
    final int? cutoffMs = period.days != null
        ? nowTimestamp - (period.days! * msPerDay)
        : null;

    final filtered = <TransactionModel>[];
    for (final tx in transactions) {
      if (cutoffMs != null) {
        if (tx.timestamp < cutoffMs || tx.timestamp > nowTimestamp) {
          continue;
        }
      }
      filtered.add(tx);
    }

    filtered.sort((a, b) {
      final cmp = a.timestamp.compareTo(b.timestamp);
      if (cmp != 0) return cmp;
      return a.id.compareTo(b.id);
    });

    return filtered;
  }

  /// Menghasilkan nama file CSV informatif:
  /// `cerah_transaksi_<mingguan|bulanan|tahunan|semua>_YYYYMMDD.csv`
  String buildFileName({
    required CsvExportPeriod period,
    required int nowTimestamp,
  }) {
    final dt = DateTime.fromMillisecondsSinceEpoch(nowTimestamp);
    final yyyy = dt.year.toString().padLeft(4, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final dd = dt.day.toString().padLeft(2, '0');
    return 'cerah_transaksi_${period.fileSlug}_$yyyy$mm$dd.csv';
  }

  /// Membangun string CSV RFC 4180 yang ramah analisis AI & Python/Pandas/Excel.
  String generateCsv({
    required List<TransactionModel> transactions,
    required List<AccountModel> accounts,
    required List<PocketModel> pockets,
    required List<CategoryModel> categories,
    required CsvExportPeriod period,
    required int nowTimestamp,
  }) {
    final filtered = filterTransactions(
      transactions: transactions,
      period: period,
      nowTimestamp: nowTimestamp,
    );

    final accountsById = <String, AccountModel>{
      for (final a in accounts) a.id: a,
    };
    final pocketsById = <String, PocketModel>{
      for (final p in pockets) p.id: p,
    };
    final categoriesById = <String, CategoryModel>{
      for (final c in categories) c.id: c,
    };

    final buffer = StringBuffer()..writeln(csvHeader);

    for (final tx in filtered) {
      final dt = DateTime.fromMillisecondsSinceEpoch(tx.timestamp);
      final dateStr =
          '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
      final timeStr =
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

      final int signedCashflow;
      if (tx.type == 'INCOME') {
        signedCashflow = tx.amount;
      } else if (tx.type == 'EXPENSE') {
        signedCashflow = -tx.amount;
      } else {
        signedCashflow = 0;
      }

      final categoryName = categoriesById[tx.categoryId]?.name ?? 'Lainnya';
      final account = accountsById[tx.accountId];
      final accountName = account?.name ?? 'Akun';
      final accountType = account?.type ?? 'LIQUID';
      final destinationAccountName =
          (tx.type == 'TRANSFER' && tx.destinationAccountId != null)
              ? (accountsById[tx.destinationAccountId!]?.name ?? '')
              : '';
      final pocketName = tx.pocketId == null
          ? 'Main Pocket'
          : (pocketsById[tx.pocketId!]?.name ?? 'Main Pocket');
      final isPrimaryIncomeStr = tx.isPrimaryIncome ? 'true' : 'false';
      final merchantStr = tx.merchantOrNote ?? '';
      final noteStr = tx.note ?? '';
      final locationStr = tx.location ?? '';

      final row = [
        dateStr,
        timeStr,
        tx.type,
        tx.amount.toString(),
        signedCashflow.toString(),
        escapeCsvField(categoryName),
        escapeCsvField(accountName),
        accountType,
        escapeCsvField(destinationAccountName),
        escapeCsvField(pocketName),
        isPrimaryIncomeStr,
        escapeCsvField(merchantStr),
        escapeCsvField(noteStr),
        escapeCsvField(locationStr),
      ].join(',');

      buffer.writeln(row);
    }

    return buffer.toString();
  }
}
