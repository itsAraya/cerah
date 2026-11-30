import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/localization/app_strings.dart';
import 'package:cerah/core/models/receivable_participant_model.dart';
import 'package:cerah/core/models/transaction_model.dart';
import 'package:cerah/core/preferences/app_preferences_provider.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:cerah/features/pockets/presentation/split_bill_screen.dart';
import 'package:cerah/features/pockets/presentation/widgets/receivable_detail_sheet.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const fixedNow = 1700000000000;

  Widget buildApp({
    required AppDatabase db,
    required RecalculationEngine engine,
    required FinanceRepository repo,
    required Widget home,
    ThemeMode themeMode = ThemeMode.light,
    Locale locale = const Locale('id'),
  }) {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recalculationEngineProvider.overrideWithValue(engine),
        financeRepositoryProvider.overrideWithValue(repo),
        currentTimeProvider.overrideWithValue(fixedNow),
        transactionClockProvider.overrideWithValue(() => fixedNow),
        appPreferencesProvider.overrideWith(
          (ref) => _FixedPreferencesNotifier(
            AppPreferencesState(themeMode: themeMode, locale: locale),
          ),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeMode,
        locale: locale,
        supportedLocales: AppStrings.supportedLocales,
        localizationsDelegates: AppStrings.localizationsDelegates,
        home: home,
      ),
    );
  }

  Future<void> scrollAndTap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
      'Alur Bagi Rata (Lapangan Futsal Rp 105.000 / 10 orang), pelunasan per orang, salin tagihan WA, & Edit Pocket',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // Tangkap panggilan clipboard agar dapat diverifikasi
    String? copiedClipboardText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall methodCall) async {
        if (methodCall.method == 'Clipboard.setData') {
          final args = methodCall.arguments as Map<dynamic, dynamic>;
          copiedClipboardText = args['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() async => db.close());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    // Saldo awal Rp 500.000 di Bank Jago
    await repo.recordTransaction(
      const TransactionModel(
        id: 'tx_init_salary',
        type: 'INCOME',
        amount: 500000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        isPrimaryIncome: true,
        timestamp: fixedNow,
      ),
    );

    await tester.pumpWidget(
      buildApp(
        db: db,
        engine: engine,
        repo: repo,
        home: const HomeScreen(),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Buka form Tambah Pocket -> pilih Piutang Teman -> ketuk Patungan / Split Bill
    await scrollAndTap(tester, find.byKey(const Key('btn_add_pocket_empty')));
    await scrollAndTap(
      tester,
      find.byKey(const Key('pocket_behavior_DEBT_RECEIVABLE')),
    );
    await scrollAndTap(
      tester,
      find.byKey(const Key('btn_open_split_bill_from_form')),
    );

    // 2. Isi Tab Bagi Rata: Lapangan Futsal Rp 105.000 untuk 10 orang (Aku ikut)
    await tester.enterText(
      find.byKey(const Key('split_title_field')),
      'Lapangan Futsal',
    );
    await tester.enterText(
      find.byKey(const Key('split_equal_total_field')),
      '105000',
    );
    await tester.pumpAndSettle();

    await scrollAndTap(tester, find.byKey(const Key('chip_people_count_10')));

    // Verifikasi pratinjau real-time
    expect(find.text('Rp 10.500 / orang'), findsOneWidget);
    expect(find.text('Rp 94.500'), findsOneWidget);
    expect(find.text('Rp 10.500'), findsOneWidget);

    // Simpan patungan
    await tester.tap(find.byKey(const Key('btn_save_split_bill')));
    await tester.pumpAndSettle();

    // Kembali ke Home: cek Hero Card & Pocket Card
    // Saldo Bank Jago = 500.000 - 105.000 = 395.000; Piutang = 94.500; EffectiveMain = 489.500
    expect(find.text('Rp 395.000'), findsWidgets);
    expect(find.text('Dana talangan (piutang): +Rp 94.500'), findsOneWidget);
    expect(find.text('Total hak uangmu: Rp 489.500'), findsOneWidget);
    expect(find.text('Lapangan Futsal'), findsWidgets);
    expect(find.text('0/9 lunas'), findsOneWidget);

    // 3. Ketuk kartu pocket Lapangan Futsal -> buka ReceivableDetailSheet
    final futsalPocket = (await repo.getPockets())
        .firstWhere((p) => p.name == 'Lapangan Futsal');
    await scrollAndTap(
      tester,
      find.byKey(Key('pocket_card_${futsalPocket.id}')),
    );

    expect(find.text('Rincian Piutang Patungan'), findsOneWidget);
    final participants = await repo.getReceivableParticipants(futsalPocket.id);
    final friend1 = participants.firstWhere((p) => p.name == 'Teman 1');
    final friend2 = participants.firstWhere((p) => p.name == 'Teman 2');

    // 4. Tandai Lunas Teman 1 (Rp 10.500) ke Bank Jago
    await scrollAndTap(
      tester,
      find.byKey(Key('btn_settle_full_${friend1.id}')),
    );
    await tester.tap(find.byKey(const Key('btn_confirm_settle_participant')));
    await tester.pumpAndSettle();

    // Sisa piutang 94.500 - 10.500 = 84.000, progres 1/9 lunas
    expect(
      tester.widget<Text>(find.byKey(const Key('receivable_detail_total'))).data,
      equals('Rp 84.000'),
    );
    expect(find.text('1/9 lunas'), findsWidgets);

    // 5. Bayar Sebagian Teman 2 (Rp 5.000) ke GoPay
    await scrollAndTap(
      tester,
      find.byKey(Key('btn_settle_partial_${friend2.id}')),
    );
    await tester.enterText(
      find.byKey(const Key('settle_amount_field')),
      '5000',
    );
    await tester.tap(find.byKey(const Key('settle_account_account_gopay')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('btn_confirm_settle_participant')));
    await tester.pumpAndSettle();

    // Sisa piutang 84.000 - 5.000 = 79.000
    expect(
      tester.widget<Text>(find.byKey(const Key('receivable_detail_total'))).data,
      equals('Rp 79.000'),
    );

    // 6. Salin Rincian Tagihan ke Clipboard (WhatsApp-ready)
    await tester.tap(find.byKey(const Key('btn_copy_split_summary')));
    await tester.pumpAndSettle();

    expect(copiedClipboardText, isNotNull);
    expect(copiedClipboardText, contains('Rincian Patungan: Lapangan Futsal'));
    expect(copiedClipboardText, contains('Teman 1: Rp 10.500 [LUNAS]'));
    expect(copiedClipboardText, contains('Rp 79.000'));

    // 7. Akses tombol Edit / Hapus Pocket tetap tersedia dan membuka PocketFormBottomSheet
    await scrollAndTap(
      tester,
      find.byKey(const Key('btn_edit_receivable_pocket')),
    );
    await scrollAndTap(tester, find.byKey(const Key('btn_pocket_actions_menu')));
    expect(find.byKey(const Key('btn_delete_pocket')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await db.close();
  });

  testWidgets(
      'Alur Split Struk ShopeeFood (Simulasi Struk -> Assign Peserta -> Simpan atomik)',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() async => db.close());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);

    await repo.recordTransaction(
      const TransactionModel(
        id: 'tx_init_shopeefood',
        type: 'INCOME',
        amount: 300000,
        accountId: 'account_bank_jago',
        categoryId: 'cat_gaji',
        isPrimaryIncome: true,
        timestamp: fixedNow,
      ),
    );

    await tester.pumpWidget(
      buildApp(
        db: db,
        engine: engine,
        repo: repo,
        home: const SplitBillScreen(
          initialTabIndex: 1,
          debugIsAndroidOverride: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Tekan tombol Simulasi Struk ShopeeFood
    await scrollAndTap(tester, find.byKey(const Key('btn_simulate_shopeefood')));

    // Verifikasi 4 item terekstrak & judul merchant terisi
    expect(find.text('Ayam Geprek Sambal Matah'), findsOneWidget);
    expect(find.text('Ayam Geprek Keju Mozarella'), findsOneWidget);
    expect(find.text('Nasi Goreng Geprek Pedas'), findsOneWidget);
    expect(find.text('2x Es Teh Manis'), findsOneWidget);

    // 2. Assign semua 4 item ke peserta default (p_me, p_friend_1, p_friend_2)
    // Item 0 -> p_me, Item 1 -> p_friend_1, Item 2 -> p_friend_2, Item 3 -> shared p_friend_1 + p_friend_2
    await scrollAndTap(tester, find.byKey(const Key('assign_item_0_p_me')));
    await scrollAndTap(tester, find.byKey(const Key('assign_item_1_p_friend_1')));
    await scrollAndTap(tester, find.byKey(const Key('assign_item_2_p_friend_2')));
    await scrollAndTap(tester, find.byKey(const Key('assign_item_3_p_friend_1')));
    await scrollAndTap(tester, find.byKey(const Key('assign_item_3_p_friend_2')));

    // Subtotal 90.000 + Fees 19.000 - Diskon 34.000 = Grand Total 75.000
    expect(find.text('Rp 75.000'), findsWidgets);

    // 3. Simpan patungan
    await tester.tap(find.byKey(const Key('btn_save_split_bill')));
    await tester.pumpAndSettle();

    final pockets = await repo.getPockets();
    expect(pockets.length, equals(1));
    expect(pockets.first.name, equals('Ayam Geprek Bensu - Tebet'));

    final savedParticipants =
        await repo.getReceivableParticipants(pockets.first.id);
    final totalShares = savedParticipants.fold<int>(
      0,
      (sum, p) => sum + p.shareAmount,
    );
    expect(totalShares, equals(75000));

    final expectedReceivable = savedParticipants
        .where((p) => !p.isMe)
        .fold<int>(0, (sum, p) => sum + p.shareAmount);
    expect(pockets.first.allocatedAmount, equals(expectedReceivable));

    // Saldo Bank Jago berkurang tepat Rp 75.000 -> Rp 225.000
    final jago = (await repo.getAccounts())
        .firstWhere((a) => a.id == 'account_bank_jago');
    expect(jago.balance, equals(225000));
    expect(tester.takeException(), isNull);

    await db.close();
  });

  group('0 Overflow Regression 360x800 — ID/EN & Light/Dark Mode', () {
    for (final locale in [const Locale('id'), const Locale('en')]) {
      for (final themeMode in [ThemeMode.light, ThemeMode.dark]) {
        testWidgets(
            'SplitBillScreen & ReceivableDetailSheet 0 overflow (${locale.languageCode}, ${themeMode.name})',
            (tester) async {
          tester.view.physicalSize = const Size(360, 800);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);

          final db = AppDatabase.forTesting(NativeDatabase.memory());
          const engine = RecalculationEngine();
          final repo = FinanceRepository(db: db, engine: engine);
          await repo.initialize(currentTimestamp: fixedNow);

          // Buat 1 pocket patungan untuk pengujian ReceivableDetailSheet
          final pocketId = await repo.saveSplitBillReceivable(
            title: 'ShopeeFood Ayam Geprek Siang',
            participants: const [
              ReceivableParticipantModel(
                id: 'me_1',
                pocketId: '',
                name: 'Aku',
                shareAmount: 20000,
                isMe: true,
                itemSummary: 'Ayam Geprek Sambal Matah',
                createdAt: fixedNow,
              ),
              ReceivableParticipantModel(
                id: 'fr_1',
                pocketId: '',
                name: 'Andi Pratama',
                shareAmount: 25000,
                paidAmount: 10000,
                isMe: false,
                itemSummary: 'Ayam Geprek Keju Mozarella, Es Teh Manis',
                createdAt: fixedNow + 1,
              ),
              ReceivableParticipantModel(
                id: 'fr_2',
                pocketId: '',
                name: 'Budi Santoso',
                shareAmount: 30000,
                paidAmount: 30000,
                isMe: false,
                itemSummary: 'Nasi Goreng Geprek Pedas',
                createdAt: fixedNow + 2,
              ),
            ],
            recordExpenseNow: false,
            totalBillAmount: 75000,
            timestamp: fixedNow,
          );
          final pocket =
              (await repo.getPockets()).firstWhere((p) => p.id == pocketId);

          // 1. Uji SplitBillScreen Tab 0 & Tab 1 (dengan simulasi ShopeeFood)
          await tester.pumpWidget(
            buildApp(
              db: db,
              engine: engine,
              repo: repo,
              themeMode: themeMode,
              locale: locale,
              home: const SplitBillScreen(debugIsAndroidOverride: false),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await tester.tap(find.byKey(const Key('tab_split_receipt')));
          await tester.pumpAndSettle();
          await scrollAndTap(
            tester,
            find.byKey(const Key('btn_simulate_shopeefood')),
          );
          expect(tester.takeException(), isNull);

          // 2. Uji ReceivableDetailSheet pada 360x800
          await tester.pumpWidget(
            buildApp(
              db: db,
              engine: engine,
              repo: repo,
              themeMode: themeMode,
              locale: locale,
              home: Scaffold(
                body: ReceivableDetailSheet(pocket: pocket),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          await db.close();
        });
      }
    }
  });
}

class _FixedPreferencesNotifier extends AppPreferencesNotifier {
  _FixedPreferencesNotifier(AppPreferencesState initial) {
    state = initial;
  }
}
