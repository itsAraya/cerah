import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/models/pocket_model.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../core/widgets/cerah_snackbar.dart';
import '../utils/pocket_ui_helpers.dart';

Future<void> showArchivedPocketsSheet(BuildContext context) {
  final palette = AppPalette.of(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: palette.surfaceCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.sheet)),
    ),
    builder: (context) => const ArchivedPocketsSheet(),
  );
}

class ArchivedPocketsSheet extends ConsumerStatefulWidget {
  const ArchivedPocketsSheet({super.key});

  @override
  ConsumerState<ArchivedPocketsSheet> createState() =>
      _ArchivedPocketsSheetState();
}

class _ArchivedPocketsSheetState extends ConsumerState<ArchivedPocketsSheet> {
  final Set<String> _busyPocketIds = <String>{};

  Future<void> _handleRestore(PocketModel pocket) async {
    if (_busyPocketIds.contains(pocket.id)) return;
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    final locksCash =
        pocket.allocatedAmount > 0 &&
        pocket.behaviorType != PocketModel.behaviorDebtReceivable;

    if (locksCash) {
      final currentSafe = ref.read(mainSafeToSpendProvider).valueOrNull ?? 0;
      final projectedSafe = currentSafe - pocket.allocatedAmount;
      final willDeficit = projectedSafe < 0;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(strings.restorePocketDialogTitle),
          content: Text(
            strings.restorePocketDialogBody(
              pocket.name,
              CurrencyFormatter.formatRupiah(pocket.allocatedAmount),
              CurrencyFormatter.formatRupiah(projectedSafe),
              willDeficit,
            ),
            style: TextStyle(
              color: willDeficit ? palette.deficitAlert : palette.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(strings.cancelButton),
            ),
            FilledButton(
              key: const Key('btn_confirm_restore_pocket'),
              style: FilledButton.styleFrom(
                backgroundColor:
                    willDeficit ? palette.deficitAlert : palette.primaryAction,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(strings.restorePocketButton),
            ),
          ],
        ),
      );

      if (confirmed != true || !mounted) return;
    }

