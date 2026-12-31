import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/account_model.dart';
import '../../../../core/models/category_model.dart';
import '../../../../core/models/pocket_item_model.dart';
import '../../../../core/models/pocket_model.dart';
import '../../../../core/models/transaction_model.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/cerah_snackbar.dart';
import '../../../transactions/presentation/widgets/quick_add_transaction_sheet.dart';
import '../../../transactions/presentation/widgets/transaction_detail_sheet.dart';
import '../../../transactions/presentation/widgets/transaction_list_tile.dart';
import '../utils/pocket_ui_helpers.dart';
import 'close_pocket_dialog.dart';
import 'pocket_form_bottom_sheet.dart';

Future<void> showPocketDetailSheet(
  BuildContext context, {
  required PocketModel pocket,
}) {
  final palette = AppPalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: palette.surfaceCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
    ),
    builder: (context) => PocketDetailSheet(pocket: pocket),
  );
}

class PocketDetailSheet extends ConsumerWidget {
  final PocketModel pocket;

  const PocketDetailSheet({
    super.key,
    required this.pocket,
  });

  List<TransactionModel> _resolvePocketTransactions({
    required PocketModel currentPocket,
    required List<TransactionModel> allTransactions,
    required Map<String, AccountModel> accountsById,
  }) {
    final isPayLaterReserve =
        currentPocket.behaviorType == PocketModel.behaviorInstallmentReserve;
    final seenIds = <String>{};
    final result = <TransactionModel>[];

    for (final tx in allTransactions) {
      var matched = tx.pocketId == currentPocket.id;
      if (!matched && isPayLaterReserve) {
        final srcAcc = accountsById[tx.accountId];
        final dstAcc = tx.destinationAccountId != null
            ? accountsById[tx.destinationAccountId!]
            : null;
        if (tx.type == 'EXPENSE' && srcAcc?.type == 'LIABILITY') {
          matched = true;
        } else if (tx.type == 'TRANSFER' &&
            (dstAcc?.type == 'LIABILITY' || srcAcc?.type == 'LIABILITY')) {
          matched = true;
        }
      }
      if (matched && seenIds.add(tx.id)) {
        result.add(tx);
      }
    }

    return result;
  }

  Future<void> _openAddOrEditItemDialog(
    BuildContext context,
    WidgetRef ref, {
    required PocketModel currentPocket,
    PocketItemModel? existingItem,
  }) async {
    final result = await showDialog<_PocketItemDraft>(
      context: context,
      builder: (_) => _PocketItemFormDialog(
        existingItem: existingItem,
      ),
    );
    if (result == null || !context.mounted) return;

    final repo = ref.read(financeRepositoryProvider);
    final nowMs = ref.read(transactionClockProvider)();
    final strings = AppStrings.of(context);

    if (existingItem == null) {
      const uuid = Uuid();
      final nextDue = result.markDueNow
          ? nowMs
          : PocketItemModel.computeNextDueAt(
              fromTimestampMs: nowMs,
              lifespanValue: result.lifespanValue,
              lifespanUnit: result.lifespanUnit,
            );
      final newItem = PocketItemModel(
        id: 'pitem_${uuid.v4()}',
        pocketId: currentPocket.id,
        name: result.name,
        amount: result.amount,
        lifespanValue: result.lifespanValue,
        lifespanUnit: result.lifespanUnit,
        lastRestockedAt: nowMs,
        nextDueAt: nextDue,
        isDueBilled: false,
        createdAt: nowMs,
      );
      await repo.createPocketItem(
        newItem,
        billImmediatelyIfDue: result.markDueNow,
        nowTimestamp: nowMs,
      );
    } else {
      final recalculatedNextDue = result.markDueNow
          ? nowMs
          : (!existingItem.isDueBilled &&
                  existingItem.lifespanValue == result.lifespanValue &&
                  existingItem.lifespanUnit == result.lifespanUnit)
              ? existingItem.nextDueAt
              : PocketItemModel.computeNextDueAt(
                  fromTimestampMs: existingItem.isDueBilled
                      ? nowMs
                      : existingItem.lastRestockedAt,
                  lifespanValue: result.lifespanValue,
                  lifespanUnit: result.lifespanUnit,
                );
      final updated = existingItem.copyWith(
        name: result.name,
        amount: result.amount,
        lifespanValue: result.lifespanValue,
        lifespanUnit: result.lifespanUnit,
        lastRestockedAt:
            (!result.markDueNow && existingItem.isDueBilled)
                ? nowMs
                : existingItem.lastRestockedAt,
        nextDueAt: recalculatedNextDue,
        isDueBilled: result.markDueNow,
      );
      await repo.updatePocketItem(updated);
      await repo.processDuePocketItems(nowTimestamp: nowMs);
    }

    if (!context.mounted) return;
    showCerahSnackBar(
      context,
      message: strings.pocketItemSavedSnackbar(result.name),
    );
  }

