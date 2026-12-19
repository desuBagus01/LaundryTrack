import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:laundry_track/theme/app_theme.dart';

/// Mengembalikan `true` apabila pengguna mengaktifkan preferensi pengurangan
/// animasi pada sistem (`prefers-reduced-motion` / `disableAnimations`).
bool prefersReducedMotion(BuildContext context) {
  return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

/// Dekorasi gelembung sabun yang melayang naik secara natural dengan ayunan
/// horizontal lembut untuk nuansa bersih dan segar pada area header/latar.
class SoapBubblesBackground extends StatefulWidget {
  const SoapBubblesBackground({
    super.key,
    this.bubbleColor = Colors.white,
    this.accentColor = const Color(0xFF99F6E4),
    this.opacity = 0.24,
    this.bubbleCount = 12,
  });

  final Color bubbleColor;
  final Color accentColor;
  final double opacity;
  final int bubbleCount;

  @override
  State<SoapBubblesBackground> createState() => _SoapBubblesBackgroundState();
}

class _SoapBubblesBackgroundState extends State<SoapBubblesBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isAnimating = false;

  static const List<_BubbleSpec> _specs = <_BubbleSpec>[
    _BubbleSpec(x: 0.08, yOffset: 0.15, radius: 14, speed: 1.0, sway: 10, phase: 0.1, useAccent: false),
    _BubbleSpec(x: 0.18, yOffset: 0.68, radius: 8, speed: 1.25, sway: 6, phase: 1.4, useAccent: true),
    _BubbleSpec(x: 0.28, yOffset: 0.42, radius: 18, speed: 0.85, sway: 12, phase: 2.3, useAccent: false),
    _BubbleSpec(x: 0.41, yOffset: 0.84, radius: 10, speed: 1.15, sway: 8, phase: 0.8, useAccent: true),
    _BubbleSpec(x: 0.54, yOffset: 0.25, radius: 12, speed: 1.05, sway: 9, phase: 3.1, useAccent: false),
    _BubbleSpec(x: 0.66, yOffset: 0.60, radius: 20, speed: 0.78, sway: 14, phase: 4.0, useAccent: true),
    _BubbleSpec(x: 0.76, yOffset: 0.12, radius: 9, speed: 1.3, sway: 7, phase: 2.8, useAccent: false),
    _BubbleSpec(x: 0.86, yOffset: 0.52, radius: 15, speed: 0.92, sway: 11, phase: 5.1, useAccent: false),
    _BubbleSpec(x: 0.93, yOffset: 0.78, radius: 11, speed: 1.18, sway: 6, phase: 1.9, useAccent: true),
    _BubbleSpec(x: 0.12, yOffset: 0.92, radius: 7, speed: 1.35, sway: 5, phase: 3.7, useAccent: false),
    _BubbleSpec(x: 0.48, yOffset: 0.55, radius: 13, speed: 0.96, sway: 10, phase: 4.6, useAccent: true),
    _BubbleSpec(x: 0.72, yOffset: 0.88, radius: 16, speed: 0.88, sway: 9, phase: 0.5, useAccent: false),
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reducedMotion = prefersReducedMotion(context);
    if (reducedMotion && _isAnimating) {
      _controller.stop();
      _controller.value = 0.25;
      _isAnimating = false;
    } else if (!reducedMotion && !_isAnimating) {
      _controller.repeat();
      _isAnimating = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeSpecs = _specs.take(widget.bubbleCount.clamp(1, _specs.length));

    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _SoapBubblesPainter(
                progress: _controller.value,
                specs: activeSpecs.toList(),
                bubbleColor: widget.bubbleColor,
                accentColor: widget.accentColor,
                baseOpacity: widget.opacity,
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

class _BubbleSpec {
  const _BubbleSpec({
    required this.x,
    required this.yOffset,
    required this.radius,
    required this.speed,
    required this.sway,
    required this.phase,
    required this.useAccent,
  });

  final double x;
  final double yOffset;
  final double radius;
  final double speed;
  final double sway;
  final double phase;
  final bool useAccent;
}

class _SoapBubblesPainter extends CustomPainter {
  const _SoapBubblesPainter({
    required this.progress,
    required this.specs,
    required this.bubbleColor,
    required this.accentColor,
    required this.baseOpacity,
  });

  final double progress;
  final List<_BubbleSpec> specs;
  final Color bubbleColor;
  final Color accentColor;
  final double baseOpacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    for (final spec in specs) {
      final cycle = (spec.yOffset + progress * spec.speed) % 1.0;
      final y = size.height * (1.08 - cycle * 1.16);
      final swayDx =
          math.sin((cycle * math.pi * 2) + spec.phase) * spec.sway;
      final x = (size.width * spec.x) + swayDx;
      final center = Offset(x, y);

      final fadeEdge = math.sin(cycle * math.pi).clamp(0.15, 1.0);
      final effectiveOpacity = (baseOpacity * fadeEdge).clamp(0.0, 1.0);
      final tint = spec.useAccent ? accentColor : bubbleColor;

      final fillPaint = Paint()
        ..color = tint.withValues(alpha: effectiveOpacity * 0.42)
        ..style = PaintingStyle.fill;

      final ringPaint = Paint()
        ..color = tint.withValues(alpha: (effectiveOpacity * 0.95).clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1;

      final highlightPaint = Paint()
        ..color = Colors.white.withValues(
          alpha: (effectiveOpacity * 1.15).clamp(0.0, 0.85),
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;

      canvas.drawCircle(center, spec.radius, fillPaint);
      canvas.drawCircle(center, spec.radius, ringPaint);

      final highlightRect = Rect.fromCircle(
        center: center,
        radius: spec.radius * 0.68,
      );
      canvas.drawArc(
        highlightRect,
        -math.pi * 0.82,
        math.pi * 0.36,
        false,
        highlightPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SoapBubblesPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.baseOpacity != baseOpacity;
  }
}

/// Animasi mengambang vertikal lembut agar elemen visual terasa hidup tanpa
/// mengganggu interaksi pengguna, dan otomatis berhenti saat reduced-motion aktif.
class FloatingMotion extends StatefulWidget {
  const FloatingMotion({
    super.key,
    required this.child,
    this.floatDistance = 4.5,
    this.duration = const Duration(milliseconds: 3400),
  });

  final Widget child;
  final double floatDistance;
  final Duration duration;

  @override
  State<FloatingMotion> createState() => _FloatingMotionState();
}

class _FloatingMotionState extends State<FloatingMotion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isAnimating = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant FloatingMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
      if (_isAnimating) {
        _controller.repeat();
      }
    }
    _syncAnimation();
  }

  void _syncAnimation() {
    final reducedMotion = prefersReducedMotion(context);
    if (reducedMotion && _isAnimating) {
      _controller.stop();
      _controller.value = 0.0;
      _isAnimating = false;
    } else if (!reducedMotion && !_isAnimating) {
      _controller.repeat();
      _isAnimating = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.floatDistance <= 0) {
      return widget.child;
    }

    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          final dy = _isAnimating
              ? math.sin(_controller.value * math.pi * 2) * widget.floatDistance
              : 0.0;
          return Transform.translate(offset: Offset(0, dy), child: child);
        },
      ),
    );
  }
}

/// Animasi masuk bertahap (fade + slide) yang digerakkan oleh [animation]
/// induk dengan rentang [interval] sehingga deterministik di UI maupun test.
class StaggeredFadeSlide extends StatelessWidget {
  const StaggeredFadeSlide({
    super.key,
    required this.animation,
    required this.child,
    this.interval = const Interval(0.0, 1.0, curve: Curves.easeOutCubic),
    this.beginOffset = const Offset(0, 0.08),
  });

  final Animation<double> animation;
  final Widget child;
  final Interval interval;
  final Offset beginOffset;

  @override
  Widget build(BuildContext context) {
    if (prefersReducedMotion(context)) {
      return child;
    }

    final curveTween = CurveTween(curve: interval);
    final opacityAnimation = animation.drive(curveTween);
    final slideAnimation = animation.drive(
      Tween<Offset>(begin: beginOffset, end: Offset.zero).chain(curveTween),
    );

    return FadeTransition(
      opacity: opacityAnimation,
      child: SlideTransition(position: slideAnimation, child: child),
    );
  }
}

/// Maskot mesin cuci soft-3D bergaya Clean & Fresh Utility dengan ekspresi
/// ramah, efek mengambang opsional, dan drum air yang berputar secara natural.
class WashingMachineIllustration extends StatefulWidget {
  const WashingMachineIllustration({
    super.key,
    this.size = 92,
    this.isSpinningFast = false,
    this.showFriendlyFace = true,
    this.enableFloat = true,
    this.floatDistance = 4.0,
  });

  final double size;
  final bool isSpinningFast;
  final bool showFriendlyFace;
  final bool enableFloat;
  final double floatDistance;

  @override
  State<WashingMachineIllustration> createState() =>
      _WashingMachineIllustrationState();
}

class _WashingMachineIllustrationState extends State<WashingMachineIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _isAnimating = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.isSpinningFast ? 1400 : 4200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimationState();
  }

  @override
  void didUpdateWidget(covariant WashingMachineIllustration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isSpinningFast != widget.isSpinningFast) {
      _controller.duration = Duration(
        milliseconds: widget.isSpinningFast ? 1400 : 4200,
      );
      if (_isAnimating) {
        _controller.repeat();
      }
    }
    _syncAnimationState();
  }

  void _syncAnimationState() {
    final reducedMotion = prefersReducedMotion(context);
    if (reducedMotion && _isAnimating) {
      _controller.stop();
      _controller.value = 0.15;
      _isAnimating = false;
    } else if (!reducedMotion && !_isAnimating) {
      _controller.repeat();
      _isAnimating = true;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final machine = RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _WashingMachinePainter(
                progress: _controller.value,
                isSpinningFast: widget.isSpinningFast,
                showFriendlyFace: widget.showFriendlyFace,
              ),
            );
          },
        ),
      ),
    );

    if (!widget.enableFloat) {
      return machine;
    }

    return FloatingMotion(
      floatDistance: widget.floatDistance,
      child: machine,
    );
  }
}

