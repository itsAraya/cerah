import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../analytics/presentation/analytics_dashboard_screen.dart';
import '../../../cycle_settings/presentation/cycle_settings_screen.dart';

class HomeHeader extends ConsumerWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);
    final cycleStatusAsync = ref.watch(activeCycleStatusProvider);
    final now = ref.watch(currentTimeProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: palette.softContainer,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: palette.surfaceBorder,
                        width: 1,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Image.asset(
                        'assets/branding/cerah_logo.png',
                        key: const Key('home_header_app_logo'),
                        width: 30,
                        height: 30,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Icon(
                          Icons.wb_sunny_rounded,
                          color: palette.primaryAction,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.appName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                            letterSpacing: -0.5,
                          ),
                        ),
                        Text(
                          strings.appTagline,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              key: const Key('btn_analytics_dashboard'),
              visualDensity: VisualDensity.compact,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AnalyticsDashboardScreen(),
                  ),
                );
              },
              tooltip: strings.analyticsTooltip,
              style: IconButton.styleFrom(
                backgroundColor: palette.surfaceCard,
                foregroundColor: palette.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  side: BorderSide(color: palette.surfaceBorder),
                ),
              ),
              icon: const Icon(Icons.insights_rounded, size: 20),
            ),
            const SizedBox(width: 6),
            IconButton(
              key: const Key('btn_cycle_settings'),
              visualDensity: VisualDensity.compact,
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CycleSettingsScreen(),
                  ),
                );
              },
              tooltip: strings.cycleSettingsTooltip,
              style: IconButton.styleFrom(
                backgroundColor: palette.surfaceCard,
                foregroundColor: palette.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  side: BorderSide(color: palette.surfaceBorder),
                ),
              ),
              icon: const Icon(Icons.tune_rounded, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 12),
        cycleStatusAsync.when(
          data: (cycle) {
            final safeDuration = max(1, cycle.cycleDurationDays);
            final elapsedMs = now - cycle.activeCycleStart;
            final elapsedDays = elapsedMs <= 0 ? 1 : (elapsedMs ~/ 86400000) + 1;
            final currentDay = elapsedDays.clamp(1, safeDuration);

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: cycle.isOverdue
                    ? palette.warningBackground
                    : palette.softContainer,
                borderRadius: BorderRadius.circular(100),
                border: Border.all(
                  color: cycle.isOverdue
                      ? palette.warningIndicator.withValues(alpha: 0.35)
                      : palette.surfaceBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.timelapse_rounded,
                    size: 14,
                    color: cycle.isOverdue
                        ? palette.warningIndicator
                        : palette.softContainerText,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      strings.cycleDayBadge(
                        currentDay,
                        safeDuration,
                        cycle.remainingDays,
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: cycle.isOverdue
                            ? palette.warningIndicator
                            : palette.softContainerText,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            );
          },
          loading: () => const SizedBox(
            height: 24,
            width: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          error: (error, stack) => const SizedBox.shrink(),
        ),
      ],
    );
  }
}