  Future<void> _handleDeleteItem(
    BuildContext context,
    WidgetRef ref, {
    required PocketItemModel item,
  }) async {
    final strings = AppStrings.of(context);
    await ref.read(financeRepositoryProvider).deletePocketItem(item.id);
    if (!context.mounted) return;
    showCerahSnackBar(
      context,
      message: strings.pocketItemDeletedSnackbar(item.name),
      tone: CerahSnackBarTone.info,
      icon: Icons.delete_outline_rounded,
    );
  }

  Future<void> _handleRestockItem(
    BuildContext context,
    WidgetRef ref, {
    required PocketItemModel item,
    required List<AccountModel> liquidAccounts,
  }) async {
    final choice = await showDialog<_RestockChoice>(
      context: context,
      builder: (_) => _RestockPocketItemDialog(
        item: item,
        liquidAccounts: liquidAccounts,
      ),
    );
    if (choice == null || !context.mounted) return;

    final nowMs = ref.read(transactionClockProvider)();
    final strings = AppStrings.of(context);
    await ref.read(financeRepositoryProvider).restockPocketItem(
          itemId: item.id,
          nowTimestamp: nowMs,
          recordExpense: choice.recordExpense,
          accountId: choice.accountId,
        );
    if (!context.mounted) return;
    showCerahSnackBar(
      context,
      message: strings.pocketItemRestockedSnackbar(item.name),
      tone: CerahSnackBarTone.success,
    );
  }

