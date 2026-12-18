import 'package:flutter/material.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/providers/handover_proof_provider.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:laundry_track/repositories/storage_repository.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:provider/provider.dart';

/// Widget reusable untuk Petugas Laundry mengambil/memilih foto bukti
/// penyerahan, melihat preview, mengunggah ke bucket privat `handover-proofs`,
/// serta mencoba lagi saat gagal (`PRD 6.5`, `PRD 7.5`, `PRD 7.6`, `US08-AC1`).
///
/// Hanya berkomunikasi dengan [HandoverProofProvider] tanpa memanggil SDK
/// Supabase atau `image_picker` secara langsung.
class HandoverProofUploadSection extends StatefulWidget {
  const HandoverProofUploadSection({
    super.key,
    required this.orderId,
    required this.orderStatus,
    this.hasProofHint = false,
    this.uploadedAtHint,
    this.provider,
    this.onProofUploaded,
  });

  final String orderId;
  final OrderStatus orderStatus;
  final bool hasProofHint;
  final DateTime? uploadedAtHint;
  final HandoverProofProvider? provider;

  /// Callback saat bukti berhasil diunggah & tercatat di `handover_proofs`,
  /// agar detail pesanan Petugas (`PetugasOrderProvider`) disinkronkan.
  final Future<void> Function()? onProofUploaded;

  /// Status pesanan yang mengizinkan Petugas mengunggah foto bukti penyerahan
  /// sesuai alur penyerahan PRD 6.3 dan state machine database.
  static bool isUploadStageStatus(OrderStatus status) {
    return status == OrderStatus.siapDiambilAtauDiantar ||
        status == OrderStatus.dalamPengantaran ||
        status == OrderStatus.diserahkan;
  }

  @override
  State<HandoverProofUploadSection> createState() =>
      _HandoverProofUploadSectionState();
}