    setState(() => _busyPocketIds.add(pocket.id));
    try {
      await ref.read(financeRepositoryProvider).restorePocket(pocket.id);
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: strings.pocketRestoredSnackbar(pocket.name),
      );
    } catch (e) {
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: e.toString(),
        tone: CerahSnackBarTone.error,
      );
    } finally {
      if (mounted) {
        setState(() => _busyPocketIds.remove(pocket.id));
      }
    }
  }

  Future<void> _handleDeletePermanently(PocketModel pocket) async {
    if (_busyPocketIds.contains(pocket.id)) return;
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.deletePocketDialogTitle),
        content: Text(
          strings.deletePocketDialogBody(
            pocket.name,
            CurrencyFormatter.formatRupiah(pocket.allocatedAmount),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancelButton),
          ),
          FilledButton(
            key: const Key('btn_confirm_delete_archived_pocket'),
            style: FilledButton.styleFrom(
              backgroundColor: palette.deficitAlert,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.deletePermanentlyButton),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyPocketIds.add(pocket.id));
    try {
      await ref.read(financeRepositoryProvider).deletePocket(pocket.id);
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: strings.pocketDeletedSnackbar(pocket.name),
        tone: CerahSnackBarTone.info,
        icon: Icons.delete_outline_rounded,
      );
    } catch (e) {
      if (!mounted) return;
      showCerahSnackBar(
        context,
        message: e.toString(),
        tone: CerahSnackBarTone.error,
      );
    } finally {
      if (mounted) {
        setState(() => _busyPocketIds.remove(pocket.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final archivedAsync = ref.watch(archivedPocketsProvider);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag handle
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

            // Header
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          strings.archivedPocketsSheetTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (archivedAsync.valueOrNull != null)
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
                            '${archivedAsync.valueOrNull!.length}',
                            style: TextStyle(
                              fontSize: 11,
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
                ),
                IconButton(
                  tooltip: strings.closeTooltip,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: palette.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 12),

            Flexible(
              child: archivedAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (err, _) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(
                    strings.failedToLoadPockets(err),
                    style: TextStyle(color: palette.deficitAlert),
                  ),
                ),
                data: (archivedPockets) {
                  if (archivedPockets.isEmpty) {
                    return _buildEmptyState(palette, strings);
                  }

                  return ListView.separated(
                    shrinkWrap: true,
                    itemCount: archivedPockets.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      return _buildArchivedPocketCard(
                        pocket: archivedPockets[index],
                        palette: palette,
                        strings: strings,
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(AppPalette palette, AppStrings strings) {
    return Container(
      key: const Key('archived_pockets_empty_state'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
      decoration: BoxDecoration(
        color: palette.backgroundCanvas,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.softContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              Icons.inventory_2_outlined,
              size: 28,
              color: palette.softContainerText,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            strings.archivedPocketsEmptyTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            strings.archivedPocketsEmptySubtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: palette.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArchivedPocketCard({
    required PocketModel pocket,
    required AppPalette palette,
    required AppStrings strings,
  }) {
    final isBusy = _busyPocketIds.contains(pocket.id);
    final isReceivable =
        pocket.behaviorType == PocketModel.behaviorDebtReceivable;
    final badgeStyle = PocketUiHelpers.getBehaviorStyle(
      pocket.behaviorType,
      palette: palette,
      strings: strings,
    );

    final behaviorFallback = PocketUiHelpers.behaviorOptions
        .where((o) => o.value == pocket.behaviorType)
        .map((o) => o.label)
        .firstOrNull ??
        pocket.behaviorType;

    return Container(
      key: Key('archived_pocket_card_${pocket.id}'),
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: badgeStyle.iconBackgroundColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  PocketUiHelpers.getIconData(pocket.icon),
                  size: 20,
                  color: badgeStyle.iconColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pocket.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Container(
                          key: Key(
                            pocket.isCompleted
                                ? 'archived_status_completed_${pocket.id}'
                                : 'archived_status_paused_${pocket.id}',
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: pocket.isCompleted
                                ? palette.positiveBackground
                                : palette.warningBackground,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                pocket.isCompleted
                                    ? Icons.check_circle_outline_rounded
                                    : Icons.pause_circle_outline_rounded,
                                size: 11,
                                color: pocket.isCompleted
                                    ? palette.positiveIndicator
                                    : palette.warningText,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                pocket.isCompleted
                                    ? strings.archivedStatusCompletedBadge
                                    : strings.archivedStatusPausedBadge,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: pocket.isCompleted
                                      ? palette.positiveIndicator
                                      : palette.warningText,
                                ),
                              ),
                            ],
                          ),
                        ),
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
                            strings.pocketBehaviorLabel(
                              pocket.behaviorType,
                              behaviorFallback,
                            ),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: badgeStyle.badgeTextColor,
                            ),
                          ),
                        ),
                        if (!isReceivable)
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
                                value: pocket.billingPeriodValue,
                                unit: pocket.billingPeriodUnit,
                                isRecurring: pocket.isRecurring,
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
                    const SizedBox(height: 6),
                    if (!isReceivable && pocket.targetAmount > 0)
                      Text(
                        strings.archivedPocketTargetLabel(
                          CurrencyFormatter.formatRupiah(pocket.targetAmount),
                        ),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    Text(
                      pocket.allocatedAmount > 0
                          ? strings.archivedPocketLockedLabel(
                              CurrencyFormatter.formatRupiah(
                                pocket.allocatedAmount,
                              ),
                            )
                          : strings.archivedPocketZeroLockedLabel,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: pocket.allocatedAmount > 0
                            ? palette.softContainerText
                            : palette.textMuted,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Material(
                color: palette.softContainer,
                borderRadius: BorderRadius.circular(100),
                child: InkWell(
                  key: Key('btn_restore_pocket_${pocket.id}'),
                  onTap: isBusy ? null : () => _handleRestore(pocket),
                  borderRadius: BorderRadius.circular(100),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.restore_rounded,
                          size: 15,
                          color: palette.softContainerText,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          strings.restorePocketButton,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: palette.softContainerText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Material(
                color: palette.deficitBackground,
                borderRadius: BorderRadius.circular(100),
                child: InkWell(
                  key: Key('btn_delete_archived_pocket_${pocket.id}'),
                  onTap: isBusy ? null : () => _handleDeletePermanently(pocket),
                  borderRadius: BorderRadius.circular(100),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          size: 15,
                          color: palette.deficitAlert,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          strings.deletePermanentlyButton,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: palette.deficitAlert,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
