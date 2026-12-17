import 'package:flutter/material.dart';
import 'package:laundry_track/config/supabase_config.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';
import 'package:provider/provider.dart';

/// Daftar konstanta route aplikasi LaundryTrack sesuai `docs/ARCHITECTURE.md`.
class AppRoutes {
  const AppRoutes._();

  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String about = '/about';

  static const String customerHome = '/customer/home';
  static const String customerOrderCreate = '/customer/order/create';
  static const String customerOrders = '/customer/orders';
  static const String customerOrderDetailPrefix = '/customer/orders/';

  static const String petugasOrders = '/petugas/orders';
  static const String petugasOrderDetailPrefix = '/petugas/orders/';

  static const String adminDashboard = '/admin/dashboard';
  static const String adminUsers = '/admin/users';
  static const String adminServices = '/admin/services';
  static const String adminOrders = '/admin/orders';

  static String customerOrderDetail(String orderId) =>
      '$customerOrderDetailPrefix$orderId';

  static String petugasOrderDetail(String orderId) =>
      '$petugasOrderDetailPrefix$orderId';
}

/// Konfigurasi routing dasar aplikasi untuk fondasi T01.
///
/// Halaman fitur bisnis per role (Auth, Customer, Petugas, Admin) akan
/// dihubungkan secara bertahap mulai T02 dan task berikutnya.
class AppRouter {
  const AppRouter({
    required this.supabaseInitialized,
    this.initializationError,
  });

  final bool supabaseInitialized;
  final String? initializationError;

  static const Set<String> _plannedStaticRoutes = <String>{
    AppRoutes.login,
    AppRoutes.register,
    AppRoutes.about,
    AppRoutes.customerHome,
    AppRoutes.customerOrderCreate,
    AppRoutes.customerOrders,
    AppRoutes.petugasOrders,
    AppRoutes.adminDashboard,
    AppRoutes.adminUsers,
    AppRoutes.adminServices,
    AppRoutes.adminOrders,
  };

  Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final routeName = settings.name ?? AppRoutes.splash;

    if (routeName == AppRoutes.splash) {
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => _FoundationShellScreen(
          supabaseInitialized: supabaseInitialized,
          initializationError: initializationError,
        ),
      );
    }

    if (_isPlannedRoute(routeName)) {
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => _RoutePlaceholderScreen(routeName: routeName),
      );
    }

    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => _UnknownRouteScreen(routeName: routeName),
    );
  }

  bool _isPlannedRoute(String routeName) {
    if (_plannedStaticRoutes.contains(routeName)) {
      return true;
    }
    return routeName.startsWith(AppRoutes.customerOrderDetailPrefix) ||
        routeName.startsWith(AppRoutes.petugasOrderDetailPrefix);
  }
}

class _FoundationShellScreen extends StatelessWidget {
  const _FoundationShellScreen({
    required this.supabaseInitialized,
    this.initializationError,
  });

  final bool supabaseInitialized;
  final String? initializationError;

  @override
  Widget build(BuildContext context) {
    final connectivity = context.watch<ConnectivityProvider>();
    final hasNetwork = connectivity.hasNetworkConnection;

    return Scaffold(
      appBar: AppBar(
        title: const Text('LaundryTrack'),
      ),
      body: Column(
        children: [
          const NetworkErrorBanner(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Status Fondasi Aplikasi (T01)',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        _StatusRow(
                          label: 'Konfigurasi Runtime',
                          value: SupabaseConfig.isConfigured
                              ? 'Tersedia (--dart-define)'
                              : 'Belum diisi',
                          isPositive: SupabaseConfig.isConfigured,
                        ),
                        const SizedBox(height: 8),
                        _StatusRow(
                          label: 'Inisialisasi Supabase',
                          value: supabaseInitialized
                              ? 'Berhasil diinisialisasi'
                              : (initializationError ?? 'Belum diinisialisasi'),
                          isPositive: supabaseInitialized,
                        ),
                        const SizedBox(height: 8),
                        _StatusRow(
                          label: 'Konektivitas Perangkat',
                          value: !connectivity.hasChecked
                              ? 'Memeriksa...'
                              : (hasNetwork
                                    ? 'Antarmuka jaringan aktif'
                                    : 'Tidak ada koneksi jaringan'),
                          isPositive: hasNetwork,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Catatan: status jaringan aktif menandakan Wi-Fi/seluler '
                          'perangkat tersambung, belum menjamin server Supabase '
                          'dapat dijangkau.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const EmptyStateWidget(
                  icon: Icons.local_laundry_service_outlined,
                  title: 'Fondasi LaundryTrack Siap',
                  description:
                      'Konfigurasi Supabase, tema Material 3, router dasar, '
                      'dan pemantauan konektivitas sudah aktif untuk tahap T02.',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.label,
    required this.value,
    required this.isPositive,
  });

  final String label;
  final String value;
  final bool isPositive;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          isPositive ? Icons.check_circle_outline : Icons.error_outline,
          size: 18,
          color: isPositive ? AppTheme.successColor : AppTheme.errorColor,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              text: '$label: ',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimaryColor,
              ),
              children: [
                TextSpan(
                  text: value,
                  style: const TextStyle(fontWeight: FontWeight.w400),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RoutePlaceholderScreen extends StatelessWidget {
  const _RoutePlaceholderScreen({required this.routeName});

  final String routeName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('LaundryTrack')),
      body: Column(
        children: [
          const NetworkErrorBanner(),
          Expanded(
            child: EmptyStateWidget(
              icon: Icons.route_outlined,
              title: 'Rute Terdaftar',
              description:
                  'Halaman untuk rute "$routeName" telah disiapkan pada router '
                  'dan akan diimplementasikan pada task berikutnya.',
              actionLabel: 'Kembali',
              onAction: () => Navigator.of(context).maybePop(),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnknownRouteScreen extends StatelessWidget {
  const _UnknownRouteScreen({required this.routeName});

  final String routeName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Halaman Tidak Ditemukan')),
      body: EmptyStateWidget(
        icon: Icons.search_off_rounded,
        title: 'Rute Tidak Dikenali',
        description: 'Rute "$routeName" tidak tersedia dalam aplikasi.',
        actionLabel: 'Kembali ke Beranda',
        onAction: () => Navigator.of(
          context,
        ).pushNamedAndRemoveUntil(AppRoutes.splash, (_) => false),
      ),
    );
  }
}
