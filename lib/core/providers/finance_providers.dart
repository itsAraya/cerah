import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/analytics/data/csv_file_exporter.dart';
import '../../features/analytics/domain/analytics_engine.dart';
import '../../features/analytics/domain/csv_export_service.dart';
import '../../features/backup/data/backup_file_handler.dart';
import '../../features/backup/domain/backup_service.dart';
import '../../features/notifications/data/notification_listener_service.dart';
import '../../features/pockets/domain/split_bill_calculator.dart';
import '../../features/qris/data/my_qris_service.dart';
import '../../features/scanner/data/share_intake_service.dart';
import '../../features/updates/data/app_update_service.dart';
import '../database/app_database.dart';
import '../engine/recalculation_engine.dart';
import '../models/account_model.dart';
import '../models/category_model.dart';
import '../models/cycle_settings_model.dart';
import '../models/pocket_item_model.dart';
import '../models/pocket_model.dart';
import '../models/receivable_participant_model.dart';
import '../models/transaction_model.dart';
import '../preferences/app_preferences_provider.dart';
import '../repositories/finance_repository.dart';
import '../services/app_icon_service.dart';
import '../services/device_location_service.dart';
import '../services/screen_brightness_service.dart';

class CycleStatus {
  final int cycleDurationDays;
  final int activeCycleStart;
  final int activeCycleEnd;
  final int remainingDays;
  final String triggerMode;
  final int? fixedDayOfMonth;
  final bool isOverdue;

  const CycleStatus({
    required this.cycleDurationDays,
    required this.activeCycleStart,
    required this.activeCycleEnd,
    required this.remainingDays,
    required this.triggerMode,
    this.fixedDayOfMonth,
    required this.isOverdue,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CycleStatus &&
          runtimeType == other.runtimeType &&
          cycleDurationDays == other.cycleDurationDays &&
          activeCycleStart == other.activeCycleStart &&
          activeCycleEnd == other.activeCycleEnd &&
          remainingDays == other.remainingDays &&
          triggerMode == other.triggerMode &&
          fixedDayOfMonth == other.fixedDayOfMonth &&
          isOverdue == other.isOverdue;

  @override
  int get hashCode =>
      cycleDurationDays.hashCode ^
      activeCycleStart.hashCode ^
      activeCycleEnd.hashCode ^
      remainingDays.hashCode ^
      triggerMode.hashCode ^
      fixedDayOfMonth.hashCode ^
      isOverdue.hashCode;
}

// ==========================================
// CORE INFRASTRUCTURE PROVIDERS
// ==========================================

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final recalculationEngineProvider = Provider<RecalculationEngine>((ref) {
  return const RecalculationEngine();
});

class AppClockNotifier extends StateNotifier<int> {
  final int Function() _nowProvider;

  AppClockNotifier(this._nowProvider) : super(_nowProvider());

  /// Menyegarkan timestamp aktif dari sumber jam terkini (dipanggil saat
  /// `AppLifecycleState.resumed`, gestur *pull-to-refresh*, atau restore DB).
  void refresh() {
    state = _nowProvider();
  }
}

final transactionClockProvider = Provider<int Function()>((ref) {
  return () => DateTime.now().millisecondsSinceEpoch;
});

final appClockProvider = StateNotifierProvider<AppClockNotifier, int>((ref) {
  final clock = ref.watch(transactionClockProvider);
  return AppClockNotifier(clock);
});

final currentTimeProvider = Provider<int>((ref) {
  return ref.watch(appClockProvider);
});

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final engine = ref.watch(recalculationEngineProvider);
  return FinanceRepository(db: db, engine: engine);
});

final shareIntakeServiceProvider = Provider<ShareIntakeService>((ref) {
  final service = ShareIntakeService();
  ref.onDispose(service.clearListener);
  return service;
});

final notificationListenerServiceProvider =
    Provider<NotificationListenerService>((ref) {
  final service = NotificationListenerService();
  ref.onDispose(service.clearListener);
  return service;
});

final appIconServiceProvider = Provider<AppIconService>((ref) {
  return AppIconService();
});

final screenBrightnessServiceProvider =
    Provider<ScreenBrightnessService>((ref) {
  return const ScreenBrightnessService();
});

final deviceLocationServiceProvider = Provider<DeviceLocationService>((ref) {
  return const DeviceLocationService();
});

final analyticsEngineProvider = Provider<AnalyticsEngine>((ref) {
  return const AnalyticsEngine();
});

