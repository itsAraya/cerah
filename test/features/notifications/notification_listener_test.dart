import 'package:cerah/core/database/app_database.dart';
import 'package:cerah/core/engine/recalculation_engine.dart';
import 'package:cerah/core/localization/app_strings.dart';
import 'package:cerah/core/preferences/app_preferences_provider.dart';
import 'package:cerah/core/providers/finance_providers.dart';
import 'package:cerah/core/repositories/finance_repository.dart';
import 'package:cerah/core/theme/app_theme.dart';
import 'package:cerah/features/cycle_settings/presentation/cycle_settings_screen.dart';
import 'package:cerah/features/home/presentation/home_screen.dart';
import 'package:cerah/features/notifications/data/notification_listener_service.dart';
import 'package:cerah/features/notifications/presentation/notification_settings_screen.dart';
import 'package:cerah/features/scanner/data/share_intake_service.dart';
import 'package:cerah/features/transactions/presentation/widgets/quick_add_transaction_sheet.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const fixedNow = 1700000000000;
  const notifChannel = MethodChannel(NotificationListenerService.channelName);
  const shareChannel = MethodChannel(ShareIntakeService.channelName);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(notifChannel, null);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(shareChannel, null);
  });

  Future<(AppDatabase, FinanceRepository)> createSeededRepo() async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    const engine = RecalculationEngine();
    final repo = FinanceRepository(db: db, engine: engine);
    await repo.initialize(currentTimestamp: fixedNow);
    return (db, repo);
  }

  Future<AppPreferencesNotifier> createPreferencesNotifier({
    ThemeMode themeMode = ThemeMode.light,
    Locale locale = const Locale('id'),
  }) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final notifier = AppPreferencesNotifier(
      initialState: AppPreferencesState(themeMode: themeMode, locale: locale),
      prefs: prefs,
    );
    return notifier;
  }

  Future<void> sendNotificationPlatformTap(
    Map<String, dynamic> arguments,
  ) async {
    final byteData = const StandardMethodCodec().encodeMethodCall(
      MethodCall('onDetectedTransactionTapped', arguments),
    );
    await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .handlePlatformMessage(
      NotificationListenerService.channelName,
      byteData,
      (_) {},
    );
  }

  group('NotificationListenerService & HomeScreen Integration', () {
    test('Non-Android guard mengembalikan fallback aman tanpa memanggil MethodChannel',
        () async {
      var invoked = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(notifChannel, (_) async {
        invoked = true;
        return null;
      });

      final desktopService =
          NotificationListenerService(debugIsAndroidOverride: false);

      expect(await desktopService.isNotificationAccessGranted(), isFalse);
      expect(await desktopService.isPostNotificationGranted(), isFalse);
      expect(await desktopService.isListenerServiceConnected(), isFalse);
      expect(await desktopService.forceRebindListenerService(), isFalse);
      expect(await desktopService.openAutostartSettings(), isFalse);
      expect(await desktopService.sendTestDetectionNotification(), isFalse);
      expect(await desktopService.setNotificationLocale('en'), isFalse);
      expect(await desktopService.getInitialDetectedTransaction(), isNull);
      expect(
        await desktopService.getWhitelistedPackages(),
        isNotEmpty,
      );
      expect(invoked, isFalse);
    });

    test(
      'forceRebindListenerService & openAutostartSettings memanggil MethodChannel pada Android dan fallback aman saat exception',
      () async {
        final invoked = <String>[];
        var shouldThrow = false;

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(notifChannel, (call) async {
          invoked.add(call.method);
          if (shouldThrow) {
            throw PlatformException(code: 'ERR', message: 'mock error');
          }
          switch (call.method) {
            case 'forceRebindListenerService':
              return true;
            case 'openAutostartSettings':
              return true;
            default:
              return null;
          }
        });

        final androidService =
            NotificationListenerService(debugIsAndroidOverride: true);

        expect(await androidService.forceRebindListenerService(), isTrue);
        expect(await androidService.openAutostartSettings(), isTrue);
        expect(
          invoked,
          equals(['forceRebindListenerService', 'openAutostartSettings']),
        );

        shouldThrow = true;
        expect(await androidService.forceRebindListenerService(), isFalse);
        expect(await androidService.openAutostartSettings(), isFalse);
      },
    );

    test(
      'setNotificationLocale menyinkronkan kode bahasa ternormalisasi (en/id) ke MethodChannel pada Android & aman saat AppPreferencesNotifier berubah',
      () async {
        final syncedLocales = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(notifChannel, (call) async {
          if (call.method == 'setNotificationLocale') {
            final args = call.arguments as Map<Object?, Object?>;
            syncedLocales.add(args['localeCode']?.toString() ?? '');
            return true;
          }
          return null;
        });

        final androidService =
            NotificationListenerService(debugIsAndroidOverride: true);
        expect(await androidService.setNotificationLocale('en_US'), isTrue);
        expect(await androidService.setNotificationLocale('id'), isTrue);
        expect(await androidService.setNotificationLocale('fr'), isTrue);
        expect(syncedLocales, equals(['en', 'id', 'id']));

        // Verifikasi integrasi dengan AppPreferencesNotifier
        syncedLocales.clear();
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final notifier = AppPreferencesNotifier(
          initialState: const AppPreferencesState(locale: Locale('id')),
          prefs: prefs,
          notificationService: androidService,
        );

        await notifier.setLocale(const Locale('en'));
        await notifier.setLocale(const Locale('id'));
        expect(syncedLocales, equals(['en', 'id']));
      },
    );

    testWidgets(
      'HomeScreen Cold Start & Warm Start dari ketukan notifikasi membuka QuickAddTransactionSheet tanpa duplikasi dan berurutan dengan ShareIntakeService',
      (tester) async {
        final (db, repo) = await createSeededRepo();

        var getInitialNotifCalls = 0;
        final coldStartCallOrder = <String>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(shareChannel, (call) async {
          if (call.method == 'getInitialSharedPayload') {
            coldStartCallOrder.add('share');
            return null;
          }
          return null;
        });

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(notifChannel, (call) async {
          if (call.method == 'getInitialDetectedTransaction') {
            coldStartCallOrder.add('notif');
            getInitialNotifCalls++;
            return {
              'amount': 15000,
              'merchantOrNote': 'Tahu Walik',
              'accountId': 'account_bank_jago',
              'type': 'EXPENSE',
            };
          }
          return null;
        });

        final shareService = ShareIntakeService(debugIsAndroidOverride: true);
        final notifService =
            NotificationListenerService(debugIsAndroidOverride: true);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              financeRepositoryProvider.overrideWithValue(repo),
              shareIntakeServiceProvider.overrideWithValue(shareService),
              notificationListenerServiceProvider
                  .overrideWithValue(notifService),
              currentTimeProvider.overrideWithValue(fixedNow),
              transactionClockProvider.overrideWithValue(() => fixedNow),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              localizationsDelegates: AppStrings.localizationsDelegates,
              supportedLocales: AppStrings.supportedLocales,
              home: const HomeScreen(),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Cold Start membuka QuickAddTransactionSheet ter-prefill secara berurutan
        expect(coldStartCallOrder, equals(['share', 'notif']));
        expect(getInitialNotifCalls, equals(1));
        expect(find.byType(QuickAddTransactionSheet), findsOneWidget);
        expect(find.text('15.000'), findsOneWidget);
        expect(find.text('Tahu Walik'), findsOneWidget);

        // Warm Start masuk saat sheet masih terbuka -> tidak menumpuk sheet kedua
        await sendNotificationPlatformTap({
          'amount': 22000,
          'merchantOrNote': 'Kopi Susu',
          'accountId': 'account_gopay',
          'type': 'EXPENSE',
        });
        await tester.pumpAndSettle();
        expect(find.byType(QuickAddTransactionSheet), findsOneWidget);

        // Tutup sheet pertama, lalu kirim Warm Start baru -> sheet terbuka dengan payload baru
        Navigator.of(tester.element(find.byType(QuickAddTransactionSheet)))
            .pop();
        await tester.pumpAndSettle();
        expect(find.byType(QuickAddTransactionSheet), findsNothing);

        await sendNotificationPlatformTap({
          'amount': 120000,
          'merchantOrNote': 'Toko Elektronik',
          'accountId': 'account_shopee_paylater',
          'type': 'EXPENSE',
        });
        await tester.pumpAndSettle();

        expect(find.byType(QuickAddTransactionSheet), findsOneWidget);
        expect(find.text('120.000'), findsOneWidget);
        expect(find.text('Toko Elektronik'), findsOneWidget);

        await db.close();
      },
    );
  });

  group('NotificationSettingsScreen — Desktop Simulator, Android Mock & 360dp',
      () {
    testWidgets(
      'Navigasi dari CycleSettingsScreen -> NotificationSettingsScreen (Desktop Fallback) & Simulator Bank + Penolakan OTP',
      (tester) async {
        final (db, repo) = await createSeededRepo();

        final desktopNotifService =
            NotificationListenerService(debugIsAndroidOverride: false);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              financeRepositoryProvider.overrideWithValue(repo),
              notificationListenerServiceProvider
                  .overrideWithValue(desktopNotifService),
              currentTimeProvider.overrideWithValue(fixedNow),
              transactionClockProvider.overrideWithValue(() => fixedNow),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              locale: const Locale('id'),
              localizationsDelegates: AppStrings.localizationsDelegates,
              supportedLocales: AppStrings.supportedLocales,
              home: const CycleSettingsScreen(),
            ),
          ),
        );

        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('btn_notification_settings')));
        await tester.pumpAndSettle();

        expect(find.byType(NotificationSettingsScreen), findsOneWidget);
        expect(
          find.text(
              'Layanan deteksi notifikasi otomatis hanya aktif di perangkat Android.'),
          findsOneWidget,
        );

        // 1. Uji OTP BRImo BRI -> ditolak keras, sheet tidak terbuka, dan SnackBar bertema Cerah floating
        await tester.ensureVisible(find.byKey(const Key('sim_preset_otp_brimo')));
        await tester.tap(find.byKey(const Key('sim_preset_otp_brimo')));
        await tester.pumpAndSettle();

        expect(find.byType(QuickAddTransactionSheet), findsNothing);
        expect(find.byKey(const Key('sim_rejected_banner')), findsOneWidget);
        final otpSnackBar = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(otpSnackBar.behavior, equals(SnackBarBehavior.floating));
        expect(otpSnackBar.shape, isA<RoundedRectangleBorder>());

        // 2. Uji Bank Jago English (Xiaomi 11T Hyphen-Wrap) -> prefill Rp5.000 & Aneka Gorengan Putra Tasi
        await tester.ensureVisible(find.byKey(const Key('sim_preset_jago_en')));
        await tester.tap(find.byKey(const Key('sim_preset_jago_en')));
        await tester.pumpAndSettle();
        expect(find.byType(QuickAddTransactionSheet), findsOneWidget);
        expect(find.text('5.000'), findsOneWidget);
        expect(find.text('Aneka Gorengan Putra Tasi'), findsOneWidget);
        Navigator.of(tester.element(find.byType(QuickAddTransactionSheet)))
            .pop();
        await tester.pumpAndSettle();

        // 2B. Uji GoPay -> membuka QuickAddTransactionSheet ter-prefill lalu tutup
        await tester.ensureVisible(find.byKey(const Key('sim_preset_gopay')));
        await tester.tap(find.byKey(const Key('sim_preset_gopay')));
        await tester.pumpAndSettle();
        expect(find.byType(QuickAddTransactionSheet), findsOneWidget);
        expect(find.text('22.000'), findsOneWidget);
        expect(find.text('Kopi Susu'), findsOneWidget);
        Navigator.of(tester.element(find.byType(QuickAddTransactionSheet)))
            .pop();
        await tester.pumpAndSettle();

        // 3. Uji SPayLater -> membuka QuickAddTransactionSheet ter-prefill lalu tutup
        await tester
            .ensureVisible(find.byKey(const Key('sim_preset_spaylater')));
        await tester.tap(find.byKey(const Key('sim_preset_spaylater')));
        await tester.pumpAndSettle();
        expect(find.byType(QuickAddTransactionSheet), findsOneWidget);
        expect(find.text('120.000'), findsOneWidget);
        expect(find.text('Toko Elektronik'), findsOneWidget);
        Navigator.of(tester.element(find.byType(QuickAddTransactionSheet)))
            .pop();
        await tester.pumpAndSettle();

        // 4. Uji QRIS Bank Jago -> membuka QuickAddTransactionSheet ter-prefill & simpan
        await tester
            .ensureVisible(find.byKey(const Key('sim_preset_jago_qris')));
        await tester.tap(find.byKey(const Key('sim_preset_jago_qris')));
        await tester.pumpAndSettle();

        expect(find.byType(QuickAddTransactionSheet), findsOneWidget);
        expect(find.text('15.000'), findsOneWidget);
        expect(find.text('Tahu Walik'), findsOneWidget);

        // Simpan transaksi agar terbukti terhubung penuh ke database lokal
        final submitBtn = find.byKey(const Key('btn_submit_transaction'));
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();
        expect(find.byType(QuickAddTransactionSheet), findsNothing);

        final txs = await repo.getTransactions();
        expect(txs.length, equals(1));
        expect(txs.first.amount, equals(15000));
        expect(txs.first.merchantOrNote, equals('Tahu Walik'));
        expect(txs.first.accountId, equals('account_bank_jago'));

        await db.close();
      },
    );

    testWidgets(
      'Mode Android via mock MethodChannel menampilkan status izin, tombol OS settings, dan Switch Whitelist',
      (tester) async {
        final (db, repo) = await createSeededRepo();

        final invokedMethods = <String>[];
        var savedWhitelist = <String>[
          'com.jago.digitalBanking',
          'com.gojek.app',
          'id.dana',
          'com.shopee.id',
          'id.co.bri.brimo',
          'com.grabtaxi.passenger',
          'co.id.bankbsi.superapp',
          'id.flip',
        ];

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(notifChannel, (call) async {
          invokedMethods.add(call.method);
          switch (call.method) {
            case 'isNotificationAccessGranted':
              return true;
            case 'isPostNotificationGranted':
              return false;
            case 'isListenerServiceConnected':
              return true;
            case 'sendTestDetectionNotification':
              return true;
            case 'requestPostNotificationPermission':
              return true;
            case 'openNotificationAccessSettings':
            case 'openBatteryOptimizationSettings':
            case 'openAutostartSettings':
              return true;
            case 'forceRebindListenerService':
              return true;
            case 'getWhitelistedPackages':
              return savedWhitelist;
            case 'setWhitelistedPackages':
              final args = call.arguments as Map<Object?, Object?>;
              savedWhitelist = (args['packages'] as List<Object?>)
                  .map((e) => e.toString())
                  .toList();
              return true;
            default:
              return null;
          }
        });

        final androidNotifService =
            NotificationListenerService(debugIsAndroidOverride: true);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              financeRepositoryProvider.overrideWithValue(repo),
              notificationListenerServiceProvider
                  .overrideWithValue(androidNotifService),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              locale: const Locale('id'),
              localizationsDelegates: AppStrings.localizationsDelegates,
              supportedLocales: AppStrings.supportedLocales,
              home: const NotificationSettingsScreen(),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('android_notif_permissions_card')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('android_whitelist_card')), findsOneWidget);

        // Pastikan setiap aplikasi whitelist menampilkan badge nama akun spesifik (tidak lagi generik Default Account)
        expect(find.text('Akun: Bank Jago'), findsOneWidget);
        expect(find.text('Akun: GoPay'), findsOneWidget);
        expect(find.text('Akun: DANA'), findsOneWidget);
        expect(find.text('Akun: ShopeePay / Shopee PayLater'), findsOneWidget);
        expect(find.text('Akun: BRImo BRI'), findsOneWidget);
        expect(find.text('Akun: Grab'), findsOneWidget);
        expect(find.text('Akun: BYOND by BSI'), findsOneWidget);
        expect(find.text('Akun: Flip'), findsOneWidget);
        expect(find.text('Akun Default'), findsNothing);

        // Tekan tombol pengaturan akses, izin notifikasi 13+, dan baterai
        await tester.tap(find.byKey(const Key('btn_open_notif_access_settings')));
        await tester.tap(find.byKey(const Key('btn_request_post_notifications')));
        await tester.ensureVisible(
          find.byKey(const Key('btn_open_battery_settings')),
        );
        await tester.tap(find.byKey(const Key('btn_open_battery_settings')));
        await tester.ensureVisible(
          find.byKey(const Key('btn_open_autostart_settings')),
        );
        await tester.tap(find.byKey(const Key('btn_open_autostart_settings')));
        await tester.pumpAndSettle();

        expect(invokedMethods, contains('openNotificationAccessSettings'));
        expect(invokedMethods, contains('requestPostNotificationPermission'));
        expect(invokedMethods, contains('openBatteryOptimizationSettings'));
        expect(invokedMethods, contains('openAutostartSettings'));

        // Verifikasi badge status koneksi listener & tombol Kirim Notifikasi Tes
        expect(
          find.byKey(const Key('listener_connection_status_badge')),
          findsOneWidget,
        );
        expect(find.text('TERHUBUNG'), findsOneWidget);
        await tester.ensureVisible(
          find.byKey(const Key('btn_send_test_notification')),
        );
        await tester.tap(find.byKey(const Key('btn_send_test_notification')));
        await tester.pumpAndSettle();
        expect(invokedMethods, contains('sendTestDetectionNotification'));

        // Toggle salah satu switch whitelist -> sinkron ke MethodChannel & tampilkan floating SnackBar Cerah
        await tester.ensureVisible(
          find.byKey(const Key('switch_whitelist_id.flip')),
        );
        await tester.tap(find.byKey(const Key('switch_whitelist_id.flip')));
        await tester.pumpAndSettle();

        expect(invokedMethods, contains('setWhitelistedPackages'));
        expect(savedWhitelist, isNot(contains('id.flip')));
        expect(savedWhitelist, contains('id.co.bri.brimo'));
        expect(savedWhitelist, contains('com.grabtaxi.passenger'));
        expect(savedWhitelist, contains('co.id.bankbsi.superapp'));
        final savedSnackBar = tester.widget<SnackBar>(find.byType(SnackBar));
        expect(savedSnackBar.behavior, equals(SnackBarBehavior.floating));

        await db.close();
      },
    );

    testWidgets(
      'Tombol Sambungkan Ulang Instan (Rebind) menampilkan loading singkat, mengubah status Unbound -> Connected, & memberi feedback SnackBar (sukses & pending)',
      (tester) async {
        final (db, repo) = await createSeededRepo();

        var isConnected = false;
        var rebindShouldSucceed = true;
        var rebindCalls = 0;

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(notifChannel, (call) async {
          switch (call.method) {
            case 'isNotificationAccessGranted':
              return true;
            case 'isPostNotificationGranted':
              return true;
            case 'isListenerServiceConnected':
              return isConnected;
            case 'forceRebindListenerService':
              rebindCalls++;
              await Future<void>.delayed(const Duration(milliseconds: 50));
              if (rebindShouldSucceed) {
                isConnected = true;
                return true;
              }
              return false;
            case 'getWhitelistedPackages':
              return const ['com.jago.digitalBanking'];
            default:
              return null;
          }
        });

        final androidService =
            NotificationListenerService(debugIsAndroidOverride: true);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              appDatabaseProvider.overrideWithValue(db),
              financeRepositoryProvider.overrideWithValue(repo),
              notificationListenerServiceProvider
                  .overrideWithValue(androidService),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              locale: const Locale('id'),
              localizationsDelegates: AppStrings.localizationsDelegates,
              supportedLocales: AppStrings.supportedLocales,
              home: const NotificationSettingsScreen(),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Status awal: izin aktif tetapi listener belum terhubung
        expect(find.text('PERLU REBIND'), findsOneWidget);
        expect(
          find.byKey(const Key('btn_force_rebind_listener')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('autostart_settings_card')),
          findsOneWidget,
        );

        // 1. Uji kasus pending (masih terputus setelah request rebind)
        rebindShouldSucceed = false;
        await tester.ensureVisible(
          find.byKey(const Key('btn_force_rebind_listener')),
        );
        await tester.tap(find.byKey(const Key('btn_force_rebind_listener')));
        await tester.pump();
        expect(
          find.byKey(const Key('rebind_loading_indicator')),
          findsOneWidget,
        );
        await tester.pumpAndSettle();

        expect(rebindCalls, equals(1));
        expect(find.text('PERLU REBIND'), findsOneWidget);
        expect(
          find.textContaining('Permintaan sambung ulang dikirim'),
          findsOneWidget,
        );

        // 2. Uji kasus sukses (instan terhubung kembali)
        rebindShouldSucceed = true;
        await tester.tap(find.byKey(const Key('btn_force_rebind_listener')));
        await tester.pump();
        expect(
          find.byKey(const Key('rebind_loading_indicator')),
          findsOneWidget,
        );
        await tester.pumpAndSettle();

        expect(rebindCalls, equals(2));
        expect(find.text('TERHUBUNG'), findsOneWidget);
        expect(
          find.text('Listener berhasil disambungkan ulang!'),
          findsOneWidget,
        );

        await db.close();
      },
    );

    testWidgets(
      'Regression 360x800: 0 overflow pada NotificationSettingsScreen (Desktop & Android, ID/EN & Light/Dark Mode)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(notifChannel, (call) async {
          switch (call.method) {
            case 'isNotificationAccessGranted':
              return true;
            case 'isPostNotificationGranted':
              return false;
            case 'isListenerServiceConnected':
              return false;
            case 'getWhitelistedPackages':
              return const [
                'com.jago.digitalBanking',
                'com.gojek.app',
                'id.dana',
                'com.shopee.id',
                'id.co.bri.brimo',
                'com.grabtaxi.passenger',
                'co.id.bankbsi.superapp',
                'id.flip',
              ];
            default:
              return null;
          }
        });

        final (db, repo) = await createSeededRepo();

        for (final isAndroidMode in [false, true]) {
          for (final locale in [const Locale('id'), const Locale('en')]) {
            for (final isDark in [false, true]) {
              final notifier = await createPreferencesNotifier(
                themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
                locale: locale,
              );
              final service = NotificationListenerService(
                debugIsAndroidOverride: isAndroidMode,
              );

              await tester.pumpWidget(
                ProviderScope(
                  overrides: [
                    appDatabaseProvider.overrideWithValue(db),
                    financeRepositoryProvider.overrideWithValue(repo),
                    notificationListenerServiceProvider
                        .overrideWithValue(service),
                    appPreferencesProvider.overrideWith((_) => notifier),
                  ],
                  child: MaterialApp(
                    theme: AppTheme.lightTheme,
                    darkTheme: AppTheme.darkTheme,
                    themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
                    locale: locale,
                    localizationsDelegates: AppStrings.localizationsDelegates,
                    supportedLocales: AppStrings.supportedLocales,
                    home: const NotificationSettingsScreen(),
                  ),
                ),
              );

              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
          }
        }

        await db.close();
      },
    );
  });
}
