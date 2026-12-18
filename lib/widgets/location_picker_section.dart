import 'package:flutter/material.dart';
import 'package:laundry_track/models/location_point.dart';
import 'package:laundry_track/providers/location_provider.dart';
import 'package:laundry_track/repositories/location_repository.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:provider/provider.dart';

/// Widget reusable untuk pengambilan koordinat GPS perangkat dan pengisian
/// alamat manual sebagai fallback pada alur pemesanan Customer.
///
/// Hanya berkomunikasi dengan [LocationProvider] (tidak memanggil SDK
/// `geolocator` secara langsung).
class LocationPickerSection extends StatefulWidget {
  const LocationPickerSection({
    super.key,
    this.isAddressRequired = false,
    this.provider,
    this.addressController,
    this.onLocationChanged,
    this.title = 'Informasi Lokasi & Alamat',
    this.helperText,
    this.enabled = true,
  });

  /// Bernilai `true` apabila alamat wajib diisi (misalnya metode
  /// `diantar_petugas`), dan `false` jika opsional (misalnya `ambil_sendiri`).
  final bool isAddressRequired;

  /// Opsional; jika `null`, widget membaca `LocationProvider` dari `BuildContext`.
  final LocationProvider? provider;

  /// Opsional; jika `null`, widget mengelola controller teks internal.
  final TextEditingController? addressController;

  /// Callback yang dipanggil saat koordinat GPS atau alamat manual berubah.
  final ValueChanged<LocationPoint>? onLocationChanged;

  final String title;
  final String? helperText;
  final bool enabled;

  @override
  State<LocationPickerSection> createState() => _LocationPickerSectionState();
}

class _LocationPickerSectionState extends State<LocationPickerSection> {
  final GlobalKey<FormFieldState<String>> _addressFieldKey =
      GlobalKey<FormFieldState<String>>();
  late TextEditingController _controller;
  late bool _ownsController;
  LocationProvider? _observedProvider;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.addressController == null;
    _controller = widget.addressController ?? TextEditingController();
    _attachProviderListener(widget.provider);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final activeProvider = _resolveProvider(listen: false);
    _attachProviderListener(activeProvider);
    _syncControllerWithProvider(activeProvider);
  }

  @override
  void didUpdateWidget(covariant LocationPickerSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.addressController != widget.addressController) {
      final previousText = _controller.text;
      if (_ownsController) {
        _controller.dispose();
      }
      _ownsController = widget.addressController == null;
      _controller =
          widget.addressController ?? TextEditingController(text: previousText);
    }

    final activeProvider = _resolveProvider(listen: false);
    _attachProviderListener(activeProvider);
    _syncControllerWithProvider(activeProvider);

    if (oldWidget.isAddressRequired && !widget.isAddressRequired) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _addressFieldKey.currentState?.validate();
        }
      });
    }
  }

  @override
  void dispose() {
    _observedProvider?.removeListener(_handleProviderChanged);
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  void _attachProviderListener(LocationProvider? provider) {
    if (identical(_observedProvider, provider)) return;
    _observedProvider?.removeListener(_handleProviderChanged);
    _observedProvider = provider;
    _observedProvider?.addListener(_handleProviderChanged);
  }

  void _handleProviderChanged() {
    final provider = _observedProvider;
    if (!mounted || provider == null) return;
    _syncControllerWithProvider(provider);
  }

  LocationProvider _resolveProvider({required bool listen}) {
    if (widget.provider != null) {
      return widget.provider!;
    }
    return listen
        ? context.watch<LocationProvider>()
        : context.read<LocationProvider>();
  }

  Future<void> _handleFetchGps(LocationProvider provider) async {
    final success = await provider.fetchCurrentLocation();
    if (!mounted) return;
    if (success) {
      widget.onLocationChanged?.call(provider.location);
    }
  }

  void _syncControllerWithProvider(LocationProvider provider) {
    if (_controller.text != provider.rawAddress) {
      _controller.value = TextEditingValue(
        text: provider.rawAddress,
        selection: TextSelection.collapsed(offset: provider.rawAddress.length),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = _resolveProvider(listen: true);
    if (widget.provider != null) {
      return AnimatedBuilder(
        animation: provider,
        builder: (context, _) => _buildContent(context, provider),
      );
    }
    return _buildContent(context, provider);
  }

  Widget _buildContent(BuildContext context, LocationProvider provider) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  color: AppTheme.primaryColor,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(widget.title, style: textTheme.titleMedium),
                ),
                _LocationStatusChip(provider: provider),
              ],
            ),
            if (widget.helperText != null &&
                widget.helperText!.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(widget.helperText!, style: textTheme.bodyMedium),
            ],
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: (!widget.enabled || provider.isLoading)
                  ? null
                  : () => _handleFetchGps(provider),
              icon: provider.isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location_rounded),
              label: Text(
                provider.isLoading
                    ? 'Mengambil Lokasi GPS...'
                    : 'Gunakan Lokasi Saat Ini',
              ),
            ),
            if (provider.hasCoordinates) ...[
              const SizedBox(height: 12),
              _GpsSuccessBanner(
                latitude: provider.latitude!,
                longitude: provider.longitude!,
                onClearCoordinates: widget.enabled
                    ? () {
                        provider.clearCoordinates();
                        widget.onLocationChanged?.call(provider.location);
                      }
                    : null,
              ),
            ],
            if (provider.errorMessage != null) ...[
              const SizedBox(height: 12),
              _LocationNoticeBanner(
                message: provider.errorMessage!,
                isWarning: true,
                actionLabel: _settingsActionLabel(provider),
                onAction: widget.enabled
                    ? _settingsActionCallback(provider)
                    : null,
              ),
            ] else if (provider.infoMessage != null &&
                !provider.hasCoordinates) ...[
              const SizedBox(height: 12),
              _LocationNoticeBanner(
                message: provider.infoMessage!,
                isWarning: false,
              ),
            ],
            const SizedBox(height: 14),
            TextFormField(
              key: _addressFieldKey,
              controller: _controller,
              enabled: widget.enabled,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              minLines: 2,
              maxLines: 3,
              textInputAction: TextInputAction.newline,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: widget.isAddressRequired
                    ? 'Alamat Lengkap *'
                    : 'Alamat Manual (Opsional)',
                hintText:
                    'Contoh: Jl. Melati No. 12, Denpasar (patokan dekat minimarket)',
                alignLabelWithHint: true,
                prefixIcon: const Padding(
                  padding: EdgeInsets.only(bottom: 24),
                  child: Icon(Icons.home_outlined),
                ),
                helperText: widget.isAddressRequired
                    ? 'Wajib diisi untuk pengantaran oleh petugas.'
                    : 'Opsional. Tetap dapat diisi manual jika GPS tidak digunakan.',
              ),
              validator: (_) =>
                  provider.validateAddress(isRequired: widget.isAddressRequired),
              onChanged: (value) {
                provider.updateManualAddress(value);
                widget.onLocationChanged?.call(provider.location);
              },
            ),
          ],
        ),
      ),
    );
  }

  String? _settingsActionLabel(LocationProvider provider) {
    if (!provider.isGpsAvailable) {
      return 'Buka Pengaturan GPS';
    }
    if (provider.permissionStatus == LocationPermissionStatus.deniedForever) {
      return 'Buka Pengaturan Izin';
    }
    return null;
  }

  VoidCallback? _settingsActionCallback(LocationProvider provider) {
    if (!provider.isGpsAvailable) {
      return () => provider.openLocationSettings();
    }
    if (provider.permissionStatus == LocationPermissionStatus.deniedForever) {
      return () => provider.openAppSettings();
    }
    return null;
  }
}

