import 'package:flutter/material.dart';
import 'package:laundry_track/providers/handover_proof_provider.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:laundry_track/repositories/storage_repository.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:provider/provider.dart';

/// Widget reusable read-only untuk menampilkan foto bukti penyerahan laundry
/// milik Customer menggunakan Signed URL dari bucket privat `handover-proofs`
/// (`US08-AC2`, `PRD 6.5`).
///
/// Hanya berkomunikasi dengan [HandoverProofProvider] tanpa memanggil SDK
/// Supabase secara langsung.
class HandoverProofViewer extends StatefulWidget {
  const HandoverProofViewer({
    super.key,
    required this.orderId,
    this.hasProofHint,
    this.uploadedAtHint,
    this.provider,
  });

  final String orderId;

  /// Petunjuk opsional dari detail pesanan (T05) apakah record
  /// `handover_proofs` sudah tersedia. Jika `null`, viewer selalu memuat
  /// langsung melalui [HandoverProofProvider].
  final bool? hasProofHint;
  final DateTime? uploadedAtHint;
  final HandoverProofProvider? provider;

  @override
  State<HandoverProofViewer> createState() => _HandoverProofViewerState();
}

class _HandoverProofViewerState extends State<HandoverProofViewer> {
  HandoverProofProvider? _provider;
  bool _ownsProvider = false;
  bool _hasRequestedInitialLoad = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final resolved = _resolveProvider();
    if (!identical(_provider, resolved.provider)) {
      if (_ownsProvider) {
        _provider?.dispose();
      }
      _provider = resolved.provider;
      _ownsProvider = resolved.owns;
      _hasRequestedInitialLoad = false;
    }

    if (!_hasRequestedInitialLoad) {
      _hasRequestedInitialLoad = true;
      _scheduleLoadIfNeeded();
    }
  }

  @override
  void didUpdateWidget(covariant HandoverProofViewer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.provider != widget.provider) {
      final resolved = _resolveProvider();
      if (!identical(_provider, resolved.provider)) {
        if (_ownsProvider) {
          _provider?.dispose();
        }
        _provider = resolved.provider;
        _ownsProvider = resolved.owns;
        _hasRequestedInitialLoad = false;
      }
    }

    if (oldWidget.orderId != widget.orderId ||
        (oldWidget.hasProofHint != true && widget.hasProofHint == true)) {
      _scheduleLoadIfNeeded();
    }
  }

  ({HandoverProofProvider provider, bool owns}) _resolveProvider() {
    if (widget.provider != null) {
      return (provider: widget.provider!, owns: false);
    }
    try {
      return (provider: context.read<HandoverProofProvider>(), owns: false);
    } on ProviderNotFoundException {
      if (_provider != null && _ownsProvider) {
        return (provider: _provider!, owns: true);
      }
      return (
        provider: HandoverProofProvider(
          storageRepository: SupabaseStorageRepository(),
        ),
        owns: true,
      );
    }
  }

  bool _shouldLoadProof() {
    if (widget.provider != null) return true;
    return widget.hasProofHint != false;
  }

  void _scheduleLoadIfNeeded() {
    if (!_shouldLoadProof()) return;
    final provider = _provider;
    if (provider == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      provider.loadHandoverProof(widget.orderId);
    });
  }

  @override
  void dispose() {
    if (_ownsProvider) {
      _provider?.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider!;
    return AnimatedBuilder(
      animation: provider,
      builder: (context, _) => _buildCard(context, provider),
    );
  }

  Widget _buildCard(BuildContext context, HandoverProofProvider provider) {
    final textTheme = Theme.of(context).textTheme;
    final isForCurrentOrder = provider.activeOrderId == widget.orderId;
    final proof = isForCurrentOrder ? provider.proof : null;
    final isLoading =
        isForCurrentOrder &&
        (provider.isLoading || provider.isLoadingSignedUrl);
    final errorMessage = isForCurrentOrder ? provider.errorMessage : null;
    final signedUrl = isForCurrentOrder ? provider.signedUrl : null;
    final isPermissionDenied =
        isForCurrentOrder && provider.isPermissionDenied;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.photo_camera_back_outlined,
                  color: AppTheme.primaryDarkColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Bukti Penyerahan', style: textTheme.titleLarge),
                ),
                if (proof != null)
                  IconButton(
                    tooltip: 'Muat Ulang Foto Bukti',
                    onPressed: isLoading
                        ? null
                        : () => provider.loadSignedUrl(
                            widget.orderId,
                            forceRefresh: true,
                          ),
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (isLoading && signedUrl == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Row(
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    ),
                    SizedBox(width: 12),
                    Text('Memuat foto bukti penyerahan...'),
                  ],
                ),
              )
            else if (isPermissionDenied)
              _ViewerNoticeBox(
                icon: Icons.lock_outline_rounded,
                message:
                    errorMessage ??
                    'Anda tidak memiliki izin untuk melihat bukti penyerahan ini.',
                isError: true,
              )
            else if (proof == null && errorMessage != null)
              _ViewerNoticeBox(
                icon: Icons.error_outline_rounded,
                message: errorMessage,
                isError: true,
                actionLabel: 'Coba Lagi',
                onAction: () => provider.loadHandoverProof(widget.orderId),
              )
            else if (proof == null)
              const _ViewerNoticeBox(
                icon: Icons.image_not_supported_outlined,
                message:
                    'Bukti penyerahan belum tersedia. Foto akan ditampilkan setelah Petugas mengunggah bukti serah terima.',
                isError: false,
              )
            else ...[
              Text(
                'Diunggah pada: ${formatOrderDateTime(proof.uploadedAt ?? widget.uploadedAtHint)}',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: 10),
              if (signedUrl != null && errorMessage == null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    height: 220,
                    color: AppTheme.scaffoldBackgroundColor,
                    child: Image.network(
                      signedUrl,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        return const Center(child: CircularProgressIndicator());
                      },
                      errorBuilder: (_, _, _) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!mounted) return;
                          provider.handleImageLoadError(widget.orderId);
                        });
                        return const Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: AppTheme.errorColor,
                            size: 36,
                          ),
                        );
                      },
                    ),
                  ),
                )
              else
                _ViewerNoticeBox(
                  icon: Icons.broken_image_outlined,
                  message:
                      errorMessage ??
                      'Foto tidak dapat dimuat. Silakan coba muat ulang.',
                  isError: true,
                  actionLabel: 'Muat Ulang Foto',
                  onAction: () => provider.loadSignedUrl(
                    widget.orderId,
                    forceRefresh: true,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ViewerNoticeBox extends StatelessWidget {
  const _ViewerNoticeBox({
    required this.icon,
    required this.message,
    required this.isError,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final bool isError;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final bgColor = isError
        ? AppTheme.errorSurfaceColor
        : AppTheme.scaffoldBackgroundColor;
    final borderColor = isError
        ? AppTheme.errorColor.withValues(alpha: 0.3)
        : AppTheme.borderColor;
    final iconColor = isError
        ? AppTheme.errorColor
        : AppTheme.textSecondaryColor;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: iconColor, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: isError
                        ? AppTheme.textPrimaryColor
                        : AppTheme.textSecondaryColor,
                  ),
                ),
              ),
            ],
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 24),
              child: OutlinedButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(actionLabel!),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

