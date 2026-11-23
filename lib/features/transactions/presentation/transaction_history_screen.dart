import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/localization/app_strings.dart';
import '../../../core/models/account_model.dart';
import '../../../core/models/category_model.dart';
import '../../../core/models/pocket_model.dart';
import '../../../core/preferences/app_preferences_provider.dart';
import '../../../core/providers/finance_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/transaction_time_formatter.dart';
import '../domain/transaction_history_filter.dart';
import 'widgets/transaction_detail_sheet.dart';
import 'widgets/transaction_list_tile.dart';

class TransactionHistoryScreen extends ConsumerStatefulWidget {
  const TransactionHistoryScreen({super.key});

  @override
  ConsumerState<TransactionHistoryScreen> createState() =>
      _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState
    extends ConsumerState<TransactionHistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  TransactionHistoryFilter _filter = const TransactionHistoryFilter();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _resetAllFilters() {
    _searchController.clear();
    setState(() {
      _filter = const TransactionHistoryFilter();
    });
  }

  Future<void> _pickCustomDateRange(int nowTimestampMs) async {
    final now = DateTime.fromMillisecondsSinceEpoch(nowTimestampMs);
    final lastDate = DateTime(now.year, now.month, now.day);
    final firstDate = DateTime(2020, 1, 1);

    DateTimeRange? initialRange;
    if (_filter.customStartMs != null && _filter.customEndMs != null) {
      var s = DateTime.fromMillisecondsSinceEpoch(_filter.customStartMs!);
      var e = DateTime.fromMillisecondsSinceEpoch(_filter.customEndMs!);
      s = DateTime(s.year, s.month, s.day);
      e = DateTime(e.year, e.month, e.day);
      if (s.isBefore(firstDate)) s = firstDate;
      if (e.isAfter(lastDate)) e = lastDate;
      if (!s.isAfter(e)) {
        initialRange = DateTimeRange(start: s, end: e);
      }
    }

    final picked = await showDateRangePicker(
      context: context,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDateRange: initialRange,
    );
    if (picked == null || !mounted) return;

    setState(() {
      _filter = _filter.copyWith(
        period: TransactionDatePeriod.custom,
        customStartMs: picked.start.millisecondsSinceEpoch,
        customEndMs: picked.end.millisecondsSinceEpoch,
      );
    });
  }

