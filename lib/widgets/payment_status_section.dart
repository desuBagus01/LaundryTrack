import 'package:flutter/material.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/payment.dart';
import 'package:laundry_track/providers/payment_provider.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:laundry_track/repositories/payment_repository.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:provider/provider.dart';

/// Mode tampilan [PaymentStatusSection] untuk memisahkan hak akses UI
/// antara Customer (baca saja) dan Petugas Laundry (baca & konfirmasi tunai).
enum PaymentSectionMode {
  customer,
  petugas,
}

/// Widget reusable untuk menampilkan status pembayaran tunai pada detail
/// pesanan Customer (T05) maupun konfirmasi pembayaran tunai satu arah pada
/// detail pesanan Petugas (T09).
///
/// Hanya berkomunikasi dengan [PaymentProvider] sesuai arsitektur wajib
/// Screen/Widget → Provider → Repository → Supabase.
class PaymentStatusSection extends StatefulWidget {
  const PaymentStatusSection.customer({
    super.key,
    required this.orderId,
    this.fallbackAmount,
    this.initialSummary,
    this.provider,
  }) : mode = PaymentSectionMode.customer,
       orderStatus = null,
       onPaymentConfirmed = null;

  const PaymentStatusSection.petugas({
    super.key,
    required this.orderId,
    required OrderStatus this.orderStatus,
    this.fallbackAmount,
    this.initialSummary,
    this.provider,
    this.onPaymentConfirmed,
  }) : mode = PaymentSectionMode.petugas;

  final PaymentSectionMode mode;
  final String orderId;
  final OrderStatus? orderStatus;
  final double? fallbackAmount;
  final OrderPaymentSummary? initialSummary;
  final PaymentProvider? provider;

  /// Callback setelah konfirmasi tunai berhasil disimpan ke database agar
  /// detail pesanan Petugas (`PetugasOrderProvider`) disinkronkan.
  final Future<void> Function()? onPaymentConfirmed;

  @override
  State<PaymentStatusSection> createState() => _PaymentStatusSectionState();
}

