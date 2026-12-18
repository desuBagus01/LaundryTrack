import 'package:flutter/material.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/customer_order_provider.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';
import 'package:laundry_track/widgets/order_status_badge.dart';
import 'package:provider/provider.dart';

/// Halaman riwayat pesanan milik Customer (`/customer/orders`).
///
/// Menampilkan daftar pesanan milik Customer yang sedang login, filter status,
/// pull-to-refresh, serta navigasi ke detail pesanan (`/customer/orders/:id`).
class CustomerOrdersScreen extends StatefulWidget {
  const CustomerOrdersScreen({
    super.key,
    this.customerOrderProvider,
  });

  final CustomerOrderProvider? customerOrderProvider;

  @override
  State<CustomerOrdersScreen> createState() => _CustomerOrdersScreenState();
}

class _CustomerOrdersScreenState extends State<CustomerOrdersScreen> {
  static const List<OrderStatus?> _filterOptions = <OrderStatus?>[
    null,
    OrderStatus.menungguKonfirmasi,
    OrderStatus.sedangDiproses,
    OrderStatus.selesai,
    OrderStatus.ditolak,
  ];

  CustomerOrderProvider? _orderProvider;
  bool _ownsOrderProvider = false;
  bool _hasRequestedInitialLoad = false;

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

    if (!_hasRequestedInitialLoad) {
      _hasRequestedInitialLoad = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final provider = _orderProvider!;
        if (!provider.hasLoaded && !provider.isLoading) {
          provider.loadOrders();
        } else if (provider.hasLoaded &&
            !provider.isLoading &&
            !provider.isRefreshing) {
          provider.refreshOrders();
        }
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

  Future<void> _refresh() {
    return _orderProvider!.refreshOrders();
  }

  Future<void> _retryInitialLoad() {
    return _orderProvider!.loadOrders();
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    await auth.signOut();
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final orderProvider = _orderProvider!;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Pesanan'),
        actions: [
          IconButton(
            tooltip: 'Muat Ulang Pesanan',
            onPressed: orderProvider.isLoading || orderProvider.isRefreshing
                ? null
                : _refresh,
            icon: const Icon(Icons.refresh_rounded),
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
                listenable: orderProvider,
                builder: (context, _) {
                  return _buildBody(
                    context: context,
                    provider: orderProvider,
                    customerName: auth.profile?.fullName,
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
    final allOrders = provider.orders;
    final filteredOrders = provider.filteredOrders;

    if (provider.isLoading && allOrders.isEmpty) {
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
            Text('Memuat riwayat pesanan...'),
          ],
        ),
      );
    }

    if (provider.hasError && allOrders.isEmpty) {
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
                      'Gagal Memuat Riwayat',
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      provider.errorMessage ??
                          'Terjadi gangguan saat memuat riwayat pesanan Anda.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: provider.isLoading ? null : _retryInitialLoad,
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
                  title: 'Belum Ada Pesanan',
                  description:
                      'Anda belum memiliki riwayat pesanan laundry. Silakan lihat katalog layanan atau buat pesanan baru.',
                  actionLabel: 'Buat Pesanan',
                  onAction: () async {
                    await Navigator.of(
                      context,
                    ).pushNamed(AppRoutes.customerOrderCreate);
                    if (!context.mounted) return;
                    await _refresh();
                  },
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
          _OrdersHeaderCard(
            customerName: customerName,
            totalCount: allOrders.length,
            onCreateOrder: () => Navigator.of(
              context,
            ).pushNamed(AppRoutes.customerOrderCreate),
            onOpenCatalog: () {
              final navigator = Navigator.of(context);
              if (navigator.canPop()) {
                navigator.pop();
              } else {
                navigator.pushReplacementNamed(AppRoutes.customerHome);
              }
            },
          ),
          const SizedBox(height: 12),
          _OrderFilterBar(
            options: _filterOptions,
            selected: provider.selectedStatusFilter,
            onSelected: provider.filterOrders,
          ),
          if (provider.hasError) ...[
            const SizedBox(height: 12),
            _RefreshErrorBanner(
              message: provider.errorMessage!,
              onRetry: _refresh,
            ),
          ],
          const SizedBox(height: 14),
          if (filteredOrders.isEmpty)
            EmptyStateWidget(
              icon: Icons.filter_list_off_rounded,
              title: 'Tidak Ada Pesanan pada Filter Ini',
              description:
                  'Belum ada pesanan dengan status yang dipilih. Tampilkan semua pesanan untuk melihat riwayat lengkap.',
              actionLabel: 'Tampilkan Semua',
              onAction: () => provider.filterOrders(null),
            )
          else
            for (var i = 0; i < filteredOrders.length; i++) ...[
              _CustomerOrderCard(
                summary: filteredOrders[i],
                onTap: () => Navigator.of(context).pushNamed(
                  AppRoutes.customerOrderDetail(filteredOrders[i].order.id),
                ),
              ),
              if (i < filteredOrders.length - 1) const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _OrdersHeaderCard extends StatelessWidget {
  const _OrdersHeaderCard({
    required this.customerName,
    required this.totalCount,
    required this.onCreateOrder,
    required this.onOpenCatalog,
  });

  final String? customerName;
  final int totalCount;
  final VoidCallback onCreateOrder;
  final VoidCallback onOpenCatalog;

  @override
  Widget build(BuildContext context) {
    final greetingName = (customerName != null && customerName!.isNotEmpty)
        ? customerName!
        : 'Customer';
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const LaundryTrackLogo(size: 48),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Halo, $greetingName',
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppTheme.primaryDarkColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text('Riwayat Pesanan Saya', style: textTheme.titleLarge),
                      const SizedBox(height: 2),
                      Text(
                        'Total $totalCount pesanan tercatat di akun Anda.',
                        style: textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onOpenCatalog,
                    icon: const Icon(Icons.local_laundry_service_outlined, size: 18),
                    label: const Text('Layanan'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onCreateOrder,
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Buat Pesanan'),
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

class _OrderFilterBar extends StatelessWidget {
  const _OrderFilterBar({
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
              onSelected: (_) => onSelected(status),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _CustomerOrderCard extends StatelessWidget {
  const _CustomerOrderCard({
    required this.summary,
    required this.onTap,
  });

  final CustomerOrderSummary summary;
  final VoidCallback onTap;

  String _shortOrderId(String id) {
    final normalized = id.trim();
    if (normalized.length <= 8) return normalized.toUpperCase();
    return normalized.substring(0, 8).toUpperCase();
  }

  String _buildItemsLabel() {
    if (summary.itemCount == 0) {
      return 'Belum ada item layanan';
    }
    if (summary.serviceNames.isEmpty) {
      return '${summary.itemCount} item layanan';
    }
    final preview = summary.serviceNames.take(2).join(', ');
    final extra = summary.serviceNames.length > 2
        ? ' +${summary.serviceNames.length - 2} lainnya'
        : '';
    return '${summary.itemCount} item ($preview$extra)';
  }

  @override
  Widget build(BuildContext context) {
    final order = summary.order;
    final textTheme = Theme.of(context).textTheme;
    final payment = summary.payment;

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
                          formatOrderDateTime(order.createdAt),
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 190),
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
                      _buildItemsLabel(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium,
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
                  if (payment != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: payment.isPaid
                            ? const Color(0xFFDCFCE7)
                            : AppTheme.warningSurfaceColor,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        payment.status,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: payment.isPaid
                              ? AppTheme.successColor
                              : AppTheme.warningColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppTheme.textSecondaryColor,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RefreshErrorBanner extends StatelessWidget {
  const _RefreshErrorBanner({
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
