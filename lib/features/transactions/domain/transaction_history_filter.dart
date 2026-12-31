import '../../../core/models/account_model.dart';
import '../../../core/models/category_model.dart';
import '../../../core/models/cycle_settings_model.dart';
import '../../../core/models/pocket_model.dart';
import '../../../core/models/transaction_model.dart';

enum TransactionDatePeriod {
  all,
  currentCycle,
  thisMonth,
  custom,
}

class TransactionHistoryFilter {
  final String searchQuery;
  final String? typeFilter; // null = all, or 'EXPENSE' | 'INCOME' | 'TRANSFER'
  final String? accountId;
  final String? categoryId;
  final TransactionDatePeriod period;
  final int? customStartMs;
  final int? customEndMs;

  const TransactionHistoryFilter({
    this.searchQuery = '',
    this.typeFilter,
    this.accountId,
    this.categoryId,
    this.period = TransactionDatePeriod.all,
    this.customStartMs,
    this.customEndMs,
  });

  bool get hasActiveFilters =>
      searchQuery.trim().isNotEmpty ||
      typeFilter != null ||
      accountId != null ||
      categoryId != null ||
      period != TransactionDatePeriod.all;

  TransactionHistoryFilter copyWith({
    String? searchQuery,
    String? typeFilter,
    bool clearTypeFilter = false,
    String? accountId,
    bool clearAccountId = false,
    String? categoryId,
    bool clearCategoryId = false,
    TransactionDatePeriod? period,
    int? customStartMs,
    int? customEndMs,
    bool clearCustomRange = false,
  }) {
    return TransactionHistoryFilter(
      searchQuery: searchQuery ?? this.searchQuery,
      typeFilter: clearTypeFilter ? null : (typeFilter ?? this.typeFilter),
      accountId: clearAccountId ? null : (accountId ?? this.accountId),
      categoryId: clearCategoryId ? null : (categoryId ?? this.categoryId),
      period: period ?? this.period,
      customStartMs:
          clearCustomRange ? null : (customStartMs ?? this.customStartMs),
      customEndMs: clearCustomRange ? null : (customEndMs ?? this.customEndMs),
    );
  }
}

class TransactionDateGroup {
  final DateTime date;
  final int representativeTimestampMs;
  final List<TransactionModel> transactions;

  const TransactionDateGroup({
    required this.date,
    required this.representativeTimestampMs,
    required this.transactions,
  });
}

class FilteredTransactionsSummary {
  final int count;
  final int totalIncome;
  final int totalExpense;

  const FilteredTransactionsSummary({
    required this.count,
    required this.totalIncome,
    required this.totalExpense,
  });
}

/// Pure Dart engine untuk pencarian, penyaringan, ringkasan, dan pengelompokan
/// riwayat transaksi secara deterministik dan 100% integer murni.
class TransactionHistoryHelper {
  const TransactionHistoryHelper._();

