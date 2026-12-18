import 'package:flutter/material.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/models/location_point.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/order_item.dart';
import 'package:laundry_track/providers/location_provider.dart';
import 'package:laundry_track/providers/petugas_order_provider.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:laundry_track/repositories/petugas_order_repository.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';
import 'package:laundry_track/widgets/open_maps_button.dart';
import 'package:laundry_track/widgets/order_status_badge.dart';
import 'package:provider/provider.dart';

/// Halaman detail dan pusat operasional Petugas Laundry untuk satu pesanan
/// (`/petugas/orders/:id`).
///
/// Mendukung pemeriksaan pesanan, terima/tolak (dengan alasan wajib),
/// catatan petugas (`staff_notes`), input penimbangan (`actual_qty`),
/// membuka lokasi Customer melalui [OpenMapsButton] (T12), transisi status
/// berurutan sesuai state machine, serta slot integrasi T10 dan T14.
class PetugasOrderDetailScreen extends StatefulWidget {
  const PetugasOrderDetailScreen({
    super.key,
    required this.orderId,
    this.petugasOrderProvider,
    this.locationProvider,
    this.paymentSection,
    this.handoverProofSection,
  });

  final String orderId;
  final PetugasOrderProvider? petugasOrderProvider;
  final LocationProvider? locationProvider;

  /// Slot injeksi widget konfirmasi & status pembayaran tunai dari modul T10.
  final Widget? paymentSection;

  /// Slot injeksi widget unggah/tampil foto bukti penyerahan dari modul T14.
  final Widget? handoverProofSection;

  @override
  State<PetugasOrderDetailScreen> createState() =>
      _PetugasOrderDetailScreenState();
}

