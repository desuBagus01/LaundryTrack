import 'package:flutter/material.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/customer_order_provider.dart';
import 'package:laundry_track/providers/service_provider.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/laundry_brand_visuals.dart';
import 'package:laundry_track/widgets/laundry_character_illustration.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';
import 'package:laundry_track/widgets/laundry_ui_components.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';
import 'package:laundry_track/widgets/order_status_badge.dart';
import 'package:provider/provider.dart';

/// Halaman beranda Customer (`/customer/home`) untuk melihat katalog layanan
/// laundry aktif beserta satuan, harga, ringkasan pesanan, dan navigasi utama.
class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryController;
  CustomerOrderProvider? _orderProvider;
  bool _hasRequestedInitialData = false;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (prefersReducedMotion(context)) {
      _entryController.value = 1.0;
    } else if (_entryController.status == AnimationStatus.dismissed) {
      _entryController.forward();
    }

    _orderProvider ??= _tryReadProvider<CustomerOrderProvider>();

    if (!_hasRequestedInitialData) {
      _hasRequestedInitialData = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<ServiceProvider>().loadActiveServices();
        final orderProv = _orderProvider;
        if (orderProv != null && !orderProv.hasLoaded && !orderProv.isLoading) {
          orderProv.loadOrders();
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
    _entryController.dispose();
    super.dispose();
  }

  Future<void> _refreshServices() async {
    await context.read<ServiceProvider>().loadActiveServices();
    final orderProv = _orderProvider;
    if (mounted && orderProv != null && !orderProv.isLoading) {
      await orderProv.refreshOrders();
    }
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
    final serviceProvider = context.watch<ServiceProvider>();
    final activeServices = serviceProvider.activeServices;
    final customerName = auth.profile?.fullName;

    return Scaffold(
      appBar: LaundryAppBar(
        title: 'Layanan Laundry',
        subtitle: 'Clean Clothes, Fresh Experience.',
        actions: [
          IconButton(
            tooltip: 'Riwayat Pesanan',
            onPressed: auth.isSubmitting
                ? null
                : () => Navigator.of(context).pushNamed(
                    AppRoutes.customerOrders,
                  ),
            icon: const Icon(Icons.receipt_long_outlined),
          ),
          IconButton(
            tooltip: 'Muat Ulang Layanan',
            onPressed: serviceProvider.isLoading ? null : _refreshServices,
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
              child: _buildBody(
                context: context,
                serviceProvider: serviceProvider,
                activeServices: activeServices,
                customerName: customerName,
                customerEmail: auth.profile?.email,
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: activeServices.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: auth.isSubmitting
                  ? null
                  : () => Navigator.pushNamed(
                      context,
                      AppRoutes.customerOrderCreate,
                    ),
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_shopping_cart_rounded),
              label: const Text('Buat Pesanan'),
            ),
      bottomNavigationBar: LaundryBottomNavigation(
        currentIndex: 0,
        items: [
          LaundryNavItem(
            label: 'Beranda',
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            onTap: () {},
          ),
          LaundryNavItem(
            label: 'Pesan',
            icon: Icons.add_circle_outline_rounded,
            activeIcon: Icons.add_circle_rounded,
            onTap: () => Navigator.of(
              context,
            ).pushNamed(AppRoutes.customerOrderCreate),
          ),
          LaundryNavItem(
            label: 'Pesanan',
            icon: Icons.receipt_long_outlined,
            activeIcon: Icons.receipt_long_rounded,
            onTap: () => Navigator.of(
              context,
            ).pushNamed(AppRoutes.customerOrders),
          ),
          LaundryNavItem(
            label: 'Tentang',
            icon: Icons.info_outline_rounded,
            activeIcon: Icons.info_rounded,
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.about),
          ),
        ],
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required ServiceProvider serviceProvider,
    required List<LaundryService> activeServices,
    required String? customerName,
    required String? customerEmail,
  }) {
    if (serviceProvider.isLoading && activeServices.isEmpty) {
      return const LaundryLoadingSkeleton(
        message: 'Memuat katalog layanan...',
      );
    }

    if (serviceProvider.hasError && activeServices.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: LaundryCard(
              withShadow: true,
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
                    'Gagal Memuat Katalog',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    serviceProvider.errorMessage ??
                        'Terjadi gangguan saat mengambil daftar layanan.',
                    style: Theme.of(context).textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  LaundryPrimaryButton(
                    label: 'Coba Lagi',
                    icon: Icons.refresh_rounded,
                    onPressed: serviceProvider.isLoading
                        ? null
                        : _refreshServices,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (activeServices.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refreshServices,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: EmptyStateWidget(
                  icon: Icons.local_laundry_service_outlined,
                  title: 'Belum Ada Layanan Tersedia',
                  description:
                      'Saat ini belum ada layanan laundry yang tersedia. Silakan periksa kembali nanti.',
                  actionLabel: 'Muat Ulang',
                  onAction: _refreshServices,
                ),
              ),
            );
          },
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refreshServices,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
        children: [
          StaggeredFadeSlide(
            animation: _entryController,
            interval: const Interval(0.0, 0.55),
            child: _CustomerCatalogHeader(
              customerName: customerName,
              customerEmail: customerEmail,
              serviceCount: activeServices.length,
              onCreateOrder: () => Navigator.of(
                context,
              ).pushNamed(AppRoutes.customerOrderCreate),
              onOpenOrders: () =>
                  Navigator.of(context).pushNamed(AppRoutes.customerOrders),
            ),
          ),
          if (_orderProvider != null) ...[
            const SizedBox(height: 14),
            ListenableBuilder(
              listenable: _orderProvider!,
              builder: (context, _) {
                final orders = _orderProvider!.orders;
                if (orders.isEmpty) {
                  return const SizedBox.shrink();
                }
                final activeCount = orders
                    .where(
                      (o) =>
                          o.order.status != OrderStatus.selesai &&
                          o.order.status != OrderStatus.ditolak,
                    )
                    .length;
                final latest = orders.first;
                return _CustomerOrderPulseCard(
                  activeCount: activeCount,
                  latestOrder: latest,
                  onTapLatest: () => Navigator.of(context).pushNamed(
                    AppRoutes.customerOrderDetail(latest.order.id),
                  ),
                );
              },
            ),
          ],
          if (serviceProvider.hasError) ...[
            const SizedBox(height: 12),
            _InlineErrorNotice(
              message: serviceProvider.errorMessage!,
              onRetry: _refreshServices,
            ),
          ],
          const SizedBox(height: 18),
          StaggeredFadeSlide(
            animation: _entryController,
            interval: const Interval(0.20, 0.72),
            child: LaundrySectionHeader(
              title: 'Katalog Layanan Laundry',
              subtitle:
                  '${activeServices.length} layanan aktif tersedia hari ini',
              icon: Icons.local_laundry_service_outlined,
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < activeServices.length; i++) ...[
            StaggeredFadeSlide(
              animation: _entryController,
              interval: Interval(
                (0.25 + i * 0.08).clamp(0.0, 0.85),
                (0.68 + i * 0.08).clamp(0.35, 1.0),
              ),
              child: _CustomerServiceCard(
                service: activeServices[i],
                onTap: () => Navigator.of(
                  context,
                ).pushNamed(AppRoutes.customerOrderCreate),
              ),
            ),
            if (i < activeServices.length - 1) const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _CustomerCatalogHeader extends StatelessWidget {
  const _CustomerCatalogHeader({
    required this.customerName,
    required this.customerEmail,
    required this.serviceCount,
    required this.onCreateOrder,
    required this.onOpenOrders,
  });

  final String? customerName;
  final String? customerEmail;
  final int serviceCount;
  final VoidCallback onCreateOrder;
  final VoidCallback onOpenOrders;

  @override
  Widget build(BuildContext context) {
    final greetingName = (customerName != null && customerName!.isNotEmpty)
        ? customerName!
        : 'Customer';
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppTheme.brandGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: AppTheme.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const LaundryTrackLogo(size: 40),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Halo, $greetingName',
                      style: textTheme.titleLarge?.copyWith(color: Colors.white),
                    ),
                    if (customerEmail != null && customerEmail!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        customerEmail!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.88),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const LaundryCharacterIllustration(
                pose: LaundryCharacterPose.carryingClothes,
                size: 84,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
            ),
            child: Text(
              'Pilih layanan laundry yang tersedia sesuai kebutuhan Anda ($serviceCount layanan aktif).',
              style: textTheme.bodySmall?.copyWith(
                color: Colors.white.withValues(alpha: 0.95),
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onOpenOrders,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.14),
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                  ),
                  icon: const Icon(Icons.receipt_long_outlined, size: 18),
                  label: const Text('Riwayat Pesanan'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CustomerOrderPulseCard extends StatelessWidget {
  const _CustomerOrderPulseCard({
    required this.activeCount,
    required this.latestOrder,
    required this.onTapLatest,
  });

  final int activeCount;
  final CustomerOrderSummary latestOrder;
  final VoidCallback onTapLatest;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final order = latestOrder.order;

    return LaundryCard(
      onTap: onTapLatest,
      withShadow: true,
      backgroundColor: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.lightBlueColor,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$activeCount pesanan aktif',
                  style: textTheme.labelSmall?.copyWith(
                    color: AppTheme.primaryDarkColor,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                'Pesanan Terbaru',
                style: textTheme.bodySmall,
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppTheme.textSecondaryColor,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatRupiah(latestOrder.displayTotal),
                      style: AppTheme.tabular(
                        textTheme.titleMedium?.copyWith(
                          color: AppTheme.primaryDarkColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      order.deliveryMethod.label,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              OrderStatusBadge(
                status: order.status,
                deliveryMethod: order.deliveryMethod,
                compact: true,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CustomerServiceCard extends StatelessWidget {
  const _CustomerServiceCard({
    required this.service,
    required this.onTap,
  });

  final LaundryService service;
  final VoidCallback onTap;

  IconData _iconForService() {
    final lowerName = service.name.toLowerCase();
    if (lowerName.contains('setrika')) {
      return Icons.iron_outlined;
    }
    if (lowerName.contains('sepatu') || lowerName.contains('tas')) {
      return Icons.cleaning_services_outlined;
    }
    if (lowerName.contains('bedcover') ||
        lowerName.contains('selimut') ||
        lowerName.contains('karpet')) {
      return Icons.bed_outlined;
    }
    if (lowerName.contains('ekspres') ||
        lowerName.contains('express') ||
        lowerName.contains('kilat')) {
      return Icons.bolt_outlined;
    }
    if (lowerName.contains('kering') || lowerName.contains('dry')) {
      return Icons.dry_cleaning_outlined;
    }
    return Icons.local_laundry_service_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasDescription =
        service.description != null && service.description!.isNotEmpty;

    return LaundryCard(
      onTap: onTap,
      withShadow: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[AppTheme.lightBlueColor, Color(0xFFD9F7F3)],
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              _iconForService(),
              color: AppTheme.primaryDarkColor,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(service.name, style: textTheme.titleMedium),
                if (hasDescription) ...[
                  const SizedBox(height: 4),
                  Text(service.description!, style: textTheme.bodyMedium),
                ],
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        formatRupiah(service.price),
                        style: AppTheme.tabular(
                          textTheme.titleLarge?.copyWith(
                            color: AppTheme.primaryDarkColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Chip(
                      label: Text('per ${service.unit}'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineErrorNotice extends StatelessWidget {
  const _InlineErrorNotice({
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