final csvExportServiceProvider = Provider<CsvExportService>((ref) {
  return const CsvExportService();
});

final csvFileExporterProvider = Provider<CsvFileExporter>((ref) {
  return const CsvFileExporter();
});

final splitBillCalculatorProvider = Provider<SplitBillCalculator>((ref) {
  return const SplitBillCalculator();
});

final myQrisServiceProvider = Provider<MyQrisService>((ref) {
  return MyQrisService();
});

final backupServiceProvider = Provider<BackupService>((ref) {
  final db = ref.watch(appDatabaseProvider);
  final clock = ref.watch(transactionClockProvider);
  return BackupService(db: db, clock: clock);
});

final backupFileHandlerProvider = Provider<BackupFileHandler>((ref) {
  return const BackupFileHandler();
});

final appUpdateServiceProvider = Provider<AppUpdateService>((ref) {
  final clock = ref.watch(transactionClockProvider);
  return AppUpdateService(clock: clock);
});

// ==========================================
// DATA STREAM PROVIDERS
// ==========================================

final accountsStreamProvider = StreamProvider<List<AccountModel>>((ref) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchAccounts();
});

final pocketsStreamProvider = StreamProvider<List<PocketModel>>((ref) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchPockets();
});

final categoriesStreamProvider = StreamProvider<List<CategoryModel>>((ref) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchCategories();
});

final cycleSettingsStreamProvider = StreamProvider<CycleSettingsModel>((ref) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchCycleSettings();
});

final transactionsStreamProvider = StreamProvider.family<List<TransactionModel>, int?>((ref, limit) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchTransactions(limit: limit);
});

final recentTransactionsStreamProvider = StreamProvider<List<TransactionModel>>((ref) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchTransactions(limit: 20);
});

final allTransactionsStreamProvider = StreamProvider<List<TransactionModel>>((ref) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchTransactions(limit: null);
});

final allReceivableParticipantsStreamProvider =
    StreamProvider<List<ReceivableParticipantModel>>((ref) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchAllReceivableParticipants();
});

final receivableParticipantsByPocketProvider = StreamProvider.family<
    List<ReceivableParticipantModel>, String>((ref, pocketId) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchReceivableParticipants(pocketId);
});

final allPocketItemsStreamProvider = StreamProvider<List<PocketItemModel>>((ref) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchAllPocketItems();
});

final pocketItemsByPocketProvider =
    StreamProvider.family<List<PocketItemModel>, String>((ref, pocketId) {
  final repo = ref.watch(financeRepositoryProvider);
  return repo.watchPocketItems(pocketId);
});

/// Daftar unik lokasi terakhir yang pernah dicatat user (terurut terbaru dulu)
/// untuk saran 1-tap offline di form transaksi.
final recentLocationsProvider = Provider<List<String>>((ref) {
  final txs = ref.watch(allTransactionsStreamProvider).value ?? const [];
  final seenLower = <String>{};
  final locations = <String>[];
  for (final tx in txs) {
    final loc = tx.location?.trim();
    if (loc != null && loc.isNotEmpty) {
      final key = loc.toLowerCase();
      if (seenLower.add(key)) {
        locations.add(loc);
        if (locations.length >= 12) break;
      }
    }
  }
  return locations;
});

// ==========================================
// DERIVED COMPUTED STATE PROVIDERS
// ==========================================

final mainSafeToSpendProvider = Provider<AsyncValue<int>>((ref) {
  final accountsAsync = ref.watch(accountsStreamProvider);
  final pocketsAsync = ref.watch(pocketsStreamProvider);
  final engine = ref.watch(recalculationEngineProvider);

  if (accountsAsync.hasError) {
    return AsyncValue.error(accountsAsync.error!, accountsAsync.stackTrace!);
  }
  if (pocketsAsync.hasError) {
    return AsyncValue.error(pocketsAsync.error!, pocketsAsync.stackTrace!);
  }

  if (accountsAsync.hasValue && pocketsAsync.hasValue) {
    final safeToSpend = engine.calculateMainSafeToSpend(
      accounts: accountsAsync.value!,
      pockets: pocketsAsync.value!,
    );
    return AsyncValue.data(safeToSpend);
  }

  return const AsyncValue.loading();
});