  static List<TransactionModel> filterTransactions({
    required List<TransactionModel> transactions,
    required TransactionHistoryFilter filter,
    required List<AccountModel> accounts,
    required List<CategoryModel> categories,
    required List<PocketModel> pockets,
    required int nowTimestampMs,
    CycleSettingsModel? cycleSettings,
    String Function(String categoryId, String rawName)? localizedCategoryName,
  }) {
    final accountsById = {for (final a in accounts) a.id: a};
    final categoriesById = {for (final c in categories) c.id: c};
    final pocketsById = {for (final p in pockets) p.id: p};

    final query = filter.searchQuery.trim().toLowerCase();

    final nowDt = DateTime.fromMillisecondsSinceEpoch(nowTimestampMs);
    final int? rangeStartMs;
    final int? rangeEndMs;

    switch (filter.period) {
      case TransactionDatePeriod.all:
        rangeStartMs = null;
        rangeEndMs = null;
        break;
      case TransactionDatePeriod.currentCycle:
        rangeStartMs = cycleSettings?.activeCycleStart;
        rangeEndMs = cycleSettings?.activeCycleEnd;
        break;
      case TransactionDatePeriod.thisMonth:
        final monthStart = DateTime(nowDt.year, nowDt.month, 1);
        final nextMonthStart = DateTime(nowDt.year, nowDt.month + 1, 1);
        rangeStartMs = monthStart.millisecondsSinceEpoch;
        rangeEndMs = nextMonthStart.millisecondsSinceEpoch - 1;
        break;
      case TransactionDatePeriod.custom:
        if (filter.customStartMs != null && filter.customEndMs != null) {
          final startDt =
              DateTime.fromMillisecondsSinceEpoch(filter.customStartMs!);
          final endDt =
              DateTime.fromMillisecondsSinceEpoch(filter.customEndMs!);
          rangeStartMs =
              DateTime(startDt.year, startDt.month, startDt.day)
                  .millisecondsSinceEpoch;
          rangeEndMs =
              DateTime(endDt.year, endDt.month, endDt.day, 23, 59, 59, 999)
                  .millisecondsSinceEpoch;
        } else {
          rangeStartMs = null;
          rangeEndMs = null;
        }
        break;
    }

    final result = <TransactionModel>[];
    for (final tx in transactions) {
      if (filter.typeFilter != null && tx.type != filter.typeFilter) {
        continue;
      }

      if (filter.accountId != null &&
          tx.accountId != filter.accountId &&
          tx.destinationAccountId != filter.accountId) {
        continue;
      }

      if (filter.categoryId != null && tx.categoryId != filter.categoryId) {
        continue;
      }

      if (rangeStartMs != null && tx.timestamp < rangeStartMs) {
        continue;
      }
      if (rangeEndMs != null && tx.timestamp > rangeEndMs) {
        continue;
      }

      if (query.isNotEmpty) {
        final merchant = (tx.merchantOrNote ?? '').toLowerCase();
        final desc = (tx.note ?? '').toLowerCase();
        final loc = (tx.location ?? '').toLowerCase();
        final srcAcc = (accountsById[tx.accountId]?.name ?? '').toLowerCase();
        final dstAcc = tx.destinationAccountId != null
            ? (accountsById[tx.destinationAccountId!]?.name ?? '').toLowerCase()
            : '';
        final cat = categoriesById[tx.categoryId];
        final rawCatName = (cat?.name ?? '').toLowerCase();
        final locCatName = (cat != null && localizedCategoryName != null)
            ? localizedCategoryName(cat.id, cat.name).toLowerCase()
            : '';
        final pocketName = tx.pocketId != null
            ? (pocketsById[tx.pocketId!]?.name ?? '').toLowerCase()
            : '';
        final typeLabel = tx.type.toLowerCase();

        final matched = merchant.contains(query) ||
            desc.contains(query) ||
            loc.contains(query) ||
            srcAcc.contains(query) ||
            dstAcc.contains(query) ||
            rawCatName.contains(query) ||
            locCatName.contains(query) ||
            pocketName.contains(query) ||
            typeLabel.contains(query);

        if (!matched) {
          continue;
        }
      }

      result.add(tx);
    }

    return result;
  }

  /// Menghitung ringkasan arus kas hasil filter dengan mengecualikan `TRANSFER`
  /// dari total Pemasukan & Pengeluaran (konsisten dengan `AnalyticsEngine`).
  static FilteredTransactionsSummary computeSummary(
    List<TransactionModel> transactions,
  ) {
    var totalIncome = 0;
    var totalExpense = 0;
    for (final tx in transactions) {
      if (tx.type == 'INCOME') {
        totalIncome += tx.amount;
      } else if (tx.type == 'EXPENSE') {
        totalExpense += tx.amount;
      }
    }
    return FilteredTransactionsSummary(
      count: transactions.length,
      totalIncome: totalIncome,
      totalExpense: totalExpense,
    );
  }

  /// Mengelompokkan transaksi (yang sudah terurut kronologis DESC) berdasarkan
  /// tanggal kalender lokal `(year, month, day)`.
  static List<TransactionDateGroup> groupByDate(
    List<TransactionModel> transactions,
  ) {
    if (transactions.isEmpty) return const [];

    final groups = <TransactionDateGroup>[];
    DateTime? currentDate;
    List<TransactionModel>? currentItems;

    for (final tx in transactions) {
      final dt = DateTime.fromMillisecondsSinceEpoch(tx.timestamp);
      final dayOnly = DateTime(dt.year, dt.month, dt.day);
      if (currentDate == null || currentDate != dayOnly) {
        currentDate = dayOnly;
        currentItems = <TransactionModel>[tx];
        groups.add(
          TransactionDateGroup(
            date: dayOnly,
            representativeTimestampMs: tx.timestamp,
            transactions: currentItems,
          ),
        );
      } else {
        currentItems!.add(tx);
      }
    }

    return groups;
  }
}