  Future<void> _handleClosePocket(
    BuildContext context,
    WidgetRef ref, {
    required PocketModel currentPocket,
    required List<AccountModel> liquidAccounts,
  }) async {
    final strings = AppStrings.of(context);
    final choice = await showClosePocketDialog(
      context,
      pocket: currentPocket,
      liquidAccounts: liquidAccounts,
    );
    if (choice == null || !context.mounted) return;

    final repo = ref.read(financeRepositoryProvider);
    if (choice.action == ClosePocketAction.recordFinalExpense &&
        choice.accountId != null) {
      final now = ref.read(transactionClockProvider)();
      await repo.closePocketWithFinalExpense(
        pocketId: currentPocket.id,
        accountId: choice.accountId!,
        timestamp: now,
        note: choice.note,
      );
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      showCerahSnackBar(
        context,
        messenger: messenger,
        message: strings.pocketClosedWithExpenseSnackbar(
          currentPocket.name,
          CurrencyFormatter.formatRupiah(currentPocket.allocatedAmount),
        ),
        tone: CerahSnackBarTone.success,
        icon: Icons.check_circle_outline_rounded,
      );
    } else {
      await repo.closePocketReleaseFunds(currentPocket.id);
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      showCerahSnackBar(
        context,
        messenger: messenger,
        message: strings.pocketClosedReleaseSnackbar(currentPocket.name),
        tone: CerahSnackBarTone.success,
        icon: Icons.check_circle_outline_rounded,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final nowMs = ref.watch(currentTimeProvider);

    final pockets = ref.watch(pocketsStreamProvider).value ?? const <PocketModel>[];
    final currentPocket =
        pockets.where((p) => p.id == pocket.id).firstOrNull ?? pocket;
    final accounts =
        ref.watch(accountsStreamProvider).value ?? const <AccountModel>[];
    final categories =
        ref.watch(categoriesStreamProvider).value ?? const <CategoryModel>[];
    final allTransactions =
        ref.watch(allTransactionsStreamProvider).value ?? const <TransactionModel>[];
    final pocketItems =
        ref.watch(pocketItemsByPocketProvider(currentPocket.id)).value ??
            const <PocketItemModel>[];

    final accountsById = {for (final a in accounts) a.id: a};
    final categoriesById = {for (final c in categories) c.id: c};
    final liquidAccounts = accounts.where((a) => a.type == 'LIQUID').toList();
    final liabilityAccounts =
        accounts.where((a) => a.type == 'LIABILITY').toList();

    final isPayLaterReserve =
        currentPocket.behaviorType == PocketModel.behaviorInstallmentReserve;
    final isDebtReceivable =
        currentPocket.behaviorType == PocketModel.behaviorDebtReceivable;
    final isDebtPayable =
        currentPocket.behaviorType == PocketModel.behaviorDebtPayable;
    final hasTarget = !isDebtReceivable && currentPocket.targetAmount > 0;
    final progress = hasTarget
        ? (currentPocket.allocatedAmount / currentPocket.targetAmount)
            .clamp(0.0, 1.0)
        : 0.0;
    final badgeStyle = PocketUiHelpers.getBehaviorStyle(
      currentPocket.behaviorType,
      palette: palette,
      strings: strings,
    );

    final pocketTransactions = _resolvePocketTransactions(
      currentPocket: currentPocket,
      allTransactions: allTransactions,
      accountsById: accountsById,
    );

    final maxHeight = MediaQuery.sizeOf(context).height * 0.90;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SingleChildScrollView(
        key: const Key('pocket_detail_scroll_view'),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag Handle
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
            const SizedBox(height: 14),

            // Header: Icon + Name + Edit Button + Close Button
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: badgeStyle.iconBackgroundColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    PocketUiHelpers.getIconData(currentPocket.icon),
                    size: 22,
                    color: badgeStyle.iconColor,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        currentPocket.name,
                        key: const Key('pocket_detail_title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: palette.textPrimary,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (badgeStyle.badgeLabel != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: badgeStyle.badgeBackgroundColor,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                badgeStyle.badgeLabel!,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: badgeStyle.badgeTextColor,
                                ),
                              ),
                            )
                          else
                            Text(
                              strings.pocketDetailSubtitle,
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.textSecondary,
                              ),
                            ),
                          if (!isDebtReceivable)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: palette.softContainer,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                strings.pocketCardPeriodBadge(
                                  value: currentPocket.billingPeriodValue,
                                  unit: currentPocket.billingPeriodUnit,
                                  isRecurring: currentPocket.isRecurring,
                                ),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: palette.softContainerText,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Tooltip(
                  message: strings.editPocketButton,
                  child: Material(
                    color: palette.softContainer,
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: const Key('btn_open_edit_pocket'),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        final parentContext = navigator.context;
                        navigator.pop();
                        showPocketFormBottomSheet(
                          parentContext,
                          pocket: currentPocket,
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(9),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 19,
                          color: palette.softContainerText,
                        ),
                      ),
                    ),
                  ),
                ),
                if (currentPocket.isActive) ...[
                  const SizedBox(width: 6),
                  Tooltip(
                    message: strings.closePocketButton,
                    child: Material(
                      color: palette.positiveBackground,
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const Key('btn_close_pocket_from_detail'),
                        onTap: () => _handleClosePocket(
                          context,
                          ref,
                          currentPocket: currentPocket,
                          liquidAccounts: liquidAccounts,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(9),
                          child: Icon(
                            Icons.check_circle_outline_rounded,
                            size: 19,
                            color: palette.positiveIndicator,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                IconButton(
                  key: const Key('btn_close_pocket_detail'),
                  onPressed: () => Navigator.of(context).pop(),
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 38,
                    height: 38,
                  ),
                  icon: Icon(
                    Icons.close_rounded,
                    color: palette.textSecondary,
                  ),
                  tooltip: strings.closeTooltip,
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Summary Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: palette.backgroundCanvas,
                borderRadius: BorderRadius.circular(AppRadii.card),
                border: Border.all(color: palette.surfaceBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          isDebtReceivable
                              ? strings.currentReceivableLabel
                              : strings.lockedFundsLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                      if (hasTarget) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              '${strings.budgetTargetLabel}: ${CurrencyFormatter.formatRupiah(currentPocket.targetAmount)}',
                              key: const Key('pocket_detail_target_text'),
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: palette.textSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      CurrencyFormatter.formatRupiah(
                        currentPocket.allocatedAmount,
                      ),
                      key: const Key('pocket_detail_allocated_value'),
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: badgeStyle.amountColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  if (hasTarget) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(100),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: isDebtPayable
                            ? palette.deficitBackground
                            : palette.softContainer,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isDebtPayable
                              ? palette.deficitAlert
                              : palette.primaryAction,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Quick Action: Catat Transaksi untuk Pocket ini
            ActionChip(
              key: const Key('btn_record_tx_for_pocket'),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              side: BorderSide.none,
              backgroundColor: palette.softContainer,
              avatar: Icon(
                Icons.add_circle_outline_rounded,
                size: 15,
                color: palette.primaryAction,
              ),
              label: Text(
                strings.recordForPocketButton,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: palette.primaryAction,
                ),
              ),
              onPressed: () {
                final navigator = Navigator.of(context);
                final parentContext = navigator.context;
                navigator.pop();
                showQuickAddTransactionSheet(
                  parentContext,
                  initialType: 'EXPENSE',
                  initialAccountId: isPayLaterReserve &&
                          liabilityAccounts.isNotEmpty
                      ? liabilityAccounts.first.id
                      : null,
                  initialPocketId:
                      isPayLaterReserve ? null : currentPocket.id,
                );
              },
            ),

            // Section: Rincian Barang & Masa Pakai (bukan Piutang & bukan PayLater)
            if (!isDebtReceivable && !isPayLaterReserve) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.pocketItemsSectionTitle,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  ActionChip(
                    key: const Key('btn_add_pocket_item'),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    side: BorderSide.none,
                    backgroundColor: palette.softContainer,
                    avatar: Icon(
                      Icons.add_rounded,
                      size: 15,
                      color: palette.primaryAction,
                    ),
                    label: Text(
                      strings.addPocketItemButton,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: palette.primaryAction,
                      ),
                    ),
                    onPressed: () => _openAddOrEditItemDialog(
                      context,
                      ref,
                      currentPocket: currentPocket,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (pocketItems.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.backgroundCanvas,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    border: Border.all(color: palette.surfaceBorder),
                  ),
                  child: Text(
                    strings.pocketItemsEmptyHint,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                      height: 1.35,
                    ),
                  ),
                )
              else
                ...pocketItems.map((item) {
                  final isDue = item.isDueAt(nowMs);
                  final remDays = item.remainingDaysAt(nowMs);
                  return Container(
                    key: Key('pocket_item_tile_${item.id}'),
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.backgroundCanvas,
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      border: Border.all(
                        color: isDue
                            ? palette.deficitBorder
                            : palette.surfaceBorder,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Baris Atas: Nama barang & harga sejajar vertikal rapi
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                item.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              CurrencyFormatter.formatRupiah(item.amount),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: palette.textPrimary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Baris Bawah: Label Perlu Beli & info sisa masa pakai sejajar dengan [Edit] [Sudah Dibeli] [Hapus]
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (isDue) ...[
                                    Container(
                                      key: Key(
                                        'pocket_item_status_${item.id}',
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.deficitBackground,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        strings.pocketItemStatusDue,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: palette.deficitAlert,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.softContainer,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        strings.pocketItemLifespanBadge(
                                          item.lifespanValue,
                                          item.lifespanUnit,
                                        ),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: palette.softContainerText,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ] else
                                    Container(
                                      key: Key(
                                        'pocket_item_status_${item.id}',
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: palette.positiveBackground,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        strings.pocketItemRemainingDetailed(
                                          remainingDays: remDays,
                                          lifespanValue: item.lifespanValue,
                                          lifespanUnit: item.lifespanUnit,
                                        ),
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: palette.positiveIndicator,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              key: Key('btn_edit_item_${item.id}'),
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints.tightFor(
                                width: 34,
                                height: 34,
                              ),
                              tooltip: strings.editPocketItemTitle,
                              onPressed: () => _openAddOrEditItemDialog(
                                context,
                                ref,
                                currentPocket: currentPocket,
                                existingItem: item,
                              ),
                              icon: Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: palette.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Tooltip(
                              message: strings.restockItemButton,
                              child: Material(
                                color: isDue
                                    ? palette.primaryAction
                                    : palette.softContainer,
                                borderRadius: BorderRadius.circular(10),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  key: Key('btn_restock_item_${item.id}'),
                                  onTap: () => _handleRestockItem(
                                    context,
                                    ref,
                                    item: item,
                                    liquidAccounts: liquidAccounts,
                                  ),
                                  child: SizedBox(
                                    width: 34,
                                    height: 34,
                                    child: Icon(
                                      Icons.shopping_cart_checkout_rounded,
                                      size: 17,
                                      color: isDue
                                          ? (palette.isDark
                                              ? const Color(0xFF081E2E)
                                              : Colors.white)
                                          : palette.softContainerText,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              key: Key('btn_delete_item_${item.id}'),
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints.tightFor(
                                width: 34,
                                height: 34,
                              ),
                              tooltip: strings.deleteButton,
                              onPressed: () => _handleDeleteItem(
                                context,
                                ref,
                                item: item,
                              ),
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: palette.deficitAlert,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
            ],

            // Section: Riwayat Transaksi Pocket / Riwayat Belanja PayLater
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    isPayLaterReserve
                        ? strings.payLaterTransactionsSectionTitle
                        : strings.pocketTransactionsSectionTitle,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: palette.softContainer,
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(
                    '${pocketTransactions.length}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: palette.softContainerText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (pocketTransactions.isEmpty)
              Container(
                key: const Key('pocket_transactions_empty'),
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.backgroundCanvas,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  border: Border.all(color: palette.surfaceBorder),
                ),
                child: Text(
                  isPayLaterReserve
                      ? strings.payLaterTransactionsEmptyHint
                      : strings.pocketTransactionsEmptyHint,
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                    height: 1.35,
                  ),
                ),
              )
            else
              ...pocketTransactions.map((tx) {
                final srcAcc = accountsById[tx.accountId];
                final dstAcc = tx.destinationAccountId != null
                    ? accountsById[tx.destinationAccountId!]
                    : null;
                final cat = categoriesById[tx.categoryId];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TransactionListTile(
                    transaction: tx,
                    accountName: srcAcc?.name ?? strings.fallbackAccount,
                    destinationAccountName: dstAcc?.name,
                    categoryIconName: cat?.icon,
                    nowTimestamp: nowMs,
                    onTap: () => showTransactionDetailSheet(
                      context,
                      transaction: tx,
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _PocketItemDraft {
  final String name;
  final int amount;
  final int lifespanValue;
  final String lifespanUnit;
  final bool markDueNow;

  const _PocketItemDraft({
    required this.name,
    required this.amount,
    required this.lifespanValue,
    required this.lifespanUnit,
    required this.markDueNow,
  });
}

class _PocketItemFormDialog extends StatefulWidget {
  final PocketItemModel? existingItem;

  const _PocketItemFormDialog({this.existingItem});

  @override
  State<_PocketItemFormDialog> createState() => _PocketItemFormDialogState();
}

class _PocketItemFormDialogState extends State<_PocketItemFormDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _amountController;
  late final TextEditingController _lifespanController;
  late String _lifespanUnit;
  late bool _markDueNow;
  String? _error;

  bool get _isEdit => widget.existingItem != null;

  @override
  void initState() {
    super.initState();
    final item = widget.existingItem;
    _nameController = TextEditingController(text: item?.name ?? '');
    _amountController = TextEditingController(
      text: item != null && item.amount > 0
          ? CurrencyFormatter.formatPlainNumber(item.amount)
          : '',
    );
    _lifespanController = TextEditingController(
      text: (item?.lifespanValue ?? 2).clamp(1, 999).toString(),
    );
    _lifespanUnit = item?.lifespanUnit ?? PocketModel.periodUnitWeek;
    _markDueNow = item?.isDueBilled ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _lifespanController.dispose();
    super.dispose();
  }

  void _submit() {
    final strings = AppStrings.of(context);
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = strings.pocketItemNameRequiredError);
      return;
    }
    final amount = CurrencyFormatter.parseRupiah(_amountController.text);
    final parsedLifespan = int.tryParse(_lifespanController.text.trim()) ?? 1;
    final lifespanValue = parsedLifespan < 1 ? 1 : parsedLifespan;

    Navigator.of(context).pop(
      _PocketItemDraft(
        name: name,
        amount: amount,
        lifespanValue: lifespanValue,
        lifespanUnit: _lifespanUnit,
        markDueNow: _markDueNow,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final onPrimary = palette.isDark ? const Color(0xFF081E2E) : Colors.white;

    return AlertDialog(
      backgroundColor: palette.surfaceCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        _isEdit ? strings.editPocketItemTitle : strings.addPocketItemTitle,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: palette.textPrimary,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('input_pocket_item_name'),
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              style: TextStyle(color: palette.textPrimary),
              decoration: InputDecoration(
                labelText: strings.pocketItemNameLabel,
                hintText: strings.pocketItemNameHint,
                errorText: _error,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('input_pocket_item_price'),
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: const [RupiahInputFormatter()],
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
              decoration: InputDecoration(
                labelText: strings.pocketItemPriceLabel,
                prefixText: 'Rp ',
                hintText: '15.000',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              strings.pocketItemLifespanLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                SizedBox(
                  width: 70,
                  child: TextField(
                    key: const Key('input_pocket_item_lifespan'),
                    controller: _lifespanController,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: palette.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                    decoration: const InputDecoration(
                      hintText: '2',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: const [
                      PocketModel.periodUnitDay,
                      PocketModel.periodUnitWeek,
                      PocketModel.periodUnitMonth,
                      PocketModel.periodUnitYear,
                    ].map((unit) {
                      final isSelected = _lifespanUnit == unit;
                      return ChoiceChip(
                        key: Key('item_lifespan_unit_$unit'),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        side: BorderSide.none,
                        showCheckmark: false,
                        selected: isSelected,
                        selectedColor: palette.primaryAction,
                        backgroundColor: palette.softContainer,
                        label: Text(strings.periodUnitChipLabel(unit)),
                        labelStyle: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isSelected
                              ? onPrimary
                              : palette.softContainerText,
                        ),
                        onSelected: (_) =>
                            setState(() => _lifespanUnit = unit),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              strings.pocketItemMarkDueNowTitle,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ChoiceChip(
                  key: const Key('chip_item_status_need_buy'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide.none,
                  showCheckmark: false,
                  selected: _markDueNow,
                  selectedColor: palette.deficitAlert,
                  backgroundColor: palette.softContainer,
                  label: Text(strings.pocketItemNeedToBuyChip),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _markDueNow
                        ? Colors.white
                        : palette.softContainerText,
                  ),
                  onSelected: (_) => setState(() => _markDueNow = true),
                ),
                ChoiceChip(
                  key: const Key('chip_item_status_bought'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  side: BorderSide.none,
                  showCheckmark: false,
                  selected: !_markDueNow,
                  selectedColor: palette.positiveIndicator,
                  backgroundColor: palette.softContainer,
                  label: Text(strings.pocketItemAlreadyBoughtChip),
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: !_markDueNow
                        ? Colors.white
                        : palette.softContainerText,
                  ),
                  onSelected: (_) => setState(() => _markDueNow = false),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _markDueNow
                  ? strings.pocketItemNeedToBuyDesc
                  : strings.pocketItemAlreadyBoughtDesc,
              style: TextStyle(
                fontSize: 11,
                color: palette.textSecondary,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancelButton),
        ),
        FilledButton(
          key: const Key('btn_save_pocket_item'),
          onPressed: _submit,
          child: Text(strings.savePocketButton),
        ),
      ],
    );
  }
}

class _RestockChoice {
  final bool recordExpense;
  final String? accountId;

  const _RestockChoice({
    required this.recordExpense,
    this.accountId,
  });
}

class _RestockPocketItemDialog extends StatefulWidget {
  final PocketItemModel item;
  final List<AccountModel> liquidAccounts;

  const _RestockPocketItemDialog({
    required this.item,
    required this.liquidAccounts,
  });

  @override
  State<_RestockPocketItemDialog> createState() =>
      _RestockPocketItemDialogState();
}

class _RestockPocketItemDialogState extends State<_RestockPocketItemDialog> {
  bool _recordExpense = false;
  String? _selectedAccountId;

  @override
  void initState() {
    super.initState();
    if (widget.liquidAccounts.isNotEmpty) {
      final def = widget.liquidAccounts.where((a) => a.isDefaultPayment);
      _selectedAccountId =
          def.isNotEmpty ? def.first.id : widget.liquidAccounts.first.id;
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final onPrimary = palette.isDark ? const Color(0xFF081E2E) : Colors.white;
    final formattedAmount = CurrencyFormatter.formatRupiah(widget.item.amount);
    final canRecordExpense =
        widget.item.amount > 0 && widget.liquidAccounts.isNotEmpty;

    return AlertDialog(
      backgroundColor: palette.surfaceCard,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(
        strings.restockDialogTitle,
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: palette.textPrimary,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.restockDialogSubtitle(widget.item.name, formattedAmount),
              style: TextStyle(
                fontSize: 12.5,
                color: palette.textSecondary,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            _buildOption(
              key: const Key('restock_option_only'),
              selected: !_recordExpense,
              title: strings.restockOnlyOptionTitle,
              subtitle: strings.restockOnlyOptionSubtitle,
              palette: palette,
              onTap: () => setState(() => _recordExpense = false),
            ),
            if (canRecordExpense) ...[
              const SizedBox(height: 8),
              _buildOption(
                key: const Key('restock_option_expense'),
                selected: _recordExpense,
                title: strings.restockWithExpenseOptionTitle,
                subtitle:
                    strings.restockWithExpenseOptionSubtitle(formattedAmount),
                palette: palette,
                onTap: () => setState(() => _recordExpense = true),
              ),
              if (_recordExpense) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: widget.liquidAccounts.map((acc) {
                    final selected = _selectedAccountId == acc.id;
                    return ChoiceChip(
                      key: Key('restock_account_${acc.id}'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: BorderSide.none,
                      showCheckmark: false,
                      selected: selected,
                      selectedColor: palette.primaryAction,
                      backgroundColor: palette.softContainer,
                      label: Text(acc.name),
                      labelStyle: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? onPrimary : palette.softContainerText,
                      ),
                      onSelected: (_) =>
                          setState(() => _selectedAccountId = acc.id),
                    );
                  }).toList(),
                ),
              ],
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancelButton),
        ),
        FilledButton(
          key: const Key('btn_confirm_restock_item'),
          onPressed: () => Navigator.of(context).pop(
            _RestockChoice(
              recordExpense: _recordExpense && canRecordExpense,
              accountId: _selectedAccountId,
            ),
          ),
          child: Text(strings.restockItemButton),
        ),
      ],
    );
  }

  Widget _buildOption({
    required Key key,
    required bool selected,
    required String title,
    required String subtitle,
    required AppPalette palette,
    required VoidCallback onTap,
  }) {
    return Material(
      color: selected ? palette.softContainer : palette.backgroundCanvas,
      borderRadius: BorderRadius.circular(AppRadii.control),
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.control),
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 18,
                color: selected ? palette.primaryAction : palette.textMuted,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? palette.softContainerText
                            : palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11,
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