class _PaymentStatusSectionState extends State<PaymentStatusSection> {
  PaymentProvider? _provider;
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
      _scheduleLoad();
    }
  }

  @override
  void didUpdateWidget(covariant PaymentStatusSection oldWidget) {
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

    final orderChanged = oldWidget.orderId != widget.orderId;
    final amountUpdatedWhileUnpaid =
        oldWidget.fallbackAmount != widget.fallbackAmount &&
        !(_provider?.isPaid ?? false);
    final summaryChanged =
        oldWidget.initialSummary?.status != widget.initialSummary?.status ||
        oldWidget.initialSummary?.amount != widget.initialSummary?.amount;

    if (orderChanged || amountUpdatedWhileUnpaid || summaryChanged) {
      _scheduleLoad();
    }
  }

  ({PaymentProvider provider, bool owns}) _resolveProvider() {
    if (widget.provider != null) {
      return (provider: widget.provider!, owns: false);
    }
    try {
      return (provider: context.read<PaymentProvider>(), owns: false);
    } on ProviderNotFoundException {
      if (_provider != null && _ownsProvider) {
        return (provider: _provider!, owns: true);
      }
      return (
        provider: PaymentProvider(
          repository: SupabasePaymentRepository(),
        ),
        owns: true,
      );
    }
  }

  void _scheduleLoad() {
    final provider = _provider;
    if (provider == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      provider.loadPayment(widget.orderId);
    });
  }

  @override
  void dispose() {
    if (_ownsProvider) {
      _provider?.dispose();
    }
    super.dispose();
  }

  Future<void> _reload() {
    return _provider!.refreshPayment(widget.orderId);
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

  Future<void> _handleConfirmCashPayment(
    PaymentProvider provider,
    double displayAmount,
  ) async {
    if (widget.mode != PaymentSectionMode.petugas) return;
    if (provider.isConfirming || provider.isPaid) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Konfirmasi Pembayaran Tunai?'),
          content: Text(
            'Pastikan Customer telah menyerahkan pembayaran tunai sebesar '
            '${formatRupiah(displayAmount)}. Setelah dikonfirmasi menjadi Sudah '
            'Dibayar, transaksi terkunci dan tidak dapat dibatalkan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Ya, Konfirmasi'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    final success = await provider.confirmCashPayment(
      widget.orderId,
      currentOrderStatus: widget.orderStatus,
    );

    if (!mounted) return;
    if (success) {
      _showSnackBar(
        provider.successMessage ?? 'Pembayaran tunai berhasil dikonfirmasi.',
        isError: false,
      );
      if (widget.onPaymentConfirmed != null) {
        await widget.onPaymentConfirmed!();
      }
    } else {
      _showSnackBar(
        provider.errorMessage ?? 'Gagal mengonfirmasi pembayaran tunai.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider!;

    return ListenableBuilder(
      listenable: provider,
      builder: (context, _) {
        final loadedForThisOrder = provider.activeOrderId == widget.orderId;
        final payment = loadedForThisOrder ? provider.payment : null;
        final initial = widget.initialSummary;

        final isPaid = payment?.isPaid ?? (initial?.isPaid ?? false);
        final statusLabel = isPaid
            ? PaymentStatus.sudahDibayar.value
            : PaymentStatus.belumDibayar.value;
        final methodLabel =
            payment?.method.label ?? PaymentMethod.tunai.label;
        final displayAmount =
            payment?.amount ??
            initial?.amount ??
            widget.fallbackAmount ??
            0;
        final confirmedAt = payment?.confirmedAt ?? initial?.confirmedAt;
        final confirmedBy = payment?.confirmedBy;

        final textTheme = Theme.of(context).textTheme;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.payments_outlined,
                      color: AppTheme.primaryDarkColor,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.mode == PaymentSectionMode.petugas
                            ? 'Pembayaran Tunai'
                            : 'Status Pembayaran',
                        style: textTheme.titleLarge,
                      ),
                    ),
                    _PaymentStatusBadge(
                      label: statusLabel,
                      isPaid: isPaid,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (provider.isLoading && payment == null) ...[
                  const Row(
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 10),
                      Text('Memuat status pembayaran...'),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                _PaymentInfoRow(label: 'Metode', value: methodLabel),
                const SizedBox(height: 6),
                _PaymentInfoRow(
                  label: 'Nominal',
                  value: formatRupiah(displayAmount),
                  valueStyle: textTheme.titleMedium?.copyWith(
                    color: AppTheme.primaryDarkColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (isPaid && confirmedAt != null) ...[
                  const SizedBox(height: 6),
                  _PaymentInfoRow(
                    label: 'Dikonfirmasi',
                    value: formatOrderDateTime(confirmedAt),
                  ),
                ],
                if (widget.mode == PaymentSectionMode.petugas &&
                    isPaid &&
                    confirmedBy != null) ...[
                  const SizedBox(height: 6),
                  _PaymentInfoRow(
                    label: 'ID Petugas',
                    value: _shortId(confirmedBy),
                  ),
                ],
                if (provider.hasError) ...[
                  const SizedBox(height: 12),
                  _PaymentErrorBox(
                    message: provider.errorMessage!,
                    onRetry: provider.isLoading || provider.isConfirming
                        ? null
                        : _reload,
                  ),
                ],
                if (widget.mode == PaymentSectionMode.customer) ...[
                  const SizedBox(height: 10),
                  Text(
                    isPaid
                        ? 'Pembayaran tunai Anda telah dikonfirmasi oleh Petugas.'
                        : 'Pembayaran dilakukan secara tunai kepada Petugas saat penyerahan laundry.',
                    style: textTheme.bodySmall?.copyWith(
                      color: AppTheme.textSecondaryColor,
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 14),
                  _buildPetugasActionArea(
                    context: context,
                    provider: provider,
                    isPaid: isPaid,
                    displayAmount: displayAmount,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPetugasActionArea({
    required BuildContext context,
    required PaymentProvider provider,
    required bool isPaid,
    required double displayAmount,
  }) {
    final textTheme = Theme.of(context).textTheme;
    final orderStatus = widget.orderStatus;

    if (isPaid) {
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
          children: [
            const Icon(
              Icons.lock_outline_rounded,
              size: 18,
              color: AppTheme.successColor,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Pembayaran tunai sudah dikonfirmasi dan terkunci (konfirmasi satu arah).',
                style: textTheme.bodySmall?.copyWith(
                  color: AppTheme.successColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final isEligibleOrder =
        orderStatus != null &&
        PaymentProvider.isOrderEligibleForConfirmation(orderStatus);

    if (!isEligibleOrder) {
      final String reason;
      if (orderStatus == OrderStatus.menungguKonfirmasi) {
        reason =
            'Konfirmasi pembayaran tunai hanya tersedia setelah pesanan diterima oleh Petugas.';
      } else if (orderStatus == OrderStatus.ditolak) {
        reason =
            'Pembayaran tidak dapat dikonfirmasi karena pesanan telah ditolak.';
      } else {
        reason =
            'Pembayaran tidak dapat dikonfirmasi pada status pesanan saat ini.';
      }

      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppTheme.scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Text(
          reason,
          style: textTheme.bodySmall?.copyWith(
            color: AppTheme.textSecondaryColor,
          ),
        ),
      );
    }

    final isBusy = provider.isConfirming || provider.isLoading;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Nominal dihitung dari total pesanan di database dan tidak dapat diubah manual.',
          style: textTheme.bodySmall?.copyWith(
            color: AppTheme.textSecondaryColor,
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: isBusy
              ? null
              : () => _handleConfirmCashPayment(provider, displayAmount),
          icon: provider.isConfirming
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check_circle_outline_rounded),
          label: Text(
            provider.isConfirming
                ? 'Mengonfirmasi...'
                : 'Konfirmasi Pembayaran Tunai',
          ),
        ),
      ],
    );
  }

  String _shortId(String rawId) {
    final trimmed = rawId.trim();
    if (trimmed.length <= 8) return trimmed.toUpperCase();
    return trimmed.substring(0, 8).toUpperCase();
  }
}

class _PaymentStatusBadge extends StatelessWidget {
  const _PaymentStatusBadge({
    required this.label,
    required this.isPaid,
  });

  final String label;
  final bool isPaid;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isPaid
            ? const Color(0xFFDCFCE7)
            : AppTheme.warningSurfaceColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: isPaid ? AppTheme.successColor : AppTheme.warningColor,
        ),
      ),
    );
  }
}

class _PaymentInfoRow extends StatelessWidget {
  const _PaymentInfoRow({
    required this.label,
    required this.value,
    this.valueStyle,
  });

  final String label;
  final String value;
  final TextStyle? valueStyle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 124,
          child: Text(
            label,
            style: textTheme.bodyMedium?.copyWith(
              color: AppTheme.textSecondaryColor,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style:
                valueStyle ??
                textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}

class _PaymentErrorBox extends StatelessWidget {
  const _PaymentErrorBox({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.errorSurfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.errorColor.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppTheme.errorColor,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppTheme.textPrimaryColor,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: const Text('Coba Lagi'),
            ),
        ],
      ),
    );
  }
}