class _HandoverProofUploadSectionState
    extends State<HandoverProofUploadSection> {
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
      _scheduleInitialLoadIfNeeded();
    }
  }

  @override
  void didUpdateWidget(covariant HandoverProofUploadSection oldWidget) {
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
        (oldWidget.orderStatus != widget.orderStatus &&
            _shouldLoadMetadata()) ||
        (!oldWidget.hasProofHint && widget.hasProofHint)) {
      _scheduleInitialLoadIfNeeded();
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

  bool _shouldLoadMetadata() {
    return widget.hasProofHint ||
        HandoverProofUploadSection.isUploadStageStatus(widget.orderStatus) ||
        widget.orderStatus == OrderStatus.selesai;
  }

  void _scheduleInitialLoadIfNeeded() {
    if (!_shouldLoadMetadata()) return;
    final provider = _provider;
    if (provider == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await provider.loadHandoverProof(widget.orderId);
      if (!mounted) return;
      if (HandoverProofUploadSection.isUploadStageStatus(widget.orderStatus)) {
        await provider.recoverLostImageIfAny();
      }
    });
  }

  @override
  void dispose() {
    if (_ownsProvider) {
      _provider?.dispose();
    }
    super.dispose();
  }

  Future<void> _handleUpload(HandoverProofProvider provider) async {
    final ok = await provider.uploadHandoverProof(widget.orderId);
    if (!mounted) return;
    if (ok) {
      await widget.onProofUploaded?.call();
      if (!mounted) return;
      _showSnackBar(
        provider.successMessage ?? 'Foto berhasil diunggah dan tersimpan.',
        isError: false,
      );
    } else if (provider.errorMessage != null) {
      _showSnackBar(provider.errorMessage!, isError: true);
    }
  }

  Future<void> _handleRetry(HandoverProofProvider provider) async {
    final ok = await provider.retryUpload(widget.orderId);
    if (!mounted) return;
    if (ok) {
      await widget.onProofUploaded?.call();
      if (!mounted) return;
      _showSnackBar(
        provider.successMessage ?? 'Foto berhasil diunggah dan tersimpan.',
        isError: false,
      );
    } else if (provider.errorMessage != null) {
      _showSnackBar(provider.errorMessage!, isError: true);
    }
  }

  void _showSnackBar(String message, {required bool isError}) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.errorColor : AppTheme.successColor,
      ),
    );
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
    final storedProof = isForCurrentOrder ? provider.proof : null;
    final hasStoredProof = storedProof != null;
    final isUploadStage = HandoverProofUploadSection.isUploadStageStatus(
      widget.orderStatus,
    );
    final isBusy =
        isForCurrentOrder && (provider.isUploading || provider.isPicking);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                if (hasStoredProof)
                  const _ProofStatusPill(
                    label: 'Tersimpan',
                    isSuccess: true,
                  )
                else if (isUploadStage)
                  const _ProofStatusPill(
                    label: 'Belum Ada',
                    isSuccess: false,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (widget.orderStatus == OrderStatus.ditolak) ...[
              Text(
                'Pesanan berstatus Ditolak tidak memerlukan bukti penyerahan laundry.',
                style: textTheme.bodyMedium,
              ),
            ] else if (!isUploadStage &&
                widget.orderStatus != OrderStatus.selesai &&
                !hasStoredProof &&
                !widget.hasProofHint) ...[
              Text(
                'Unggah foto bukti penyerahan akan aktif ketika pesanan berada pada tahap siap diambil/diantar atau diserahkan. Bukti wajib tersimpan sebelum status diubah menjadi Selesai.',
                style: textTheme.bodyMedium,
              ),
            ] else if (isForCurrentOrder &&
                provider.isLoading &&
                !hasStoredProof) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.2),
                    ),
                    SizedBox(width: 12),
                    Text('Memeriksa bukti penyerahan...'),
                  ],
                ),
              ),
            ] else if (hasStoredProof) ...[
              _StoredProofView(
                uploadedAt: storedProof.uploadedAt ?? widget.uploadedAtHint,
                signedUrl: provider.signedUrl,
                isLoadingSignedUrl: provider.isLoadingSignedUrl,
                errorMessage: provider.errorMessage,
                onRefreshUrl: () =>
                    provider.loadSignedUrl(widget.orderId, forceRefresh: true),
                onImageError: () =>
                    provider.handleImageLoadError(widget.orderId),
              ),
            ] else if (widget.hasProofHint && !isUploadStage) ...[
              Text(
                'Bukti penyerahan telah tercatat (${formatOrderDateTime(widget.uploadedAtHint)}).',
                style: textTheme.bodyMedium,
              ),
            ] else if (widget.orderStatus == OrderStatus.selesai) ...[
              Text(
                'Bukti penyerahan belum tersedia.',
                style: textTheme.bodyMedium,
              ),
            ] else ...[
              if (provider.isCameraPermissionDenied) ...[
                _FeedbackBanner(
                  message: provider.errorMessage ??
                      'Izin kamera diperlukan untuk mengambil foto bukti penyerahan.',
                  isError: true,
                  helperText: provider.isCameraPermissionDeniedForever
                      ? 'Buka Pengaturan perangkat > Aplikasi > LaundryTrack > Izin > Kamera untuk mengaktifkan izin, atau gunakan tombol Pilih dari Galeri.'
                      : 'Anda tetap dapat memilih foto dari galeri perangkat.',
                ),
                const SizedBox(height: 12),
              ] else if (provider.errorMessage != null) ...[
                _FeedbackBanner(
                  message: provider.errorMessage!,
                  isError: true,
                ),
                const SizedBox(height: 12),
              ] else if (provider.successMessage != null) ...[
                _FeedbackBanner(
                  message: provider.successMessage!,
                  isError: false,
                ),
                const SizedBox(height: 12),
              ],
              if (provider.selectedImage != null) ...[
                _SelectedPreviewCard(
                  image: provider.selectedImage!,
                  isUploading: provider.isUploading,
                  canRetry: provider.canRetry,
                  onUpload: () => _handleUpload(provider),
                  onRetry: () => _handleRetry(provider),
                  onClearSelection: isBusy ? null : provider.clearSelectedImage,
                  onRepickCamera: isBusy ? null : provider.pickImageFromCamera,
                  onRepickGallery:
                      isBusy ? null : provider.pickImageFromGallery,
                ),
              ] else ...[
                Text(
                  'Bukti penyerahan belum tersedia. Ambil foto saat penyerahan laundry sebelum menyelesaikan pesanan.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: isBusy ? null : provider.pickImageFromCamera,
                        icon: provider.isPicking
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.camera_alt_outlined),
                        label: const Text('Ambil Foto'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            isBusy ? null : provider.pickImageFromGallery,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: const Text('Pilih dari Galeri'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _ProofStatusPill extends StatelessWidget {
  const _ProofStatusPill({
    required this.label,
    required this.isSuccess,
  });

  final String label;
  final bool isSuccess;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isSuccess
            ? const Color(0xFFDCFCE7)
            : AppTheme.warningSurfaceColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: isSuccess ? AppTheme.successColor : AppTheme.warningColor,
        ),
      ),
    );
  }
}

