import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/laundry_brand_visuals.dart';

/// Variasi pose kontekstual maskot manusia petugas LaundryTrack agar sesuai
/// dengan skenario tiap halaman (selain Splash & Login).
enum LaundryCharacterPose {
  welcome,
  carryingClothes,
  checkingOrder,
  info,
  success,
  empty,
  helping,
}

/// Maskot karakter manusia petugas laundry profesional bergaya soft-3D dengan
/// seragam biru-teal, pencahayaan lembut, serta animasi masuk & gerak ramah
/// yang aman untuk `pumpAndSettle` maupun `prefers-reduced-motion`.
class LaundryCharacterIllustration extends StatefulWidget {
  const LaundryCharacterIllustration({
    super.key,
    this.pose = LaundryCharacterPose.welcome,
    this.size = 104,
    this.animateContinuously = false,
  });

  final LaundryCharacterPose pose;
  final double size;

  /// Secara default `false` agar animasi masuk selesai rapi (friendly settle)
  /// dan tidak menghalangi `pumpAndSettle`; aktifkan hanya jika ingin gerakan idle berulang.
  final bool animateContinuously;

  @override
  State<LaundryCharacterIllustration> createState() =>
      _LaundryCharacterIllustrationState();
}

class _LaundryCharacterIllustrationState
    extends State<LaundryCharacterIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _hasPlayed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.animateContinuously ? 2400 : 850),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant LaundryCharacterIllustration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animateContinuously != widget.animateContinuously) {
      _controller.duration = Duration(
        milliseconds: widget.animateContinuously ? 2400 : 850,
      );
      _hasPlayed = false;
    }
    _syncAnimation();
  }

  void _syncAnimation() {
    final reducedMotion = prefersReducedMotion(context);
    if (reducedMotion) {
      _controller.stop();
      _controller.value = 1.0;
      _hasPlayed = true;
      return;
    }
    if (widget.animateContinuously) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else if (!_hasPlayed) {
      _hasPlayed = true;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = prefersReducedMotion(context);

    return RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final t = reducedMotion ? 1.0 : _controller.value;
            final entryScale = widget.animateContinuously || reducedMotion
                ? 1.0
                : Curves.easeOutBack.transform(t.clamp(0.0, 1.0));
            final waveAngle = reducedMotion
                ? 0.0
                : math.sin(t * math.pi * (widget.animateContinuously ? 2 : 3)) *
                      (widget.animateContinuously ? 0.14 : (1.0 - t) * 0.24);
            final verticalShift = reducedMotion
                ? 0.0
                : (widget.animateContinuously
                      ? math.sin(t * math.pi * 2) * 2.5
                      : (1.0 - Curves.easeOutCubic.transform(t)) * 6.0);

            return Transform.translate(
              offset: Offset(0, verticalShift),
              child: Transform.scale(
                scale: 0.88 + (0.12 * entryScale),
                child: CustomPaint(
                  painter: _LaundryCharacterPainter(
                    pose: widget.pose,
                    waveAngle: waveAngle,
                    progress: t,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _LaundryCharacterPainter extends CustomPainter {
  const _LaundryCharacterPainter({
    required this.pose,
    required this.waveAngle,
    required this.progress,
  });

  final LaundryCharacterPose pose;
  final double waveAngle;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Halo latar lembut bergradasi Light Blue -> Teal tipis.
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.52),
      w * 0.44,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFEAF6FC), Color(0xFFD9F7F3)],
        ).createShader(Rect.fromCircle(
          center: Offset(w * 0.5, h * 0.52),
          radius: w * 0.44,
        )),
    );

    // Bayangan lantai lembut di bawah karakter.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.915),
        width: w * 0.54,
        height: h * 0.075,
      ),
      Paint()
        ..color = AppTheme.primaryDarkColor.withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );

    // Lengan kiri (belakang / menyapa / menopang).
    _drawLeftArm(canvas, w, h);

    // Kaki & celana kerja rapi.
    final pantsPaint = Paint()..color = const Color(0xFF1E3A5F);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.37, h * 0.72, w * 0.105, h * 0.17),
        Radius.circular(w * 0.05),
      ),
      pantsPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.525, h * 0.72, w * 0.105, h * 0.17),
        Radius.circular(w * 0.05),
      ),
      pantsPaint,
    );

    // Sepatu putih-biru rapi.
    final shoePaint = Paint()..color = Colors.white;
    final solePaint = Paint()..color = AppTheme.primaryDarkColor;
    for (final dx in <double>[w * 0.355, w * 0.525]) {
      final shoeRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(dx, h * 0.855, w * 0.125, h * 0.055),
        Radius.circular(w * 0.03),
      );
      canvas.drawRRect(shoeRect, shoePaint);
      canvas.drawLine(
        Offset(dx + w * 0.015, h * 0.895),
        Offset(dx + w * 0.11, h * 0.895),
        solePaint..strokeWidth = math.max(1.5, w * 0.018),
      );
    }

    // Badan seragam biru-teal soft-3D.
    final torsoRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.32, h * 0.455, w * 0.36, h * 0.30),
      Radius.circular(w * 0.13),
    );
    canvas.drawRRect(
      torsoRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[AppTheme.primaryColor, AppTheme.primaryDarkColor],
        ).createShader(torsoRect.outerRect),
    );

    // Celemek / apron putih-teal rapi khas petugas LaundryTrack.
    final apronRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.365, h * 0.505, w * 0.27, h * 0.245),
      Radius.circular(w * 0.08),
    );
    canvas.drawRRect(
      apronRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Colors.white, Color(0xFFEAF6FC)],
        ).createShader(apronRect.outerRect),
    );
    canvas.drawRRect(
      apronRect,
      Paint()
        ..color = const Color(0xFFBAE6FD)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, w * 0.012),
    );

    // Kerah seragam & emblem teal di dada kiri.
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.42, h * 0.46)
        ..lineTo(w * 0.50, h * 0.51)
        ..lineTo(w * 0.58, h * 0.46),
      Paint()
        ..color = AppTheme.tealSurfaceColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.8, w * 0.022)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(
      Offset(w * 0.56, h * 0.56),
      w * 0.032,
      Paint()..color = AppTheme.secondaryColor,
    );
    canvas.drawCircle(
      Offset(w * 0.56, h * 0.56),
      w * 0.014,
      Paint()..color = Colors.white,
    );

    // Leher.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.5, h * 0.445),
          width: w * 0.09,
          height: h * 0.07,
        ),
        Radius.circular(w * 0.04),
      ),
      Paint()..color = const Color(0xFFF3C19C),
    );

    // Kepala soft-3D.
    final headCenter = Offset(w * 0.5, h * 0.305);
    final headRadius = w * 0.165;

    // Telinga kiri & kanan.
    for (final side in <double>[-1.0, 1.0]) {
      canvas.drawCircle(
        Offset(headCenter.dx + side * headRadius * 0.96, headCenter.dy + h * 0.015),
        w * 0.032,
        Paint()..color = const Color(0xFFF3C19C),
      );
    }

    // Wajah dengan gradasi kulit hangat lembut.
    canvas.drawCircle(
      headCenter,
      headRadius,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.25, -0.35),
          radius: 1.0,
          colors: <Color>[Color(0xFFFFE5CF), Color(0xFFF8CBA8)],
        ).createShader(Rect.fromCircle(center: headCenter, radius: headRadius)),
    );

    // Rambut rapi + topi visor biru-teal LaundryTrack.
    canvas.drawArc(
      Rect.fromCircle(
        center: Offset(headCenter.dx, headCenter.dy - h * 0.015),
        radius: headRadius * 1.02,
      ),
      math.pi * 0.98,
      math.pi * 1.04,
      true,
      Paint()..color = const Color(0xFF1E293B),
    );
    final capRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(
        headCenter.dx - headRadius * 0.98,
        headCenter.dy - headRadius * 1.08,
        headRadius * 1.96,
        headRadius * 0.72,
      ),
      topLeft: Radius.circular(headRadius * 0.95),
      topRight: Radius.circular(headRadius * 0.95),
      bottomLeft: Radius.circular(w * 0.025),
      bottomRight: Radius.circular(w * 0.025),
    );
    canvas.drawRRect(
      capRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[AppTheme.primaryColor, AppTheme.secondaryColor],
        ).createShader(capRect.outerRect),
    );
    // Visor topi.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          headCenter.dx - headRadius * 0.6,
          headCenter.dy - headRadius * 0.48,
          headRadius * 1.55,
          h * 0.032,
        ),
        Radius.circular(w * 0.03),
      ),
      Paint()..color = AppTheme.primaryDarkColor,
    );

    // Ekspresi wajah ramah & profesional.
    final eyePaint = Paint()..color = AppTheme.textPrimaryColor;
    final catchlightPaint = Paint()..color = Colors.white;
    final leftEye = Offset(headCenter.dx - w * 0.056, headCenter.dy + h * 0.012);
    final rightEye = Offset(headCenter.dx + w * 0.056, headCenter.dy + h * 0.012);
    final eyeRadius = w * 0.022;

    if (pose == LaundryCharacterPose.success) {
      // Mata bahagia melengkung ke atas.
      final happyEyePaint = Paint()
        ..color = AppTheme.textPrimaryColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.5, w * 0.018)
        ..strokeCap = StrokeCap.round;
      for (final eye in <Offset>[leftEye, rightEye]) {
        final arc = Path()
          ..moveTo(eye.dx - eyeRadius, eye.dy + eyeRadius * 0.2)
          ..quadraticBezierTo(
            eye.dx,
            eye.dy - eyeRadius * 1.1,
            eye.dx + eyeRadius,
            eye.dy + eyeRadius * 0.2,
          );
        canvas.drawPath(arc, happyEyePaint);
      }
    } else {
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
    }

    // Rona pipi hangat.
    final cheekPaint = Paint()
      ..color = const Color(0xFFFB7185).withValues(alpha: 0.25);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(headCenter.dx - w * 0.095, headCenter.dy + h * 0.045),
        width: w * 0.055,
        height: h * 0.028,
      ),
      cheekPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(headCenter.dx + w * 0.095, headCenter.dy + h * 0.045),
        width: w * 0.055,
        height: h * 0.028,
      ),
      cheekPaint,
    );

    // Senyuman ramah.
    final smileWidth = pose == LaundryCharacterPose.empty ? 0.038 : 0.052;
    final smileDip = pose == LaundryCharacterPose.empty ? 0.072 : 0.092;
    canvas.drawPath(
      Path()
        ..moveTo(headCenter.dx - w * smileWidth, headCenter.dy + h * 0.052)
        ..quadraticBezierTo(
          headCenter.dx,
          headCenter.dy + h * smileDip,
          headCenter.dx + w * smileWidth,
          headCenter.dy + h * 0.052,
        ),
      Paint()
        ..color = const Color(0xFF9A3412)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.3, w * 0.017)
        ..strokeCap = StrokeCap.round,
    );

    // Lengan kanan & properti kontekstual sesuai pose.
    _drawRightArmAndProp(canvas, w, h);

    // Aksen gelembung segar & kilau tipis.
    _drawFreshSparkles(canvas, w, h);
  }

  void _drawLeftArm(Canvas canvas, double w, double h) {
    final sleevePaint = Paint()
      ..color = AppTheme.primaryColor
      ..strokeWidth = w * 0.075
      ..strokeCap = StrokeCap.round;
    final handPaint = Paint()..color = const Color(0xFFFAD3B4);

    if (pose == LaundryCharacterPose.welcome ||
        pose == LaundryCharacterPose.info ||
        pose == LaundryCharacterPose.success) {
      // Tangan kiri melambai/terangkat ramah.
      canvas.save();
      final shoulder = Offset(w * 0.33, h * 0.50);
      canvas.translate(shoulder.dx, shoulder.dy);
      canvas.rotate(waveAngle);
      final handPos = Offset(-w * 0.14, -h * 0.11);
      canvas.drawLine(Offset.zero, handPos, sleevePaint);
      canvas.drawCircle(handPos, w * 0.044, handPaint);
      canvas.restore();
      return;
    }

    final elbow = Offset(w * 0.25, h * 0.59);
    canvas.drawLine(Offset(w * 0.33, h * 0.50), elbow, sleevePaint);
    canvas.drawCircle(elbow, w * 0.042, handPaint);
  }

  void _drawRightArmAndProp(Canvas canvas, double w, double h) {
    final sleevePaint = Paint()
      ..color = AppTheme.primaryDarkColor
      ..strokeWidth = w * 0.075
      ..strokeCap = StrokeCap.round;
    final handPaint = Paint()..color = const Color(0xFFFAD3B4);

    switch (pose) {
      case LaundryCharacterPose.carryingClothes:
      case LaundryCharacterPose.helping:
      case LaundryCharacterPose.empty:
        // Lengan kanan memegang keranjang laundry atau lipatan pakaian bersih.
        final holdPos = Offset(w * 0.72, h * 0.62);
        canvas.drawLine(Offset(w * 0.67, h * 0.50), holdPos, sleevePaint);
        _drawLaundryBasket(canvas, w, h);
        canvas.drawCircle(holdPos, w * 0.042, handPaint);
        break;
      case LaundryCharacterPose.checkingOrder:
      case LaundryCharacterPose.info:
        // Lengan kanan memegang clipboard pesanan rapi.
        final clipHold = Offset(w * 0.71, h * 0.59);
        canvas.drawLine(Offset(w * 0.67, h * 0.50), clipHold, sleevePaint);
        _drawClipboardProp(canvas, w, h);
        canvas.drawCircle(clipHold, w * 0.04, handPaint);
        break;
      case LaundryCharacterPose.success:
        // Lengan kanan terangkat dengan badge centang sukses.
        final upHand = Offset(w * 0.76, h * 0.42);
        canvas.drawLine(Offset(w * 0.67, h * 0.50), upHand, sleevePaint);
        canvas.drawCircle(upHand, w * 0.042, handPaint);
        _drawSuccessBadgeProp(canvas, w, h);
        break;
      case LaundryCharacterPose.welcome:
        // Membawa keranjang pakaian segar kecil di sisi kanan.
        final holdPos = Offset(w * 0.70, h * 0.61);
        canvas.drawLine(Offset(w * 0.67, h * 0.50), holdPos, sleevePaint);
        _drawLaundryBasket(canvas, w, h);
        canvas.drawCircle(holdPos, w * 0.042, handPaint);
        break;
    }
  }

  void _drawLaundryBasket(Canvas canvas, double w, double h) {
    // Lipatan pakaian bersih berwarna biru muda & putih di atas keranjang.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.57, h * 0.535, w * 0.21, h * 0.055),
        Radius.circular(w * 0.025),
      ),
      Paint()..color = const Color(0xFFBAE6FD),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.59, h * 0.495, w * 0.17, h * 0.05),
        Radius.circular(w * 0.025),
      ),
      Paint()..color = Colors.white,
    );

    // Keranjang teal soft-3D.
    final basketPath = Path()
      ..moveTo(w * 0.54, h * 0.575)
      ..lineTo(w * 0.81, h * 0.575)
      ..lineTo(w * 0.77, h * 0.725)
      ..lineTo(w * 0.58, h * 0.725)
      ..close();
    canvas.drawPath(
      basketPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[AppTheme.secondaryColor, Color(0xFF0F766E)],
        ).createShader(Rect.fromLTWH(w * 0.54, h * 0.575, w * 0.27, h * 0.15)),
    );
    // Bibir atas keranjang.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.525, h * 0.562, w * 0.30, h * 0.03),
        Radius.circular(w * 0.015),
      ),
      Paint()..color = const Color(0xFF2DD4BF),
    );
  }

  void _drawClipboardProp(Canvas canvas, double w, double h) {
    final boardRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.59, h * 0.47, w * 0.22, h * 0.24),
      Radius.circular(w * 0.035),
    );
    canvas.drawRRect(
      boardRect,
      Paint()..color = AppTheme.secondaryColor,
    );
    final paperRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.615, h * 0.505, w * 0.17, h * 0.18),
      Radius.circular(w * 0.02),
    );
    canvas.drawRRect(paperRect, Paint()..color = Colors.white);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.66, h * 0.458, w * 0.08, h * 0.032),
        Radius.circular(w * 0.015),
      ),
      Paint()..color = AppTheme.primaryDarkColor,
    );

    // Garis checklist & centang biru.
    final linePaint = Paint()
      ..color = AppTheme.primaryColor
      ..strokeWidth = math.max(1.2, w * 0.015)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.64, h * 0.555),
      Offset(w * 0.75, h * 0.555),
      linePaint,
    );
    canvas.drawLine(
      Offset(w * 0.64, h * 0.605),
      Offset(w * 0.73, h * 0.605),
      linePaint..color = const Color(0xFF94A3B8),
    );
    canvas.drawLine(
      Offset(w * 0.64, h * 0.648),
      Offset(w * 0.76, h * 0.648),
      linePaint,
    );
  }

  void _drawSuccessBadgeProp(Canvas canvas, double w, double h) {
    final badgeCenter = Offset(w * 0.78, h * 0.30);
    canvas.drawCircle(
      badgeCenter,
      w * 0.085,
      Paint()..color = AppTheme.secondaryColor,
    );
    final checkPath = Path()
      ..moveTo(badgeCenter.dx - w * 0.036, badgeCenter.dy)
      ..lineTo(badgeCenter.dx - w * 0.008, badgeCenter.dy + h * 0.032)
      ..lineTo(badgeCenter.dx + w * 0.042, badgeCenter.dy - h * 0.032);
    canvas.drawPath(
      checkPath,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.8, w * 0.022)
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  void _drawFreshSparkles(Canvas canvas, double w, double h) {
    final bubblePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = AppTheme.primaryColor.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final bubbles = <(Offset, double)>[
      (Offset(w * 0.19, h * 0.24), w * 0.028),
      (Offset(w * 0.82, h * 0.22), w * 0.022),
      (Offset(w * 0.23, h * 0.74), w * 0.020),
    ];

    for (final (center, radius) in bubbles) {
      canvas.drawCircle(center, radius, bubblePaint);
      canvas.drawCircle(center, radius, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _LaundryCharacterPainter oldDelegate) {
    return oldDelegate.pose != pose ||
        oldDelegate.waveAngle != waveAngle ||
        oldDelegate.progress != progress;
  }
}
