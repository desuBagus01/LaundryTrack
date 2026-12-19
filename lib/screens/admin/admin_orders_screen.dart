import 'package:flutter/material.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/order_item.dart';
import 'package:laundry_track/models/payment.dart';
import 'package:laundry_track/providers/admin_dashboard_provider.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/handover_proof_provider.dart';
import 'package:laundry_track/repositories/admin_report_repository.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/handover_proof_viewer.dart';
import 'package:laundry_track/widgets/laundry_brand_visuals.dart';
import 'package:laundry_track/widgets/laundry_character_illustration.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';
import 'package:laundry_track/widgets/laundry_ui_components.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';
import 'package:laundry_track/widgets/order_status_badge.dart';
import 'package:provider/provider.dart';

/// Halaman pemantauan seluruh pesanan & transaksi untuk Admin (`/admin/orders`).
///
/// Admin hanya dapat memantau daftar/detail pesanan, melihat status pembayaran
/// (T10) & bukti penyerahan via Signed URL (T14), serta menghapus pesanan
/// kosong berstatus `Menunggu Konfirmasi` sesuai PRD 7.2.
///
/// Admin tidak memiliki aksi perubahan status operasional, penolakan,
/// penimbangan, catatan petugas, maupun konfirmasi/ubah pembayaran.
class AdminOrdersScreen extends StatefulWidget {
  const AdminOrdersScreen({
    super.key,
    this.adminDashboardProvider,
    this.handoverProofProvider,
  });

  final AdminDashboardProvider? adminDashboardProvider;
  final HandoverProofProvider? handoverProofProvider;