final totalReceivablesProvider = Provider<AsyncValue<int>>((ref) {
  final accountsAsync = ref.watch(accountsStreamProvider);
  final pocketsAsync = ref.watch(pocketsStreamProvider);
  final engine = ref.watch(recalculationEngineProvider);

  if (accountsAsync.hasError) {
    return AsyncValue.error(accountsAsync.error!, accountsAsync.stackTrace!);
  }
  if (pocketsAsync.hasError) {
    return AsyncValue.error(pocketsAsync.error!, pocketsAsync.stackTrace!);
  }

  if (pocketsAsync.hasValue) {
    final totalReceivables = engine.calculateTotalReceivables(
      pocketsAsync.value!,
    );
    return AsyncValue.data(totalReceivables);
  }

  return const AsyncValue.loading();
});

final effectiveMainWithReceivablesProvider = Provider<AsyncValue<int>>((ref) {
  final accountsAsync = ref.watch(accountsStreamProvider);
  final pocketsAsync = ref.watch(pocketsStreamProvider);
  final engine = ref.watch(recalculationEngineProvider);

  if (accountsAsync.hasError) {
    return AsyncValue.error(accountsAsync.error!, accountsAsync.stackTrace!);
  }
  if (pocketsAsync.hasError) {
    return AsyncValue.error(pocketsAsync.error!, pocketsAsync.stackTrace!);
  }

  if (accountsAsync.hasValue && pocketsAsync.hasValue) {
    final effectiveMain = engine.calculateEffectiveMainWithReceivables(
      accounts: accountsAsync.value!,
      pockets: pocketsAsync.value!,
    );
    return AsyncValue.data(effectiveMain);
  }

  return const AsyncValue.loading();
});

final activeCycleStatusProvider = Provider<AsyncValue<CycleStatus>>((ref) {
  final cycleAsync = ref.watch(cycleSettingsStreamProvider);
  final now = ref.watch(currentTimeProvider);
  final engine = ref.watch(recalculationEngineProvider);

  if (cycleAsync.hasError) {
    return AsyncValue.error(cycleAsync.error!, cycleAsync.stackTrace!);
  }

  if (cycleAsync.hasValue) {
    final cycle = cycleAsync.value!;
    final remainingDays = engine.calculateRemainingDays(
      activeCycleEnd: cycle.activeCycleEnd,
      nowTimestamp: now,
    );
    final isOverdue = now >= cycle.activeCycleEnd;

    return AsyncValue.data(
      CycleStatus(
        cycleDurationDays: cycle.cycleDurationDays,
        activeCycleStart: cycle.activeCycleStart,
        activeCycleEnd: cycle.activeCycleEnd,
        remainingDays: remainingDays,
        triggerMode: cycle.triggerMode,
        fixedDayOfMonth: cycle.fixedDayOfMonth,
        isOverdue: isOverdue,
      ),
    );
  }

  return const AsyncValue.loading();
});

final dailySpendingLimitProvider = Provider<AsyncValue<int>>((ref) {
  final safeToSpendAsync = ref.watch(mainSafeToSpendProvider);
  final cycleStatusAsync = ref.watch(activeCycleStatusProvider);
  final engine = ref.watch(recalculationEngineProvider);

  if (safeToSpendAsync.hasError) {
    return AsyncValue.error(safeToSpendAsync.error!, safeToSpendAsync.stackTrace!);
  }
  if (cycleStatusAsync.hasError) {
    return AsyncValue.error(cycleStatusAsync.error!, cycleStatusAsync.stackTrace!);
  }

  if (safeToSpendAsync.hasValue && cycleStatusAsync.hasValue) {
    final limit = engine.calculateDailySpendingLimit(
      mainSafeToSpend: safeToSpendAsync.value!,
      remainingDays: cycleStatusAsync.value!.remainingDays,
    );
    return AsyncValue.data(limit);
  }

  return const AsyncValue.loading();
});

final analyticsSnapshotProvider =
    Provider.family<AsyncValue<AnalyticsSnapshot>, int>((ref, monthsWindow) {
  final accountsAsync = ref.watch(accountsStreamProvider);
  final categoriesAsync = ref.watch(categoriesStreamProvider);
  final transactionsAsync = ref.watch(allTransactionsStreamProvider);
  final engine = ref.watch(analyticsEngineProvider);
  final clock = ref.watch(transactionClockProvider);
  final isEn = ref.watch(appPreferencesProvider.select((s) => s.isEnglish));

  if (accountsAsync.hasError) {
    return AsyncValue.error(accountsAsync.error!, accountsAsync.stackTrace!);
  }
  if (categoriesAsync.hasError) {
    return AsyncValue.error(
      categoriesAsync.error!,
      categoriesAsync.stackTrace!,
    );
  }
  if (transactionsAsync.hasError) {
    return AsyncValue.error(
      transactionsAsync.error!,
      transactionsAsync.stackTrace!,
    );
  }

  if (accountsAsync.hasValue &&
      categoriesAsync.hasValue &&
      transactionsAsync.hasValue) {
    final nowTimestamp = clock();
    final snapshot = engine.buildSnapshot(
      accounts: accountsAsync.value!,
      categories: categoriesAsync.value!,
      transactions: transactionsAsync.value!,
      nowTimestamp: nowTimestamp,
      monthsWindow: monthsWindow,
      isEn: isEn,
    );
    return AsyncValue.data(snapshot);
  }

  return const AsyncValue.loading();
});

