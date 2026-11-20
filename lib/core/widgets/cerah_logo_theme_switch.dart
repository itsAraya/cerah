import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class CerahLogoThemeSwitch extends StatefulWidget {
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
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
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
    super.dispose();
  }

  void _handleTap() {
    final isCurrentlyDark = Theme.of(context).brightness == Brightness.dark;
    final targetIsDark = !isCurrentlyDark;
    _pendingToggleTargetIsDark = targetIsDark;
    _lastIsDark = targetIsDark;
    _controller.animateTo(
      targetIsDark ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeInOutCubic,
    );
    widget.onToggle();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final logoWidget = MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleTap,
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return CustomPaint(
                key: const Key('cerah_logo_vector_paint'),
                size: Size.square(widget.size),
                painter: CerahLogoPainter(
                  progress: _controller.value,
                  isDarkSurface: isDark,
                ),
              );
            },
          ),
        ),
      ),
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      return Tooltip(
        message: widget.tooltip!,
        child: logoWidget,
      );
    }
    return logoWidget;
  }
}

class CerahLogoPainter extends CustomPainter {
  /// 0.0 = Mode Terang (Matahari muncul penuh), 1.0 = Mode Gelap (Bulan sabit muncul penuh).
  final double progress;
  final bool isDarkSurface;

  const CerahLogoPainter({
    required this.progress,
    required this.isDarkSurface,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final w = size.width;
    final h = size.height;

    // =========================================================================
    // 1. LAPISAN BELAKANG: MATAHARI (0.0..0.5) <-> BULAN SABIT (0.5..1.0)
    // =========================================================================
    final emergedCenter = Offset(w * 0.28, h * 0.36);
    final tuckedCenter = Offset(w * 0.52, h * 0.62);

    if (progress < 0.55) {
      final sunT = (progress / 0.5).clamp(0.0, 1.0);
      final easedSunT = Curves.easeInOutCubic.transform(sunT);
      final sunCenter = Offset.lerp(emergedCenter, tuckedCenter, easedSunT)!;
      final sunScale = 1.0 - (0.62 * easedSunT);
      final sunRadius = w * 0.165 * sunScale;
      final rayOpacity = (1.0 - sunT * 1.4).clamp(0.0, 1.0);

      // Garis sinar matahari di belakang awan
      if (rayOpacity > 0.01) {
        final rayPaint = Paint()
          ..color = const Color(0xFFFBBF24).withValues(alpha: rayOpacity)
          ..strokeWidth = math.max(1.3, w * 0.048 * sunScale)
          ..strokeCap = StrokeCap.round;

        const rayAngles = [150.0, 180.0, 210.0, 240.0, 270.0, 300.0];
        final innerR = sunRadius * 1.24;
        final outerR = sunRadius * 1.62;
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
      final moonRadius = w * 0.175 * moonScale;

      canvas.save();
      canvas.translate(moonCenter.dx, moonCenter.dy);
      canvas.rotate(-0.35 + (0.25 * easedMoonT));

      final outerCircle = Path()
        ..addOval(Rect.fromCircle(center: Offset.zero, radius: moonRadius));
      final cutoutCircle = Path()
        ..addOval(
          Rect.fromCircle(
            center: Offset(moonRadius * 0.42, -moonRadius * 0.24),
            radius: moonRadius * 0.84,
          ),
        );
      final crescentPath = Path.combine(
        PathOperation.difference,
        outerCircle,
        cutoutCircle,
      );

      final moonPaint = Paint()
        ..color = const Color(0xFFFDE68A)
        ..style = PaintingStyle.fill;
      canvas.drawPath(crescentPath, moonPaint);
      canvas.restore();
    }

    // =========================================================================
    // 2. LAPISAN DEPAN: AWAN PUTIH BERALAS DATAR (FLAT BOTTOM)
    // =========================================================================
    final cloudBottom = h * 0.87;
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

    // Clip datar pada alas bawah awan agar flat bottom rapi
    final flatBottomMask = Path()
      ..addRect(Rect.fromLTRB(0, 0, w, cloudBottom));
    final cloudPath = Path.combine(
      PathOperation.intersect,
      cloudParts,
      flatBottomMask,
    );

    // Bayangan tipis lembut di bawah awan agar tegas di Light & Dark Mode
    canvas.drawPath(
      cloudPath.shift(Offset(0, h * 0.028)),
      Paint()
        ..color = isDarkSurface
            ? Colors.black.withValues(alpha: 0.28)
            : const Color(0xFFBAE6FD).withValues(alpha: 0.65),
    );

    // Tubuh awan putih bersih
    canvas.drawPath(
      cloudPath,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );

    // Outline hairline halus di Light Mode agar awan tidak menyatu pudar dengan #F4F9FD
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
        oldDelegate.isDarkSurface != isDarkSurface;
  }
}