class _PetugasOrderDetailScreenState extends State<PetugasOrderDetailScreen> {
  PetugasOrderProvider? _orderProvider;
  bool _ownsOrderProvider = false;
  bool _hasRequestedInitialDetail = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_orderProvider == null) {
      final provided =
          widget.petugasOrderProvider ??
          _tryReadProvider<PetugasOrderProvider>();
      if (provided != null) {
        _orderProvider = provided;
        _ownsOrderProvider = false;
      } else {
        _orderProvider = PetugasOrderProvider(
          repository: SupabasePetugasOrderRepository(),
        );
        _ownsOrderProvider = true;
      }
    }

    if (!_hasRequestedInitialDetail) {
      _hasRequestedInitialDetail = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _orderProvider!.loadOrderDetail(widget.orderId);
      });
    }
  }

  @override
  void didUpdateWidget(covariant PetugasOrderDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.orderId != widget.orderId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _orderProvider?.loadOrderDetail(widget.orderId);
      });
    }
  }

  T? _tryReadProvider<T>() {
    try {
      return context.read<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void dispose() {
    if (_ownsOrderProvider) {
      _orderProvider?.dispose();
    }
    super.dispose();
  }

  Future<void> _reloadDetail() {
    return _orderProvider!.loadOrderDetail(widget.orderId);
  }

  void _showFeedbackSnackBar(String message, {required bool isError}) {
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

  Future<void> _handleAcceptOrder(PetugasOrderDetail detail) async {
    final provider = _orderProvider!;
    if (provider.isOperating) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Terima Pesanan?'),
          content: Text(
            'Pesanan akan dikonfirmasi dan berpindah ke status "${OrderStatus.dikonfirmasi.value}".',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Ya, Terima'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    final success = await provider.acceptOrder(detail.order.id);
    if (!mounted) return;
    if (success) {
      _showFeedbackSnackBar(
        provider.actionSuccessMessage ?? 'Pesanan berhasil dikonfirmasi.',
        isError: false,
      );
    } else {
      _showFeedbackSnackBar(
        provider.actionErrorMessage ?? 'Gagal mengonfirmasi pesanan.',
        isError: true,
      );
    }
  }

  Future<void> _handleRejectOrder(PetugasOrderDetail detail) async {
    final provider = _orderProvider!;
    if (provider.isOperating) return;

    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _RejectOrderDialog(),
    );

    if (!mounted || reason == null) return;

    final success = await provider.rejectOrder(detail.order.id, reason);
    if (!mounted) return;
    if (success) {
      _showFeedbackSnackBar(
        provider.actionSuccessMessage ?? 'Pesanan berhasil ditolak.',
        isError: false,
      );
    } else {
      _showFeedbackSnackBar(
        provider.actionErrorMessage ?? 'Gagal menolak pesanan.',
        isError: true,
      );
    }
  }

  Future<void> _handleSaveStaffNotes(
    PetugasOrderDetail detail,
    String notes,
  ) async {
    final provider = _orderProvider!;
    if (provider.isOperating) return;

    final success = await provider.updateStaffNotes(detail.order.id, notes);
    if (!mounted) return;
    if (success) {
      _showFeedbackSnackBar(
        provider.actionSuccessMessage ?? 'Catatan petugas berhasil disimpan.',
        isError: false,
      );
    } else {
      _showFeedbackSnackBar(
        provider.actionErrorMessage ?? 'Gagal menyimpan catatan petugas.',
        isError: true,
      );
    }
  }

  Future<void> _handleSaveQuantities(
    PetugasOrderDetail detail,
    Map<String, double> quantities,
  ) async {
    final provider = _orderProvider!;
    if (provider.isOperating) return;

    final success = await provider.updateActualQuantities(
      detail.order.id,
      quantities,
    );
    if (!mounted) return;
    if (success) {
      _showFeedbackSnackBar(
        provider.actionSuccessMessage ??
            'Hasil penimbangan berhasil disimpan.',
        isError: false,
      );
    } else {
      _showFeedbackSnackBar(
        provider.actionErrorMessage ?? 'Gagal menyimpan hasil penimbangan.',
        isError: true,
      );
    }
  }

  Future<void> _handleAdvanceStatus(
    PetugasOrderDetail detail,
    OrderStatus nextStatus,
  ) async {
    final provider = _orderProvider!;
    if (provider.isOperating) return;

    final actionLabel = OrderStatusStateMachine.actionLabelForNextStatus(
      nextStatus,
      detail.order.deliveryMethod,
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Perbarui Status Pesanan?'),
          content: Text(
            'Status pesanan akan diperbarui dari "${detail.order.status.value}" menjadi "${nextStatus.value}".',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(actionLabel),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    final success = await provider.advanceOrderStatus(
      detail.order.id,
      explicitNextStatus: nextStatus,
    );
    if (!mounted) return;
    if (success) {
      _showFeedbackSnackBar(
        provider.actionSuccessMessage ?? 'Status pesanan berhasil diperbarui.',
        isError: false,
      );
    } else {
      _showFeedbackSnackBar(
        provider.actionErrorMessage ?? 'Gagal memperbarui status pesanan.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = _orderProvider!;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Pesanan Petugas'),
        actions: [
          ListenableBuilder(
            listenable: provider,
            builder: (context, _) {
              return IconButton(
                tooltip: 'Muat Ulang Detail',
                onPressed: provider.isLoadingDetail || provider.isOperating
                    ? null
                    : _reloadDetail,
                icon: const Icon(Icons.refresh_rounded),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const NetworkErrorBanner(),
            Expanded(
              child: ListenableBuilder(
                listenable: provider,
                builder: (context, _) {
                  return _buildBody(context, provider);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, PetugasOrderProvider provider) {
    final detail = provider.selectedOrder;

    if (provider.isLoadingDetail && detail == null) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2.8),
            ),
            SizedBox(height: 12),
            Text('Memuat detail pesanan...'),
          ],
        ),
      );
    }

    if (provider.hasDetailError && detail == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: const BoxDecoration(
                        color: AppTheme.errorSurfaceColor,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.error_outline_rounded,
                        color: AppTheme.errorColor,
                        size: 30,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Gagal Memuat Detail',
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      provider.detailErrorMessage ??
                          'Terjadi gangguan saat memuat detail pesanan.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: provider.isLoadingDetail ? null : _reloadDetail,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (provider.detailNotFound || detail == null) {
      return EmptyStateWidget(
        icon: Icons.search_off_rounded,
        title: 'Pesanan Tidak Ditemukan',
        description:
            'Pesanan ini tidak ditemukan atau Anda tidak memiliki akses untuk mengelolanya.',
        actionLabel: 'Kembali',
        onAction: () => Navigator.of(context).maybePop(),
      );
    }

    final order = detail.order;

    return RefreshIndicator(
      onRefresh: _reloadDetail,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (provider.actionErrorMessage != null) ...[
            _InlineFeedbackBanner(
              message: provider.actionErrorMessage!,
              isError: true,
              onDismiss: provider.clearActionMessages,
            ),
            const SizedBox(height: 12),
          ],
          _OrderOverviewCard(order: order),
          const SizedBox(height: 14),
          _CustomerInfoCard(
            order: order,
            customer: detail.customer,
            locationProvider: widget.locationProvider,
          ),
          const SizedBox(height: 14),
          if (order.status == OrderStatus.ditolak) ...[
            _RejectedOrderCard(rejectionReason: order.rejectionReason),
            const SizedBox(height: 14),
          ] else ...[
            _OperationalActionsCard(
              detail: detail,
              isOperating: provider.isOperating,
              onAccept: () => _handleAcceptOrder(detail),
              onReject: () => _handleRejectOrder(detail),
              onAdvanceStatus: (next) => _handleAdvanceStatus(detail, next),
            ),
            const SizedBox(height: 14),
            _StatusFlowCard(
              currentStatus: order.status,
              deliveryMethod: order.deliveryMethod,
            ),
            const SizedBox(height: 14),
          ],
          _OrderItemsCard(items: detail.items),
          const SizedBox(height: 14),
          _WeighingSectionCard(
            key: ValueKey<String>(
              'weigh-${order.id}-${order.status.value}-${order.updatedAt?.millisecondsSinceEpoch ?? 0}',
            ),
            detail: detail,
            isOperating: provider.isOperating,
            onSaveQuantities: (quantities) =>
                _handleSaveQuantities(detail, quantities),
          ),
          const SizedBox(height: 14),
          _OrderTotalCard(order: order),
          const SizedBox(height: 14),
          _StaffNotesEditorCard(
            key: ValueKey<String>(
              'notes-${order.id}-${order.staffNotes ?? ''}-${order.status.value}',
            ),
            staffNotes: order.staffNotes,
            canEdit: detail.canEditStaffNotes,
            isOperating: provider.isOperating,
            onSave: (notes) => _handleSaveStaffNotes(detail, notes),
          ),
          const SizedBox(height: 14),
          widget.paymentSection ??
              _PaymentStatusSlot(
                payment: detail.payment,
                fallbackAmount: detail.effectiveTotal,
              ),
          const SizedBox(height: 14),
          widget.handoverProofSection ??
              _HandoverProofSlot(handoverProof: detail.handoverProof),
        ],
      ),
    );
  }
}

class _InlineFeedbackBanner extends StatelessWidget {
  const _InlineFeedbackBanner({
    required this.message,
    required this.isError,
    required this.onDismiss,
  });

  final String message;
  final bool isError;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final bg = isError ? AppTheme.errorSurfaceColor : const Color(0xFFDCFCE7);
    final fg = isError ? AppTheme.errorColor : AppTheme.successColor;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.check_circle_outline,
            color: fg,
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
          IconButton(
            tooltip: 'Tutup',
            onPressed: onDismiss,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

class _OrderOverviewCard extends StatelessWidget {
  const _OrderOverviewCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasCustomerNotes =
        order.customerNotes != null && order.customerNotes!.isNotEmpty;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Informasi Pesanan', style: textTheme.titleLarge),
                OrderStatusBadge(
                  status: order.status,
                  deliveryMethod: order.deliveryMethod,
                ),
              ],
            ),
            const SizedBox(height: 14),
            _InfoRow(label: 'ID Pesanan', value: order.id),
            const SizedBox(height: 8),
            _InfoRow(
              label: 'Tanggal Pesan',
              value: formatOrderDateTime(order.createdAt),
            ),
            const SizedBox(height: 8),
            _InfoRow(
              label: 'Metode Layanan',
              value: order.deliveryMethod.label,
            ),
            const SizedBox(height: 8),
            _InfoRow(
              label: 'Catatan Customer',
              value: hasCustomerNotes
                  ? order.customerNotes!
                  : 'Tidak ada catatan dari Customer.',
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerInfoCard extends StatelessWidget {
  const _CustomerInfoCard({
    required this.order,
    required this.customer,
    this.locationProvider,
  });

  final Order order;
  final PetugasCustomerInfo? customer;
  final LocationProvider? locationProvider;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasPhone =
        customer?.phone != null && customer!.phone!.trim().isNotEmpty;
    final hasAddress =
        order.address != null && order.address!.trim().isNotEmpty;
    final location = LocationPoint(
      latitude: order.latitude,
      longitude: order.longitude,
      address: order.address,
    );
    final hasValidCoords = location.hasValidCoordinates;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.person_pin_circle_outlined,
                  color: AppTheme.primaryDarkColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text('Informasi Customer & Lokasi', style: textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: 12),
            _InfoRow(
              label: 'Nama Customer',
              value: customer?.fullName ?? 'Customer',
            ),
            const SizedBox(height: 8),
            _InfoRow(
              label: 'Nomor Telepon',
              value: hasPhone ? customer!.phone! : 'Belum tersedia',
            ),
            const SizedBox(height: 8),
            _InfoRow(
              label: 'Alamat',
              value: hasAddress ? order.address! : 'Tidak ada alamat tercantum',
            ),
            if (hasValidCoords) ...[
              const SizedBox(height: 8),
              _InfoRow(
                label: 'Koordinat GPS',
                value: location.formattedCoordinates,
              ),
            ],
            const SizedBox(height: 12),
            if (!hasValidCoords) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_off_outlined,
                      size: 18,
                      color: AppTheme.warningColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Lokasi Customer belum tersedia.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppTheme.textPrimaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (hasAddress &&
                  order.deliveryMethod == DeliveryMethod.diantarPetugas) ...[
                const SizedBox(height: 10),
                OpenMapsButton(
                  location: location,
                  provider: locationProvider,
                  label: 'Cari Alamat di Maps',
                  expanded: true,
                ),
              ],
            ] else ...[
              OpenMapsButton(
                location: location,
                provider: locationProvider,
                label: 'Buka Lokasi Customer di Maps',
                expanded: true,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _OperationalActionsCard extends StatelessWidget {
  const _OperationalActionsCard({
    required this.detail,
    required this.isOperating,
    required this.onAccept,
    required this.onReject,
    required this.onAdvanceStatus,
  });

  final PetugasOrderDetail detail;
  final bool isOperating;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final ValueChanged<OrderStatus> onAdvanceStatus;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final order = detail.order;
    final nextStatus = detail.nextOperationalStatus;

    if (order.status == OrderStatus.selesai) {
      return Card(
        color: const Color(0xFFF0FDF4),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(
                Icons.verified_rounded,
                color: AppTheme.successColor,
                size: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Pesanan telah selesai diproses. Tidak ada aksi status lanjutan.',
                  style: textTheme.bodyLarge?.copyWith(
                    color: AppTheme.successColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Tindakan Petugas', style: textTheme.titleLarge),
            const SizedBox(height: 6),
            if (detail.canConfirmOrReject) ...[
              Text(
                'Periksa detail item dan lokasi sebelum menerima atau menolak pesanan.',
                style: textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isOperating ? null : onReject,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.errorColor,
                        side: const BorderSide(color: AppTheme.errorColor),
                      ),
                      icon: const Icon(Icons.close_rounded),
                      label: const Text('Tolak Pesanan'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: isOperating ? null : onAccept,
                      icon: isOperating
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_rounded),
                      label: const Text('Terima Pesanan'),
                    ),
                  ),
                ],
              ),
            ] else if (nextStatus != null) ...[
              Text(
                'Tahap berikutnya sesuai alur ${order.deliveryMethod.label}: "${nextStatus.value}".',
                style: textTheme.bodyMedium,
              ),
              if (nextStatus == OrderStatus.selesai &&
                  !detail.canCompleteOrder) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.warningSurfaceColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Syarat menyelesaikan pesanan belum lengkap:',
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppTheme.warningColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (!detail.hasHandoverProof)
                        Text(
                          '• Foto bukti penyerahan (modul T14) belum diunggah.',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppTheme.textPrimaryColor,
                          ),
                        ),
                      if (!detail.isPaymentConfirmed)
                        Text(
                          '• Pembayaran tunai (modul T10) belum dikonfirmasi Sudah Dibayar.',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppTheme.textPrimaryColor,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: (isOperating ||
                        (nextStatus == OrderStatus.selesai &&
                            !detail.canCompleteOrder))
                    ? null
                    : () => onAdvanceStatus(nextStatus),
                icon: isOperating
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.arrow_forward_rounded),
                label: Text(
                  OrderStatusStateMachine.actionLabelForNextStatus(
                    nextStatus,
                    order.deliveryMethod,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _RejectOrderDialog extends StatefulWidget {
  const _RejectOrderDialog();

  @override
  State<_RejectOrderDialog> createState() => _RejectOrderDialogState();
}

class _RejectOrderDialogState extends State<_RejectOrderDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  bool _confirmStep = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _proceed() {
    if (!_formKey.currentState!.validate()) return;
    if (!_confirmStep) {
      setState(() {
        _confirmStep = true;
      });
      return;
    }
    Navigator.of(context).pop(_reasonController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        _confirmStep ? 'Konfirmasi Penolakan?' : 'Tolak Pesanan',
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _confirmStep
                  ? 'Pesanan yang ditolak tidak dapat diproses lagi. Pastikan alasan penolakan sudah jelas untuk Customer.'
                  : 'Masukkan alasan penolakan pesanan. Alasan wajib diisi dan akan dilihat oleh Customer.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _reasonController,
              enabled: !_confirmStep,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Alasan Penolakan *',
                hintText: 'Contoh: Bahan pakaian memerlukan dry-clean khusus',
              ),
              validator: (value) {
                if ((value?.trim() ?? '').isEmpty) {
                  return 'Alasan penolakan wajib diisi.';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            if (_confirmStep) {
              setState(() {
                _confirmStep = false;
              });
            } else {
              Navigator.of(context).pop();
            }
          },
          child: Text(_confirmStep ? 'Ubah Alasan' : 'Batal'),
        ),
        FilledButton(
          onPressed: _proceed,
          style: FilledButton.styleFrom(
            backgroundColor: AppTheme.errorColor,
          ),
          child: Text(_confirmStep ? 'Konfirmasi Tolak' : 'Lanjutkan'),
        ),
      ],
    );
  }
}

class _RejectedOrderCard extends StatelessWidget {
  const _RejectedOrderCard({required this.rejectionReason});

  final String? rejectionReason;

  @override
  Widget build(BuildContext context) {
    final hasReason =
        rejectionReason != null && rejectionReason!.trim().isNotEmpty;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      color: AppTheme.errorSurfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppTheme.errorColor.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.cancel_outlined,
                  color: AppTheme.errorColor,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Text(
                  'Pesanan Ditolak',
                  style: textTheme.titleMedium?.copyWith(
                    color: AppTheme.errorColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              hasReason
                  ? 'Alasan: $rejectionReason'
                  : 'Alasan penolakan belum tersedia.',
              style: textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusFlowCard extends StatelessWidget {
  const _StatusFlowCard({
    required this.currentStatus,
    required this.deliveryMethod,
  });

  final OrderStatus currentStatus;
  final DeliveryMethod deliveryMethod;

  @override
  Widget build(BuildContext context) {
    final steps = orderTrackingStepsFor(deliveryMethod);
    final currentIndex = steps.indexOf(currentStatus);
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Alur Status Laundry', style: textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              deliveryMethod == DeliveryMethod.ambilSendiri
                  ? 'Metode Ambil Sendiri: melewati tahap Dalam Pengantaran.'
                  : 'Metode Diantar Petugas: mewajibkan tahap Dalam Pengantaran.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < steps.length; i++)
                  _StepChip(
                    label: resolveOrderStatusVisual(
                      status: steps[i],
                      deliveryMethod: deliveryMethod,
                    ).label,
                    isCompleted: currentIndex != -1 && i < currentIndex,
                    isCurrent: i == currentIndex,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StepChip extends StatelessWidget {
  const _StepChip({
    required this.label,
    required this.isCompleted,
    required this.isCurrent,
  });

  final String label;
  final bool isCompleted;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final bgColor = isCurrent
        ? AppTheme.primaryColor
        : (isCompleted
              ? const Color(0xFFDCFCE7)
              : AppTheme.scaffoldBackgroundColor);
    final fgColor = isCurrent
        ? Colors.white
        : (isCompleted
              ? AppTheme.successColor
              : AppTheme.textSecondaryColor);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isCurrent ? AppTheme.primaryColor : AppTheme.borderColor,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fgColor,
          fontSize: 12,
          fontWeight: (isCurrent || isCompleted)
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
    );
  }
}

class _OrderItemsCard extends StatelessWidget {
  const _OrderItemsCard({required this.items});

  final List<OrderItem> items;

  String _formatQty(double qty) {
    if (qty == qty.truncateToDouble()) {
      return qty.toInt().toString();
    }
    return qty.toString();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Item Pesanan', style: textTheme.titleLarge),
                ),
                Chip(
                  label: Text('${items.length} item'),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              Text(
                'Belum ada item layanan tercatat pada pesanan ini.',
                style: textTheme.bodyMedium,
              )
            else
              for (var i = 0; i < items.length; i++) ...[
                _OrderItemRow(item: items[i], formatQty: _formatQty),
                if (i < items.length - 1) ...[
                  const SizedBox(height: 10),
                  const Divider(),
                  const SizedBox(height: 10),
                ],
              ],
          ],
        ),
      ),
    );
  }
}

class _OrderItemRow extends StatelessWidget {
  const _OrderItemRow({required this.item, required this.formatQty});

  final OrderItem item;
  final String Function(double) formatQty;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(item.serviceName, style: textTheme.titleMedium),
            ),
            const SizedBox(width: 8),
            Text(
              formatRupiah(item.subtotal),
              style: textTheme.titleMedium?.copyWith(
                color: AppTheme.primaryDarkColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Harga satuan: ${formatRupiah(item.unitPrice)}',
          style: textTheme.bodyMedium,
        ),
        Text(
          'Jumlah estimasi: ${formatQty(item.estimatedQty)}',
          style: textTheme.bodyMedium,
        ),
        Text(
          item.actualQty != null
              ? 'Jumlah aktual: ${formatQty(item.actualQty!)}'
              : 'Jumlah aktual: Belum ditimbang',
          style: textTheme.bodyMedium?.copyWith(
            fontWeight: item.actualQty != null
                ? FontWeight.w600
                : FontWeight.w400,
            color: item.actualQty != null
                ? AppTheme.textPrimaryColor
                : AppTheme.textSecondaryColor,
          ),
        ),
      ],
    );
  }
}

class _WeighingSectionCard extends StatefulWidget {
  const _WeighingSectionCard({
    super.key,
    required this.detail,
    required this.isOperating,
    required this.onSaveQuantities,
  });

  final PetugasOrderDetail detail;
  final bool isOperating;
  final ValueChanged<Map<String, double>> onSaveQuantities;

  @override
  State<_WeighingSectionCard> createState() => _WeighingSectionCardState();
}

class _WeighingSectionCardState extends State<_WeighingSectionCard> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers =
      <String, TextEditingController>{};

  @override
  void initState() {
    super.initState();
    for (final item in widget.detail.items) {
      final initialValue = item.actualQty ?? item.estimatedQty;
      _controllers[item.id] = TextEditingController(
        text: _formatInputQty(initialValue),
      );
    }
  }

  String _formatInputQty(double qty) {
    if (qty == qty.truncateToDouble()) {
      return qty.toInt().toString();
    }
    return qty.toString();
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  double? _parseQty(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    return double.tryParse(trimmed.replaceAll(',', '.'));
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final result = <String, double>{};
    for (final item in widget.detail.items) {
      final parsed = _parseQty(_controllers[item.id]?.text);
      if (parsed != null) {
        result[item.id] = parsed;
      }
    }
    widget.onSaveQuantities(result);
  }

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail;
    final textTheme = Theme.of(context).textTheme;
    final canEdit = detail.canEditActualQuantities && detail.items.isNotEmpty;

    final String lockMessage;
    if (detail.order.status == OrderStatus.menungguKonfirmasi) {
      lockMessage =
          'Penimbangan dapat diisi setelah pesanan dikonfirmasi oleh Petugas.';
    } else if (detail.isPaymentConfirmed) {
      lockMessage =
          'Penimbangan terkunci karena pembayaran tunai sudah dikonfirmasi.';
    } else {
      lockMessage =
          'Penimbangan hanya dapat diubah sebelum pesanan masuk tahap pengantaran atau selesai.';
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.scale_outlined,
                    color: AppTheme.primaryDarkColor,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Penimbangan Aktual', style: textTheme.titleLarge),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                canEdit
                    ? 'Masukkan jumlah/berat aktual tiap layanan. Subtotal dan total akhir dihitung otomatis oleh sistem database.'
                    : lockMessage,
                style: textTheme.bodyMedium,
              ),
              if (detail.items.isNotEmpty && canEdit) ...[
                const SizedBox(height: 14),
                for (var i = 0; i < detail.items.length; i++) ...[
                  TextFormField(
                    controller: _controllers[detail.items[i].id],
                    enabled: !widget.isOperating,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: i == detail.items.length - 1
                        ? TextInputAction.done
                        : TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: '${detail.items[i].serviceName} (Aktual)',
                      helperText:
                          'Estimasi awal: ${_formatInputQty(detail.items[i].estimatedQty)} • Harga satuan: ${formatRupiah(detail.items[i].unitPrice)}',
                    ),
                    validator: (value) {
                      final trimmed = value?.trim() ?? '';
                      if (trimmed.isEmpty) {
                        return 'Jumlah aktual wajib diisi.';
                      }
                      final parsed = _parseQty(trimmed);
                      if (parsed == null || !parsed.isFinite) {
                        return 'Masukkan angka yang valid.';
                      }
                      if (parsed < 0) {
                        return 'Jumlah aktual tidak boleh bernilai negatif.';
                      }
                      if (parsed <= 0) {
                        return 'Jumlah aktual harus lebih besar dari 0.';
                      }
                      return null;
                    },
                  ),
                  if (i < detail.items.length - 1) const SizedBox(height: 12),
                ],
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: widget.isOperating ? null : _submit,
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Simpan Hasil Penimbangan'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _OrderTotalCard extends StatelessWidget {
  const _OrderTotalCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasFinal = order.finalTotal != null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ringkasan Total Biaya', style: textTheme.titleLarge),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Estimasi Total', style: textTheme.bodyLarge),
                Text(
                  formatRupiah(order.estimatedTotal),
                  style: textTheme.titleMedium,
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total Akhir', style: textTheme.titleMedium),
                      if (!hasFinal)
                        Text(
                          'Akan terisi otomatis setelah hasil penimbangan disimpan.',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  hasFinal ? formatRupiah(order.finalTotal!) : 'Belum tersedia',
                  style: textTheme.titleMedium?.copyWith(
                    color: hasFinal
                        ? AppTheme.primaryDarkColor
                        : AppTheme.textSecondaryColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StaffNotesEditorCard extends StatefulWidget {
  const _StaffNotesEditorCard({
    super.key,
    required this.staffNotes,
    required this.canEdit,
    required this.isOperating,
    required this.onSave,
  });

  final String? staffNotes;
  final bool canEdit;
  final bool isOperating;
  final ValueChanged<String> onSave;

  @override
  State<_StaffNotesEditorCard> createState() => _StaffNotesEditorCardState();
}

class _StaffNotesEditorCardState extends State<_StaffNotesEditorCard> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.staffNotes ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                  Icons.sticky_note_2_outlined,
                  color: AppTheme.primaryDarkColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text('Catatan Petugas', style: textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Catatan ini terpisah dari catatan Customer dan tidak mengubah detail pesanan Customer.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              enabled: widget.canEdit && !widget.isOperating,
              maxLines: 3,
              minLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Catatan Internal Petugas',
                hintText: 'Contoh: Noda tinta di kerah sudah ditangani khusus',
              ),
            ),
            if (widget.canEdit) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: widget.isOperating
                    ? null
                    : () {
                        FocusScope.of(context).unfocus();
                        widget.onSave(_controller.text);
                      },
                icon: const Icon(Icons.note_alt_outlined),
                label: const Text('Simpan Catatan Petugas'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PaymentStatusSlot extends StatelessWidget {
  const _PaymentStatusSlot({
    required this.payment,
    required this.fallbackAmount,
  });

  final OrderPaymentSummary? payment;
  final double fallbackAmount;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final statusText = payment?.status ?? 'Belum Dibayar';
    final isPaid = payment?.isPaid ?? false;
    final displayAmount = payment?.amount ?? fallbackAmount;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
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
                  child: Text('Pembayaran Tunai', style: textTheme.titleLarge),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isPaid
                        ? const Color(0xFFDCFCE7)
                        : AppTheme.warningSurfaceColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    statusText,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isPaid
                          ? AppTheme.successColor
                          : AppTheme.warningColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _InfoRow(label: 'Metode', value: 'Tunai'),
            const SizedBox(height: 6),
            _InfoRow(label: 'Nominal', value: formatRupiah(displayAmount)),
            if (isPaid && payment?.confirmedAt != null) ...[
              const SizedBox(height: 6),
              _InfoRow(
                label: 'Dikonfirmasi',
                value: formatOrderDateTime(payment!.confirmedAt),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              'Konfirmasi pembayaran tunai disediakan melalui slot integrasi modul T10 (terpisah dari status proses laundry).',
              style: textTheme.bodySmall?.copyWith(
                color: AppTheme.textSecondaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HandoverProofSlot extends StatelessWidget {
  const _HandoverProofSlot({required this.handoverProof});

  final HandoverProofSummary? handoverProof;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasProof = handoverProof != null;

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
              ],
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    hasProof
                        ? Icons.verified_outlined
                        : Icons.upload_file_outlined,
                    color: hasProof
                        ? AppTheme.successColor
                        : AppTheme.textSecondaryColor,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      hasProof
                          ? 'Foto bukti penyerahan telah tercatat (${formatOrderDateTime(handoverProof!.uploadedAt)}). Komponen penampil/penggantian foto akan terintegrasi pada modul T14.'
                          : 'Slot bukti penyerahan (modul T14). Foto bukti penyerahan wajib diunggah sebelum pesanan dapat ditandai Selesai.',
                      style: textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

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
            style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }
}
