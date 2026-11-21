import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Controller yang diekspos oleh [ThemeCircularRevealScope] untuk memicu
/// animasi transisi tema berbentuk gelombang lingkaran (*Circular Reveal*).
abstract class ThemeCircularRevealController {
  /// Bernilai `true` selama proses capture snapshot atau animasi reveal berjalan.
  bool get isAnimating;

  /// Memicu animasi transisi tema lingkaran menyebar dari titik [globalOrigin].
  Future<void> triggerThemeReveal({
    required Offset globalOrigin,
    required bool toDark,
    required VoidCallback onToggleTheme,
  });
}

/// Scope transisi tema *Circular Reveal* murni Flutter (tanpa package eksternal).
///
/// Wajib dipasang di dalam `MaterialApp.builder` sehingga berada di dalam bingkai
/// HP `DevicePreview` di Linux Desktop dan menggunakan koordinat lokal relatif
/// terhadap `RenderRepaintBoundary` miliknya.
class ThemeCircularRevealScope extends StatefulWidget {
  final Widget child;

  const ThemeCircularRevealScope({
    super.key,
    required this.child,
  });

  static ThemeCircularRevealController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_ThemeCircularRevealInherited>()
        ?.controller;
  }

  static ThemeCircularRevealController of(BuildContext context) {
    final controller = maybeOf(context);
    assert(
      controller != null,
      'ThemeCircularRevealScope tidak ditemukan pada ancestor widget tree.',
    );
    return controller!;
  }

  @override
  State<ThemeCircularRevealScope> createState() =>
      _ThemeCircularRevealScopeState();
}

