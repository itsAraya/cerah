import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'theme_circular_reveal.dart';

class CerahLogoThemeSwitch extends StatefulWidget {
  /// Rasio posisi vertikal (`y / size.height`) tempat alas datar awan digambar.
  static const double cloudBottomFactor = 0.87;

  final VoidCallback onToggle;
  final double size;
  final String? tooltip;

  const CerahLogoThemeSwitch({
    super.key,
    required this.onToggle,
    this.size = 38,
    this.tooltip,
  });

  @override
  State<CerahLogoThemeSwitch> createState() => _CerahLogoThemeSwitchState();
}

class _CerahLogoThemeSwitchState extends State<CerahLogoThemeSwitch>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _hoverController;
  bool _hasInitializedBrightness = false;
  bool _lastIsDark = false;
  bool? _pendingToggleTargetIsDark;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _hoverController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
  }

  void _syncBrightness(bool isDark) {
    if (!_hasInitializedBrightness) {
      _hasInitializedBrightness = true;
      _lastIsDark = isDark;
      _controller.value = isDark ? 1.0 : 0.0;
      return;
    }

    if (_pendingToggleTargetIsDark != null) {
      if (isDark == _pendingToggleTargetIsDark) {
        _pendingToggleTargetIsDark = null;
        _lastIsDark = isDark;
      }
      return;
    }

    if (_lastIsDark != isDark) {
      _lastIsDark = isDark;
      _controller.animateTo(
        isDark ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncBrightness(Theme.of(context).brightness == Brightness.dark);
  }

  @override
  void didUpdateWidget(covariant CerahLogoThemeSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncBrightness(Theme.of(context).brightness == Brightness.dark);
  }

  @override
  void dispose() {
    _controller.dispose();
    _hoverController.dispose();
    super.dispose();
  }

  void _handleTap() {
    final isCurrentlyDark = Theme.of(context).brightness == Brightness.dark;
    final targetIsDark = !isCurrentlyDark;
    final reveal = ThemeCircularRevealScope.maybeOf(context);

    void startLogoAnimationAndToggle() {
      if (!mounted) return;
      _pendingToggleTargetIsDark = targetIsDark;
      _lastIsDark = targetIsDark;
      _controller.animateTo(
        targetIsDark ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOutCubic,
      );
      widget.onToggle();
    }

    if (reveal == null) {
      startLogoAnimationAndToggle();
      return;
    }

    if (reveal.isAnimating) {
      return;
    }

    Offset globalOrigin = Offset.zero;
    final renderObject = context.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      // Titik pusat visual matahari / bulan di dalam kanvas CerahLogoPainter
      final celestialLocal = Offset(
        renderObject.size.width * 0.29,
        renderObject.size.height * 0.43,
      );
      globalOrigin = renderObject.localToGlobal(celestialLocal);
    }

    // Panggil triggerThemeReveal terlebih dahulu sebelum animasi logo dimulai
    // agar RepaintBoundary tidak langsung berstatus debugNeedsPaint == true.
    unawaited(
      reveal.triggerThemeReveal(
        globalOrigin: globalOrigin,
        toDark: targetIsDark,
        onToggleTheme: startLogoAnimationAndToggle,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final logoWidget = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => _hoverController.forward(),
      onExit: (_) => _hoverController.reverse(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleTap,
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: AnimatedBuilder(
            animation: Listenable.merge([_controller, _hoverController]),
            builder: (context, _) {
              return CustomPaint(
                key: const Key('cerah_logo_vector_paint'),
                size: Size.square(widget.size),
                painter: CerahLogoPainter(
                  progress: _controller.value,
                  hoverProgress: Curves.easeOutCubic.transform(
                    _hoverController.value,
                  ),
                  isDarkSurface: isDark,
                ),
              );
            },
          ),
        ),
      ),
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      return _CloudBaselineBox(
        baselineFactor: CerahLogoThemeSwitch.cloudBottomFactor,
        child: Tooltip(
          message: widget.tooltip!,
          child: logoWidget,
        ),
      );
    }
    return _CloudBaselineBox(
      baselineFactor: CerahLogoThemeSwitch.cloudBottomFactor,
      child: logoWidget,
    );
  }
}

/// Mengekspos baseline alfabetis tepat pada posisi alas datar awan (`size.height * baselineFactor`)
/// sehingga `Row(crossAxisAlignment: CrossAxisAlignment.baseline)` dapat menyelaraskan
/// garis bawah datar awan sejajar presisi dengan baseline teks `"Cerah"`.
class _CloudBaselineBox extends SingleChildRenderObjectWidget {
  final double baselineFactor;

  const _CloudBaselineBox({
    required this.baselineFactor,
    required super.child,
  });

