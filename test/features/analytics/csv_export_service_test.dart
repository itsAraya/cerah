import 'package:cerah/core/models/account_model.dart';
import 'package:cerah/core/models/category_model.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/features/analytics/domain/csv_export_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = CsvExportService();

  const accounts = [
    AccountModel(
      id: 'acc_jago',
      name: 'Bank Jago',
      type: 'LIQUID',
      balance: 2000000,
    ),
    AccountModel(
      id: 'acc_spaylater',
      name: 'Shopee PayLater, Cicilan',
      type: 'LIABILITY',
      balance: 300000,
    ),
  ];

  const pockets = [
    PocketModel(
      id: 'pocket_kakak',
      name: 'Kirim "Kakak"',
      icon: 'family_restroom',
      behaviorType: 'FIXED_COMMITMENT',
      targetAmount: 200000,
      allocatedAmount: 100000,
      allocationRule: 'AUTO_BY_CYCLE',
      isActive: true,
    ),
  ];

  const categories = [
    CategoryModel(
      id: 'cat_gaji',
      name: 'Gaji',
      type: 'INCOME',
      icon: 'payments',
    ),
    CategoryModel(
      id: 'cat_makan',
      name: 'Makan, Jajan & Kopi',
      type: 'EXPENSE',
      icon: 'restaurant',
    ),
    CategoryModel(
      id: 'cat_cicilan',
      name: 'Cicilan',
      type: 'EXPENSE',
      icon: 'receipt_long',
    ),
  ];

  test('buildFileName generates cerah_transaksi_<slug>_YYYYMMDD.csv', () {
    final ts = DateTime(2026, 11, 19, 18, 30).millisecondsSinceEpoch;
    expect(
      service.buildFileName(period: CsvExportPeriod.weekly, nowTimestamp: ts),
      equals('cerah_transaksi_mingguan_20261119.csv'),
    );
    expect(
      service.buildFileName(period: CsvExportPeriod.monthly, nowTimestamp: ts),
      equals('cerah_transaksi_bulanan_20261119.csv'),
    );
    expect(
      service.buildFileName(period: CsvExportPeriod.yearly, nowTimestamp: ts),
      equals('cerah_transaksi_tahunan_20261119.csv'),
    );
    expect(
      service.buildFileName(period: CsvExportPeriod.all, nowTimestamp: ts),
      equals('cerah_transaksi_semua_20261119.csv'),
    );
  });

  test('filterTransactions filters 1 Minggu (7d), 1 Bulan (30d), 1 Tahun (365d), and Semua Data in chronological order', () {
    final now = DateTime(2026, 11, 19, 12, 0).millisecondsSinceEpoch;
    const day = CsvExportService.msPerDay;

    final tx2YearsAgo = TransactionModel(
      id: 'tx_400d',
      type: 'INCOME',
      amount: 1000000,
      accountId: 'acc_jago',
      categoryId: 'cat_gaji',
      timestamp: now - (400 * day),
    );
    final tx100DaysAgo = TransactionModel(
      id: 'tx_100d',
      type: 'EXPENSE',
      amount: 200000,
      accountId: 'acc_jago',
      categoryId: 'cat_makan',
      timestamp: now - (100 * day),
    );
    final tx20DaysAgo = TransactionModel(
      id: 'tx_20d',
      type: 'EXPENSE',
      amount: 50000,
      accountId: 'acc_jago',
      categoryId: 'cat_makan',
      timestamp: now - (20 * day),
    );
    final tx3DaysAgo = TransactionModel(
      id: 'tx_3d',
      type: 'INCOME',
      amount: 500000,
      accountId: 'acc_jago',
      categoryId: 'cat_gaji',
      timestamp: now - (3 * day),
    );

    // Masukkan secara acak untuk menguji pengurutan kronologis
    final allTxs = [tx3DaysAgo, tx2YearsAgo, tx20DaysAgo, tx100DaysAgo];

    final weekly = service.filterTransactions(
      transactions: allTxs,
      period: CsvExportPeriod.weekly,
      nowTimestamp: now,
    );
    expect(weekly.map((t) => t.id).toList(), equals(['tx_3d']));

    final monthly = service.filterTransactions(
      transactions: allTxs,
      period: CsvExportPeriod.monthly,
      nowTimestamp: now,
    );
    expect(monthly.map((t) => t.id).toList(), equals(['tx_20d', 'tx_3d']));

    final yearly = service.filterTransactions(
      transactions: allTxs,
      period: CsvExportPeriod.yearly,
      nowTimestamp: now,
    );
    expect(
      yearly.map((t) => t.id).toList(),
      equals(['tx_100d', 'tx_20d', 'tx_3d']),
    );

    final all = service.filterTransactions(
      transactions: allTxs,
      period: CsvExportPeriod.all,
      nowTimestamp: now,
    );
    expect(
      all.map((t) => t.id).toList(),
      equals(['tx_400d', 'tx_100d', 'tx_20d', 'tx_3d']),
    );
  });

  test('generateCsv formats signed_cashflow_idr, Main Pocket fallback, and RFC-4180 escaping on all text columns', () {
    final t1 = DateTime(2026, 11, 10, 9, 5).millisecondsSinceEpoch;
    final t2 = DateTime(2026, 11, 11, 13, 30).millisecondsSinceEpoch;
    final t3 = DateTime(2026, 11, 12, 19, 45).millisecondsSinceEpoch;

    final transactions = [
      TransactionModel(
        id: 'tx_1_income',
        type: 'INCOME',
        amount: 2500000,
        accountId: 'acc_jago',
        pocketId: null, // Harus dipetakan ke Main Pocket
        categoryId: 'cat_gaji',
        merchantOrNote: 'Gaji Bulanan',
        isPrimaryIncome: true,
        timestamp: t1,
      ),
      TransactionModel(
        id: 'tx_2_expense_escaped',
        type: 'EXPENSE',
        amount: 45000,
        accountId: 'acc_spaylater', // Mengandung koma: "Shopee PayLater, Cicilan"
        pocketId: 'pocket_kakak', // Mengandung kutip: 'Kirim "Kakak"'
        categoryId: 'cat_makan', // Mengandung koma: "Makan, Jajan & Kopi"
        merchantOrNote: 'Nasi Goreng, "Spesial"\nPedas',
        isPrimaryIncome: false,
        timestamp: t2,
      ),
      TransactionModel(
        id: 'tx_3_transfer',
        type: 'TRANSFER',
        amount: 100000,
        accountId: 'acc_jago',
        destinationAccountId: 'acc_spaylater', // Mengandung koma: "Shopee PayLater, Cicilan"
        pocketId: null,
        categoryId: 'cat_cicilan',
        merchantOrNote: 'Bayar PayLater',
        isPrimaryIncome: false,
        timestamp: t3,
      ),
      TransactionModel(
        id: 'tx_4_legacy_transfer',
        type: 'TRANSFER',
        amount: 50000,
        accountId: 'acc_jago',
        destinationAccountId: null,
        pocketId: null,
        categoryId: 'cat_cicilan',
        merchantOrNote: 'Topup GoPay',
        isPrimaryIncome: false,
        timestamp: t3 + 60000,
      ),
    ];

    final csv = service.generateCsv(
      transactions: transactions,
      accounts: accounts,
      pockets: pockets,
      categories: categories,
      period: CsvExportPeriod.all,
      nowTimestamp: t3 + 60000,
    );

    // Header baris pertama
    expect(
      csv.startsWith('${CsvExportService.csvHeader}\n'),
      isTrue,
    );

    // Baris 1: INCOME -> signed_cashflow_idr = 2500000 (tanpa +), destination_account kosong, pocket = Main Pocket, is_primary_income = true
    expect(
      csv,
      contains(
        '2026-11-10,09:05,INCOME,2500000,2500000,Gaji,Bank Jago,LIQUID,,Main Pocket,true,Gaji Bulanan,,\n',
      ),
    );

    // Baris 2: EXPENSE -> signed_cashflow_idr = -45000, RFC-4180 escaping pada category, account, pocket, dan merchant_or_note multiline
    expect(
      csv,
      contains(
        '2026-11-11,13:30,EXPENSE,45000,-45000,"Makan, Jajan & Kopi","Shopee PayLater, Cicilan",LIABILITY,,"Kirim ""Kakak""",false,"Nasi Goreng, ""Spesial""\nPedas",,\n',
      ),
    );

    // Baris 3: TRANSFER v4 -> signed_cashflow_idr = 0 & destination_account ter-escape RFC-4180
    expect(
      csv,
      contains(
        '2026-11-12,19:45,TRANSFER,100000,0,Cicilan,Bank Jago,LIQUID,"Shopee PayLater, Cicilan",Main Pocket,false,Bayar PayLater,,\n',
      ),
    );

    // Baris 4: TRANSFER lawas tanpa destinationAccountId -> destination_account kosong
    expect(
      csv,
      contains(
        '2026-11-12,19:46,TRANSFER,50000,0,Cicilan,Bank Jago,LIQUID,,Main Pocket,false,Topup GoPay,,\n',
      ),
    );
  });
}