  @override
  State<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends State<AdminOrdersScreen> {
  static const List<OrderStatus?> _filterOptions = <OrderStatus?>[
    null,
    ...OrderStatus.values,
  ];

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  AdminDashboardProvider? _provider;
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
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final provider = _provider!;
        if (!provider.hasLoadedOrders && !provider.isLoadingOrders) {
          provider.loadOrders();
        } else if (provider.hasLoadedOrders &&
            !provider.isLoadingOrders &&
            !provider.isRefreshingOrders) {
          provider.refreshOrders();
        }
      });
    }
  }

  ({AdminDashboardProvider provider, bool owns}) _resolveProvider() {
    if (widget.adminDashboardProvider != null) {
      return (provider: widget.adminDashboardProvider!, owns: false);
    }
    try {
      return (provider: context.read<AdminDashboardProvider>(), owns: false);
    } on ProviderNotFoundException {
      if (_provider != null && _ownsProvider) {
        return (provider: _provider!, owns: true);
      }
      return (
        provider: AdminDashboardProvider(
          repository: SupabaseAdminReportRepository(),
        ),
        owns: true,
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (_ownsProvider) {
      _provider?.dispose();
    }
    super.dispose();
  }

  Future<void> _refresh() {
    return _provider!.refreshOrders();
  }

  Future<void> _retryInitialLoad() {
    return _provider!.loadOrders();
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    await auth.signOut();
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  Future<void> _openOrderDetail(AdminOrderSummary summary) async {
    await Navigator.of(context).push<void>(
      LaundryPageTransition.route<void>(
        builder: (_) => _AdminOrderDetailPage(
          orderId: summary.order.id,
          provider: _provider!,
          handoverProofProvider: widget.handoverProofProvider,
        ),
      ),
    );
  }

  Future<void> _confirmAndDeleteEmptyOrder(String orderId) async {
    final provider = _provider!;
    if (provider.isDeletingOrder) return;

    final confirmed = await showDeleteEmptyOrderDialog(context);
    if (!mounted || !confirmed) return;

    final deleted = await provider.deleteEmptyOrder(orderId);
    if (!mounted) return;

    final message = deleted
        ? (provider.actionSuccessMessage ?? 'Pesanan kosong berhasil dihapus.')
        : (provider.actionErrorMessage ?? 'Gagal menghapus pesanan kosong.');
    _showSnackBar(message, isError: !deleted);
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
    final auth = context.watch<AuthProvider>();
    final provider = _provider!;

    return Scaffold(
      appBar: LaundryAppBar(
        title: 'Pemantauan Pesanan',
        subtitle: 'Pantau seluruh pesanan & pembayaran',
        actions: [
          ListenableBuilder(
            listenable: provider,
            builder: (context, _) {
              final isBusy =
                  provider.isLoadingOrders || provider.isRefreshingOrders;
              return IconButton(
                tooltip: 'Muat Ulang Pesanan',
                onPressed: isBusy ? null : _refresh,
                icon: const Icon(Icons.refresh_rounded),
              );
            },
          ),
          IconButton(
            tooltip: 'Tentang Aplikasi',
            onPressed: auth.isSubmitting
                ? null
                : () => Navigator.of(context).pushNamed(AppRoutes.about),
            icon: const Icon(Icons.info_outline_rounded),
          ),
          IconButton(
            tooltip: 'Keluar',
            onPressed: auth.isSubmitting ? null : _logout,
            icon: const Icon(Icons.logout_rounded),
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
                  return _buildBody(context: context, provider: provider);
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
    required AdminDashboardProvider provider,
  }) {
    final allOrders = provider.orders;
    final query = _searchQuery.trim().toLowerCase();
    final filteredOrders = query.isEmpty
        ? provider.filteredOrders
        : provider.filteredOrders.where((summary) {
            final idMatch = summary.order.id.toLowerCase().contains(query);
            final nameMatch = (summary.customer?.fullName ?? '')
                .toLowerCase()
                .contains(query);
            return idMatch || nameMatch;
          }).toList();
    final reducedMotion = prefersReducedMotion(context);

    if (provider.isLoadingOrders && allOrders.isEmpty) {
      return const LaundryLoadingSkeleton(
        message: 'Memuat daftar pesanan...',
      );
    }

    if (provider.hasOrdersError && allOrders.isEmpty) {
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
                      'Gagal Memuat Pesanan',
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      provider.ordersErrorMessage ??
                          'Terjadi gangguan saat memuat seluruh pesanan.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: provider.isLoadingOrders
                          ? null
                          : _retryInitialLoad,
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

    if (allOrders.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refresh,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: EmptyStateWidget(
                  icon: Icons.receipt_long_outlined,
                  title: 'Belum Ada Pesanan Masuk',
                  description:
                      'Saat ini belum ada pesanan laundry yang tercatat di sistem.',
                  actionLabel: 'Muat Ulang',
                  onAction: _refresh,
                ),
              ),
            );
          },
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _AdminOrdersHeaderCard(totalCount: allOrders.length),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _searchQuery = value),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Cari ID pesanan atau nama customer...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      tooltip: 'Hapus pencarian',
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(Icons.close_rounded),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          _AdminOrderFilterBar(
            options: _filterOptions,
            selected: provider.selectedStatusFilter,
            onSelected: provider.filterOrders,
          ),
          if (provider.hasOrdersError) ...[
            const SizedBox(height: 12),
            _InlineErrorBanner(
              message: provider.ordersErrorMessage!,
              onRetry: _refresh,
            ),
          ],
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: reducedMotion
                ? Duration.zero
                : const Duration(milliseconds: 220),
            child: filteredOrders.isEmpty
                ? EmptyStateWidget(
                    key: const ValueKey<String>('admin-orders-filter-empty'),
                    icon: Icons.filter_list_off_rounded,
                    title: 'Tidak Ada Pesanan pada Filter Ini',
                    description:
                        'Belum ada pesanan yang cocok dengan filter atau kata kunci pencarian.',
                    actionLabel: 'Tampilkan Semua',
                    onAction: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                      provider.filterOrders(null);
                    },
                  )
                : Column(
                    key: ValueKey<String>(
                      'admin-orders-${provider.selectedStatusFilter?.value ?? "all"}-$query-${filteredOrders.length}',
                    ),
                    children: [
                      for (var i = 0; i < filteredOrders.length; i++) ...[
                        _AdminOrderCard(
                          summary: filteredOrders[i],
                          isDeletingThis:
                              provider.isDeletingOrder &&
                              provider.deletingOrderId ==
                                  filteredOrders[i].order.id,
                          isAnyDeleting: provider.isDeletingOrder,
                          onTap: () => _openOrderDetail(filteredOrders[i]),
                          onDeletePressed:
                              filteredOrders[i].canDeleteEmptyOrder
                              ? () => _confirmAndDeleteEmptyOrder(
                                  filteredOrders[i].order.id,
                                )
                              : null,
                        ),
                        if (i < filteredOrders.length - 1)
                          const SizedBox(height: 12),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// Dialog konfirmasi standar sebelum Admin menghapus pesanan kosong
/// `Menunggu Konfirmasi` sesuai PRD 7.2.
Future<bool> showDeleteEmptyOrderDialog(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: const Text('Hapus Pesanan Kosong?'),
        content: const Text(
          'Apakah Anda yakin ingin menghapus pesanan kosong ini? '
          'Pesanan yang dihapus tidak dapat dikembalikan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.errorColor),
            child: const Text('Hapus Pesanan'),
          ),
        ],
      );
    },
  );
  return confirmed ?? false;
}

class _AdminOrdersHeaderCard extends StatelessWidget {
  const _AdminOrdersHeaderCard({required this.totalCount});

  final int totalCount;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppTheme.brandGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const LaundryTrackLogo(size: 38),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Semua Pesanan & Transaksi',
                  style: textTheme.titleLarge?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  'Total $totalCount pesanan. Pemantauan bersifat read-only kecuali hapus pesanan kosong Menunggu Konfirmasi.',
                  style: textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const LaundryCharacterIllustration(
            pose: LaundryCharacterPose.checkingOrder,
            size: 72,
          ),
        ],
      ),
    );
  }
}