  @override
  RenderObject createRenderObject(BuildContext context) {
    return _RenderCloudBaselineBox(baselineFactor);
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderCloudBaselineBox renderObject,
  ) {
    renderObject.baselineFactor = baselineFactor;
  }
}

class _RenderCloudBaselineBox extends RenderProxyBox {
  double _baselineFactor;

  _RenderCloudBaselineBox(this._baselineFactor);

  set baselineFactor(double value) {
    if (_baselineFactor == value) return;
    _baselineFactor = value;
    markNeedsLayout();
  }

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    if (baseline != TextBaseline.alphabetic) {
      return super.computeDistanceToActualBaseline(baseline);
    }
    return size.height * _baselineFactor;
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    if (baseline != TextBaseline.alphabetic) {
      return super.computeDryBaseline(constraints, baseline);
    }
    final childSize = getDryLayout(constraints);
    return childSize.height * _baselineFactor;
  }
}

class CerahLogoPainter extends CustomPainter {
  /// 0.0 = Mode Terang (Matahari muncul penuh), 1.0 = Mode Gelap (Bulan muncul penuh).
  final double progress;

  /// 0.0..1.0 efek hover bloom halus (one-shot di Desktop, tanpa repeat loop).
  final double hoverProgress;
  final bool isDarkSurface;

