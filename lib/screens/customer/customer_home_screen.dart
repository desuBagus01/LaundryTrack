import 'package:flutter/material.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/service_provider.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';
import 'package:provider/provider.dart';

/// Halaman beranda Customer (`/customer/home`) untuk melihat katalog layanan
/// laundry aktif beserta satuan dan harganya.
class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ServiceProvider>().loadActiveServices();
    });
  }

  Future<void> _refreshServices() {
    return context.read<ServiceProvider>().loadActiveServices();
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
      appBar: AppBar(
        title: const Text('Layanan Laundry'),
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
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required ServiceProvider serviceProvider,
    required List<LaundryService> activeServices,
    required String? customerName,
  }) {
    if (serviceProvider.isLoading && activeServices.isEmpty) {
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
            Text('Memuat katalog layanan...'),
          ],
        ),
      );
    }

    if (serviceProvider.hasError && activeServices.isEmpty) {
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
                    FilledButton.icon(
                      onPressed: serviceProvider.isLoading
                          ? null
                          : _refreshServices,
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
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        children: [
          _CustomerCatalogHeader(
            customerName: customerName,
            serviceCount: activeServices.length,
            onOpenOrders: () =>
                Navigator.of(context).pushNamed(AppRoutes.customerOrders),
          ),
          if (serviceProvider.hasError) ...[
            const SizedBox(height: 12),
            _InlineErrorNotice(
              message: serviceProvider.errorMessage!,
              onRetry: _refreshServices,
            ),
          ],
          const SizedBox(height: 16),
          for (var i = 0; i < activeServices.length; i++) ...[
            _CustomerServiceCard(service: activeServices[i]),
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
    required this.serviceCount,
    required this.onOpenOrders,
  });

  final String? customerName;
  final int serviceCount;
  final VoidCallback onOpenOrders;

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
                const LaundryTrackLogo(size: 52),
                const SizedBox(width: 14),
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
                      Text(
                        'Katalog Layanan Laundry',
                        style: textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pilih layanan laundry yang tersedia sesuai kebutuhan Anda ($serviceCount layanan aktif).',
                        style: textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onOpenOrders,
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Riwayat Pesanan'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerServiceCard extends StatelessWidget {
  const _CustomerServiceCard({required this.service});

  final LaundryService service;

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

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppTheme.surfaceTintSubtle,
                borderRadius: BorderRadius.circular(12),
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
                          style: textTheme.titleLarge?.copyWith(
                            color: AppTheme.primaryDarkColor,
                            fontWeight: FontWeight.w700,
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
