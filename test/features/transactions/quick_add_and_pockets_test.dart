import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/localization/app_strings.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/core/preferences/app_preferences_provider.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_colors.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/core/utils/currency_formatter.dart';
import 'package:cerah/core/utils/transaction_time_formatter.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:cerah/features/transactions/presentation/widgets/quick_add_transaction_sheet.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    await tester.pumpAndSettle();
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
    await tester.tap(find.byKey(const Key('btn_open_edit_pocket')));
    await tester.pumpAndSettle();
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
    await tester.tap(find.byKey(const Key('btn_open_edit_pocket')));
    await tester.pumpAndSettle();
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
    await tester.tap(find.byKey(const Key('btn_open_edit_pocket')));
    await tester.pumpAndSettle();
    await scrollAndTap(tester, find.byKey(const Key('btn_deactivate_pocket')));

    // Pocket dinonaktifkan -> hilang dari grid aktif & saldo pulih ke Rp 90.000
    expect(find.text('Dana Liburan'), findsNothing);
    expect(find.text('Belum Ada Pocket Aktif'), findsOneWidget);
    expect(find.text('Rp 90.000'), findsOneWidget);

    await db.close();
  });

  testWidgets(
      'Tiket 3.5 flow: Buat pocket DEBT_PAYABLE (Kunci Penuh & delta edit) dan DEBT_RECEIVABLE, catat talangan, pelunasan teman di tab INCOME, dan bayar hutangku',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    // Saldo awal Bank Jago Rp 500.000
    await repo.recordTransaction(
      const TransactionModel(
        id: 'tx_seed_500k',
        type: 'INCOME',
        amount: 500000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        isPrimaryIncome: false,
        timestamp: fixedNow,
      ),
    );

    await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
    await tester.pumpAndSettle();

    // ---------------------------------------------------------
    // 1. BUAT POCKET DEBT_PAYABLE ("Hutang Budi") DENGAN TOMBOL KUNCI PENUH
    // ---------------------------------------------------------
    await scrollAndTap(tester, find.byKey(const Key('btn_add_pocket_empty')));
    await tester.enterText(
      find.byKey(const Key('pocket_name_field')),
      'Hutang Budi',
    );
    await scrollAndTap(
      tester,
      find.byKey(const Key('pocket_behavior_DEBT_PAYABLE')),
    );

    expect(find.text('Total / Sisa Hutangku'), findsOneWidget);
    expect(find.text('Dana Dikunci Sekarang'), findsOneWidget);
    expect(find.byKey(const Key('btn_lock_full_debt')), findsOneWidget);

    // Tap Kunci Penuh saat target masih kosong -> aman (tetap kosong & tidak crash)
    await scrollAndTap(tester, find.byKey(const Key('btn_lock_full_debt')));
    expect(tester.takeException(), isNull);

    // Isi target Rp 200.000 lalu tap Kunci Penuh -> alokasi otomatis terisi 200.000
    await tester.enterText(
      find.byKey(const Key('pocket_target_field')),
      '200000',
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_lock_full_debt')));

    final allocatedField = tester.widget<TextField>(
      find.byKey(const Key('pocket_allocated_field')),
    );
    expect(allocatedField.controller?.text, equals('200.000'));
    expect(find.byKey(const Key('pocket_deficit_warning')), findsNothing);

    await scrollAndTap(tester, find.byKey(const Key('btn_save_pocket')));

    // Main_Safe_To_Spend = 500.000 - 200.000 = 300.000
    expect(find.text('Rp 300.000'), findsOneWidget);
    expect(find.text('Terkunci Rp 200.000 / Sisa Rp 200.000'), findsOneWidget);

    // ---------------------------------------------------------
    // 2. BUAT POCKET DEBT_RECEIVABLE ("Talangan Andi") — TANPA TARGET & TANPA DEFICIT WARNING
    // ---------------------------------------------------------
    await scrollAndTap(tester, find.byKey(const Key('btn_add_pocket_grid')));
    await tester.enterText(
      find.byKey(const Key('pocket_name_field')),
      'Talangan Andi',
    );
    await scrollAndTap(
      tester,
      find.byKey(const Key('pocket_behavior_DEBT_RECEIVABLE')),
    );

    // Input target & allocation_rule disembunyikan
    expect(find.byKey(const Key('pocket_target_field')), findsNothing);
    expect(find.byKey(const Key('pocket_rule_AUTO_BY_CYCLE')), findsNothing);
    expect(find.text('Nominal Piutang / Talangan Saat Ini'), findsOneWidget);

    // Meski diisi Rp 900.000 (> Main_Safe_To_Spend Rp 300.000), TIDAK menampilkan deficit warning
    await tester.enterText(
      find.byKey(const Key('pocket_allocated_field')),
      '900000',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pocket_deficit_warning')), findsNothing);

    // Jika diubah ke DEBT_PAYABLE saat alokasi 900.000 -> delta warning langsung muncul!
    await scrollAndTap(
      tester,
      find.byKey(const Key('pocket_behavior_DEBT_PAYABLE')),
    );
    expect(find.byKey(const Key('pocket_deficit_warning')), findsOneWidget);

    // Kembalikan ke DEBT_RECEIVABLE dengan alokasi awal 0 (akan dicatat lewat transaksi talangan)
    await scrollAndTap(
      tester,
      find.byKey(const Key('pocket_behavior_DEBT_RECEIVABLE')),
    );
    await tester.enterText(
      find.byKey(const Key('pocket_allocated_field')),
      '0',
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_save_pocket')));

    final allPockets = await repo.getPockets();
    final hutangBudi = allPockets.firstWhere((p) => p.name == 'Hutang Budi');
    final talanganAndi = allPockets.firstWhere((p) => p.name == 'Talangan Andi');

    // ---------------------------------------------------------
    // 3. CATAT PENGELUARAN NALANGIN TEMAN (Rp 100.000 ke Talangan Andi)
    // ---------------------------------------------------------
    await tester.tap(find.byKey(const Key('btn_quick_add')));
    await tester.pumpAndSettle();

    // Verifikasi label kontekstual pada chip pocket EXPENSE
    expect(
      find.text('Talangan Andi • Nalangin (Rp 0)'),
      findsOneWidget,
    );
    expect(
      find.text('Hutang Budi • Bayar Hutang (Sisa Rp 200.000)'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('quick_add_amount_field')),
      '100000',
    );
    await tester.enterText(
      find.byKey(const Key('quick_add_note_field')),
      'Talangin Tiket Andi',
    );
    await scrollAndTap(
      tester,
      find.byKey(Key('chip_pocket_${talanganAndi.id}')),
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_submit_transaction')));

    // Saldo Bank Jago turun ke 400.000, Main_Safe_To_Spend = 400.000 - 200.000 = 200.000
    // Piutang Andi naik ke 100.000 -> Panel transparan Hero tampil: EffectiveMain = 300.000
    expect(find.text('Rp 200.000'), findsWidgets);
    expect(find.byKey(const Key('hero_receivables_panel')), findsOneWidget);
    expect(find.text('Dana talangan (piutang): +Rp 100.000'), findsOneWidget);
    expect(find.text('Total hak uangmu: Rp 300.000'), findsOneWidget);
    expect(find.text('Piutang aktif: Rp 100.000'), findsOneWidget);

    // ---------------------------------------------------------
    // 4. SANITASI PERPINDAHAN TAB & CATAT PELUNASAN TEMAN DI TAB INCOME (Rp 60.000)
    // ---------------------------------------------------------
    await tester.tap(find.byKey(const Key('btn_quick_add')));
    await tester.pumpAndSettle();

    // Pilih pocket Hutang Budi di tab EXPENSE, lalu pindah ke tab INCOME -> _selectedPocketId harus di-reset ke Main Pocket
    await scrollAndTap(
      tester,
      find.byKey(Key('chip_pocket_${hutangBudi.id}')),
    );
    await scrollAndTap(tester, find.byKey(const Key('tab_type_income')));

    // Di tab INCOME, Tujuan Pemasukan tampil; Main Pocket / Biasa terpilih default & switch Pemasukan Utama aktif
    expect(find.text('Tujuan Pemasukan'), findsOneWidget);
    final mainIncomeChip = tester.widget<ChoiceChip>(
      find.byKey(const Key('chip_income_pocket_main')),
    );
    expect(mainIncomeChip.selected, isTrue);

    var incomeSwitch = tester.widget<SwitchListTile>(
      find.byKey(const Key('switch_primary_income')),
    );
    expect(incomeSwitch.value, isTrue);
    expect(incomeSwitch.onChanged, isNotNull);

    // Pilih chip Pelunasan: Talangan Andi -> switch Pemasukan Utama otomatis mati & nonaktif
    await scrollAndTap(
      tester,
      find.byKey(Key('chip_income_pocket_${talanganAndi.id}')),
    );
    incomeSwitch = tester.widget<SwitchListTile>(
      find.byKey(const Key('switch_primary_income')),
    );
    expect(incomeSwitch.value, isFalse);
    expect(incomeSwitch.onChanged, isNull);

    await tester.enterText(
      find.byKey(const Key('quick_add_amount_field')),
      '60000',
    );
    await tester.enterText(
      find.byKey(const Key('quick_add_note_field')),
      'Andi ganti sebagian',
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_submit_transaction')));

    // Saldo Bank Jago naik ke 460.000 -> Main_Safe_To_Spend = 260.000
    // Sisa Piutang Andi = 40.000 -> Total hak uangmu tetap Rp 300.000
    expect(find.text('Rp 260.000'), findsOneWidget);
    expect(find.text('Dana talangan (piutang): +Rp 40.000'), findsOneWidget);
    expect(find.text('Total hak uangmu: Rp 300.000'), findsOneWidget);
    expect(find.text('Piutang aktif: Rp 40.000'), findsOneWidget);

    // ---------------------------------------------------------
    // 5. BAYAR HUTANGKU SEBAGIAN (Rp 150.000 dari pocket Hutang Budi)
    // ---------------------------------------------------------
    await tester.tap(find.byKey(const Key('btn_quick_add')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('quick_add_amount_field')),
      '150000',
    );
    await tester.enterText(
      find.byKey(const Key('quick_add_note_field')),
      'Cicil Hutang Budi',
    );
    await scrollAndTap(
      tester,
      find.byKey(Key('chip_pocket_${hutangBudi.id}')),
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_submit_transaction')));

    // Hutang Budi: allocatedAmount 200.000 -> 50.000, targetAmount 200.000 -> 50.000
    // Main_Safe_To_Spend tetap Rp 260.000 karena memakai dana yang sudah dikunci
    expect(find.text('Rp 260.000'), findsOneWidget);
    expect(find.text('Terkunci Rp 50.000 / Sisa Rp 50.000'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await db.close();
  });

  testWidgets(
      'Custom Category (+ Tambah), Pocket Billing Periods (Tiap 1 bln / Tiap 1 thn), Mark as Done vs Reset Current Period, & 0 overflow on 360x800',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    // Saldo awal Rp 400.000
    await repo.recordTransaction(
      const TransactionModel(
        id: 'tx_seed_400k',
        type: 'INCOME',
        amount: 400000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        isPrimaryIncome: false,
        timestamp: fixedNow,
      ),
    );

    await tester.pumpWidget(buildTestApp(db: db, engine: engine, repo: repo));
    await tester.pumpAndSettle();

    // ---------------------------------------------------------
    // 1. TAMBAH KATEGORI KUSTOM DI QUICK-ADD SHEET (+ Tambah)
    // ---------------------------------------------------------
    await tester.tap(find.byKey(const Key('btn_quick_add')));
    await tester.pumpAndSettle();

    // Pastikan kategori bawaan baru (misal Olahraga & Hobi) sudah tersedia
    expect(find.byKey(const Key('chip_category_cat_olahraga')), findsOneWidget);

    await scrollAndTap(
      tester,
      find.byKey(const Key('chip_add_custom_category')),
    );
    expect(find.text('Tambah Kategori Baru'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('input_custom_category_name')),
      'Badminton Rutin',
    );
    await tester.tap(find.byKey(const Key('btn_save_custom_category')));
    await tester.pumpAndSettle();

    // Kategori baru otomatis muncul dan terpilih
    expect(find.text('Badminton Rutin'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('quick_add_amount_field')),
      '35000',
    );
    await tester.enterText(
      find.byKey(const Key('quick_add_note_field')),
      'Patungan GOR',
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_submit_transaction')));

    // Saldo turun menjadi 365.000
    expect(find.text('Rp 365.000'), findsWidgets);

    // ---------------------------------------------------------
    // 2. BUAT POCKET WAJIB BERULANG (Sabun Rp 30.000 / 1 Bulan) & POCKET SEKALI PAKAI (Servis Rp 65.000)
    // ---------------------------------------------------------
    await scrollAndTap(tester, find.byKey(const Key('btn_add_pocket_empty')));
    await tester.enterText(
      find.byKey(const Key('pocket_name_field')),
      'Sabun Bulanan',
    );
    await tester.enterText(
      find.byKey(const Key('pocket_target_field')),
      '30000',
    );
    await tester.enterText(
      find.byKey(const Key('pocket_allocated_field')),
      '30000',
    );
    await tester.pumpAndSettle();

    // Pratinjau potongan langsung menampilkan Rp 15.000 / siklus pada siklus 14 hari
    expect(
      find.text('Siklus aktif 14 hari: potong Rp 15.000 / siklus'),
      findsOneWidget,
    );

    await scrollAndTap(tester, find.byKey(const Key('btn_save_pocket')));
    expect(find.text('Sabun Bulanan'), findsOneWidget);
    expect(find.text('Tiap 1 bln'), findsOneWidget);

    // Buat Pocket Sekali Pakai ("Servis Kipas", isRecurring = false, allocated = 65.000)
    await scrollAndTap(tester, find.byKey(const Key('btn_add_pocket_grid')));
    await tester.enterText(
      find.byKey(const Key('pocket_name_field')),
      'Servis Kipas',
    );
    await tester.enterText(
      find.byKey(const Key('pocket_target_field')),
      '65000',
    );
    await tester.enterText(
      find.byKey(const Key('pocket_allocated_field')),
      '65000',
    );
    await scrollAndTap(
      tester,
      find.byKey(const Key('pocket_recurring_false')),
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_save_pocket')));

    expect(find.text('Servis Kipas'), findsOneWidget);
    expect(find.text('Sekali pakai'), findsOneWidget);
    // Safe-to-Spend = 365.000 - (30.000 + 65.000) = 270.000
    expect(find.text('Rp 270.000'), findsOneWidget);

    final currentPockets = await repo.getPockets();
    final sabunPocket =
        currentPockets.firstWhere((p) => p.name == 'Sabun Bulanan');
    final kipasPocket =
        currentPockets.firstWhere((p) => p.name == 'Servis Kipas');

    // ---------------------------------------------------------
    // 3. AKSI RESET PERIODE INI (WAJIB BERULANG)
    // ---------------------------------------------------------
    await scrollAndTap(
      tester,
      find.byKey(Key('pocket_card_${sabunPocket.id}')),
    );
    await tester.tap(find.byKey(const Key('btn_open_edit_pocket')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('btn_reset_pocket_period')), findsOneWidget);
    await scrollAndTap(
      tester,
      find.byKey(const Key('btn_reset_pocket_period')),
    );
    expect(find.text('Reset Periode Ini?'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('btn_confirm_reset_pocket_period')),
    );
    await tester.pumpAndSettle();

    // Sabun Bulanan tetap aktif di grid namun allocatedAmount kembali ke Rp 0 -> Safe-to-Spend naik ke Rp 300.000
    expect(find.text('Sabun Bulanan'), findsOneWidget);
    expect(find.text('Rp 300.000'), findsOneWidget);

    // ---------------------------------------------------------
    // 4. AKSI SELESAI / TUTUP POCKET (CAIRKAN SISA KE SAFE-TO-SPEND)
    // ---------------------------------------------------------
    await scrollAndTap(
      tester,
      find.byKey(Key('pocket_card_${kipasPocket.id}')),
    );
    await tester.tap(find.byKey(const Key('btn_open_edit_pocket')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('btn_mark_pocket_done')), findsOneWidget);
    await scrollAndTap(
      tester,
      find.byKey(const Key('btn_mark_pocket_done')),
    );
    expect(find.text('Selesai / Tutup Pocket?'), findsOneWidget);
    expect(
      find.textContaining('Rp 65.000'),
      findsWidgets,
    );
    expect(find.byKey(const Key('close_option_release')), findsOneWidget);
    expect(find.byKey(const Key('close_option_expense')), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('btn_confirm_close_pocket')),
    );
    await tester.pumpAndSettle();

    // Servis Kipas selesai & diarsipkan, sisa dana Rp 65.000 kembali ke Main Pocket -> Safe-to-Spend = Rp 365.000
    expect(find.text('Servis Kipas'), findsNothing);
    expect(find.text('Rp 365.000'), findsWidgets);
    expect(tester.takeException(), isNull);

    await db.close();
  });

  testWidgets(
      'Quick-Add Optional Date & Time Picker: default memakai transactionClockProvider, custom initialTimestamp & Date/Time picker tersimpan akurat, anti-future clamp, & 0 overflow 360x800 (ID/EN, Light/Dark)',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final nowDt = DateTime(2026, 11, 22, 14, 30);
    final nowMs = nowDt.millisecondsSinceEpoch;
    final twoDaysAgoDt = DateTime(2026, 11, 20, 9, 15);
    final twoDaysAgoMs = twoDaysAgoDt.millisecondsSinceEpoch;
    final futureMs = DateTime(2026, 11, 22, 23, 55).millisecondsSinceEpoch;

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: nowMs);

    // 1. Default tanpa menyentuh pemilih waktu -> memakai transactionClockProvider
    await tester.pumpWidget(
      buildTestApp(db: db, engine: engine, repo: repo, nowTimestamp: nowMs),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('btn_quick_add')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('btn_pick_transaction_time')), findsOneWidget);
    expect(find.text('Sekarang • 22 Nov, 14:30'), findsOneWidget);
    expect(find.byKey(const Key('btn_reset_transaction_time')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('quick_add_amount_field')),
      '20000',
    );
    await tester.enterText(
      find.byKey(const Key('quick_add_note_field')),
      'Kopi Sekarang',
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_submit_transaction')));

    var txs = await repo.getTransactions();
    final defaultTx = txs.firstWhere((t) => t.merchantOrNote == 'Kopi Sekarang');
    expect(defaultTx.timestamp, equals(nowMs));
    expect(find.text('Hari ini • 14:30'), findsOneWidget);

    // 2. Pilih tanggal & jam via showDatePicker + showTimePicker (pilih tgl 21 Nov)
    await tester.tap(find.byKey(const Key('btn_quick_add')));
    await tester.pumpAndSettle();

    await scrollAndTap(
      tester,
      find.byKey(const Key('btn_pick_transaction_time')),
    );
    // Pilih tanggal 21 di DatePicker lalu OK
    await tester.tap(find.text('21'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    // Konfirmasi TimePicker (jam default 14:30)
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(find.text('21 Nov, 14:30'), findsOneWidget);
    expect(find.byKey(const Key('btn_reset_transaction_time')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('quick_add_amount_field')),
      '15000',
    );
    await tester.enterText(
      find.byKey(const Key('quick_add_note_field')),
      'Tahu Kemarin',
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_submit_transaction')));

    txs = await repo.getTransactions();
    final pickedTx = txs.firstWhere((t) => t.merchantOrNote == 'Tahu Kemarin');
    expect(
      pickedTx.timestamp,
      equals(DateTime(2026, 11, 21, 14, 30).millisecondsSinceEpoch),
    );
    expect(find.text('Kemarin • 14:30'), findsOneWidget);

    // 3. Uji initialTimestamp kustom (2 hari lalu), tombol reset, dan anti-future clamp
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          recalculationEngineProvider.overrideWithValue(engine),
          financeRepositoryProvider.overrideWithValue(repo),
          currentTimeProvider.overrideWithValue(nowMs),
          transactionClockProvider.overrideWithValue(() => nowMs),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          locale: const Locale('id'),
          localizationsDelegates: AppStrings.localizationsDelegates,
          supportedLocales: AppStrings.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FilledButton(
                    key: const Key('open_custom_ts'),
                    onPressed: () => showQuickAddTransactionSheet(
                      context,
                      initialAmount: 45000,
                      initialMerchantOrNote: 'Makan 2 Hari Lalu',
                      initialTimestamp: twoDaysAgoMs,
                    ),
                    child: const Text('Custom TS'),
                  ),
                  FilledButton(
                    key: const Key('open_future_ts'),
                    onPressed: () => showQuickAddTransactionSheet(
                      context,
                      initialAmount: 12000,
                      initialMerchantOrNote: 'Clamp Masa Depan',
                      initialTimestamp: futureMs,
                    ),
                    child: const Text('Future TS'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // A. Simpan transaksi dengan initialTimestamp 20 Nov 09:15
    await tester.tap(find.byKey(const Key('open_custom_ts')));
    await tester.pumpAndSettle();
    expect(find.text('20 Nov, 09:15'), findsOneWidget);
    expect(find.byKey(const Key('btn_reset_transaction_time')), findsOneWidget);
    await scrollAndTap(tester, find.byKey(const Key('btn_submit_transaction')));

    txs = await repo.getTransactions();
    final twoDaysAgoTx =
        txs.firstWhere((t) => t.merchantOrNote == 'Makan 2 Hari Lalu');
    expect(twoDaysAgoTx.timestamp, equals(twoDaysAgoMs));

    // B. initialTimestamp di masa depan otomatis di-clamp ke nowMs & tombol reset kembali ke 'Sekarang'
    await tester.tap(find.byKey(const Key('open_future_ts')));
    await tester.pumpAndSettle();
    expect(find.text('22 Nov, 14:30'), findsOneWidget);
    await tester.tap(find.byKey(const Key('btn_reset_transaction_time')));
    await tester.pumpAndSettle();
    expect(find.text('Sekarang • 22 Nov, 14:30'), findsOneWidget);
    expect(find.byKey(const Key('btn_reset_transaction_time')), findsNothing);
    Navigator.of(tester.element(find.byType(QuickAddTransactionSheet))).pop();
    await tester.pumpAndSettle();

    // 4. Regression 360x800: 0 overflow pada QuickAddTransactionSheet (ID/EN & Light/Dark)
    for (final locale in [const Locale('id'), const Locale('en')]) {
      for (final isDark in [false, true]) {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final notifier = AppPreferencesNotifier(
          initialState: AppPreferencesState(
            themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
            locale: locale,
          ),
          prefs: prefs,
        );

        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              financeRepositoryProvider.overrideWithValue(repo),
              appPreferencesProvider.overrideWith((_) => notifier),
              currentTimeProvider.overrideWithValue(nowMs),
              transactionClockProvider.overrideWithValue(() => nowMs),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
              locale: locale,
              localizationsDelegates: AppStrings.localizationsDelegates,
              supportedLocales: AppStrings.supportedLocales,
              home: Scaffold(
                body: QuickAddTransactionSheet(
                  initialTimestamp: DateTime(2025, 12, 20, 8, 5)
                      .millisecondsSinceEpoch,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          find.text(
            TransactionTimeFormatter.formatPickerDateTime(
              timestampMs:
                  DateTime(2025, 12, 20, 8, 5).millisecondsSinceEpoch,
              isEn: locale.languageCode == 'en',
              nowTimestampMs: nowMs,
            ),
          ),
          findsOneWidget,
        );
      }
    }

    await db.close();
  });
}