class _WashingMachinePainter extends CustomPainter {
  const _WashingMachinePainter({
    required this.progress,
    required this.isSpinningFast,
    required this.showFriendlyFace,
  });

  final double progress;
  final bool isSpinningFast;
  final bool showFriendlyFace;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.11, h * 0.07, w * 0.78, h * 0.83),
      Radius.circular(w * 0.19),
    );

    // Bayangan lembut di bawah maskot mesin cuci.
    final shadowPaint = Paint()
      ..color = AppTheme.primaryDarkColor.withValues(alpha: 0.16)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.945),
        width: w * 0.68,
        height: h * 0.08,
      ),
      shadowPaint,
    );

    // Kaki karet kecil kiri & kanan untuk kesan 3D yang membumi.
    final footPaint = Paint()..color = AppTheme.primaryDarkColor;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.25, h * 0.905),
          width: w * 0.11,
          height: h * 0.055,
        ),
        Radius.circular(w * 0.03),
      ),
      footPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.75, h * 0.905),
          width: w * 0.11,
          height: h * 0.055,
        ),
        Radius.circular(w * 0.03),
      ),
      footPaint,
    );

    // Lapisan bevel bawah/samping soft-3D.
    final depthRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.11, h * 0.095, w * 0.78, h * 0.825),
      Radius.circular(w * 0.19),
    );
    canvas.drawRRect(
      depthRect,
      Paint()..color = const Color(0xFFBFDBFE),
    );

    // Bodi utama mesin cuci dengan shading soft-3D.
    final bodyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[
          Color(0xFFFFFFFF),
          Color(0xFFF3F9FF),
          Color(0xFFE2F1FE),
        ],
        stops: <double>[0.0, 0.58, 1.0],
      ).createShader(bodyRect.outerRect);
    canvas.drawRRect(bodyRect, bodyPaint);

    // Highlight glossy tipis di tepi atas bodi.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.145, h * 0.088, w * 0.71, h * 0.06),
        Radius.circular(w * 0.08),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.75),
    );

    final borderPaint = Paint()
      ..color = const Color(0xFF93C5FD)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, w * 0.018);
    canvas.drawRRect(bodyRect, borderPaint);

    // Panel dahi atas untuk ekspresi ramah & kontrol mini.
    final panelRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.11, h * 0.07, w * 0.78, h * 0.225),
      topLeft: Radius.circular(w * 0.19),
      topRight: Radius.circular(w * 0.19),
    );
    final panelPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0xFFE0F2FE),
          Color(0xFFF0F9FF),
        ],
      ).createShader(panelRect.outerRect);
    canvas.drawRRect(panelRect, panelPaint);

    // Garis pemisah panel atas lembut.
    canvas.drawLine(
      Offset(w * 0.125, h * 0.295),
      Offset(w * 0.875, h * 0.295),
      Paint()
        ..color = const Color(0xFFBAE6FD)
        ..strokeWidth = math.max(1.0, w * 0.014),
    );

    // Laci deterjen mini di sisi kiri & lampu status di sisi kanan.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.17, h * 0.145, w * 0.13, h * 0.055),
        Radius.circular(w * 0.028),
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.92),
    );
    canvas.drawCircle(
      Offset(w * 0.765, h * 0.168),
      w * 0.028,
      Paint()
        ..color = isSpinningFast
            ? AppTheme.secondaryColor
            : AppTheme.primaryColor,
    );
    canvas.drawCircle(
      Offset(w * 0.758, h * 0.161),
      w * 0.009,
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );

    // Ekspresi maskot ramah (mata berkilau, rona pipi lembut, dan senyuman).
    if (showFriendlyFace) {
      final eyePaint = Paint()..color = AppTheme.textPrimaryColor;
      final catchlightPaint = Paint()..color = Colors.white;
      final leftEye = Offset(w * 0.415, h * 0.175);
      final rightEye = Offset(w * 0.585, h * 0.175);
      final eyeRadius = w * 0.032;

      canvas.drawCircle(leftEye, eyeRadius, eyePaint);
      canvas.drawCircle(rightEye, eyeRadius, eyePaint);
      canvas.drawCircle(
        Offset(leftEye.dx - eyeRadius * 0.3, leftEye.dy - eyeRadius * 0.3),
        eyeRadius * 0.34,
        catchlightPaint,
      );
      canvas.drawCircle(
        Offset(rightEye.dx - eyeRadius * 0.3, rightEye.dy - eyeRadius * 0.3),
        eyeRadius * 0.34,
        catchlightPaint,
      );

      final blushPaint = Paint()
        ..color = const Color(0xFFFB7185).withValues(alpha: 0.32);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.35, h * 0.215),
          width: w * 0.075,
          height: h * 0.038,
        ),
        blushPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.65, h * 0.215),
          width: w * 0.075,
          height: h * 0.038,
        ),
        blushPaint,
      );

      final smilePath = Path()
        ..moveTo(w * 0.445, h * 0.212)
        ..quadraticBezierTo(w * 0.50, h * 0.258, w * 0.555, h * 0.212);
      canvas.drawPath(
        smilePath,
        Paint()
          ..color = AppTheme.primaryDarkColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.3, w * 0.022)
          ..strokeCap = StrokeCap.round,
      );
    }

    // Pintu bundar drum mesin cuci bergaya soft-3D.
    final drumCenter = Offset(w * 0.5, h * 0.595);
    final outerDrumRadius = w * 0.268;
    final innerDrumRadius = w * 0.198;

    // Bayangan ceruk di bawah ring drum.
    canvas.drawCircle(
      Offset(drumCenter.dx, drumCenter.dy + h * 0.018),
      outerDrumRadius,
      Paint()
        ..color = AppTheme.primaryDarkColor.withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );

    canvas.drawCircle(
      drumCenter,
      outerDrumRadius,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Color(0xFF38BDF8),
            AppTheme.primaryColor,
            AppTheme.secondaryColor,
          ],
          stops: <double>[0.0, 0.52, 1.0],
        ).createShader(
          Rect.fromCircle(center: drumCenter, radius: outerDrumRadius),
        ),
    );

    // Ring highlight glossy pada bezel luar drum.
    canvas.drawArc(
      Rect.fromCircle(center: drumCenter, radius: outerDrumRadius * 0.91),
      -math.pi * 0.88,
      math.pi * 0.55,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.4, w * 0.02),
    );

    canvas.drawCircle(
      drumCenter,
      innerDrumRadius,
      Paint()..color = const Color(0xFFE0F2FE),
    );

    // Air, ombak ganda & gelembung berputar di dalam drum kaca.
    canvas.save();
    canvas.clipPath(
      Path()
        ..addOval(
          Rect.fromCircle(center: drumCenter, radius: innerDrumRadius),
        ),
    );

    final angle = progress * math.pi * 2;
    final waveOffset = math.sin(angle) * (innerDrumRadius * 0.16);
    final secondaryWaveOffset = math.cos(angle) * (innerDrumRadius * 0.12);

    final backWaterPath = Path()
      ..moveTo(
        drumCenter.dx - innerDrumRadius,
        drumCenter.dy - secondaryWaveOffset * 0.6,
      )
      ..quadraticBezierTo(
        drumCenter.dx - innerDrumRadius * 0.35,
        drumCenter.dy + innerDrumRadius * 0.25 + secondaryWaveOffset,
        drumCenter.dx + innerDrumRadius * 0.2,
        drumCenter.dy - secondaryWaveOffset * 0.5,
      )
      ..quadraticBezierTo(
        drumCenter.dx + innerDrumRadius * 0.65,
        drumCenter.dy - innerDrumRadius * 0.3 - secondaryWaveOffset,
        drumCenter.dx + innerDrumRadius,
        drumCenter.dy + secondaryWaveOffset * 0.4,
      )
      ..lineTo(drumCenter.dx + innerDrumRadius, drumCenter.dy + innerDrumRadius)
      ..lineTo(drumCenter.dx - innerDrumRadius, drumCenter.dy + innerDrumRadius)
      ..close();

    canvas.drawPath(
      backWaterPath,
      Paint()..color = const Color(0xFF7DD3FC).withValues(alpha: 0.55),
    );

    final waterPath = Path()
      ..moveTo(drumCenter.dx - innerDrumRadius, drumCenter.dy + waveOffset)
      ..quadraticBezierTo(
        drumCenter.dx - innerDrumRadius * 0.35,
        drumCenter.dy - innerDrumRadius * 0.35 + waveOffset,
        drumCenter.dx,
        drumCenter.dy + waveOffset * 0.5,
      )
      ..quadraticBezierTo(
        drumCenter.dx + innerDrumRadius * 0.35,
        drumCenter.dy + innerDrumRadius * 0.35 - waveOffset,
        drumCenter.dx + innerDrumRadius,
        drumCenter.dy - waveOffset,
      )
      ..lineTo(drumCenter.dx + innerDrumRadius, drumCenter.dy + innerDrumRadius)
      ..lineTo(drumCenter.dx - innerDrumRadius, drumCenter.dy + innerDrumRadius)
      ..close();

    canvas.drawPath(
      waterPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            AppTheme.primaryColor.withValues(alpha: 0.78),
            AppTheme.secondaryColor.withValues(alpha: 0.92),
          ],
        ).createShader(
          Rect.fromCircle(center: drumCenter, radius: innerDrumRadius),
        ),
    );

    // Gelembung sabun & busa berputar di dalam drum.
    for (var i = 0; i < 4; i++) {
      final orbit = angle + (i * math.pi / 2);
      final orbitFactor = i.isEven ? 0.46 : 0.28;
      final bx = drumCenter.dx + math.cos(orbit) * (innerDrumRadius * orbitFactor);
      final by = drumCenter.dy + math.sin(orbit) * (innerDrumRadius * orbitFactor);
      canvas.drawCircle(
        Offset(bx, by),
        w * (0.02 + (i % 2) * 0.011),
        Paint()..color = Colors.white.withValues(alpha: 0.88),
      );
    }
    canvas.restore();

    // Kilau kaca pintu drum.
    canvas.drawArc(
      Rect.fromCircle(center: drumCenter, radius: innerDrumRadius * 0.78),
      -math.pi * 0.85,
      math.pi * 0.38,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.82)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, w * 0.022)
        ..strokeCap = StrokeCap.round,
    );

    // Pegangan pintu sebelah kanan beraksen soft-3D.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(drumCenter.dx + outerDrumRadius * 0.92, drumCenter.dy),
          width: w * 0.048,
          height: h * 0.135,
        ),
        Radius.circular(w * 0.024),
      ),
      Paint()..color = AppTheme.primaryDarkColor,
    );
  }

  @override
  bool shouldRepaint(covariant _WashingMachinePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.isSpinningFast != isSpinningFast ||
        oldDelegate.showFriendlyFace != showFriendlyFace;
  }
}