  const CerahLogoPainter({
    required this.progress,
    this.hoverProgress = 0.0,
    required this.isDarkSurface,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final w = size.width;
    final h = size.height;

    // =========================================================================
    // 0. LAPISAN PALING BELAKANG: LUMINOUS HALO RING + BENDA LANGIT
    //    (Matahari 0.0..0.5 <-> Bulan Bulat Berkawah 0.5..1.0)
    // =========================================================================
    final emergedCenter = Offset(w * 0.29, h * 0.43);
    final tuckedCenter = Offset(w * 0.52, h * 0.64);
    final hoverBoost = hoverProgress.clamp(0.0, 1.0);

    if (progress < 0.55) {
      final sunT = (progress / 0.5).clamp(0.0, 1.0);
      final easedSunT = Curves.easeInOutCubic.transform(sunT);
      final sunCenter = Offset.lerp(emergedCenter, tuckedCenter, easedSunT)!;
      final sunScale = 1.0 - (0.62 * easedSunT);
      final sunRadius = w * 0.165 * sunScale;
      final haloOpacity = (1.0 - easedSunT).clamp(0.0, 1.0);
      final rayOpacity = (1.0 - sunT * 1.4).clamp(0.0, 1.0);

      // Lapisan 0A + 0B: Outer Soft Glow & Concentric Halo Ring Matahari (Emas-Amber)
      if (haloOpacity > 0.01) {
        final glowRadius = sunRadius * (2.25 + 0.18 * hoverBoost);
        final glowRect = Rect.fromCircle(center: sunCenter, radius: glowRadius);
        final intensity = (1.0 + 0.22 * hoverBoost) * haloOpacity;

        final outerGlowPaint = Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFF59E0B)
                  .withValues(alpha: (0.24 * intensity).clamp(0.0, 1.0)),
              const Color(0xFFFBBF24)
                  .withValues(alpha: (0.12 * intensity).clamp(0.0, 1.0)),
              const Color(0xFFFBBF24).withValues(alpha: 0.0),
            ],
            stops: const [0.22, 0.58, 1.0],
          ).createShader(glowRect);
        canvas.drawCircle(sunCenter, glowRadius, outerGlowPaint);

        // Cincin cahaya konsentris dalam (lembut & hangat di atas #F4F9FD)
        final innerRingPaint = Paint()
          ..color = const Color(0xFFF59E0B)
              .withValues(alpha: (0.24 * intensity).clamp(0.0, 1.0))
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, w * 0.030 * sunScale)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.7);
        canvas.drawCircle(
          sunCenter,
          sunRadius * (1.42 + 0.08 * hoverBoost),
          innerRingPaint,
        );

        // Cincin cahaya konsentris luar (pendar tipis meluas)
        final outerRingPaint = Paint()
          ..color = const Color(0xFFFBBF24)
              .withValues(alpha: (0.15 * intensity).clamp(0.0, 1.0))
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.85, w * 0.022 * sunScale)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4);
        canvas.drawCircle(
          sunCenter,
          sunRadius * (1.80 + 0.12 * hoverBoost),
          outerRingPaint,
        );
      }

      // Garis sinar matahari di belakang awan
      if (rayOpacity > 0.01) {
        final rayPaint = Paint()
          ..color = const Color(0xFFFBBF24).withValues(alpha: rayOpacity)
          ..strokeWidth = math.max(1.25, w * 0.044 * sunScale)
          ..strokeCap = StrokeCap.round;

        const rayAngles = [150.0, 180.0, 210.0, 240.0, 270.0, 300.0];
        final innerR = sunRadius * 1.18;
        final outerR = sunRadius * 1.48;
        for (final deg in rayAngles) {
          final rad = deg * math.pi / 180.0;
          final p1 = Offset(
            sunCenter.dx + math.cos(rad) * innerR,
            sunCenter.dy + math.sin(rad) * innerR,
          );
          final p2 = Offset(
            sunCenter.dx + math.cos(rad) * outerR,
            sunCenter.dy + math.sin(rad) * outerR,
          );
          canvas.drawLine(p1, p2, rayPaint);
        }
      }

      // Lingkaran matahari hangat (#F59E0B -> #FBBF24)
      final sunRect = Rect.fromCircle(center: sunCenter, radius: sunRadius);
      final sunPaint = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFBBF24), Color(0xFFF59E0B)],
        ).createShader(sunRect);
      canvas.drawCircle(sunCenter, sunRadius, sunPaint);
    }

    if (progress > 0.45) {
      final moonT = ((progress - 0.5) / 0.5).clamp(0.0, 1.0);
      final easedMoonT = Curves.easeInOutCubic.transform(moonT);
      final moonCenter = Offset.lerp(tuckedCenter, emergedCenter, easedMoonT)!;
      final moonScale = 0.38 + (0.62 * easedMoonT);
      final moonRadius = w * 0.18 * moonScale;
      final haloOpacity = easedMoonT.clamp(0.0, 1.0);

      // Lapisan 0A + 0B: Outer Soft Glow & Concentric Halo Ring Bulan (Biru-Es + Inti Hangat)
      if (haloOpacity > 0.01) {
        final glowRadius = moonRadius * (2.20 + 0.20 * hoverBoost);
        final glowRect = Rect.fromCircle(center: moonCenter, radius: glowRadius);
        final intensity = (1.0 + 0.25 * hoverBoost) * haloOpacity;

        final moonGlowPaint = Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFDE68A)
                  .withValues(alpha: (0.28 * intensity).clamp(0.0, 1.0)),
              const Color(0xFF7DD3FC)
                  .withValues(alpha: (0.34 * intensity).clamp(0.0, 1.0)),
              const Color(0xFFBAE6FD)
                  .withValues(alpha: (0.14 * intensity).clamp(0.0, 1.0)),
              const Color(0xFF7DD3FC).withValues(alpha: 0.0),
            ],
            stops: const [0.18, 0.46, 0.74, 1.0],
          ).createShader(glowRect);
        canvas.drawCircle(moonCenter, glowRadius, moonGlowPaint);

        // Cincin cahaya bulan dalam (perak biru-es elegan)
        final moonInnerRingPaint = Paint()
          ..color = const Color(0xFFBAE6FD)
              .withValues(alpha: (0.46 * intensity).clamp(0.0, 1.0))
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, w * 0.030 * moonScale)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.7);
        canvas.drawCircle(
          moonCenter,
          moonRadius * (1.36 + 0.08 * hoverBoost),
          moonInnerRingPaint,
        );

        // Cincin cahaya bulan luar (halo biru langit lembut)
        final moonOuterRingPaint = Paint()
          ..color = const Color(0xFF7DD3FC)
              .withValues(alpha: (0.30 * intensity).clamp(0.0, 1.0))
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.85, w * 0.022 * moonScale)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.6);
        canvas.drawCircle(
          moonCenter,
          moonRadius * (1.72 + 0.12 * hoverBoost),
          moonOuterRingPaint,
        );
      }

      canvas.save();

      // Clip seluruh detail bulan (shading + kawah) di dalam bentuk bulan bulat penuh
      final moonClip = Path()
        ..addOval(Rect.fromCircle(center: moonCenter, radius: moonRadius));
      canvas.clipPath(moonClip);

      // Dasar bulan bulat penuh warna perak-putih lembut
      final moonRect = Rect.fromCircle(center: moonCenter, radius: moonRadius);
      final moonBasePaint = Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.35),
          radius: 1.15,
          colors: [
            Color(0xFFFFFFFF),
            Color(0xFFE2E8F0),
            Color(0xFFCBD5E1),
          ],
          stops: [0.0, 0.62, 1.0],
        ).createShader(moonRect);
      canvas.drawCircle(moonCenter, moonRadius, moonBasePaint);

      // Lengkungan bayangan tipis di sisi kanan-bawah bulan
      final shadowArc = Path.combine(
        PathOperation.difference,
        moonClip,
        Path()
          ..addOval(
            Rect.fromCircle(
              center: Offset(
                moonCenter.dx - moonRadius * 0.22,
                moonCenter.dy - moonRadius * 0.20,
              ),
              radius: moonRadius * 0.96,
            ),
          ),
      );
      canvas.drawPath(
        shadowArc,
        Paint()..color = const Color(0xFF94A3B8).withValues(alpha: 0.45),
      );

      // Detail kawah bulan
      final craterRimPaint = Paint()..color = const Color(0xFF94A3B8);
      final craterFillPaint = Paint()..color = const Color(0xFFCBD5E1);
      final craterDarkPaint = Paint()
        ..color = const Color(0xFF94A3B8).withValues(alpha: 0.65);

      void drawCrater(
        double dx,
        double dy,
        double rx,
        double ry, {
        bool dark = false,
      }) {
        final cCenter = Offset(
          moonCenter.dx + moonRadius * dx,
          moonCenter.dy + moonRadius * dy,
        );
        final craterRect = Rect.fromCenter(
          center: cCenter,
          width: moonRadius * rx * 2,
          height: moonRadius * ry * 2,
        );
        canvas.drawOval(craterRect, dark ? craterDarkPaint : craterRimPaint);
        final innerRect = Rect.fromCenter(
          center: Offset(cCenter.dx, cCenter.dy + moonRadius * ry * 0.18),
          width: moonRadius * rx * 1.82,
          height: moonRadius * ry * 1.65,
        );
        canvas.drawOval(innerRect, craterFillPaint);
      }

      drawCrater(-0.22, -0.52, 0.26, 0.17);
      drawCrater(0.46, -0.44, 0.14, 0.12, dark: true);
      drawCrater(-0.48, -0.06, 0.16, 0.15);
      drawCrater(0.08, -0.14, 0.11, 0.11);
      drawCrater(-0.24, 0.30, 0.13, 0.12, dark: true);
      drawCrater(0.42, 0.08, 0.10, 0.10);

      canvas.restore();
    }

    // =========================================================================
    // 2. LAPISAN DEPAN: AWAN PUTIH BERALAS DATAR (FLAT BOTTOM)
    // =========================================================================
    final cloudBottom = h * CerahLogoThemeSwitch.cloudBottomFactor;
    final leftArcCenter = Offset(w * 0.28, h * 0.69);
    final leftArcRadius = w * 0.18;
    final mainDomeCenter = Offset(w * 0.54, h * 0.54);
    final mainDomeRadius = w * 0.24;
    final rightArcCenter = Offset(w * 0.77, h * 0.69);
    final rightArcRadius = w * 0.18;

    final cloudParts = Path()
      ..addOval(Rect.fromCircle(center: leftArcCenter, radius: leftArcRadius))
      ..addOval(Rect.fromCircle(center: mainDomeCenter, radius: mainDomeRadius))
      ..addOval(Rect.fromCircle(center: rightArcCenter, radius: rightArcRadius))
      ..addRRect(
        RRect.fromLTRBR(
          w * 0.10,
          h * 0.68,
          w * 0.95,
          cloudBottom,
          Radius.circular(w * 0.14),
        ),
      );

    final flatBottomMask = Path()
      ..addRect(Rect.fromLTRB(0, 0, w, cloudBottom));
    final cloudPath = Path.combine(
      PathOperation.intersect,
      cloudParts,
      flatBottomMask,
    );

    canvas.drawPath(
      cloudPath.shift(Offset(0, h * 0.028)),
      Paint()
        ..color = isDarkSurface
            ? Colors.black.withValues(alpha: 0.28)
            : const Color(0xFFBAE6FD).withValues(alpha: 0.65),
    );

    canvas.drawPath(
      cloudPath,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );

    if (!isDarkSurface) {
      canvas.drawPath(
        cloudPath,
        Paint()
          ..color = const Color(0xFFCBDCEB)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
    }

    // =========================================================================
    // 3. LINGKARAN BIRU LANGIT PENUH + TEKS "Rp" TAJAM DI TENGAH AWAN
    // =========================================================================
    final badgeCenter = Offset(w * 0.53, h * 0.64);
    final badgeRadius = w * 0.195;
    final badgeRect = Rect.fromCircle(center: badgeCenter, radius: badgeRadius);

    final badgePaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF0284C7), Color(0xFF38BDF8)],
      ).createShader(badgeRect);
    canvas.drawCircle(badgeCenter, badgeRadius, badgePaint);

    final textPainter = TextPainter(
      text: TextSpan(
        text: 'Rp',
        style: TextStyle(
          color: Colors.white,
          fontSize: w * 0.215,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();

    final textOffset = Offset(
      badgeCenter.dx - textPainter.width / 2,
      badgeCenter.dy - textPainter.height / 2,
    );
    textPainter.paint(canvas, textOffset);
  }

  @override
  bool shouldRepaint(covariant CerahLogoPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.hoverProgress != hoverProgress ||
        oldDelegate.isDarkSurface != isDarkSurface;
  }
}
