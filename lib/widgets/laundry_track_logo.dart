import 'package:flutter/material.dart';

/// Widget reusable untuk menampilkan logo resmi aplikasi LaundryTrack
/// tanpa distorsi maupun pemotongan (`BoxFit.contain`).
class LaundryTrackLogo extends StatelessWidget {
  const LaundryTrackLogo({
    super.key,
    this.size = 96,
    this.semanticLabel = 'Logo LaundryTrack',
  });

  /// Path relatif aset logo di `pubspec.yaml`.
  static const String assetPath = 'assets/logo/logo aplikasi.png';

  /// Ukuran sisi kotak penampung logo dalam logical pixel.
  final double size;

  /// Label aksesibilitas untuk pembaca layar.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        assetPath,
        width: size,
        height: size,
        fit: BoxFit.contain,
        semanticLabel: semanticLabel,
      ),
    );
  }
}