class _AdminOrderFilterBar extends StatelessWidget {
  const _AdminOrderFilterBar({
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final List<OrderStatus?> options;
  final OrderStatus? selected;
  final ValueChanged<OrderStatus?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options.map((status) {
          final isSelected = selected == status;
          final label = status == null ? 'Semua' : status.value;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(label),
              selected: isSelected,
              selectedColor: AppTheme.primaryColor,
              labelStyle: TextStyle(
                color: isSelected ? Colors.white : AppTheme.primaryDarkColor,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
              onSelected: (_) => onSelected(status),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _AdminOrderCard extends StatelessWidget {
  const _AdminOrderCard({
    required this.summary,
    required this.isDeletingThis,
    required this.isAnyDeleting,
    required this.onTap,
    this.onDeletePressed,
  });

  final AdminOrderSummary summary;
  final bool isDeletingThis;
  final bool isAnyDeleting;
  final VoidCallback onTap;
  final VoidCallback? onDeletePressed;

  String _shortOrderId(String id) {
    final normalized = id.trim();
    if (normalized.length <= 8) return normalized.toUpperCase();
    return normalized.substring(0, 8).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final order = summary.order;
    final customerName = summary.customer?.fullName ?? 'Customer';
    final payment = summary.payment;
    final isPaid = payment?.isPaid ?? false;
    final paymentLabel =
        payment?.status.value ?? PaymentStatus.belumDibayar.value;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pesanan #${_shortOrderId(order.id)}',
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          customerName,
                          style: textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatOrderDateTime(order.createdAt),
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 185),
                    child: OrderStatusBadge(
                      status: order.status,
                      deliveryMethod: order.deliveryMethod,
                      compact: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    order.deliveryMethod == DeliveryMethod.diantarPetugas
                        ? Icons.local_shipping_outlined
                        : Icons.storefront_outlined,
                    size: 16,
                    color: AppTheme.textSecondaryColor,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      order.deliveryMethod.label,
                      style: textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(
                    Icons.local_laundry_service_outlined,
                    size: 16,
                    color: AppTheme.textSecondaryColor,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      summary.itemCount == 0
                          ? '0 item (pesanan kosong)'
                          : '${summary.itemCount} item layanan',
                      style: textTheme.bodyMedium?.copyWith(
                        color: summary.itemCount == 0
                            ? AppTheme.warningColor
                            : AppTheme.textSecondaryColor,
                        fontWeight: summary.itemCount == 0
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          summary.hasFinalTotal
                              ? 'Total Akhir'
                              : 'Estimasi Total',
                          style: textTheme.bodySmall?.copyWith(
                            color: AppTheme.textSecondaryColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          formatRupiah(summary.displayTotal),
                          style: textTheme.titleMedium?.copyWith(
                            color: AppTheme.primaryDarkColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _AdminPaymentChip(label: paymentLabel, isPaid: isPaid),
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textSecondaryColor,
                  ),
                ],
              ),
              if (onDeletePressed != null) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: isAnyDeleting ? null : onDeletePressed,
                  icon: isDeletingThis
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.delete_outline_rounded, size: 18),
                  label: Text(
                    isDeletingThis ? 'Menghapus...' : 'Hapus Pesanan Kosong',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.errorColor,
                    side: BorderSide(
                      color: AppTheme.errorColor.withValues(alpha: 0.45),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminPaymentChip extends StatelessWidget {
  const _AdminPaymentChip({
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

class _AdminOrderDetailPage extends StatefulWidget {
  const _AdminOrderDetailPage({
    required this.orderId,
    required this.provider,
    this.handoverProofProvider,
  });

  final String orderId;
  final AdminDashboardProvider provider;
  final HandoverProofProvider? handoverProofProvider;

  @override
  State<_AdminOrderDetailPage> createState() => _AdminOrderDetailPageState();
}

class _AdminOrderDetailPageState extends State<_AdminOrderDetailPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.provider.loadOrderDetail(widget.orderId);
    });
  }

  Future<void> _reload() {
    return widget.provider.loadOrderDetail(widget.orderId);
  }

  Future<void> _deleteCurrentEmptyOrder() async {
    if (widget.provider.isDeletingOrder) return;
    final confirmed = await showDeleteEmptyOrderDialog(context);
    if (!mounted || !confirmed) return;

    final deleted = await widget.provider.deleteEmptyOrder(widget.orderId);
    if (!mounted) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    final message = deleted
        ? (widget.provider.actionSuccessMessage ??
              'Pesanan kosong berhasil dihapus.')
        : (widget.provider.actionErrorMessage ??
              'Gagal menghapus pesanan kosong.');
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: deleted
              ? AppTheme.successColor
              : AppTheme.errorColor,
        ),
      );

    if (deleted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Pesanan (Admin)'),
        actions: [
          ListenableBuilder(
            listenable: provider,
            builder: (context, _) {
              return IconButton(
                tooltip: 'Muat Ulang Detail',
                onPressed: provider.isLoadingDetail ? null : _reload,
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
                builder: (context, _) => _buildDetailBody(context, provider),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailBody(
    BuildContext context,
    AdminDashboardProvider provider,
  ) {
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
                      onPressed: provider.isLoadingDetail ? null : _reload,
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
            'Data pesanan tidak ditemukan atau sudah dihapus sebelumnya.',
        actionLabel: 'Kembali',
        onAction: () => Navigator.of(context).maybePop(),
      );
    }

    final order = detail.order;

    return RefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _AdminCustomerCard(customer: detail.customer, order: order),
          const SizedBox(height: 14),
          _AdminOrderInfoCard(order: order),
          if (order.status == OrderStatus.ditolak) ...[
            const SizedBox(height: 14),
            _AdminRejectionCard(rejectionReason: order.rejectionReason),
          ],
          const SizedBox(height: 14),
          _AdminOrderItemsCard(items: detail.items, order: order),
          const SizedBox(height: 14),
          _AdminPaymentReadOnlyCard(
            payment: detail.payment,
            fallbackAmount: detail.effectiveTotal,
          ),
          const SizedBox(height: 14),
          // Bukti penyerahan read-only menggunakan mekanisme Signed URL dari T14.
          HandoverProofViewer(
            orderId: order.id,
            hasProofHint: detail.hasHandoverProof,
            uploadedAtHint: detail.handoverProof?.uploadedAt,
            provider: widget.handoverProofProvider,
          ),
          if (detail.canDeleteEmptyOrder) ...[
            const SizedBox(height: 16),
            _DeleteEmptyOrderCard(
              isDeleting:
                  provider.isDeletingOrder &&
                  provider.deletingOrderId == order.id,
              onDeletePressed: _deleteCurrentEmptyOrder,
            ),
          ],
        ],
      ),
    );
  }
}

class _AdminCustomerCard extends StatelessWidget {
  const _AdminCustomerCard({
    required this.customer,
    required this.order,
  });

  final AdminCustomerInfo? customer;
  final Order order;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Informasi Customer', style: textTheme.titleLarge),
            const SizedBox(height: 10),
            _DetailInfoRow(
              label: 'Nama',
              value: customer?.fullName ?? 'Customer',
            ),
            if (customer?.email != null) ...[
              const SizedBox(height: 6),
              _DetailInfoRow(label: 'Email', value: customer!.email!),
            ],
            if (customer?.phone != null) ...[
              const SizedBox(height: 6),
              _DetailInfoRow(label: 'Telepon', value: customer!.phone!),
            ],
            const SizedBox(height: 6),
            _DetailInfoRow(label: 'ID Customer', value: order.customerId),
          ],
        ),
      ),
    );
  }
}

class _AdminOrderInfoCard extends StatelessWidget {
  const _AdminOrderInfoCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasAddress = order.address != null && order.address!.isNotEmpty;
    final hasCustomerNotes =
        order.customerNotes != null && order.customerNotes!.isNotEmpty;
    final hasStaffNotes =
        order.staffNotes != null && order.staffNotes!.isNotEmpty;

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
            const SizedBox(height: 12),
            _DetailInfoRow(label: 'ID Pesanan', value: order.id),
            const SizedBox(height: 6),
            _DetailInfoRow(
              label: 'Tanggal Pesan',
              value: formatOrderDateTime(order.createdAt),
            ),
            const SizedBox(height: 6),
            _DetailInfoRow(
              label: 'Metode Layanan',
              value: order.deliveryMethod.label,
            ),
            if (hasAddress) ...[
              const SizedBox(height: 6),
              _DetailInfoRow(label: 'Alamat', value: order.address!),
            ],
            if (hasCustomerNotes) ...[
              const SizedBox(height: 6),
              _DetailInfoRow(
                label: 'Catatan Customer',
                value: order.customerNotes!,
              ),
            ],
            const SizedBox(height: 6),
            _DetailInfoRow(
              label: 'Catatan Petugas',
              value: hasStaffNotes
                  ? order.staffNotes!
                  : 'Belum ada catatan dari Petugas.',
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminRejectionCard extends StatelessWidget {
  const _AdminRejectionCard({required this.rejectionReason});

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
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  'Alasan Penolakan (Riwayat Disimpan)',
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
                  ? rejectionReason!
                  : 'Alasan penolakan belum tercatat.',
              style: textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminOrderItemsCard extends StatelessWidget {
  const _AdminOrderItemsCard({
    required this.items,
    required this.order,
  });

  final List<OrderItem> items;
  final Order order;

  String _formatQty(double qty) {
    if (qty == qty.truncateToDouble()) {
      return qty.toInt().toString();
    }
    return qty.toString();
  }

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
            Row(
              children: [
                Expanded(
                  child: Text('Item Layanan', style: textTheme.titleLarge),
                ),
                Chip(label: Text('${items.length} item')),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.warningSurfaceColor.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Pesanan ini belum memiliki item layanan (pesanan kosong).',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppTheme.textPrimaryColor,
                  ),
                ),
              )
            else
              for (var i = 0; i < items.length; i++) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            items[i].serviceName,
                            style: textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Harga satuan: ${formatRupiah(items[i].unitPrice)}',
                            style: textTheme.bodyMedium,
                          ),
                          Text(
                            'Estimasi: ${_formatQty(items[i].estimatedQty)}'
                            '${items[i].actualQty != null ? ' • Aktual: ${_formatQty(items[i].actualQty!)}' : ''}',
                            style: textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      formatRupiah(items[i].subtotal),
                      style: textTheme.titleMedium?.copyWith(
                        color: AppTheme.primaryDarkColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                if (i < items.length - 1) ...[
                  const SizedBox(height: 10),
                  const Divider(),
                  const SizedBox(height: 10),
                ],
              ],
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 10),
            _DetailInfoRow(
              label: 'Estimasi Total',
              value: formatRupiah(order.estimatedTotal),
            ),
            const SizedBox(height: 6),
            _DetailInfoRow(
              label: 'Total Akhir',
              value: hasFinal
                  ? formatRupiah(order.finalTotal!)
                  : 'Belum tersedia',
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminPaymentReadOnlyCard extends StatelessWidget {
  const _AdminPaymentReadOnlyCard({
    required this.payment,
    required this.fallbackAmount,
  });

  final Payment? payment;
  final double fallbackAmount;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isPaid = payment?.isPaid ?? false;
    final statusLabel =
        payment?.status.value ?? PaymentStatus.belumDibayar.value;
    final methodLabel = payment?.method.label ?? PaymentMethod.tunai.label;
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
                  child: Text(
                    'Informasi Pembayaran',
                    style: textTheme.titleLarge,
                  ),
                ),
                _AdminPaymentChip(label: statusLabel, isPaid: isPaid),
              ],
            ),
            const SizedBox(height: 12),
            _DetailInfoRow(label: 'Metode', value: methodLabel),
            const SizedBox(height: 6),
            _DetailInfoRow(
              label: 'Nominal',
              value: formatRupiah(displayAmount),
            ),
            if (isPaid && payment?.confirmedAt != null) ...[
              const SizedBox(height: 6),
              _DetailInfoRow(
                label: 'Waktu Konfirmasi',
                value: formatOrderDateTime(payment!.confirmedAt),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              'Admin hanya dapat memantau status dan nominal pembayaran dari database.',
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

class _DeleteEmptyOrderCard extends StatelessWidget {
  const _DeleteEmptyOrderCard({
    required this.isDeleting,
    required this.onDeletePressed,
  });

  final bool isDeleting;
  final VoidCallback onDeletePressed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      color: AppTheme.errorSurfaceColor.withValues(alpha: 0.55),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: AppTheme.errorColor.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pembersihan Pesanan Kosong (PRD 7.2)',
              style: textTheme.titleMedium?.copyWith(
                color: AppTheme.errorColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Pesanan ini berstatus Menunggu Konfirmasi dan tidak memiliki item layanan sehingga dapat dihapus oleh Admin.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: isDeleting ? null : onDeletePressed,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.errorColor,
              ),
              icon: isDeleting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.delete_outline_rounded),
              label: Text(
                isDeleting ? 'Menghapus...' : 'Hapus Pesanan Kosong',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  const _DetailInfoRow({required this.label, required this.value});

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

class _InlineErrorBanner extends StatelessWidget {
  const _InlineErrorBanner({
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.errorSurfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.errorColor.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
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
          TextButton(
            onPressed: onRetry,
            child: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}