class _FeedbackBanner extends StatelessWidget {
  const _FeedbackBanner({
    required this.message,
    required this.isError,
    this.helperText,
  });

  final String message;
  final bool isError;
  final String? helperText;

  @override
  Widget build(BuildContext context) {
    final bgColor = isError
        ? AppTheme.errorSurfaceColor
        : const Color(0xFFF0FDF4);
    final fgColor = isError ? AppTheme.errorColor : AppTheme.successColor;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fgColor.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                color: fgColor,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppTheme.textPrimaryColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (helperText != null && helperText!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 30),
              child: Text(
                helperText!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppTheme.textSecondaryColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SelectedPreviewCard extends StatelessWidget {
  const _SelectedPreviewCard({
    required this.image,
    required this.isUploading,
    required this.canRetry,
    required this.onUpload,
    required this.onRetry,
    this.onClearSelection,
    this.onRepickCamera,
    this.onRepickGallery,
  });

  final PickedImageFile image;
  final bool isUploading;
  final bool canRetry;
  final VoidCallback onUpload;
  final VoidCallback onRetry;
  final VoidCallback? onClearSelection;
  final VoidCallback? onRepickCamera;
  final VoidCallback? onRepickGallery;

  @override
  Widget build(BuildContext context) {
    final sizeKb = (image.sizeBytes / 1024).toStringAsFixed(1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: 200,
            color: AppTheme.scaffoldBackgroundColor,
            child: Image.memory(
              image.bytes,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => const Center(
                child: Icon(
                  Icons.broken_image_outlined,
                  size: 40,
                  color: AppTheme.textSecondaryColor,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Preview foto (${image.fileName} • $sizeKb KB) — belum diunggah ke server.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: AppTheme.textSecondaryColor,
          ),
        ),
        const SizedBox(height: 12),
        if (canRetry)
          FilledButton.icon(
            onPressed: isUploading ? null : onRetry,
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.warningColor,
            ),
            icon: isUploading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.refresh_rounded),
            label: Text(isUploading ? 'Mengunggah Ulang...' : 'Coba Lagi'),
          )
        else
          FilledButton.icon(
            onPressed: isUploading ? null : onUpload,
            icon: isUploading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.cloud_upload_outlined),
            label: Text(isUploading ? 'Mengunggah Bukti...' : 'Unggah Bukti'),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: onRepickCamera,
              icon: const Icon(Icons.camera_alt_outlined, size: 18),
              label: const Text('Ganti via Kamera'),
            ),
            OutlinedButton.icon(
              onPressed: onRepickGallery,
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: const Text('Ganti via Galeri'),
            ),
            TextButton(
              onPressed: onClearSelection,
              child: const Text('Batal Pilih'),
            ),
          ],
        ),
      ],
    );
  }
}

class _StoredProofView extends StatelessWidget {
  const _StoredProofView({
    required this.uploadedAt,
    required this.signedUrl,
    required this.isLoadingSignedUrl,
    required this.errorMessage,
    required this.onRefreshUrl,
    required this.onImageError,
  });

  final DateTime? uploadedAt;
  final String? signedUrl;
  final bool isLoadingSignedUrl;
  final String? errorMessage;
  final VoidCallback onRefreshUrl;
  final VoidCallback onImageError;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FeedbackBanner(
          message: 'Bukti Penyerahan Tersimpan',
          isError: false,
          helperText: 'Diunggah pada: ${formatOrderDateTime(uploadedAt)}',
        ),
        const SizedBox(height: 12),
        if (isLoadingSignedUrl)
          const SizedBox(
            height: 180,
            child: Center(child: CircularProgressIndicator()),
          )
        else if (signedUrl != null && errorMessage == null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 220,
              color: AppTheme.scaffoldBackgroundColor,
              child: Image.network(
                signedUrl!,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return const Center(child: CircularProgressIndicator());
                },
                errorBuilder: (_, _, _) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    onImageError();
                  });
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.broken_image_outlined,
                            color: AppTheme.errorColor,
                            size: 32,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Foto tidak dapat dimuat. Silakan coba muat ulang.',
                            style: textTheme.bodyMedium,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  errorMessage ??
                      'Foto tidak dapat dimuat. Silakan coba muat ulang.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: onRefreshUrl,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Muat Ulang Foto'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

