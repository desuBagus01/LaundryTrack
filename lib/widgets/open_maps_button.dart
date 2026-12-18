import 'package:flutter/material.dart';
import 'package:laundry_track/models/location_point.dart';
import 'package:laundry_track/providers/location_provider.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:provider/provider.dart';

/// Tombol reusable untuk membuka lokasi pesanan melalui aplikasi Maps
/// eksternal sesuai US07-AC3 dan PRD 3.2 (tanpa peta interaktif in-app).
///
/// Memprioritaskan titik koordinat (`latitude`, `longitude`) apabila tersedia,
/// atau pencarian alamat teks apabila koordinat tidak tersedia.
class OpenMapsButton extends StatelessWidget {
  const OpenMapsButton({
    super.key,
    required this.location,
    this.provider,
    this.label = 'Buka di Maps',
    this.expanded = false,
  });

  final LocationPoint location;

  /// Opsional; jika `null`, widget membaca `LocationProvider` dari `BuildContext`.
  final LocationProvider? provider;

  final String label;
  final bool expanded;

  Future<void> _handlePressed(
    BuildContext context,
    LocationProvider activeProvider,
  ) async {
    final launched = await activeProvider.openLocationInExternalMaps(location);
    if (!context.mounted || launched) return;

    final message =
        activeProvider.errorMessage ??
        'Tidak dapat membuka aplikasi Maps eksternal.';
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppTheme.errorColor,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final activeProvider = provider ?? context.watch<LocationProvider>();
    if (provider != null) {
      return AnimatedBuilder(
        animation: activeProvider,
        builder: (context, _) => _buildButtonContent(context, activeProvider),
      );
    }
    return _buildButtonContent(context, activeProvider);
  }

  Widget _buildButtonContent(
    BuildContext context,
    LocationProvider activeProvider,
  ) {
    final hasCoordinates = location.hasValidCoordinates;
    final hasAddress = location.hasAddress;
    final canOpen = hasCoordinates || hasAddress;
    final isBusy = activeProvider.isOpeningMaps;

    final String helperMessage;
    if (hasCoordinates) {
      helperMessage =
          'Membuka koordinat ${location.formattedCoordinates} di aplikasi Maps.';
    } else if (hasAddress) {
      helperMessage = 'Membuka pencarian alamat di aplikasi Maps.';
    } else {
      helperMessage = 'Koordinat dan alamat lokasi belum tersedia.';
    }

    final button = OutlinedButton.icon(
      onPressed: (!canOpen || isBusy)
          ? null
          : () => _handlePressed(context, activeProvider),
      icon: isBusy
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.map_outlined),
      label: Text(isBusy ? 'Membuka Maps...' : label),
    );

    return Column(
      crossAxisAlignment:
          expanded ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (expanded) SizedBox(width: double.infinity, child: button) else button,
        const SizedBox(height: 6),
        Text(
          helperMessage,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: canOpen
                ? AppTheme.textSecondaryColor
                : AppTheme.warningColor,
          ),
        ),
      ],
    );
  }
}