  Future<void> _pickAccountFilter(List<AccountModel> accounts) async {
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    final selected = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: palette.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.65,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.surfaceBorder,
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                  child: Text(
                    strings.chooseAccountFilterTitle,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                Flexible(
                  child: ListView(
                    key: const Key('account_filter_list'),
                    shrinkWrap: true,
                    children: [
                      ListTile(
                        key: const Key('account_filter_option_all'),
                        leading: Icon(
                          Icons.account_balance_wallet_outlined,
                          color: palette.primaryAction,
                        ),
                        title: Text(
                          strings.filterAllAccountsOption,
                          style: TextStyle(
                            fontWeight: _filter.accountId == null
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                        trailing: _filter.accountId == null
                            ? Icon(Icons.check_rounded,
                                color: palette.primaryAction)
                            : null,
                        onTap: () => Navigator.of(sheetContext).pop('__ALL__'),
                      ),
                      ...accounts.map((acc) {
                        final isSelected = _filter.accountId == acc.id;
                        return ListTile(
                          key: Key('account_filter_option_${acc.id}'),
                          leading: Icon(
                            acc.type == 'LIABILITY'
                                ? Icons.credit_card_rounded
                                : Icons.account_balance_rounded,
                            color: acc.type == 'LIABILITY'
                                ? palette.warningIndicator
                                : palette.softContainerText,
                          ),
                          title: Text(
                            acc.name,
                            style: TextStyle(
                              fontWeight: isSelected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          trailing: isSelected
                              ? Icon(Icons.check_rounded,
                                  color: palette.primaryAction)
                              : null,
                          onTap: () => Navigator.of(sheetContext).pop(acc.id),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );

    if (selected == null || !mounted) return;
    setState(() {
      if (selected == '__ALL__') {
        _filter = _filter.copyWith(clearAccountId: true);
      } else {
        _filter = _filter.copyWith(accountId: selected);
      }
    });
  }

  Future<void> _pickCategoryFilter(List<CategoryModel> categories) async {
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    final selected = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: palette.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.65,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 12),
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.surfaceBorder,
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
                  child: Text(
                    strings.chooseCategoryFilterTitle,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                Flexible(
                  child: ListView(
                    key: const Key('category_filter_list'),
                    shrinkWrap: true,
                    children: [
                      ListTile(
                        key: const Key('category_filter_option_all'),
                        leading: Icon(
                          Icons.category_outlined,
                          color: palette.primaryAction,
                        ),
                        title: Text(
                          strings.filterAllCategoriesOption,
                          style: TextStyle(
                            fontWeight: _filter.categoryId == null
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                        trailing: _filter.categoryId == null
                            ? Icon(Icons.check_rounded,
                                color: palette.primaryAction)
                            : null,
                        onTap: () => Navigator.of(sheetContext).pop('__ALL__'),
                      ),
                      ...categories.map((cat) {
                        final isSelected = _filter.categoryId == cat.id;
                        return ListTile(
                          key: Key('category_filter_option_${cat.id}'),
                          leading: Icon(
                            resolveTransactionCategoryIcon(cat.id, cat.icon),
                            color: cat.type == 'INCOME'
                                ? palette.positiveIndicator
                                : palette.softContainerText,
                          ),
                          title: Text(
                            strings.categoryDisplayName(cat.id, cat.name),
                            style: TextStyle(
                              fontWeight: isSelected
                                  ? FontWeight.w800
                                  : FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                          trailing: isSelected
                              ? Icon(Icons.check_rounded,
                                  color: palette.primaryAction)
                              : null,
                          onTap: () => Navigator.of(sheetContext).pop(cat.id),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );

    if (selected == null || !mounted) return;
    setState(() {
      if (selected == '__ALL__') {
        _filter = _filter.copyWith(clearCategoryId: true);
      } else {
        _filter = _filter.copyWith(categoryId: selected);
      }
    });
  }

  String _formatCustomRangeShort(AppStrings strings) {
    if (_filter.customStartMs == null || _filter.customEndMs == null) {
      return strings.filterPeriodCustom;
    }
    final startLabel = TransactionTimeFormatter.formatDateGroupHeader(
      timestampMs: _filter.customStartMs!,
      nowTimestampMs: 0, // always full date
      isEn: strings.isEn,
    );
    final endLabel = TransactionTimeFormatter.formatDateGroupHeader(
      timestampMs: _filter.customEndMs!,
      nowTimestampMs: 0,
      isEn: strings.isEn,
    );
    return '$startLabel – $endLabel';
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final onPrimary = palette.isDark ? const Color(0xFF081E2E) : Colors.white;

    final transactionsAsync = ref.watch(allTransactionsStreamProvider);
    final accounts =
        ref.watch(accountsStreamProvider).value ?? const <AccountModel>[];
    final categories =
        ref.watch(categoriesStreamProvider).value ?? const <CategoryModel>[];
    final pockets =
        ref.watch(pocketsStreamProvider).value ?? const <PocketModel>[];
    final cycleSettings = ref.watch(cycleSettingsStreamProvider).value;
    // Guardrail 5: Gunakan currentTimeProvider agar deterministik & reaktif
    final nowTimestamp = ref.watch(currentTimeProvider);

    final accountsById = {for (final a in accounts) a.id: a.name};
    final categoriesById = {for (final c in categories) c.id: c};
    final pocketsById = {for (final p in pockets) p.id: p.name};

    final selectedAccountLabel = _filter.accountId != null
        ? (accountsById[_filter.accountId!] ?? strings.filterAccountChipDefault)
        : strings.filterAccountChipDefault;

    final selectedCategory =
        _filter.categoryId != null ? categoriesById[_filter.categoryId!] : null;
    final selectedCategoryLabel = selectedCategory != null
        ? strings.categoryDisplayName(
            selectedCategory.id,
            selectedCategory.name,
          )
        : strings.filterCategoryChipDefault;

    return Scaffold(
      backgroundColor: palette.backgroundCanvas,
      appBar: AppBar(
        title: Text(strings.transactionHistoryTitle),
        actions: [
          if (_filter.hasActiveFilters)
            TextButton(
              key: const Key('btn_reset_history_filters'),
              onPressed: _resetAllFilters,
              child: Text(
                strings.resetFiltersButton,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: palette.primaryAction,
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar & Filter Chips
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: TextField(
              key: const Key('input_search_transactions'),
              controller: _searchController,
              style: TextStyle(color: palette.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: strings.searchTransactionsHint,
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: palette.textSecondary,
                  size: 20,
                ),
                suffixIcon: _filter.searchQuery.isNotEmpty
                    ? IconButton(
                        key: const Key('btn_clear_search'),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _filter = _filter.copyWith(searchQuery: '');
                          });
                        },
                        icon: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: palette.textSecondary,
                        ),
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
              ),
              onChanged: (val) =>
                  setState(() => _filter = _filter.copyWith(searchQuery: val)),
            ),
          ),
          const SizedBox(height: 10),

          // Baris 1: Filter Tipe (Chip tanpa border)
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                _buildTypeFilterChip(
                  chipKey: const Key('filter_type_all'),
                  label: strings.filterAllLabel,
                  typeValue: null,
                  palette: palette,
                  onPrimary: onPrimary,
                ),
                const SizedBox(width: 8),
                _buildTypeFilterChip(
                  chipKey: const Key('filter_type_EXPENSE'),
                  label: strings.tabExpense,
                  typeValue: 'EXPENSE',
                  palette: palette,
                  onPrimary: onPrimary,
                ),
                const SizedBox(width: 8),
                _buildTypeFilterChip(
                  chipKey: const Key('filter_type_INCOME'),
                  label: strings.tabIncome,
                  typeValue: 'INCOME',
                  palette: palette,
                  onPrimary: onPrimary,
                ),
                const SizedBox(width: 8),
                _buildTypeFilterChip(
                  chipKey: const Key('filter_type_TRANSFER'),
                  label: strings.tabTransfer,
                  typeValue: 'TRANSFER',
                  palette: palette,
                  onPrimary: onPrimary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Baris 2: Filter Rentang Waktu, Akun, & Kategori (Chip tanpa border)
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                _buildPeriodFilterChip(
                  chipKey: const Key('filter_period_all'),
                  label: strings.filterPeriodAll,
                  period: TransactionDatePeriod.all,
                  palette: palette,
                  onPrimary: onPrimary,
                ),
                const SizedBox(width: 8),
                _buildPeriodFilterChip(
                  chipKey: const Key('filter_period_currentCycle'),
                  label: strings.filterPeriodCurrentCycle,
                  period: TransactionDatePeriod.currentCycle,
                  palette: palette,
                  onPrimary: onPrimary,
                ),
                const SizedBox(width: 8),
                _buildPeriodFilterChip(
                  chipKey: const Key('filter_period_thisMonth'),
                  label: strings.filterPeriodThisMonth,
                  period: TransactionDatePeriod.thisMonth,
                  palette: palette,
                  onPrimary: onPrimary,
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  key: const Key('filter_period_custom'),
                  side: BorderSide.none,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  selected: _filter.period == TransactionDatePeriod.custom,
                  selectedColor: palette.primaryAction,
                  backgroundColor: palette.softContainer,
                  label: Text(
                    _filter.period == TransactionDatePeriod.custom
                        ? _formatCustomRangeShort(strings)
                        : strings.filterPeriodCustom,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _filter.period == TransactionDatePeriod.custom
                          ? onPrimary
                          : palette.softContainerText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  onSelected: (_) => _pickCustomDateRange(nowTimestamp),
                ),
                const SizedBox(width: 8),
                ActionChip(
                  key: const Key('filter_account_chip'),
                  side: BorderSide.none,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: _filter.accountId != null
                      ? palette.primaryAction
                      : palette.softContainer,
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        selectedAccountLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _filter.accountId != null
                              ? onPrimary
                              : palette.softContainerText,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: _filter.accountId != null
                            ? onPrimary
                            : palette.softContainerText,
                      ),
                    ],
                  ),
                  onPressed: () => _pickAccountFilter(accounts),
                ),
                const SizedBox(width: 8),
                ActionChip(
                  key: const Key('filter_category_chip'),
                  side: BorderSide.none,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: _filter.categoryId != null
                      ? palette.primaryAction
                      : palette.softContainer,
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        selectedCategoryLabel,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _filter.categoryId != null
                              ? onPrimary
                              : palette.softContainerText,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: _filter.categoryId != null
                            ? onPrimary
                            : palette.softContainerText,
                      ),
                    ],
                  ),
                  onPressed: () => _pickCategoryFilter(categories),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Konten Daftar Terkelompok Tanggal
          Expanded(
            child: transactionsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    strings.failedToLoadTransactions(e),
                    style: TextStyle(color: palette.deficitAlert),
                  ),
                ),
              ),
              data: (allTransactions) {
                if (allTransactions.isEmpty) {
                  return _buildEmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: strings.noTransactionsTitle,
                    subtitle: strings.noTransactionsSubtitle,
                    showReset: false,
                    palette: palette,
                    strings: strings,
                  );
                }

                final filtered = TransactionHistoryHelper.filterTransactions(
                  transactions: allTransactions,
                  filter: _filter,
                  accounts: accounts,
                  categories: categories,
                  pockets: pockets,
                  nowTimestampMs: nowTimestamp,
                  cycleSettings: cycleSettings,
                  localizedCategoryName: strings.categoryDisplayName,
                );

                if (filtered.isEmpty) {
                  return _buildEmptyState(
                    icon: Icons.search_off_rounded,
                    title: strings.noFilteredTransactionsTitle,
                    subtitle: strings.noFilteredTransactionsSubtitle,
                    showReset: _filter.hasActiveFilters,
                    palette: palette,
                    strings: strings,
                  );
                }

                final summary = TransactionHistoryHelper.computeSummary(filtered);
                final groups = TransactionHistoryHelper.groupByDate(filtered);

                return ListView.builder(
                  key: const Key('transaction_history_list'),
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                  itemCount: groups.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _buildSummaryCard(summary, palette, strings),
                      );
                    }
                    final group = groups[index - 1];
                    final headerLabel =
                        TransactionTimeFormatter.formatDateGroupHeader(
                      timestampMs: group.representativeTimestampMs,
                      nowTimestampMs: nowTimestamp,
                      isEn: strings.isEn,
                    );

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(
                              left: 4,
                              bottom: 8,
                            ),
                            child: Text(
                              headerLabel,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                                color: palette.textSecondary,
                                letterSpacing: 0.1,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          ...List.generate(group.transactions.length, (i) {
                            final tx = group.transactions[i];
                            final srcName = accountsById[tx.accountId] ??
                                strings.fallbackAccount;
                            final dstName = tx.destinationAccountId != null
                                ? accountsById[tx.destinationAccountId!]
                                : null;
                            final pocketName = tx.pocketId != null
                                ? pocketsById[tx.pocketId!]
                                : null;
                            final catIcon = categoriesById[tx.categoryId]?.icon;

                            return Padding(
                              padding: EdgeInsets.only(
                                bottom:
                                    i < group.transactions.length - 1 ? 10 : 0,
                              ),
                              child: TransactionListTile(
                                transaction: tx,
                                accountName: srcName,
                                destinationAccountName: dstName,
                                pocketName: pocketName,
                                categoryIconName: catIcon,
                                nowTimestamp: nowTimestamp,
                                timeOnly: true,
                                onTap: () => showTransactionDetailSheet(
                                  context,
                                  transaction: tx,
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeFilterChip({
    required Key chipKey,
    required String label,
    required String? typeValue,
    required AppPalette palette,
    required Color onPrimary,
  }) {
    final isSelected = _filter.typeFilter == typeValue;
    return ChoiceChip(
      key: chipKey,
      side: BorderSide.none,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      selected: isSelected,
      selectedColor: palette.primaryAction,
      backgroundColor: palette.softContainer,
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isSelected ? onPrimary : palette.softContainerText,
        ),
      ),
      onSelected: (_) {
        setState(() {
          if (typeValue == null) {
            _filter = _filter.copyWith(clearTypeFilter: true);
          } else {
            _filter = _filter.copyWith(typeFilter: typeValue);
          }
        });
      },
    );
  }

  Widget _buildPeriodFilterChip({
    required Key chipKey,
    required String label,
    required TransactionDatePeriod period,
    required AppPalette palette,
    required Color onPrimary,
  }) {
    final isSelected = _filter.period == period;
    return ChoiceChip(
      key: chipKey,
      side: BorderSide.none,
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      selected: isSelected,
      selectedColor: palette.primaryAction,
      backgroundColor: palette.softContainer,
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isSelected ? onPrimary : palette.softContainerText,
        ),
      ),
      onSelected: (_) {
        setState(() {
          _filter = _filter.copyWith(
            period: period,
            clearCustomRange: period != TransactionDatePeriod.custom,
          );
        });
      },
    );
  }

  Widget _buildSummaryCard(
    FilteredTransactionsSummary summary,
    AppPalette palette,
    AppStrings strings,
  ) {
    return Container(
      key: const Key('history_summary_card'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.filteredCountLabel(summary.count),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: palette.textSecondary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.filteredIncomeSummaryLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '+${CurrencyFormatter.formatRupiah(summary.totalIncome)}',
                        key: const Key('history_summary_income'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: palette.positiveIndicator,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      strings.filteredExpenseSummaryLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        '-${CurrencyFormatter.formatRupiah(summary.totalExpense)}',
                        key: const Key('history_summary_expense'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool showReset,
    required AppPalette palette,
    required AppStrings strings,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 42, color: palette.textMuted),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: palette.textSecondary,
                height: 1.4,
              ),
            ),
            if (showReset) ...[
              const SizedBox(height: 14),
              FilledButton.tonal(
                key: const Key('btn_empty_reset_filters'),
                onPressed: _resetAllFilters,
                child: Text(strings.resetFiltersButton),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
