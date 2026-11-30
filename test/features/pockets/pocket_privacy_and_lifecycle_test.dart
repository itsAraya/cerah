import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/localization/app_strings.dart';
import 'package:cerah/core/models/pocket_model.dart';
import 'package:cerah/core/models/receivable_participant_model.dart';
import 'package:cerah/core/preferences/app_preferences_provider.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 25, 10, 0).millisecondsSinceEpoch;

  Future<Widget> buildHomeApp({
    required AppDatabase db,
    required FinanceRepository repo,
    Locale locale = const Locale('id'),
    ThemeMode themeMode = ThemeMode.light,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final notifier = AppPreferencesNotifier(
      initialState: AppPreferencesState(themeMode: themeMode, locale: locale),
      prefs: prefs,
    );

    return ProviderScope(
      key: UniqueKey(),
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recalculationEngineProvider.overrideWithValue(
          const RecalculationEngine(),
        ),
        financeRepositoryProvider.overrideWithValue(repo),
        appPreferencesProvider.overrideWith((_) => notifier),
        currentTimeProvider.overrideWithValue(fixedNow),
        transactionClockProvider.overrideWithValue(() => fixedNow),
      ],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeMode,
        locale: locale,
        localizationsDelegates: AppStrings.localizationsDelegates,
        supportedLocales: AppStrings.supportedLocales,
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

  group('Tiket 6.1 — Pocket Privacy (Hide Pocket) & Lifecycle (End/Close)', () {
    testWidgets(
      'Hide Pocket end-to-end: toggle Sembunyikan dari Beranda, tetap kunci kas & bisa dipilih di Quick-Add, Privacy Peek toggle tampil/sembunyi',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repo = FinanceRepository(
          db: db,
          engine: const RecalculationEngine(),
        );
        await repo.initialize(currentTimestamp: fixedNow);
        await repo.reconcileAccountBalance(
          accountId: 'account_bank_jago',
          actualBalance: 1000000,
          recordAdjustmentTransaction: false,
          timestamp: fixedNow,
        );

        await tester.pumpWidget(await buildHomeApp(db: db, repo: repo));
        await tester.pumpAndSettle();

        // 1. Tambah pocket baru dengan toggle "Sembunyikan dari Beranda" aktif
        await scrollAndTap(tester, find.byKey(const Key('btn_add_pocket_empty')));
        await tester.enterText(
          find.byKey(const Key('pocket_name_field')),
          'Dana Darurat Rahasia',
        );
        await tester.enterText(
          find.byKey(const Key('pocket_target_field')),
          '500000',
        );
        await tester.enterText(
          find.byKey(const Key('pocket_allocated_field')),
          '300000',
        );
        await tester.pumpAndSettle();
        final formScrollable = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(Scrollable),
        );
        await tester.drag(formScrollable.first, const Offset(0, -400));
        await tester.pumpAndSettle();
        await scrollAndTap(tester, find.byKey(const Key('switch_hide_pocket')));
        await scrollAndTap(tester, find.byKey(const Key('btn_save_pocket')));

        final hiddenPocket = (await repo.getPockets())
            .firstWhere((p) => p.name == 'Dana Darurat Rahasia');
        expect(hiddenPocket.isActive, isTrue);
        expect(hiddenPocket.isHidden, isTrue);

        // 2. Tidak dirender di grid default, tetapi tetap mengunci Rp 300.000 -> Safe-to-Spend = Rp 700.000
        expect(find.byKey(Key('pocket_card_${hiddenPocket.id}')), findsNothing);
        expect(find.byKey(const Key('all_pockets_hidden_card')), findsOneWidget);
        expect(find.byKey(const Key('btn_toggle_hidden_pockets')), findsOneWidget);
        expect(find.text('Tersembunyi (1)'), findsOneWidget);
        expect(find.text('Rp 700.000'), findsOneWidget);
        expect(find.text('Rp 300.000'), findsWidgets);

        // 3. Aktifkan Privacy Peek -> kartu tampil sementara lengkap dengan badge mata
        await tester.tap(find.byKey(const Key('btn_toggle_hidden_pockets')));
        await tester.pumpAndSettle();
        expect(find.byKey(Key('pocket_card_${hiddenPocket.id}')), findsOneWidget);
        expect(
          find.byKey(Key('pocket_hidden_badge_${hiddenPocket.id}')),
          findsOneWidget,
        );

        // Nonaktifkan Privacy Peek -> kembali tersembunyi
        await tester.tap(find.byKey(const Key('btn_toggle_hidden_pockets')));
        await tester.pumpAndSettle();
        expect(find.byKey(Key('pocket_card_${hiddenPocket.id}')), findsNothing);

        // 4. Pocket aktif tersembunyi tetap dapat dipilih di QuickAddTransactionSheet
        await tester.tap(find.byKey(const Key('btn_quick_add')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(Key('chip_pocket_${hiddenPocket.id}')),
          findsOneWidget,
        );

        expect(tester.takeException(), isNull);
        await db.close();
      },
    );

    testWidgets(
      'End/Close Pocket end-to-end: Cairkan Sisa vs Catat Pengeluaran Penutup + Tutup, Dijeda vs Selesai di Arsip, & Restore reset isCompleted',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repo = FinanceRepository(
          db: db,
          engine: const RecalculationEngine(),
        );
        await repo.initialize(currentTimestamp: fixedNow);
        await repo.reconcileAccountBalance(
          accountId: 'account_bank_jago',
          actualBalance: 1000000,
          recordAdjustmentTransaction: false,
          timestamp: fixedNow,
        );
        await repo.reconcileAccountBalance(
          accountId: 'account_gopay',
          actualBalance: 500000,
          recordAdjustmentTransaction: false,
          timestamp: fixedNow,
        );

        await repo.createPocket(
          const PocketModel(
            id: 'p_recurring_bill',
            name: 'Kos Bulanan',
            icon: 'home',
            behaviorType: PocketModel.behaviorFixedCommitment,
            targetAmount: 400000,
            allocatedAmount: 200000,
            isActive: true,
            isRecurring: true,
          ),
        );
        await repo.createPocket(
          const PocketModel(
            id: 'p_target_gadget',
            name: 'Beli Earbuds',
            icon: 'savings',
            behaviorType: PocketModel.behaviorSinkingFund,
            targetAmount: 300000,
            allocatedAmount: 300000,
            isActive: true,
            isRecurring: false,
          ),
        );
        await repo.createPocket(
          const PocketModel(
            id: 'p_pause_me',
            name: 'Gym Sementara',
            icon: 'wallet',
            behaviorType: PocketModel.behaviorSpendingCap,
            targetAmount: 150000,
            allocatedAmount: 50000,
            isActive: true,
          ),
        );

        await tester.pumpWidget(await buildHomeApp(db: db, repo: repo));
        await tester.pumpAndSettle();

        // 1. Tutup FIXED_COMMITMENT (berulang!) dengan opsi 1: Cairkan Sisa ke Safe-to-Spend & Tutup
        await scrollAndTap(
          tester,
          find.byKey(const Key('pocket_card_p_recurring_bill')),
        );
        expect(
          find.byKey(const Key('pocket_form_header_row')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('pocket_edit_bottom_actions_row')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('btn_reset_pocket_period')), findsOneWidget);
        expect(find.byKey(const Key('btn_mark_pocket_done')), findsOneWidget);
        expect(find.byKey(const Key('btn_deactivate_pocket')), findsOneWidget);
        expect(find.byKey(const Key('btn_delete_pocket')), findsOneWidget);

        // Verifikasi Reset & Tutup sejajar di header dengan judul Edit Pocket & tombol X Close
        final resetRect = tester.getRect(
          find.byKey(const Key('btn_reset_pocket_period')),
        );
        final closePocketRect = tester.getRect(
          find.byKey(const Key('btn_mark_pocket_done')),
        );
        final closeSheetRect = tester.getRect(
          find.byKey(const Key('btn_close_pocket_sheet')),
        );
        expect((resetRect.center.dy - closeSheetRect.center.dy).abs(), lessThan(4));
        expect((closePocketRect.center.dy - closeSheetRect.center.dy).abs(), lessThan(4));

        // Verifikasi tombol Simpan, Jeda, & Hapus sejajar di bawah dengan rasio 7 : 1.5 : 1.5 (14 : 3 : 3)
        // sekaligus verifikasi header (Edit Pocket, Reset, Tutup, Close X) tetap sticky di atas setelah scroll ke bawah!
        await tester.ensureVisible(find.byKey(const Key('btn_save_pocket')));
        await tester.pumpAndSettle();
        final resetRectAfterScroll = tester.getRect(
          find.byKey(const Key('btn_reset_pocket_period')),
        );
        final closePocketRectAfterScroll = tester.getRect(
          find.byKey(const Key('btn_mark_pocket_done')),
        );
        final closeSheetRectAfterScroll = tester.getRect(
          find.byKey(const Key('btn_close_pocket_sheet')),
        );
        expect(resetRectAfterScroll.top, closeTo(resetRect.top, 0.5));
        expect(closePocketRectAfterScroll.top, closeTo(closePocketRect.top, 0.5));
        expect(closeSheetRectAfterScroll.top, closeTo(closeSheetRect.top, 0.5));

        final saveBtnRect = tester.getRect(
          find.byKey(const Key('btn_save_pocket')),
        );
        final pauseBtnRect = tester.getRect(
          find.byKey(const Key('btn_deactivate_pocket')),
        );
        final deleteBtnRect = tester.getRect(
          find.byKey(const Key('btn_delete_pocket')),
        );
        expect((saveBtnRect.center.dy - pauseBtnRect.center.dy).abs(), lessThan(2));
        expect((pauseBtnRect.center.dy - deleteBtnRect.center.dy).abs(), lessThan(2));
        expect((pauseBtnRect.width - deleteBtnRect.width).abs(), lessThan(2));
        expect(saveBtnRect.width / pauseBtnRect.width, closeTo(14 / 3, 0.25));

        // Karena header sticky, tombol Tutup Pocket langsung bisa ditekan tanpa scroll ke atas
        await tester.tap(find.byKey(const Key('btn_mark_pocket_done')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('dialog_close_pocket')), findsOneWidget);
        expect(find.byKey(const Key('close_option_release')), findsOneWidget);
        expect(find.byKey(const Key('close_option_expense')), findsOneWidget);
        await tester.tap(find.byKey(const Key('btn_confirm_close_pocket')));
        await tester.pumpAndSettle();

        final closedBill = (await repo.getPockets())
            .firstWhere((p) => p.id == 'p_recurring_bill');
        expect(closedBill.isActive, isFalse);
        expect(closedBill.isCompleted, isTrue);
        expect(closedBill.allocatedAmount, equals(0));

        // 2. Tutup SINKING_FUND dengan opsi 2: Catat Pengeluaran Penutup + Tutup via GoPay
        await scrollAndTap(
          tester,
          find.byKey(const Key('pocket_card_p_target_gadget')),
        );
        await scrollAndTap(tester, find.byKey(const Key('btn_mark_pocket_done')));
        await tester.tap(find.byKey(const Key('close_option_expense')));
        await tester.pumpAndSettle();
        await scrollAndTap(
          tester,
          find.byKey(const Key('close_expense_account_account_gopay')),
        );
        await tester.enterText(
          find.byKey(const Key('close_expense_note_field')),
          'Checkout Earbuds',
        );
        await tester.tap(find.byKey(const Key('btn_confirm_close_pocket')));
        await tester.pumpAndSettle();

        final gopay = (await repo.getAccounts())
            .firstWhere((a) => a.id == 'account_gopay');
        expect(gopay.balance, equals(200000)); // 500.000 - 300.000
        final txs = await repo.getTransactions();
        expect(
          txs.any(
            (t) =>
                t.type == 'EXPENSE' &&
                t.amount == 300000 &&
                t.accountId == 'account_gopay' &&
                t.pocketId == 'p_target_gadget' &&
                t.merchantOrNote == 'Checkout Earbuds',
          ),
          isTrue,
        );

        // 3. Jeda (Nonaktifkan Sementara) pocket ke-3
        await scrollAndTap(
          tester,
          find.byKey(const Key('pocket_card_p_pause_me')),
        );
        await scrollAndTap(tester, find.byKey(const Key('btn_deactivate_pocket')));

        // 4. Buka Arsip -> verifikasi pembeda Selesai / Lunas vs Dijeda
        await tester.tap(find.byKey(const Key('btn_open_archived_pockets')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('archived_status_completed_p_recurring_bill')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('archived_status_completed_p_target_gadget')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('archived_status_paused_p_pause_me')),
          findsOneWidget,
        );

        // 5. Aktifkan kembali p_recurring_bill -> isActive = true & isCompleted = false
        await scrollAndTap(
          tester,
          find.byKey(const Key('btn_restore_pocket_p_recurring_bill')),
        );
        final restoredBill = (await repo.getPockets())
            .firstWhere((p) => p.id == 'p_recurring_bill');
        expect(restoredBill.isActive, isTrue);
        expect(restoredBill.isCompleted, isFalse);

        expect(tester.takeException(), isNull);
        await db.close();
      },
    );

    testWidgets(
      'Auto-prompt opsional muncul saat hutang DEBT_PAYABLE lunas di Quick-Add dan saat semua peserta Split Bill lunas di ReceivableDetailSheet',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repo = FinanceRepository(
          db: db,
          engine: const RecalculationEngine(),
        );
        await repo.initialize(currentTimestamp: fixedNow);
        await repo.reconcileAccountBalance(
          accountId: 'account_bank_jago',
          actualBalance: 1000000,
          recordAdjustmentTransaction: false,
          timestamp: fixedNow,
        );

        // Pocket 1: DEBT_PAYABLE Rp 100.000
        await repo.createPocket(
          const PocketModel(
            id: 'p_debt_auto',
            name: 'Hutang Raka',
            icon: 'handshake',
            behaviorType: PocketModel.behaviorDebtPayable,
            targetAmount: 100000,
            allocatedAmount: 100000,
            isActive: true,
          ),
        );

        // Pocket 2: Split Bill DEBT_RECEIVABLE 1 teman belum lunas
        final splitPocketId = await repo.saveSplitBillReceivable(
          title: 'Ngopi Sore',
          participants: [
            ReceivableParticipantModel(
              id: 'rp_me_1',
              pocketId: '',
              name: 'Aku',
              shareAmount: 25000,
              paidAmount: 25000,
              isMe: true,
              createdAt: fixedNow,
            ),
            ReceivableParticipantModel(
              id: 'rp_budi_1',
              pocketId: '',
              name: 'Budi',
              shareAmount: 25000,
              paidAmount: 0,
              isMe: false,
              createdAt: fixedNow + 1,
            ),
          ],
          recordExpenseNow: false,
          totalBillAmount: 50000,
          timestamp: fixedNow,
        );

        await tester.pumpWidget(await buildHomeApp(db: db, repo: repo));
        await tester.pumpAndSettle();

        // A. Lunasi Hutang Raka via Quick-Add -> auto-prompt muncul -> Tutup Pocket
        await tester.tap(find.byKey(const Key('btn_quick_add')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('quick_add_amount_field')),
          '100000',
        );
        await tester.pumpAndSettle();
        final quickAddScrollable = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(Scrollable),
        );
        await tester.drag(quickAddScrollable.first, const Offset(0, -300));
        await tester.pumpAndSettle();
        await scrollAndTap(
          tester,
          find.byKey(const Key('chip_pocket_p_debt_auto')),
        );
        await scrollAndTap(
          tester,
          find.byKey(const Key('btn_submit_transaction')),
        );

        expect(
          find.byKey(const Key('dialog_auto_close_settled_pocket')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('btn_auto_close_confirm')));
        await tester.pumpAndSettle();

        final debtAfter = (await repo.getPockets())
            .firstWhere((p) => p.id == 'p_debt_auto');
        expect(debtAfter.isActive, isFalse);
        expect(debtAfter.isCompleted, isTrue);
        expect(debtAfter.targetAmount, equals(0));
        expect(debtAfter.allocatedAmount, equals(0));

        // B. Lunasi Budi di ReceivableDetailSheet -> auto-prompt muncul -> Tutup Pocket
        await scrollAndTap(
          tester,
          find.byKey(Key('pocket_card_$splitPocketId')),
        );
        await scrollAndTap(
          tester,
          find.byKey(const Key('btn_settle_full_rp_budi_1')),
        );
        await tester.tap(find.byKey(const Key('btn_confirm_settle_participant')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('dialog_auto_close_settled_pocket')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('btn_auto_close_confirm')));
        await tester.pumpAndSettle();

        final splitAfter = (await repo.getPockets())
            .firstWhere((p) => p.id == splitPocketId);
        expect(splitAfter.isActive, isFalse);
        expect(splitAfter.isCompleted, isTrue);

        expect(tester.takeException(), isNull);
        await db.close();
      },
    );

    testWidgets(
      'Regression 360x800 (ID/EN & Light/Dark): Header dengan Tersembunyi (N) + Arsip (N) + total terkunci jutaan, Peek ON/OFF, Smart Close Dialog, & ArchivedPocketsSheet 0 overflow',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repo = FinanceRepository(
          db: db,
          engine: const RecalculationEngine(),
        );
        await repo.initialize(currentTimestamp: fixedNow);
        await repo.reconcileAccountBalance(
          accountId: 'account_bank_jago',
          actualBalance: 25000000,
          recordAdjustmentTransaction: false,
          timestamp: fixedNow,
        );

        await repo.createPocket(
          const PocketModel(
            id: 'p_vis_1',
            name: 'Dana Darurat Utama',
            icon: 'savings',
            behaviorType: PocketModel.behaviorSinkingFund,
            targetAmount: 10000000,
            allocatedAmount: 6500000,
            isActive: true,
            isHidden: false,
          ),
        );
        await repo.createPocket(
          const PocketModel(
            id: 'p_hid_1',
            name: 'Hutang Rahasia Panjang',
            icon: 'handshake',
            behaviorType: PocketModel.behaviorDebtPayable,
            targetAmount: 4000000,
            allocatedAmount: 2000000,
            isActive: true,
            isHidden: true,
          ),
        );
        await repo.createPocket(
          const PocketModel(
            id: 'p_arch_done',
            name: 'Target Laptop Lunas',
            icon: 'savings',
            behaviorType: PocketModel.behaviorSinkingFund,
            targetAmount: 8000000,
            allocatedAmount: 0,
            isActive: false,
            isCompleted: true,
          ),
        );
        await repo.createPocket(
          const PocketModel(
            id: 'p_arch_pause',
            name: 'Langganan Dijeda',
            icon: 'wallet',
            behaviorType: PocketModel.behaviorFixedCommitment,
            targetAmount: 150000,
            allocatedAmount: 75000,
            isActive: false,
            isCompleted: false,
          ),
        );

        for (final locale in [const Locale('id'), const Locale('en')]) {
          for (final mode in [ThemeMode.light, ThemeMode.dark]) {
            await tester.pumpWidget(
              await buildHomeApp(
                db: db,
                repo: repo,
                locale: locale,
                themeMode: mode,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            final expectedHiddenChip =
                locale.languageCode == 'en' ? 'Hidden (1)' : 'Tersembunyi (1)';
            final expectedArchiveChip =
                locale.languageCode == 'en' ? 'Archive (2)' : 'Arsip (2)';
            expect(find.text(expectedHiddenChip), findsOneWidget);
            expect(find.text(expectedArchiveChip), findsOneWidget);

            // Toggle Privacy Peek ON -> verifikasi kartu DEBT_PAYABLE tersembunyi + badge mata 0 overflow
            await tester.tap(find.byKey(const Key('btn_toggle_hidden_pockets')));
            await tester.pumpAndSettle();
            expect(
              find.byKey(const Key('pocket_hidden_badge_p_hid_1')),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);

            // Buka PocketFormBottomSheet -> buka Smart Close Dialog -> pilih opsi Catat Pengeluaran Penutup (9 akun) -> 0 overflow
            await scrollAndTap(
              tester,
              find.byKey(const Key('pocket_card_p_vis_1')),
            );
            expect(tester.takeException(), isNull);
            await scrollAndTap(
              tester,
              find.byKey(const Key('btn_mark_pocket_done')),
            );
            expect(tester.takeException(), isNull);
            await tester.tap(find.byKey(const Key('close_option_expense')));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Tutup dialog & form sheet
            await tester.tap(
              find.text(locale.languageCode == 'en' ? 'Cancel' : 'Batal'),
            );
            await tester.pumpAndSettle();
            await scrollAndTap(
              tester,
              find.byTooltip(locale.languageCode == 'en' ? 'Close' : 'Tutup'),
            );

            // Buka ArchivedPocketsSheet -> verifikasi badge Completed & Paused 0 overflow
            await scrollAndTap(
              tester,
              find.byKey(const Key('btn_open_archived_pockets')),
            );
            expect(
              find.byKey(const Key('archived_status_completed_p_arch_done')),
              findsOneWidget,
            );
            expect(
              find.byKey(const Key('archived_status_paused_p_arch_pause')),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
            await tester.tap(
              find.byTooltip(locale.languageCode == 'en' ? 'Close' : 'Tutup'),
            );
            await tester.pumpAndSettle();
          }
        }
        await db.close();
      },
    );
  });
}
