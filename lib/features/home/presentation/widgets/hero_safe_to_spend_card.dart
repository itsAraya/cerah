import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/preferences/app_preferences_provider.dart';
import '../../../../core/providers/finance_providers.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/currency_formatter.dart';

class HeroSafeToSpendCard extends ConsumerStatefulWidget {
  const HeroSafeToSpendCard({super.key});

  @override
  ConsumerState<HeroSafeToSpendCard> createState() =>
      _HeroSafeToSpendCardState();
}

class _HeroSafeToSpendCardState extends ConsumerState<HeroSafeToSpendCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shineController;
  late final Animation<double> _shineProgress;

  @override
  void initState() {
    super.initState();
    _shineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 880),
    );
    _shineProgress = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 55,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 45,
      ),
    ]).animate(_shineController);
  }

  @override
  void dispose() {
    _shineController.dispose();
    super.dispose();
  }

  void _triggerShine() {
    if (!mounted) return;
    if (_shineController.isAnimating) return;
    _shineController.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(appPreferencesProvider);
    final strings = AppStrings.of(context);
    final palette = AppPalette.of(context);

    final safeToSpendAsync = ref.watch(mainSafeToSpendProvider);
    final dailyLimitAsync = ref.watch(dailySpendingLimitProvider);
    final totalReceivablesAsync = ref.watch(totalReceivablesProvider);
    final effectiveMainAsync = ref.watch(effectiveMainWithReceivablesProvider);
    final accountsAsync = ref.watch(accountsStreamProvider);
    final pocketsAsync = ref.watch(pocketsStreamProvider);
    final engine = ref.watch(recalculationEngineProvider);

    return safeToSpendAsync.when(
      data: (safeToSpend) {
        final isDeficit = safeToSpend < 0;

        final totalLiquid = accountsAsync.value
                ?.where((a) => a.type == 'LIQUID')
                .fold<int>(0, (sum, a) => sum + a.balance) ??
            0;

        final totalLocked = pocketsAsync.value != null
            ? engine.calculateTotalLockedPockets(pocketsAsync.value!)
            : 0;

        final totalReceivables = totalReceivablesAsync.value ?? 0;
        final effectiveMain =
            effectiveMainAsync.value ?? (safeToSpend + totalReceivables);

        final dailyLimit = dailyLimitAsync.value ?? 0;

        final deficitCapsuleBg = palette.isDark
            ? palette.surfaceCard.withValues(alpha: 0.72)
            : Colors.white;
        final deficitPanelBg = palette.isDark
            ? palette.surfaceCard.withValues(alpha: 0.58)
            : Colors.white.withValues(alpha: 0.82);

        return MouseRegion(
          key: const Key('hero_safe_to_spend_mouse_region'),
          onEnter: (_) => _triggerShine(),
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            key: const Key('hero_safe_to_spend_tap_target'),
            behavior: HitTestBehavior.opaque,
            onTap: _triggerShine,
            child: Container(
              key: const Key('hero_safe_to_spend_card'),
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadii.hero),
                gradient: isDeficit
                    ? null
                    : const LinearGradient(
                        colors: [
                          AppColors.heroGradientStart,
                          AppColors.heroGradientEnd,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                color: isDeficit ? palette.deficitBackground : null,
                border: isDeficit
                    ? Border.all(color: palette.deficitBorder, width: 1.5)
                    : null,
                boxShadow: [
                  BoxShadow(
                    color: isDeficit
                        ? palette.deficitAlert.withValues(alpha: 0.08)
                        : AppColors.heroGradientStart.withValues(
                            alpha: palette.isDark ? 0.32 : 0.22,
                          ),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  // Potongan bayangan diagonal (shadow cut) + kilau cahaya (shining sheen)
                  // yang bergerak menyatu saat kartu di-hover atau diklik.
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _shineProgress,
                        builder: (context, _) {
                          return CustomPaint(
                            key: const Key('hero_shining_sheen_layer'),
                            painter: HeroDiagonalSheenPainter(
                              progress: _shineProgress.value,
                              isDeficit: isDeficit,
                              isDark: palette.isDark,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Label Header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Icon(
                                    isDeficit
                                        ? Icons.warning_amber_rounded
                                        : Icons.shield_outlined,
                                    color: isDeficit
                                        ? palette.deficitAlert
                                        : Colors.white.withValues(alpha: 0.9),
                                    size: 18,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      isDeficit
                                          ? strings.budgetDeficitTitle
                                          : strings.safeToSpendTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: isDeficit
                                            ? palette.deficitAlert
                                            : Colors.white
                                                .withValues(alpha: 0.92),
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isDeficit
                                    ? palette.deficitAlert
                                        .withValues(alpha: 0.14)
                                    : Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                isDeficit
                                    ? strings.checkPocketBadge
                                    : strings.safeBadge,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: isDeficit
                                      ? palette.deficitAlert
                                      : Colors.white,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Nominal Utama Safe-to-Spend (36sp, Bold, tabularFigures)
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            CurrencyFormatter.formatRupiah(safeToSpend),
                            style: TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.w800,
                              color: isDeficit
                                  ? palette.deficitAlert
                                  : Colors.white,
                              letterSpacing: -1,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Kapsul Jatah Harian (dilengkapi FittedBox anti-truncate)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isDeficit
                                ? deficitCapsuleBg
                                : Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDeficit
                                  ? palette.deficitBorder
                                  : Colors.white.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.speed_rounded,
                                size: 16,
                                color: isDeficit
                                    ? palette.deficitAlert
                                    : Colors.white,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    strings.dailySafeLimit(
                                      CurrencyFormatter.formatRupiah(
                                        dailyLimit,
                                      ),
                                    ),
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: isDeficit
                                          ? palette.deficitAlert
                                          : Colors.white,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Kapsul/Panel Dana Transparan Piutang Teman
                        if (totalReceivables > 0) ...[
                          const SizedBox(height: 12),
                          Container(
                            key: const Key('hero_receivables_panel'),
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: isDeficit
                                  ? deficitPanelBg
                                  : Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isDeficit
                                    ? palette.deficitBorder
                                    : Colors.white.withValues(alpha: 0.28),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.handshake_outlined,
                                      size: 15,
                                      color: isDeficit
                                          ? palette.deficitAlert
                                          : Colors.white.withValues(
                                              alpha: 0.95,
                                            ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        strings.receivablesAdvance(
                                          CurrencyFormatter.formatRupiah(
                                            totalReceivables,
                                          ),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: isDeficit
                                              ? palette.deficitAlert
                                              : Colors.white.withValues(
                                                  alpha: 0.95,
                                                ),
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  strings.effectiveTotalMoney(
                                    CurrencyFormatter.formatRupiah(
                                      effectiveMain,
                                    ),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: isDeficit
                                        ? palette.textPrimary
                                        : Colors.white,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),

                        // Sub-info: Total Saldo Bank & Terkunci di Pocket
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.only(top: 14),
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                color: isDeficit
                                    ? palette.deficitBorder
                                        .withValues(alpha: 0.5)
                                    : Colors.white.withValues(alpha: 0.22),
                              ),
                            ),
                          ),
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 6,
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              Text(
                                strings.totalBankBalance(
                                  CurrencyFormatter.formatRupiah(totalLiquid),
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDeficit
                                      ? palette.textSecondary
                                      : Colors.white.withValues(alpha: 0.88),
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              Text(
                                strings.lockedInPockets(
                                  CurrencyFormatter.formatRupiah(totalLocked),
                                ),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isDeficit
                                      ? palette.textSecondary
                                      : Colors.white.withValues(alpha: 0.88),
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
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
      },
      loading: () => Container(
        height: 180,
        decoration: BoxDecoration(
          color: palette.softContainer,
          borderRadius: BorderRadius.circular(AppRadii.hero),
        ),
        alignment: Alignment.center,
        child: CircularProgressIndicator(color: palette.primaryAction),
      ),
      error: (e, stack) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: palette.deficitBackground,
          borderRadius: BorderRadius.circular(AppRadii.hero),
        ),
        child: Text(
          strings.failedToLoadBalance(e),
          style: TextStyle(color: palette.deficitAlert),
        ),
      ),
    );
  }
}

class HeroDiagonalSheenPainter extends CustomPainter {
  final double progress;
  final bool isDeficit;
  final bool isDark;

  const HeroDiagonalSheenPainter({
    required this.progress,
    required this.isDeficit,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // Posisi garis potong diagonal utama (0.56 saat diam -> bergerak menyapu ke 0.14 -> kembali ke 0.56).
    // Seluruh bagian potongan warna gelap (shadow cut) dan kilau terang (light sheen)
    // diikat langsung ke koordinat cutX ini sehingga bergerak 100% menyatu.
    final cutRatio = 0.56 - (progress * 0.44);
    final cutX = size.width * cutRatio;
    final tiltX = size.height * 0.38;

    final topCutX = cutX + tiltX;
    final bottomCutX = cutX - tiltX;

    final pulse = math.sin(progress * math.pi);

    // 1. POTONGAN WARNA LEBIH GELAP (Diagonal Shadow Cut Facet)
    // Mencakup bidang kiri-atas hingga garis potong diagonal (topCutX -> bottomCutX)
    // dan ikut bergeser penuh saat animasi berjalan.
    final darkFacetPath = Path()
      ..moveTo(-20, -20)
      ..lineTo(topCutX, -20)
      ..lineTo(bottomCutX, size.height + 20)
      ..lineTo(-20, size.height + 20)
      ..close();

    final shadowEdgeAlpha = isDeficit
        ? (isDark ? 0.22 : 0.07) + (pulse * 0.04)
        : 0.17 + (pulse * 0.07);
    final shadowBaseAlpha = isDeficit
        ? (isDark ? 0.10 : 0.03)
        : 0.07 + (pulse * 0.03);

    final shadowTintColor = isDeficit
        ? (isDark ? Colors.black : const Color(0xFF9F1239))
        : const Color(0xFF03406A);

    final darkFacetPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(cutX - size.width * 0.55, size.height * 0.2),
        Offset(cutX, size.height * 0.75),
        [
          shadowTintColor.withValues(alpha: shadowBaseAlpha),
          shadowTintColor.withValues(alpha: shadowEdgeAlpha),
        ],
      );

    canvas.drawPath(darkFacetPath, darkFacetPaint);

    // Pita bayangan kontras tepat di tepi pertemuan potongan diagonal (Shadow Crease)
    final creaseWidth = size.width * 0.11;
    final shadowCreasePath = Path()
      ..moveTo(topCutX - creaseWidth, -20)
      ..lineTo(topCutX, -20)
      ..lineTo(bottomCutX, size.height + 20)
      ..lineTo(bottomCutX - creaseWidth, size.height + 20)
      ..close();

    final shadowCreasePaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(cutX - creaseWidth, size.height * 0.4),
        Offset(cutX, size.height * 0.6),
        [
          shadowTintColor.withValues(alpha: 0.0),
          shadowTintColor.withValues(alpha: shadowEdgeAlpha * 0.85),
        ],
      );

    canvas.drawPath(shadowCreasePath, shadowCreasePaint);

    // 2. PITA KILAU CAHAYA UTAMA (Shining Light Sheen) tepat menempel di sisi kanan potongan gelap
    final sheenWidth = size.width * 0.26;
    final sheenAlpha = (isDeficit
            ? (isDark ? 0.12 : 0.42) + (pulse * 0.18)
            : 0.16 + (pulse * 0.20))
        .clamp(0.0, 0.55);

    final sheenPath = Path()
      ..moveTo(topCutX, -20)
      ..lineTo(topCutX + sheenWidth, -20)
      ..lineTo(bottomCutX + sheenWidth, size.height + 20)
      ..lineTo(bottomCutX, size.height + 20)
      ..close();

    // Shader diikat ke koordinat lokal cutX (bukan Offset.zero & size yang statis)
    final sheenPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(cutX, size.height * 0.35),
        Offset(cutX + sheenWidth, size.height * 0.65),
        [
          Colors.white.withValues(alpha: sheenAlpha),
          Colors.white.withValues(alpha: sheenAlpha * 0.45),
          Colors.white.withValues(alpha: 0.0),
        ],
        const [0.0, 0.45, 1.0],
      );

    canvas.drawPath(sheenPath, sheenPaint);

    // 3. PITA PANTULAN KEDUA (Secondary Glass Reflection Stripe) yang ikut bergerak bersama potongan
    final gap = size.width * 0.045;
    final accentWidth = size.width * 0.075;
    final accentStartTop = topCutX + sheenWidth + gap;
    final accentStartBottom = bottomCutX + sheenWidth + gap;

    final accentPath = Path()
      ..moveTo(accentStartTop, -20)
      ..lineTo(accentStartTop + accentWidth, -20)
      ..lineTo(accentStartBottom + accentWidth, size.height + 20)
      ..lineTo(accentStartBottom, size.height + 20)
      ..close();

    final accentPaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(cutX + sheenWidth + gap, size.height * 0.4),
        Offset(cutX + sheenWidth + gap + accentWidth, size.height * 0.6),
        [
          Colors.white.withValues(alpha: sheenAlpha * 0.55),
          Colors.white.withValues(alpha: sheenAlpha * 0.15),
        ],
      );

    canvas.drawPath(accentPath, accentPaint);
  }

  @override
  bool shouldRepaint(covariant HeroDiagonalSheenPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isDeficit != isDeficit ||
        oldDelegate.isDark != isDark;
  }
}
