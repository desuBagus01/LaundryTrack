import 'package:flutter/material.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:provider/provider.dart';

/// Banner informasi gangguan jaringan perangkat beserta panduan troubleshooting.
///
/// Banner tampil otomatis ketika [ConnectivityProvider] mendeteksi perangkat
/// tidak memiliki konektivitas jaringan atau gagal membaca status jaringan,
/// lalu menghilang kembali saat konektivitas perangkat pulih.
class NetworkErrorBanner extends StatelessWidget {
  const NetworkErrorBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<ConnectivityProvider>(
      builder: (context, connectivity, _) {
        final showOffline =
            connectivity.hasChecked && !connectivity.hasNetworkConnection;
        final showError = connectivity.hasError;

        if (!showOffline && !showError) {
          return const SizedBox.shrink();
        }

        final isErrorOnly = showError && !showOffline;
        final backgroundColor = isErrorOnly
            ? AppTheme.warningSurfaceColor
            : AppTheme.errorSurfaceColor;
        final accentColor = isErrorOnly
            ? AppTheme.warningColor
            : AppTheme.errorColor;
        final headline = isErrorOnly
            ? (connectivity.errorMessage ??
                  'Status jaringan perangkat tidak dapat dibaca.')
            : 'Perangkat tidak terhubung ke jaringan. Periksa Wi-Fi atau data seluler Anda.';

        return Material(
          color: backgroundColor,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: accentColor.withValues(alpha: 0.25)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      isErrorOnly
                          ? Icons.warning_amber_rounded
                          : Icons.wifi_off_rounded,
                      color: accentColor,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        headline,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppTheme.textPrimaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: connectivity.isChecking
                          ? null
                          : () => connectivity.refreshStatus(),
                      style: TextButton.styleFrom(
                        foregroundColor: accentColor,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        connectivity.isChecking ? 'Memeriksa...' : 'Periksa Ulang',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 30),
                  child: Text(
                    'Panduan: 1) Aktifkan Wi-Fi atau data seluler. '
                    '2) Pastikan mode pesawat tidak aktif. '
                    '3) Coba ulangi tindakan setelah jaringan tersedia.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppTheme.textSecondaryColor,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