class _ThemeCircularRevealScopeState extends State<ThemeCircularRevealScope>
    with SingleTickerProviderStateMixin
    implements ThemeCircularRevealController {
  static const Duration _revealDuration = Duration(milliseconds: 650);

  final GlobalKey _boundaryKey = GlobalKey();
  late final AnimationController _controller;

  ui.Image? _snapshotImage;
  Offset _localOrigin = Offset.zero;
  double _maxRadius = 0.0;
  bool _toDark = false;
  bool _isAnimating = false;

  @override
  bool get isAnimating => _isAnimating;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _revealDuration,
    )..addStatusListener(_handleAnimationStatus);
  }

  void _handleAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _releaseSnapshot();
      _isAnimating = false;
      if (mounted) {
        setState(() {});
      }
    }
  }

  void _releaseSnapshot() {
    final image = _snapshotImage;
    _snapshotImage = null;
    image?.dispose();
  }

  double _computeMaxRadius(Offset origin, Size size) {
    final dTopLeft = (origin - Offset.zero).distance;
    final dTopRight = (origin - Offset(size.width, 0)).distance;
    final dBottomLeft = (origin - Offset(0, size.height)).distance;
    final dBottomRight = (origin - Offset(size.width, size.height)).distance;
    return math.max(
      math.max(dTopLeft, dTopRight),
      math.max(dBottomLeft, dBottomRight),
    );
  }

  @override
  Future<void> triggerThemeReveal({
    required Offset globalOrigin,
    required bool toDark,
    required VoidCallback onToggleTheme,
  }) async {
    // Abaikan tap ganda saat animasi sedang berlangsung
    if (_isAnimating) return;

    // Hormati preferensi aksesibilitas Reduce Motion / disableAnimations
    if (MediaQuery.disableAnimationsOf(context)) {
      onToggleTheme();
      return;
    }

    final initialBoundary = _boundaryKey.currentContext?.findRenderObject()
        as RenderRepaintBoundary?;
    if (initialBoundary == null ||
        !initialBoundary.hasSize ||
        initialBoundary.size.isEmpty) {
      onToggleTheme();
      return;
    }

    _isAnimating = true;

    try {
      // Bila boundary sedang berstatus debugNeedsPaint (mis. hover bloom / ripple),
      // tunggu akhir frame aktif terlebih dahulu agar toImageSync selalu mulus.
      if (initialBoundary.debugNeedsPaint) {
        await WidgetsBinding.instance.endOfFrame;
        if (!mounted) {
          _isAnimating = false;
          return;
        }
      }

      final boundary = _boundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null ||
          !boundary.hasSize ||
          boundary.size.isEmpty ||
          boundary.debugNeedsPaint) {
        _isAnimating = false;
        onToggleTheme();
        return;
      }

      final pixelRatio = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.0);
      final snapshot = boundary.toImageSync(pixelRatio: pixelRatio);

      final localOrigin = boundary.globalToLocal(globalOrigin);
      final maxRadius = _computeMaxRadius(localOrigin, boundary.size);

      _releaseSnapshot();
      _snapshotImage = snapshot;
      _localOrigin = localOrigin;
      _maxRadius = maxRadius;
      _toDark = toDark;

      // Ganti tema tepat setelah snapshot tema lama berhasil ditangkap
      onToggleTheme();

      if (!mounted) {
        _releaseSnapshot();
        _isAnimating = false;
        return;
      }

      setState(() {});
      unawaited(_controller.forward(from: 0.0));
    } catch (_) {
      _releaseSnapshot();
      _isAnimating = false;
      if (mounted) {
        onToggleTheme();
      }
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_handleAnimationStatus);
    _controller.dispose();
    _releaseSnapshot();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshotImage;
    final showOverlay = _isAnimating && snapshot != null;

    return _ThemeCircularRevealInherited(
      controller: this,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          RepaintBoundary(
            key: _boundaryKey,
            child: widget.child,
          ),
          if (showOverlay)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final easedT =
                        Curves.easeInOutCubic.transform(_controller.value);
                    final currentRadius = _maxRadius * easedT;
                    return Stack(
                      key: const Key('theme_circular_reveal_overlay'),
                      fit: StackFit.expand,
                      children: [
                        ClipPath(
                          key: const Key('theme_circular_reveal_clip'),
                          clipper: _InvertedCircleClipper(
                            center: _localOrigin,
                            radius: currentRadius,
                          ),
                          child: CustomPaint(
                            painter: _SnapshotImagePainter(image: snapshot),
                          ),
                        ),
                        CustomPaint(
                          key: const Key('theme_circular_reveal_wave'),
                          painter: _RevealWaveEdgePainter(
                            center: _localOrigin,
                            radius: currentRadius,
                            progress: easedT,
                            toDark: _toDark,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ThemeCircularRevealInherited extends InheritedWidget {
  final ThemeCircularRevealController controller;

  const _ThemeCircularRevealInherited({
    required this.controller,
    required super.child,
  });

  @override
  bool updateShouldNotify(covariant _ThemeCircularRevealInherited oldWidget) {
    return oldWidget.controller != controller;
  }
}

/// Memotong lapisan snapshot tema lama dengan lubang lingkaran meluas
/// (`PathFillType.evenOdd`) sehingga tema baru memancar keluar dari titik logo.
class _InvertedCircleClipper extends CustomClipper<Path> {
  final Offset center;
  final double radius;

  const _InvertedCircleClipper({
    required this.center,
    required this.radius,
  });

  @override
  Path getClip(Size size) {
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    if (radius > 0) {
      path.addOval(Rect.fromCircle(center: center, radius: radius));
    }
    return path;
  }

  @override
  bool shouldReclip(covariant _InvertedCircleClipper oldClipper) {
    return oldClipper.center != center || oldClipper.radius != radius;
  }
}

/// Menggambar snapshot tema lama 1:1 secara ringan dengan `FilterQuality.low`.
class _SnapshotImagePainter extends CustomPainter {
  final ui.Image image;

  const _SnapshotImagePainter({required this.image});

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final dst = Offset.zero & size;
    final paint = Paint()..filterQuality = FilterQuality.low;
    canvas.drawImageRect(image, src, dst, paint);
  }

  @override
  bool shouldRepaint(covariant _SnapshotImagePainter oldDelegate) {
    return oldDelegate.image != image;
  }
}

/// Menggambar cincin cahaya tipis berpendar lembut (*Solar / Lunar Wave Edge*)
/// tepat di keliling `radius` yang memudar halus ke `opacity: 0` di akhir animasi.
class _RevealWaveEdgePainter extends CustomPainter {
  final Offset center;
  final double radius;
  final double progress;
  final bool toDark;

  const _RevealWaveEdgePainter({
    required this.center,
    required this.radius,
    required this.progress,
    required this.toDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (radius <= 0.5 || progress >= 1.0) return;

    final rampIn = (progress / 0.08).clamp(0.0, 1.0);
    final fadeOut = (1.0 - Curves.easeIn.transform(progress)).clamp(0.0, 1.0);
    final opacity = rampIn * fadeOut;
    if (opacity <= 0.005) return;

    final outerColor = toDark
        ? const Color(0xFF38BDF8) // Aura malam biru-es lembut
        : const Color(0xFFFBBF24); // Pancaran sinar matahari emas-amber hangat
    final innerColor = toDark
        ? const Color(0xFF7DD3FC)
        : const Color(0xFFFDE68A);

    final outerGlowPaint = Paint()
      ..color = outerColor.withValues(alpha: 0.42 * opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18.0
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12.0);
    canvas.drawCircle(center, radius, outerGlowPaint);

    final innerRimPaint = Paint()
      ..color = innerColor.withValues(alpha: 0.72 * opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0);
    canvas.drawCircle(center, radius, innerRimPaint);
  }

  @override
  bool shouldRepaint(covariant _RevealWaveEdgePainter oldDelegate) {
    return oldDelegate.center != center ||
        oldDelegate.radius != radius ||
        oldDelegate.progress != progress ||
        oldDelegate.toDark != toDark;
  }
}
