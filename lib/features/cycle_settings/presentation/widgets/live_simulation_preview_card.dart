import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/recalculation_engine.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../pockets/presentation/utils/pocket_ui_helpers.dart';

class LiveSimulationPreviewCard extends StatelessWidget {
  final int cycleDurationDays;
  final List<ObligationCutSimulation> simulations;

  const LiveSimulationPreviewCard({
    super.key,
    required this.cycleDurationDays,
    required this.simulations,
  });

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final strings = AppStrings.of(context);
    final totalRawCut =
        simulations.fold<int>(0, (sum, item) => sum + item.rawCut);

    return Container(
      key: const Key('live_simulation_preview_card'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: palette.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.softContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.auto_graph_rounded,
                  color: palette.softContainerText,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.liveSimulationTitle,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.liveSimulationSubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.textSecondary.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: palette.softContainer,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  strings.daysPill(cycleDurationDays),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: palette.softContainerText,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (simulations.isEmpty)
            Container(
              key: const Key('live_simulation_empty_state'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              decoration: BoxDecoration(
                color: palette.backgroundCanvas,
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(color: palette.surfaceBorder),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.savings_outlined,
                    size: 32,
                    color: palette.softContainerText,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    strings.noObligationPocketsTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.noObligationPocketsSubtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            for (var i = 0; i < simulations.length; i++) ...[
              _SimulationRow(
                simulation: simulations[i],
                palette: palette,
                strings: strings,
              ),
              if (i < simulations.length - 1)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Divider(
                    height: 1,
                    color: palette.surfaceBorder,
                  ),
                ),
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: palette.softContainer.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      strings.totalDeductionPerIncome,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: palette.softContainerText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    CurrencyFormatter.formatRupiah(totalRawCut),
                    key: const Key('live_simulation_total'),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: palette.softContainerText,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SimulationRow extends StatelessWidget {
  final ObligationCutSimulation simulation;
  final AppPalette palette;
  final AppStrings strings;

  const _SimulationRow({
    required this.simulation,
    required this.palette,
    required this.strings,
  });

  @override
  Widget build(BuildContext context) {
    final pocket = simulation.pocket;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: palette.backgroundCanvas,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.surfaceBorder),
          ),
          child: Icon(
            PocketUiHelpers.getIconData(pocket.icon),
            size: 20,
            color: palette.primaryAction,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                pocket.name,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: palette.softContainer,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      strings.pocketCardPeriodBadge(
                        value: pocket.billingPeriodValue,
                        unit: pocket.billingPeriodUnit,
                        isRecurring: pocket.isRecurring,
                      ),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: palette.softContainerText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: palette.softContainer,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      simulation.ratioLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: palette.softContainerText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Text(
                    strings.targetLabel(
                      CurrencyFormatter.formatRupiah(pocket.targetAmount),
                    ),
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              if (simulation.isCapped) ...[
                const SizedBox(height: 4),
                Text(
                  simulation.actualNextCut == 0
                      ? strings.targetFullNextZero
                      : strings.remainingTargetNextCut(
                          CurrencyFormatter.formatRupiah(
                            simulation.actualNextCut,
                          ),
                        ),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: palette.positiveIndicator,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              CurrencyFormatter.formatRupiah(simulation.rawCut),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              strings.perIncomeSuffix,
              style: TextStyle(
                fontSize: 11,
                color: palette.textMuted,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
