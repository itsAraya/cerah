import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_colors.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/core/utils/currency_formatter.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const fixedNow = 1700000000000;

  Widget buildTestApp({
    required AppDatabase db,
    required RecalculationEngine engine,
    required FinanceRepository repo,
    int nowTimestamp = fixedNow,
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recalculationEngineProvider.overrideWithValue(engine),
        financeRepositoryProvider.overrideWithValue(repo),
        currentTimeProvider.overrideWithValue(nowTimestamp),
        transactionClockProvider.overrideWithValue(() => nowTimestamp),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: const HomeScreen(),
      ),
    );
  }

  Future<void> scrollAndTap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  test('RupiahInputFormatter clamps input to 12 digits and parses pure int', () {
    const formatter = RupiahInputFormatter();
    final formatted = formatter.formatEditUpdate(
      TextEditingValue.empty,
      const TextEditingValue(text: '123456789012999'),
    );
    expect(formatted.text, equals('123.456.789.012'));
    expect(CurrencyFormatter.parseRupiah(formatted.text), equals(123456789012));
  });

  testWidgets(
      'Quick-Add flow: Pemasukan Utama (LIQUID only), Pengeluaran Harian, Belanja PayLater, dan Pelunasan PayLater',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    // Tambah 1 pocket kewajiban rutin: Kirim Kakak target Rp 200.000
    await repo.createPocket(
      const PocketModel(
        id: 'pocket_kirim_kakak',
        name: 'Kirim Kakak',
        icon: 'family_restroom',
        behaviorType: 'FIXED_COMMITMENT',
        targetAmount: 200000,
        allocatedAmount: 0,
        allocationRule: 'AUTO_BY_CYCLE',
        isActive: true,
      ),
    );

    await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
    await tester.pumpAndSettle();

    // ---------------------------------------------------------
    // 1. PEMASUKAN UTAMA (Rp 500.000) via Quick-Add
    // ---------------------------------------------------------
    await tester.tap(find.byKey(const Key('btn_quick_add')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tab_type_income')));
    await tester.pumpAndSettle();

    // Verifikasi akun LIABILITY (Shopee PayLater) TIDAK tampil pada tab INCOME
    expect(find.byKey(const Key('chip_account_account_bank_jago')), findsOneWidget);
    expect(find.byKey(const Key('chip_account_account_gopay')), findsOneWidget);
    expect(find.byKey(const Key('chip_account_account_tunai')), findsOneWidget);
    expect(
      find.byKey(const Key('chip_account_account_shopee_paylater')),
      findsNothing,
    );

    // Default toggle Pemasukan Utama harus aktif (true)
    final switchWidget = tester.widget<SwitchListTile>(
      find.byKey(const Key('switch_primary_income')),
    );
    expect(switchWidget.value, isTrue);

    await tester.enterText(
      find.byKey(const Key('quick_add_amount_field')),
      '500000',
    );
    await tester.enterText(
      find.byKey(const Key('quick_add_note_field')),
      'Kiriman 14 Hari',
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_submit_transaction')));

    // Siklus 14 hari -> Kirim Kakak terpotong 50% (Rp 100.000)
    // Main_Safe_To_Spend = 500.000 - 100.000 = 400.000
    // Daily_Spending_Limit = 400.000 ~/ 14 = 28.571
    expect(find.text('Rp 400.000'), findsOneWidget);
    expect(find.text('Batas aman hari ini: Rp 28.571 / hari'), findsOneWidget);
    expect(find.text('Total Saldo Bank: Rp 500.000'), findsOneWidget);
    expect(find.text('Terkunci di Pocket: Rp 100.000'), findsOneWidget);
    expect(find.text('Kiriman 14 Hari'), findsOneWidget);

    // ---------------------------------------------------------
    // 2. PENGELUARAN HARIAN ("Tahu Walik" Rp 25.000, Main Pocket)
    // ---------------------------------------------------------
    await tester.tap(find.byKey(const Key('btn_quick_add')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('quick_add_amount_field')),
      '25000',
    );
    await tester.enterText(
      find.byKey(const Key('quick_add_note_field')),
      'Tahu Walik',
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_submit_transaction')));

    // Safe-to-Spend turun 25.000 -> Rp 375.000
    expect(find.text('Rp 375.000'), findsOneWidget);
    expect(find.text('Total Saldo Bank: Rp 475.000'), findsOneWidget);
    expect(find.text('Tahu Walik'), findsOneWidget);

    // ---------------------------------------------------------
    // 3. BELANJA PAYLATER (Rp 120.000 via Shopee PayLater, EC-07)
    // ---------------------------------------------------------
    await tester.tap(find.byKey(const Key('btn_quick_add')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('quick_add_amount_field')),
      '120000',
    );
    await tester.enterText(
      find.byKey(const Key('quick_add_note_field')),
      'Sepatu Lari',
    );
    await scrollAndTap(
      tester,
      find.byKey(const Key('chip_account_account_shopee_paylater')),
    );

    // Saat akun LIABILITY dipilih, Sumber Pocket harus tersembunyi
    expect(find.byKey(const Key('chip_pocket_main')), findsNothing);

    await scrollAndTap(tester, find.byKey(const Key('btn_submit_transaction')));

    // Total Saldo Bank tetap Rp 475.000, Terkunci di Pocket jadi 100.000 + 120.000 = 220.000
    // Main_Safe_To_Spend turun langsung menjadi Rp 255.000
    expect(find.text('Rp 255.000'), findsOneWidget);
    expect(find.text('Total Saldo Bank: Rp 475.000'), findsOneWidget);
    expect(find.text('Terkunci di Pocket: Rp 220.000'), findsOneWidget);
    expect(find.text('Cadangan PayLater'), findsOneWidget);

    // ---------------------------------------------------------
    // 4. PELUNASAN PAYLATER (TRANSFER Bank Jago -> Shopee PayLater via Cadangan PayLater)
    // ---------------------------------------------------------
    await tester.tap(find.byKey(const Key('btn_quick_add')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tab_type_transfer')));
    await tester.pumpAndSettle();

    // Otomatis mempra-pilih Shopee PayLater sebagai tujuan & Cadangan PayLater sebagai Sumber Pocket
    expect(
      find.byKey(const Key('chip_pocket_pocket_cadangan_paylater')),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('quick_add_amount_field')),
      '120000',
    );
    await tester.enterText(
      find.byKey(const Key('quick_add_note_field')),
      'Lunas PayLater',
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_submit_transaction')));

    // Bank Jago berkurang 120.000 -> Total Saldo Bank = 355.000
    // Cadangan PayLater turun ke 0 -> Terkunci di Pocket kembali ke 100.000
    // Main_Safe_To_Spend tetap stabil Rp 255.000!
    expect(find.text('Rp 255.000'), findsOneWidget);
    expect(find.text('Total Saldo Bank: Rp 355.000'), findsOneWidget);
    expect(find.text('Terkunci di Pocket: Rp 100.000'), findsOneWidget);

    final accountsAfterPay = await repo.getAccounts();
    final payLaterAcc = accountsAfterPay.firstWhere(
      (a) => a.id == 'account_shopee_paylater',
    );
    expect(payLaterAcc.balance, equals(0));

    // ---------------------------------------------------------
    // 5. TRANSFER ANTAR-DOMPET LIQUID (Bank Jago -> GoPay)
    // ---------------------------------------------------------
    await tester.tap(find.byKey(const Key('btn_quick_add')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('tab_type_transfer')));
    await tester.pumpAndSettle();

    // Pilih tujuan GoPay (LIQUID) -> Sumber Pocket harus disembunyikan
    await scrollAndTap(
      tester,
      find.byKey(const Key('chip_dest_account_account_gopay')),
    );
    expect(find.byKey(const Key('chip_pocket_main')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('quick_add_amount_field')),
      '55000',
    );
    await tester.enterText(
      find.byKey(const Key('quick_add_note_field')),
      'Isi GoPay',
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_submit_transaction')));

    // Total Saldo Bank tetap Rp 355.000 (Jago 300.000 + GoPay 55.000), Pocket tidak tersentuh
    final accountsAfterTransfer = await repo.getAccounts();
    final jago = accountsAfterTransfer.firstWhere((a) => a.id == 'account_bank_jago');
    final gopay = accountsAfterTransfer.firstWhere((a) => a.id == 'account_gopay');
    expect(jago.balance, equals(300000));
    expect(gopay.balance, equals(55000));
    expect(find.text('Rp 255.000'), findsOneWidget);

    await db.close();
  });

  testWidgets(
      'Dynamic Custom Pocket CRUD: tambah mendadak hingga defisit (EC-05), edit delta warning, validasi persen, nonaktifkan & hapus aman FK',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    // Saldo awal tunai Rp 100.000
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_initial',
        type: 'INCOME',
        amount: 100000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        merchantOrNote: 'Saldo Awal',
        isPrimaryIncome: false,
        timestamp: fixedNow,
      ),
    );

    await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
    await tester.pumpAndSettle();

    expect(find.text('Belum Ada Pocket Aktif'), findsOneWidget);

    // ---------------------------------------------------------
    // 1. TAMBAH POCKET MENDADAK HINGGA DEFISIT (EC-05)
    // ---------------------------------------------------------
    await scrollAndTap(tester, find.byKey(const Key('btn_add_pocket_empty')));
    expect(find.text('Tambah Pocket Baru'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('pocket_name_field')),
      'Servis Laptop',
    );
    await scrollAndTap(tester, find.byKey(const Key('pocket_icon_build')));
    await scrollAndTap(
      tester,
      find.byKey(const Key('pocket_behavior_FIXED_COMMITMENT')),
    );
    await tester.enterText(
      find.byKey(const Key('pocket_target_field')),
      '150000',
    );
    await tester.enterText(
      find.byKey(const Key('pocket_allocated_field')),
      '150000',
    );
    await tester.pumpAndSettle();

    // Live deficit warning tampil di dalam sheet (-Rp 50.000)
    expect(find.byKey(const Key('pocket_deficit_warning')), findsOneWidget);
    expect(find.textContaining('-Rp 50.000'), findsOneWidget);

    // Validasi CUSTOM_PERCENTAGE menolak > 100
    await scrollAndTap(
      tester,
      find.byKey(const Key('pocket_rule_CUSTOM_PERCENTAGE')),
    );
    await tester.enterText(
      find.byKey(const Key('pocket_custom_split_field')),
      '150',
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_save_pocket')));
    expect(
      find.text('Persentase kustom harus berada di antara 1 sampai 100%.'),
      findsOneWidget,
    );

    // Kembalikan ke AUTO_BY_CYCLE lalu simpan
    await scrollAndTap(
      tester,
      find.byKey(const Key('pocket_rule_AUTO_BY_CYCLE')),
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_save_pocket')));

    // Verifikasi HomeScreen langsung menampilkan state DEFISIT merah
    expect(find.text('DEFISIT ANGGARAN'), findsOneWidget);
    expect(find.text('-Rp 50.000'), findsOneWidget);
    expect(find.text('Batas aman hari ini: Rp 0 / hari'), findsOneWidget);
    expect(find.text('Servis Laptop'), findsOneWidget);

    final heroContainer = tester.widget<Container>(
      find.byKey(const Key('hero_safe_to_spend_card')),
    );
    final decoration = heroContainer.decoration as BoxDecoration;
    expect(decoration.color, equals(AppColors.deficitBackground));

    // ---------------------------------------------------------
    // 2. EDIT POCKET: delta live warning & pulihkan saldo positif
    // ---------------------------------------------------------
    final pockets = await repo.getPockets();
    final laptopPocket = pockets.first;

    // Catat 1 transaksi yang mereferensikan pocket ini untuk uji keamanan FK saat delete nanti
    await repo.recordTransaction(
      TransactionModel(
        id: 'tx_laptop_dp',
        type: 'EXPENSE',
        amount: 10000,
        accountId: 'account_bank_jago',
        pocketId: laptopPocket.id,
        categoryId: 'cat_belanja',
        merchantOrNote: 'DP Servis',
        timestamp: fixedNow + 1000,
      ),
    );
    await tester.pumpAndSettle();
    // Saldo Bank Jago = 90.000, Pocket = 140.000 -> SafeToSpend tetap -50.000

    await scrollAndTap(
      tester,
      find.byKey(Key('pocket_card_${laptopPocket.id}')),
    );
    expect(find.text('Edit Pocket'), findsOneWidget);

    // Turunkan dana terkunci menjadi Rp 40.000 -> proyeksi SafeToSpend = -50.000 + 140.000 - 40.000 = +50.000 (tidak defisit!)
    await tester.enterText(
      find.byKey(const Key('pocket_name_field')),
      'Servis Urgent',
    );
    await tester.enterText(
      find.byKey(const Key('pocket_allocated_field')),
      '40000',
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pocket_deficit_warning')), findsNothing);

    await scrollAndTap(tester, find.byKey(const Key('btn_save_pocket')));

    // HomeScreen kembali normal (Uang Bebas Pakai = Rp 50.000)
    expect(find.text('Uang Bebas Pakai'), findsOneWidget);
    expect(find.text('Rp 50.000'), findsOneWidget);
    expect(find.text('Servis Urgent'), findsOneWidget);

    // ---------------------------------------------------------
    // 3. HAPUS POCKET YANG PERNAH DIPAKAI TRANSAKSI (FK SAFE)
    // ---------------------------------------------------------
    await scrollAndTap(
      tester,
      find.byKey(Key('pocket_card_${laptopPocket.id}')),
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_delete_pocket')));
    await tester.tap(find.byKey(const Key('btn_confirm_delete_pocket')));
    await tester.pumpAndSettle();

    // Pocket terhapus, transaksi riwayat tetap ada, Safe-to-Spend kembali ke Rp 90.000
    expect(find.text('Servis Urgent'), findsNothing);
    expect(find.text('Belum Ada Pocket Aktif'), findsOneWidget);
    expect(find.text('Rp 90.000'), findsOneWidget);

    // ---------------------------------------------------------
    // 4. TAMBAH & NONAKTIFKAN POCKET
    // ---------------------------------------------------------
    await scrollAndTap(tester, find.byKey(const Key('btn_add_pocket_empty')));
    await tester.enterText(
      find.byKey(const Key('pocket_name_field')),
      'Dana Liburan',
    );
    await tester.enterText(
      find.byKey(const Key('pocket_allocated_field')),
      '30000',
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_save_pocket')));
    expect(find.text('Dana Liburan'), findsOneWidget);
    expect(find.text('Rp 60.000'), findsOneWidget);

    final activePockets = await repo.getPockets();
    final liburanPocket = activePockets.first;

    await scrollAndTap(
      tester,
      find.byKey(Key('pocket_card_${liburanPocket.id}')),
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_deactivate_pocket')));

    // Pocket dinonaktifkan -> hilang dari grid aktif & saldo pulih ke Rp 90.000
    expect(find.text('Dana Liburan'), findsNothing);
    expect(find.text('Belum Ada Pocket Aktif'), findsOneWidget);
    expect(find.text('Rp 90.000'), findsOneWidget);

    await db.close();
  });
}
