import 'package:flutter/material.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/order_item.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/customer_order_provider.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';
import 'package:laundry_track/widgets/order_status_badge.dart';
import 'package:provider/provider.dart';

/// Halaman detail satu pesanan Customer (`/customer/orders/:id`).
///
/// Menampilkan informasi utama pesanan, pelacakan status sesuai metode layanan,
/// rincian item layanan, estimasi/total akhir, catatan petugas, alasan
/// penolakan (jika `Ditolak`), serta slot integrasi pembayaran (T10) dan
/// bukti penyerahan (T14).
class CustomerOrderDetailScreen extends StatefulWidget {
  const CustomerOrderDetailScreen({
    super.key,
    required this.orderId,
    this.customerOrderProvider,
    this.paymentSection,
    this.handoverProofSection,
  });

  final String orderId;
  final CustomerOrderProvider? customerOrderProvider;

  /// Slot injeksi widget `PaymentStatusSection` dari modul T10.
  final Widget? paymentSection;

  /// Slot injeksi widget `HandoverProofViewer` dari modul T14.
  final Widget? handoverProofSection;

  @override
  State<CustomerOrderDetailScreen> createState() =>
      _CustomerOrderDetailScreenState();
}

class _CustomerOrderDetailScreenState extends State<CustomerOrderDetailScreen> {
  CustomerOrderProvider? _orderProvider;
  bool _ownsOrderProvider = false;
  bool _hasRequestedInitialDetail = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_orderProvider == null) {
      final provided =
          widget.customerOrderProvider ??
          _tryReadProvider<CustomerOrderProvider>();
      if (provided != null) {
        _orderProvider = provided;
        _ownsOrderProvider = false;
      } else {
        _orderProvider = CustomerOrderProvider(
          repository: SupabaseCustomerOrderRepository(),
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
  void didUpdateWidget(covariant CustomerOrderDetailScreen oldWidget) {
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

  @override
  Widget build(BuildContext context) {
    final provider = _orderProvider!;
    final customerProfile = context.watch<AuthProvider>().profile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Pesanan'),
        actions: [
          ListenableBuilder(
            listenable: provider,
            builder: (context, _) {
              return IconButton(
                tooltip: 'Muat Ulang Detail',
                onPressed: provider.isLoadingDetail ? null : _reloadDetail,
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
                  return _buildBody(
                    context: context,
                    provider: provider,
                    customerName: customerProfile?.fullName,
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required CustomerOrderProvider provider,
    required String? customerName,
  }) {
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
        icon: Icons.lock_outline_rounded,
        title: 'Pesanan Tidak Ditemukan',
        description:
            'Pesanan ini tidak ditemukan atau Anda tidak memiliki akses untuk melihat data pesanan tersebut.',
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
          _OrderOverviewCard(order: order, customerName: customerName),
          const SizedBox(height: 14),
          if (order.status == OrderStatus.ditolak) ...[
            _RejectedOrderCard(rejectionReason: order.rejectionReason),
            const SizedBox(height: 14),
          ] else ...[
            _OrderTrackingTimelineCard(
              currentStatus: order.status,
              deliveryMethod: order.deliveryMethod,
            ),
            const SizedBox(height: 14),
          ],
          _OrderItemsCard(items: detail.items),
          const SizedBox(height: 14),
          _OrderTotalCard(order: order),
          const SizedBox(height: 14),
          _StaffNotesCard(staffNotes: order.staffNotes),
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

class _OrderOverviewCard extends StatelessWidget {
  const _OrderOverviewCard({
    required this.order,
    required this.customerName,
  });

  final Order order;
  final String? customerName;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasAddress = order.address != null && order.address!.isNotEmpty;
    final hasCoords = order.latitude != null && order.longitude != null;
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
            if (customerName != null && customerName!.isNotEmpty) ...[
              const SizedBox(height: 8),
              _InfoRow(label: 'Pemesan', value: customerName!),
            ],
            const SizedBox(height: 8),
            _InfoRow(
              label: 'Metode Layanan',
              value: order.deliveryMethod.label,
            ),
            if (hasAddress) ...[
              const SizedBox(height: 8),
              _InfoRow(label: 'Alamat', value: order.address!),
            ],
            if (hasCoords) ...[
              const SizedBox(height: 8),
              _InfoRow(
                label: 'Koordinat GPS',
                value:
                    '${order.latitude!.toStringAsFixed(6)}, ${order.longitude!.toStringAsFixed(6)}',
              ),
            ],
            if (hasCustomerNotes) ...[
              const SizedBox(height: 8),
              _InfoRow(label: 'Catatan Anda', value: order.customerNotes!),
            ],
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
                Expanded(
                  child: Text(
                    'Pesanan Ditolak',
                    style: textTheme.titleMedium?.copyWith(
                      color: AppTheme.errorColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Alasan Penolakan:',
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimaryColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              hasReason
                  ? rejectionReason!
                  : 'Alasan penolakan belum tersedia pada data pesanan. Silakan hubungi Petugas atau Admin.',
              style: textTheme.bodyLarge?.copyWith(
                color: AppTheme.textPrimaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderTrackingTimelineCard extends StatelessWidget {
  const _OrderTrackingTimelineCard({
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
            Text('Pelacakan Status Pesanan', style: textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              deliveryMethod == DeliveryMethod.ambilSendiri
                  ? 'Alur pengambilan sendiri di toko (tanpa tahap pengantaran).'
                  : 'Alur pengantaran oleh Petugas ke lokasi Anda.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < steps.length; i++)
              _TimelineStepRow(
                label: resolveOrderStatusVisual(
                  status: steps[i],
                  deliveryMethod: deliveryMethod,
                ).label,
                isCompleted: currentIndex != -1 && i < currentIndex,
                isActive: i == currentIndex,
                isNext: currentIndex != -1 && i == currentIndex + 1,
                isLast: i == steps.length - 1,
              ),
          ],
        ),
      ),
    );
  }
}

class _TimelineStepRow extends StatelessWidget {
  const _TimelineStepRow({
    required this.label,
    required this.isCompleted,
    required this.isActive,
    required this.isNext,
    required this.isLast,
  });

  final String label;
  final bool isCompleted;
  final bool isActive;
  final bool isNext;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final Color dotColor;
    final IconData dotIcon;
    if (isCompleted) {
      dotColor = AppTheme.successColor;
      dotIcon = Icons.check_rounded;
    } else if (isActive) {
      dotColor = AppTheme.primaryColor;
      dotIcon = Icons.radio_button_checked_rounded;
    } else {
      dotColor = AppTheme.borderColor;
      dotIcon = Icons.circle;
    }

    final textTheme = Theme.of(context).textTheme;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: (isCompleted || isActive)
                        ? dotColor
                        : AppTheme.scaffoldBackgroundColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: (isCompleted || isActive)
                          ? dotColor
                          : AppTheme.borderColor,
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    dotIcon,
                    size: (isCompleted || isActive) ? 14 : 8,
                    color: (isCompleted || isActive)
                        ? Colors.white
                        : AppTheme.textSecondaryColor,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: isCompleted
                          ? AppTheme.successColor
                          : AppTheme.borderColor,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 2 : 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: textTheme.bodyLarge?.copyWith(
                        fontWeight: isActive
                            ? FontWeight.w700
                            : (isCompleted ? FontWeight.w600 : FontWeight.w400),
                        color: (isCompleted || isActive)
                            ? AppTheme.textPrimaryColor
                            : AppTheme.textSecondaryColor,
                      ),
                    ),
                  ),
                  if (isActive)
                    const _MiniTag(
                      text: 'Saat Ini',
                      foreground: AppTheme.primaryDarkColor,
                      background: AppTheme.surfaceTintSubtle,
                    )
                  else if (isNext)
                    const _MiniTag(
                      text: 'Berikutnya',
                      foreground: AppTheme.textSecondaryColor,
                      background: Color(0xFFF1F5F9),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({
    required this.text,
    required this.foreground,
    required this.background,
  });

  final String text;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 11,
          fontWeight: FontWeight.w700,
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
                  child: Text('Rincian Layanan', style: textTheme.titleLarge),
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
                _OrderItemTile(
                  item: items[i],
                  formatQty: _formatQty,
                ),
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

class _OrderItemTile extends StatelessWidget {
  const _OrderItemTile({
    required this.item,
    required this.formatQty,
  });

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
        const SizedBox(height: 6),
        Text(
          'Harga satuan: ${formatRupiah(item.unitPrice)}',
          style: textTheme.bodyMedium,
        ),
        const SizedBox(height: 2),
        Text(
          'Estimasi jumlah/berat: ${formatQty(item.estimatedQty)}',
          style: textTheme.bodyMedium,
        ),
        const SizedBox(height: 2),
        Text(
          item.actualQty != null
              ? 'Jumlah/berat aktual: ${formatQty(item.actualQty!)}'
              : 'Jumlah/berat aktual: Menunggu penimbangan Petugas',
          style: textTheme.bodyMedium?.copyWith(
            color: item.actualQty != null
                ? AppTheme.textPrimaryColor
                : AppTheme.textSecondaryColor,
            fontWeight: item.actualQty != null
                ? FontWeight.w600
                : FontWeight.w400,
          ),
        ),
      ],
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
            Text('Total Biaya', style: textTheme.titleLarge),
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
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Total Biaya Akhir', style: textTheme.titleMedium),
                      if (!hasFinal)
                        Text(
                          'Akan diperbarui setelah penimbangan/konfirmasi Petugas.',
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

class _StaffNotesCard extends StatelessWidget {
  const _StaffNotesCard({required this.staffNotes});

  final String? staffNotes;

  @override
  Widget build(BuildContext context) {
    final hasNotes = staffNotes != null && staffNotes!.trim().isNotEmpty;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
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
            const SizedBox(height: 10),
            Text(
              hasNotes ? staffNotes! : 'Belum ada catatan dari Petugas.',
              style: hasNotes ? textTheme.bodyLarge : textTheme.bodyMedium,
            ),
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
                  child: Text('Status Pembayaran', style: textTheme.titleLarge),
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
              'Pembayaran dilakukan secara tunai dan dikonfirmasi oleh Petugas (slot modul T10).',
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
                        : Icons.image_not_supported_outlined,
                    color: hasProof
                        ? AppTheme.successColor
                        : AppTheme.textSecondaryColor,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      hasProof
                          ? 'Foto bukti penyerahan telah tersedia (${formatOrderDateTime(handoverProof!.uploadedAt)}). Penampil foto terproteksi Signed URL akan terintegrasi pada modul T14.'
                          : 'Bukti penyerahan belum tersedia. Foto akan ditampilkan setelah Petugas mengunggah bukti serah terima.',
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
