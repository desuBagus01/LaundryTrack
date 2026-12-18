import 'package:flutter/material.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/screens/admin/admin_services_screen.dart';
import 'package:laundry_track/screens/admin/admin_users_screen.dart';
import 'package:laundry_track/screens/auth/login_screen.dart';
import 'package:laundry_track/screens/auth/register_screen.dart';
import 'package:laundry_track/screens/auth/splash_screen.dart';
import 'package:laundry_track/screens/common/about_screen.dart';
import 'package:laundry_track/screens/customer/create_order_screen.dart';
import 'package:laundry_track/screens/customer/customer_home_screen.dart';
import 'package:laundry_track/screens/customer/customer_order_detail_screen.dart';
import 'package:laundry_track/screens/customer/customer_orders_screen.dart';
import 'package:laundry_track/screens/petugas/petugas_order_detail_screen.dart';
import 'package:laundry_track/screens/petugas/petugas_orders_screen.dart';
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

  static const String customerRoot = '/customer';
  static const String customerHome = '/customer/home';
  static const String customerOrderCreate = '/customer/order/create';
  static const String customerOrders = '/customer/orders';
  static const String customerOrderDetailPrefix = '/customer/orders/';

  static const String petugasRoot = '/petugas';
  static const String petugasOrders = '/petugas/orders';
  static const String petugasOrderDetailPrefix = '/petugas/orders/';

  static const String adminRoot = '/admin';
  static const String adminDashboard = '/admin/dashboard';
  static const String adminUsers = '/admin/users';
  static const String adminServices = '/admin/services';
  static const String adminOrders = '/admin/orders';

  static String customerOrderDetail(String orderId) =>
      '$customerOrderDetailPrefix$orderId';

  static String petugasOrderDetail(String orderId) =>
      '$petugasOrderDetailPrefix$orderId';

  /// Mengembalikan route beranda utama untuk masing-masing role.
  static String homeForRole(UserRole role) {
    switch (role) {
      case UserRole.customer:
        return customerHome;
      case UserRole.petugas:
        return petugasOrders;
      case UserRole.admin:
        return adminDashboard;
    }
  }

  /// Menormalisasi alias prefix role ke route beranda resmi.
  static String normalize(String routeName) {
    switch (routeName) {
      case customerRoot:
        return customerHome;
      case petugasRoot:
      case '$petugasRoot/':
      case '$petugasOrders/':
        return petugasOrders;
      case adminRoot:
        return adminDashboard;
      default:
        return routeName;
    }
  }
}

/// Konfigurasi routing aplikasi LaundryTrack beserta Route Guard berbasis role.
class AppRouter {
  const AppRouter({
    required this.authProvider,
  });

  final AuthProvider authProvider;

  static const Set<String> _publicRoutes = <String>{
    AppRoutes.login,
    AppRoutes.register,
    AppRoutes.about,
  };

  static const Set<String> _plannedRoleRoutes = <String>{
    AppRoutes.customerHome,
    AppRoutes.customerOrderCreate,
    AppRoutes.customerOrders,
    AppRoutes.petugasOrders,
    AppRoutes.adminDashboard,
    AppRoutes.adminUsers,
    AppRoutes.adminServices,
    AppRoutes.adminOrders,
  };

  /// Menentukan route tujuan yang sah berdasarkan status autentikasi dan role
  /// pengguna saat ini untuk mencegah akses lintas-role maupun redirect loop.
  static String resolveGuardedRoute({
    required String requestedRoute,
    required AuthProvider auth,
  }) {
    final normalized = AppRoutes.normalize(requestedRoute);

    if (normalized == AppRoutes.splash) {
      return AppRoutes.splash;
    }

    if (auth.status == AuthStatus.initial || auth.status == AuthStatus.loading) {
      if (_publicRoutes.contains(normalized)) {
        return normalized;
      }
      return AppRoutes.splash;
    }

    if (!auth.isAuthenticated) {
      if (_publicRoutes.contains(normalized)) {
        return normalized;
      }
      return AppRoutes.login;
    }

    final role = auth.currentRole!;
    if (normalized == AppRoutes.about) {
      return AppRoutes.about;
    }

    if (normalized == AppRoutes.login || normalized == AppRoutes.register) {
      return AppRoutes.homeForRole(role);
    }

    if (isRouteAllowedForRole(normalized, role)) {
      return normalized;
    }

    return AppRoutes.homeForRole(role);
  }