final analyticsSnapshotForPeriodProvider =
    Provider.family<AsyncValue<AnalyticsSnapshot>, AnalyticsPeriodQuery>(
  (ref, periodQuery) {
    final accountsAsync = ref.watch(accountsStreamProvider);
    final categoriesAsync = ref.watch(categoriesStreamProvider);
    final transactionsAsync = ref.watch(allTransactionsStreamProvider);
    final cycleAsync = ref.watch(cycleSettingsStreamProvider);
    final engine = ref.watch(analyticsEngineProvider);
    final clock = ref.watch(transactionClockProvider);
    final isEn = ref.watch(appPreferencesProvider.select((s) => s.isEnglish));

    if (accountsAsync.hasError) {
      return AsyncValue.error(accountsAsync.error!, accountsAsync.stackTrace!);
    }
    if (categoriesAsync.hasError) {
      return AsyncValue.error(
        categoriesAsync.error!,
        categoriesAsync.stackTrace!,
      );
    }
    if (transactionsAsync.hasError) {
      return AsyncValue.error(
        transactionsAsync.error!,
        transactionsAsync.stackTrace!,
      );
    }
    if (cycleAsync.hasError) {
      return AsyncValue.error(cycleAsync.error!, cycleAsync.stackTrace!);
    }

    if (accountsAsync.hasValue &&
        categoriesAsync.hasValue &&
        transactionsAsync.hasValue) {
      final nowTimestamp = clock();
      final cycle = cycleAsync.valueOrNull;
      final snapshot = engine.buildSnapshotForPeriod(
        accounts: accountsAsync.value!,
        categories: categoriesAsync.value!,
        transactions: transactionsAsync.value!,
        nowTimestamp: nowTimestamp,
        periodQuery: periodQuery,
        activeCycleStartMs: cycle?.activeCycleStart,
        activeCycleEndMs: cycle?.activeCycleEnd,
        isEn: isEn,
      );
      return AsyncValue.data(snapshot);
    }

    return const AsyncValue.loading();
  },
);

final archivedPocketsProvider = Provider<AsyncValue<List<PocketModel>>>((ref) {
  final pocketsAsync = ref.watch(pocketsStreamProvider);
  return pocketsAsync.whenData(
    (pockets) => pockets.where((p) => !p.isActive).toList(),
  );
});

/// Menyegarkan seluruh stream & derived Riverpod providers setelah proses
/// restore database selesai, TANPA menyentuh / meng-invalidate `appDatabaseProvider`.
void invalidateFinanceProviders(WidgetRef ref) {
  ref.read(appClockProvider.notifier).refresh();
  ref.invalidate(accountsStreamProvider);
  ref.invalidate(pocketsStreamProvider);
  ref.invalidate(archivedPocketsProvider);
  ref.invalidate(categoriesStreamProvider);
  ref.invalidate(cycleSettingsStreamProvider);
  ref.invalidate(transactionsStreamProvider);
  ref.invalidate(recentTransactionsStreamProvider);
  ref.invalidate(allTransactionsStreamProvider);
  ref.invalidate(allReceivableParticipantsStreamProvider);
  ref.invalidate(receivableParticipantsByPocketProvider);
  ref.invalidate(allPocketItemsStreamProvider);
  ref.invalidate(pocketItemsByPocketProvider);
  ref.invalidate(mainSafeToSpendProvider);
  ref.invalidate(totalReceivablesProvider);
  ref.invalidate(effectiveMainWithReceivablesProvider);
  ref.invalidate(activeCycleStatusProvider);
  ref.invalidate(dailySpendingLimitProvider);
  ref.invalidate(analyticsSnapshotProvider);
  ref.invalidate(analyticsSnapshotForPeriodProvider);
}
