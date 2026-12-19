import 'package:flutter/material.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/providers/admin_dashboard_provider.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/repositories/admin_report_repository.dart';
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

/// Halaman dashboard utama Admin (`/admin/dashboard`) untuk melihat
/// rekapitulasi jumlah pesanan per status, ringkasan pembayaran tunai
/// (`Sudah Dibayar` dan `Belum Dibayar`), serta navigasi ke modul Admin
/// (`/admin/orders`, `/admin/services`, `/admin/users`).
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    super.key,
    this.adminDashboardProvider,
  });

  final AdminDashboardProvider? adminDashboardProvider;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryController;
  AdminDashboardProvider? _provider;
  bool _ownsProvider = false;
  bool _hasRequestedInitialLoad = false;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 660),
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
        if (!provider.hasLoadedDashboard && !provider.isLoadingDashboard) {
          provider.loadDashboard();
        } else if (provider.hasLoadedDashboard &&
            !provider.isLoadingDashboard &&
            !provider.isRefreshingDashboard) {
          provider.refreshDashboard();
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
    _entryController.dispose();
    if (_ownsProvider) {
      _provider?.dispose();
    }
    super.dispose();
  }

  Future<void> _refresh() {
    return _provider!.refreshDashboard();
  }

  Future<void> _retryInitialLoad() {
    return _provider!.loadDashboard();
  }

  Future<void> _openAdminOrders() async {
    await Navigator.of(context).pushNamed(AppRoutes.adminOrders);
    if (!mounted) return;
    await _provider!.refreshDashboard();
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
    final provider = _provider!;

    return Scaffold(
      appBar: LaundryAppBar(
        title: 'Dashboard Admin',
        subtitle: 'Rekapitulasi operasional & pembayaran',
        actions: [
          ListenableBuilder(
            listenable: provider,
            builder: (context, _) {
              final isBusy =
                  provider.isLoadingDashboard || provider.isRefreshingDashboard;
              return IconButton(
                tooltip: 'Muat Ulang Dashboard',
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
                  return _buildBody(
                    context: context,
                    provider: provider,
                    adminName: auth.profile?.fullName,
                    adminEmail: auth.profile?.email,
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: LaundryBottomNavigation(
        currentIndex: 0,
        items: [
          LaundryNavItem(
            label: 'Dashboard',
            icon: Icons.dashboard_outlined,
            activeIcon: Icons.dashboard_rounded,
            onTap: () {},
          ),
          LaundryNavItem(
            label: 'Pesanan',
            icon: Icons.receipt_long_outlined,
            activeIcon: Icons.receipt_long_rounded,
            onTap: _openAdminOrders,
          ),
          LaundryNavItem(
            label: 'Layanan',
            icon: Icons.local_laundry_service_outlined,
            activeIcon: Icons.local_laundry_service_rounded,
            onTap: () => Navigator.of(
              context,
            ).pushNamed(AppRoutes.adminServices),
          ),
          LaundryNavItem(
            label: 'Akun',
            icon: Icons.group_outlined,
            activeIcon: Icons.group_rounded,
            onTap: () => Navigator.of(context).pushNamed(AppRoutes.adminUsers),
          ),
        ],
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required AdminDashboardProvider provider,
    required String? adminName,
    required String? adminEmail,
  }) {
    final summary = provider.summary;

    if (provider.isLoadingDashboard && summary == null) {
      return const LaundryLoadingSkeleton(
        message: 'Memuat ringkasan dashboard...',
      );
    }

    if (provider.hasDashboardError && summary == null) {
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
                      'Gagal Memuat Dashboard',
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      provider.dashboardErrorMessage ??
                          'Terjadi gangguan saat memuat data rekapitulasi.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: provider.isLoadingDashboard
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

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          StaggeredFadeSlide(
            animation: _entryController,
            interval: const Interval(0.0, 0.55),
            child: _AdminWelcomeCard(
              adminName: adminName,
              adminEmail: adminEmail,
              totalOrders: summary?.totalOrders ?? 0,
              onOpenOrders: _openAdminOrders,
              onOpenServices: () =>
                  Navigator.of(context).pushNamed(AppRoutes.adminServices),
              onOpenUsers: () =>
                  Navigator.of(context).pushNamed(AppRoutes.adminUsers),
            ),
          ),
          if (provider.hasDashboardError) ...[
            const SizedBox(height: 12),
            _InlineRefreshErrorNotice(
              message: provider.dashboardErrorMessage!,
              onRetry: _refresh,
            ),
          ],
          const SizedBox(height: 16),
          if (summary == null || summary.isEmpty)
            EmptyStateWidget(
              icon: Icons.analytics_outlined,
              title: 'Belum Ada Data Pesanan & Transaksi',
              description:
                  'Belum ada pesanan atau transaksi pembayaran yang tercatat di sistem. Tarik ke bawah untuk memuat ulang.',
              actionLabel: 'Buka Daftar Pesanan',
              onAction: _openAdminOrders,
            )
          else ...[
            StaggeredFadeSlide(
              animation: _entryController,
              interval: const Interval(0.18, 0.72),
              child: _PaymentSummarySection(summary: summary),
            ),
            const SizedBox(height: 16),
            StaggeredFadeSlide(
              animation: _entryController,
              interval: const Interval(0.32, 0.92),
              child: _OrderStatusSummarySection(
                summary: summary,
                onOpenOrders: _openAdminOrders,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AdminWelcomeCard extends StatelessWidget {
  const _AdminWelcomeCard({
    required this.adminName,
    required this.adminEmail,
    required this.totalOrders,
    required this.onOpenOrders,
    required this.onOpenServices,
    required this.onOpenUsers,
  });

  final String? adminName;
  final String? adminEmail;
  final int totalOrders;
  final VoidCallback onOpenOrders;
  final VoidCallback onOpenServices;
  final VoidCallback onOpenUsers;

  @override
  Widget build(BuildContext context) {
    final greetingName = (adminName != null && adminName!.isNotEmpty)
        ? adminName!
        : 'Admin';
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
                padding: const EdgeInsets.all(5),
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
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Halo, $greetingName',
                            style: textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.92),
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Admin',
                            style: textTheme.labelSmall?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Panel Pemantauan Admin',
                      style: textTheme.titleLarge?.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Total $totalOrders pesanan tercatat di sistem.',
                      style: textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                    if (adminEmail != null && adminEmail!.isNotEmpty)
                      Text(
                        adminEmail!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                  ],
                ),
              ),
              const LaundryCharacterIllustration(
                pose: LaundryCharacterPose.checkingOrder,
                size: 80,
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onOpenOrders,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppTheme.primaryDarkColor,
            ),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('Pantau Semua Pesanan'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onOpenServices,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.14),
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                  ),
                  icon: const Icon(
                    Icons.local_laundry_service_outlined,
                    size: 18,
                  ),
                  label: const Text('Kelola Layanan'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onOpenUsers,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    backgroundColor: Colors.white.withValues(alpha: 0.14),
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.35),
                    ),
                  ),
                  icon: const Icon(Icons.group_outlined, size: 18),
                  label: const Text('Kelola Akun'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PaymentSummarySection extends StatelessWidget {
  const _PaymentSummarySection({required this.summary});

  final AdminDashboardSummary summary;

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
                const Icon(
                  Icons.payments_outlined,
                  color: AppTheme.primaryDarkColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Ringkasan Pembayaran Tunai',
                    style: textTheme.titleLarge,
                  ),
                ),
                Chip(label: Text('${summary.totalTransactions} transaksi')),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Rekapitulasi berdasarkan nominal transaksi pada tabel pembayaran.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            _PaymentMetricTile(
              title: 'Sudah Dibayar',
              transactionCount: summary.paidCount,
              totalAmount: summary.paidTotalAmount,
              accentColor: AppTheme.successColor,
              backgroundColor: const Color(0xFFF0FDF4),
              icon: Icons.verified_outlined,
            ),
            const SizedBox(height: 10),
            _PaymentMetricTile(
              title: 'Belum Dibayar',
              transactionCount: summary.unpaidCount,
              totalAmount: summary.unpaidTotalAmount,
              accentColor: AppTheme.warningColor,
              backgroundColor: AppTheme.warningSurfaceColor.withValues(
                alpha: 0.45,
              ),
              icon: Icons.schedule_outlined,
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentMetricTile extends StatelessWidget {
  const _PaymentMetricTile({
    required this.title,
    required this.transactionCount,
    required this.totalAmount,
    required this.accentColor,
    required this.backgroundColor,
    required this.icon,
  });

  final String title;
  final int transactionCount;
  final double totalAmount;
  final Color accentColor;
  final Color backgroundColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accentColor.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accentColor, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.titleMedium?.copyWith(color: accentColor),
                ),
                const SizedBox(height: 2),
                Text(
                  '$transactionCount transaksi',
                  style: textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatRupiah(totalAmount),
            style: textTheme.titleLarge?.copyWith(
              color: accentColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderStatusSummarySection extends StatelessWidget {
  const _OrderStatusSummarySection({
    required this.summary,
    required this.onOpenOrders,
  });

  final AdminDashboardSummary summary;
  final VoidCallback onOpenOrders;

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
                  Icons.bar_chart_rounded,
                  color: AppTheme.primaryDarkColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Rekapitulasi Pesanan per Status',
                    style: textTheme.titleLarge,
                  ),
                ),
                Chip(label: Text('${summary.totalOrders} pesanan')),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Distribusi seluruh pesanan aktif, selesai, dan ditolak.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            for (var i = 0; i < OrderStatus.values.length; i++) ...[
              _StatusCountRow(
                status: OrderStatus.values[i],
                count: summary.countForStatus(OrderStatus.values[i]),
                totalOrders: summary.totalOrders,
              ),
              if (i < OrderStatus.values.length - 1) ...[
                const SizedBox(height: 8),
                const Divider(),
                const SizedBox(height: 8),
              ],
            ],
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onOpenOrders,
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('Lihat Daftar Lengkap Pesanan'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusCountRow extends StatelessWidget {
  const _StatusCountRow({
    required this.status,
    required this.count,
    required this.totalOrders,
  });

  final OrderStatus status;
  final int count;
  final int totalOrders;

  @override
  Widget build(BuildContext context) {
    final visual = resolveOrderStatusVisual(status: status);
    final textTheme = Theme.of(context).textTheme;
    final ratio = totalOrders > 0 ? (count / totalOrders).clamp(0.0, 1.0) : 0.0;
    final reducedMotion = prefersReducedMotion(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(visual.icon, size: 18, color: visual.foregroundColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                status.value,
                style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              constraints: const BoxConstraints(minWidth: 38),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: count > 0
                    ? visual.backgroundColor
                    : AppTheme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: count > 0
                      ? visual.foregroundColor.withValues(alpha: 0.25)
                      : AppTheme.borderColor,
                ),
              ),
              child: Text(
                '$count',
                textAlign: TextAlign.center,
                style: AppTheme.tabular(
                  TextStyle(
                    color: count > 0
                        ? visual.foregroundColor
                        : AppTheme.textSecondaryColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (count > 0) ...[
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(
                begin: reducedMotion ? ratio : 0.0,
                end: ratio,
              ),
              duration: reducedMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 480),
              curve: Curves.easeOutCubic,
              builder: (context, animatedRatio, _) {
                return LinearProgressIndicator(
                  value: animatedRatio,
                  minHeight: 5,
                  backgroundColor: AppTheme.lightBlueColor,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    visual.foregroundColor,
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _InlineRefreshErrorNotice extends StatelessWidget {
  const _InlineRefreshErrorNotice({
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