  /// Memeriksa apakah [routeName] termasuk dalam grup route milik [role].
  static bool isRouteAllowedForRole(String routeName, UserRole role) {
    final normalized = AppRoutes.normalize(routeName);
    switch (role) {
      case UserRole.customer:
        return normalized.startsWith('${AppRoutes.customerRoot}/');
      case UserRole.petugas:
        return normalized.startsWith('${AppRoutes.petugasRoot}/');
      case UserRole.admin:
        return normalized.startsWith('${AppRoutes.adminRoot}/');
    }
  }

  Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final requested = settings.name ?? AppRoutes.splash;
    final resolved = resolveGuardedRoute(
      requestedRoute: requested,
      auth: authProvider,
    );

    final effectiveSettings = resolved == requested
        ? settings
        : RouteSettings(name: resolved, arguments: settings.arguments);

    switch (resolved) {
      case AppRoutes.splash:
        return MaterialPageRoute<void>(
          settings: effectiveSettings,
          builder: (_) => const SplashScreen(),
        );
      case AppRoutes.login:
        return MaterialPageRoute<void>(
          settings: effectiveSettings,
          builder: (_) => const LoginScreen(),
        );
      case AppRoutes.register:
        return MaterialPageRoute<void>(
          settings: effectiveSettings,
          builder: (_) => const RegisterScreen(),
        );
      case AppRoutes.about:
        return MaterialPageRoute<void>(
          settings: effectiveSettings,
          builder: (_) => const AboutScreen(),
        );
      case AppRoutes.customerHome:
        return MaterialPageRoute<void>(
          settings: effectiveSettings,
          builder: (_) => const CustomerHomeScreen(),
        );
      case AppRoutes.customerOrderCreate:
        return MaterialPageRoute<void>(
          settings: effectiveSettings,
          builder: (_) => const CreateOrderScreen(),
        );
      case AppRoutes.customerOrders:
        return MaterialPageRoute<void>(
          settings: effectiveSettings,
          builder: (_) => const CustomerOrdersScreen(),
        );
      case AppRoutes.petugasOrders:
        return MaterialPageRoute<void>(
          settings: effectiveSettings,
          builder: (_) => const PetugasOrdersScreen(),
        );
      case AppRoutes.adminDashboard:
        return MaterialPageRoute<void>(
          settings: effectiveSettings,
          builder: (_) => const _RoleHomePlaceholderScreen(
            expectedRole: UserRole.admin,
            title: 'Dashboard Admin',
            placeholderDescription:
                'Pengelolaan layanan, akun pengguna, dan rekapitulasi transaksi akan diintegrasikan pada T04, T06, dan T08.',
          ),
        );
      case AppRoutes.adminUsers:
        return MaterialPageRoute<void>(
          settings: effectiveSettings,
          builder: (_) => const AdminUsersScreen(),
        );
      case AppRoutes.adminServices:
        return MaterialPageRoute<void>(
          settings: effectiveSettings,
          builder: (_) => const AdminServicesScreen(),
        );
      default:
        if (resolved.startsWith(AppRoutes.customerOrderDetailPrefix)) {
          final orderId = resolved
              .substring(AppRoutes.customerOrderDetailPrefix.length)
              .trim();
          if (orderId.isNotEmpty) {
            return MaterialPageRoute<void>(
              settings: effectiveSettings,
              builder: (_) => CustomerOrderDetailScreen(orderId: orderId),
            );
          }
          return MaterialPageRoute<void>(
            settings: effectiveSettings,
            builder: (_) => _UnknownRouteScreen(routeName: resolved),
          );
        }
        if (resolved.startsWith(AppRoutes.petugasOrderDetailPrefix)) {
          final orderId = resolved
              .substring(AppRoutes.petugasOrderDetailPrefix.length)
              .trim();
          if (orderId.isNotEmpty) {
            return MaterialPageRoute<void>(
              settings: effectiveSettings,
              builder: (_) => PetugasOrderDetailScreen(orderId: orderId),
            );
          }
          return MaterialPageRoute<void>(
            settings: effectiveSettings,
            builder: (_) => _UnknownRouteScreen(routeName: resolved),
          );
        }
        if (_isPlannedRoute(resolved)) {
          return MaterialPageRoute<void>(
            settings: effectiveSettings,
            builder: (_) => _RoutePlaceholderScreen(routeName: resolved),
          );
        }
        return MaterialPageRoute<void>(
          settings: effectiveSettings,
          builder: (_) => _UnknownRouteScreen(routeName: resolved),
        );
    }
  }

  bool _isPlannedRoute(String routeName) {
    if (_plannedRoleRoutes.contains(routeName)) {
      return true;
    }
    return routeName.startsWith(AppRoutes.customerOrderDetailPrefix) ||
        routeName.startsWith(AppRoutes.petugasOrderDetailPrefix);
  }
}

