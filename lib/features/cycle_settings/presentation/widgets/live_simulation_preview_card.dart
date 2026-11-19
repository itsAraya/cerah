import 'package:material_ui/material_ui.dart';

import '../../../../core/engine/recalculation_engine.dart';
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
    final totalRawCut = simulations.fold<int>(0, (sum, item) => sum + item.rawCut);

    return Container(
      key: const Key('live_simulation_preview_card'),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.softContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.auto_graph_rounded,
                  color: AppColors.softContainerText,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Simulasi Potongan Langsung',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Estimasi potong otomatis tiap pemasukan utama',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.softContainer,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  '$cycleDurationDays Hari',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.softContainerText,
                    fontFeatures: [FontFeature.tabularFigures()],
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
                color: AppColors.backgroundCanvas,
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(color: AppColors.surfaceBorder),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.savings_outlined,
                    size: 32,
                    color: AppColors.softContainerText,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'Belum Ada Pocket Kewajiban Aktif',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Buat pocket Kewajiban Tetap atau Dana Tujuan di Beranda untuk melihat simulasi potongan otomatis per pemasukan.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            for (var i = 0; i < simulations.length; i++) ...[
              _SimulationRow(simulation: simulations[i]),
              if (i < simulations.length - 1)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(
                    height: 1,
                    color: AppColors.surfaceBorder,
                  ),
                ),
            ],
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.softContainer.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Potongan / Pemasukan',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.softContainerText,
                    ),
                  ),
                  Text(
                    CurrencyFormatter.formatRupiah(totalRawCut),
                    key: const Key('live_simulation_total'),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.softContainerText,
                      fontFeatures: [FontFeature.tabularFigures()],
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

  const _SimulationRow({required this.simulation});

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
            color: AppColors.backgroundCanvas,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.surfaceBorder),
          ),
          child: Icon(
            PocketUiHelpers.getIconData(pocket.icon),
            size: 20,
            color: AppColors.primaryAction,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                pocket.name,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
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
                      color: AppColors.softContainer,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      simulation.ratioLabel,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.softContainerText,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Text(
                    'Target ${CurrencyFormatter.formatRupiah(pocket.targetAmount)}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              if (simulation.isCapped) ...[
                const SizedBox(height: 4),
                Text(
                  simulation.actualNextCut == 0
                      ? 'Target sudah penuh — potongan berikutnya Rp 0'
                      : 'Sisa target: potongan berikutnya ${CurrencyFormatter.formatRupiah(simulation.actualNextCut)}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.positiveIndicator,
                    fontFeatures: [FontFeature.tabularFigures()],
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
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'per pemasukan',
              style: TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