class _LocationStatusChip extends StatelessWidget {
  const _LocationStatusChip({required this.provider});

  final LocationProvider provider;

  @override
  Widget build(BuildContext context) {
    final String label;
    final Color bgColor;
    final Color fgColor;

    if (provider.hasCoordinates) {
      label = 'GPS Tersimpan';
      bgColor = const Color(0xFFDCFCE7);
      fgColor = AppTheme.successColor;
    } else if (provider.useManualAddress || provider.hasAddress) {
      label = 'Alamat Manual';
      bgColor = AppTheme.surfaceTintSubtle;
      fgColor = AppTheme.primaryDarkColor;
    } else {
      label = 'Belum Diisi';
      bgColor = AppTheme.scaffoldBackgroundColor;
      fgColor = AppTheme.textSecondaryColor;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fgColor,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _GpsSuccessBanner extends StatelessWidget {
  const _GpsSuccessBanner({
    required this.latitude,
    required this.longitude,
    this.onClearCoordinates,
  });

  final double latitude;
  final double longitude;
  final VoidCallback? onClearCoordinates;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.successColor.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.check_circle_outline_rounded,
            color: AppTheme.successColor,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Titik lokasi GPS berhasil diperoleh',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppTheme.textPrimaryColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Lat: ${latitude.toStringAsFixed(6)} | Lng: ${longitude.toStringAsFixed(6)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.textSecondaryColor,
                  ),
                ),
              ],
            ),
          ),
          if (onClearCoordinates != null)
            IconButton(
              tooltip: 'Hapus koordinat GPS dan gunakan alamat manual',
              onPressed: onClearCoordinates,
              icon: const Icon(Icons.close_rounded, size: 18),
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
    );
  }
}

class _LocationNoticeBanner extends StatelessWidget {
  const _LocationNoticeBanner({
    required this.message,
    required this.isWarning,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final bool isWarning;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final bgColor = isWarning
        ? AppTheme.warningSurfaceColor
        : AppTheme.surfaceTintSubtle;
    final accentColor = isWarning
        ? AppTheme.warningColor
        : AppTheme.primaryDarkColor;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accentColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isWarning
                    ? Icons.info_outline_rounded
                    : Icons.place_outlined,
                color: accentColor,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppTheme.textPrimaryColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 22),
              child: TextButton(
                onPressed: onAction,
                style: TextButton.styleFrom(
                  foregroundColor: accentColor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(actionLabel!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