class _RoleHomePlaceholderScreen extends StatelessWidget {
  const _RoleHomePlaceholderScreen({
    required this.expectedRole,
    required this.title,
    required this.placeholderDescription,
  });

  final UserRole expectedRole;
  final String title;
  final String placeholderDescription;

  Future<void> _logout(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    await auth.signOut();
    if (!context.mounted) return;
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profile = auth.profile;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: 'Tentang Aplikasi',
            onPressed: auth.isSubmitting
                ? null
                : () => Navigator.of(context).pushNamed(AppRoutes.about),
            icon: const Icon(Icons.info_outline_rounded),
          ),
          IconButton(
            tooltip: 'Keluar',
            onPressed: auth.isSubmitting ? null : () => _logout(context),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const NetworkErrorBanner(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 24,
                            backgroundColor: AppTheme.surfaceTintSubtle,
                            child: Icon(
                              _iconForRole(expectedRole),
                              color: AppTheme.primaryColor,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  profile?.fullName ?? expectedRole.displayName,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  profile?.email ?? '',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                          Chip(label: Text(expectedRole.displayName)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  EmptyStateWidget(
                    icon: _iconForRole(expectedRole),
                    title: 'Autentikasi ${expectedRole.displayName} Berhasil',
                    description: placeholderDescription,
                    actionLabel: auth.isSubmitting
                        ? 'Keluar...'
                        : 'Keluar dari Akun',
                    onAction: auth.isSubmitting
                        ? () {}
                        : () => _logout(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconForRole(UserRole role) {
    switch (role) {
      case UserRole.customer:
        return Icons.local_laundry_service_outlined;
      case UserRole.petugas:
        return Icons.engineering_outlined;
      case UserRole.admin:
        return Icons.admin_panel_settings_outlined;
    }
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
    final auth = context.read<AuthProvider>();
    final fallbackRoute = auth.isAuthenticated
        ? AppRoutes.homeForRole(auth.currentRole!)
        : AppRoutes.login;

    return Scaffold(
      appBar: AppBar(title: const Text('Halaman Tidak Ditemukan')),
      body: EmptyStateWidget(
        icon: Icons.search_off_rounded,
        title: 'Rute Tidak Dikenali',
        description: 'Rute "$routeName" tidak tersedia dalam aplikasi.',
        actionLabel: 'Kembali ke Beranda',
        onAction: () => Navigator.of(
          context,
        ).pushNamedAndRemoveUntil(fallbackRoute, (_) => false),
      ),
    );
  }
}
