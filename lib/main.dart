import 'package:flutter/material.dart';
import 'package:laundry_track/config/supabase_config.dart';
import 'package:laundry_track/providers/admin_dashboard_provider.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/providers/customer_order_provider.dart';
import 'package:laundry_track/providers/handover_proof_provider.dart';
import 'package:laundry_track/providers/location_provider.dart';
import 'package:laundry_track/providers/order_draft_provider.dart';
import 'package:laundry_track/providers/payment_provider.dart';
import 'package:laundry_track/providers/petugas_order_provider.dart';
import 'package:laundry_track/providers/service_provider.dart';
import 'package:laundry_track/providers/user_management_provider.dart';
import 'package:laundry_track/repositories/admin_report_repository.dart';
import 'package:laundry_track/repositories/auth_repository.dart';
import 'package:laundry_track/repositories/customer_order_repository.dart';
import 'package:laundry_track/repositories/location_repository.dart';
import 'package:laundry_track/repositories/order_repository.dart';
import 'package:laundry_track/repositories/payment_repository.dart';
import 'package:laundry_track/repositories/petugas_order_repository.dart';
import 'package:laundry_track/repositories/profile_repository.dart';
import 'package:laundry_track/repositories/service_repository.dart';
import 'package:laundry_track/repositories/storage_repository.dart';
import 'package:laundry_track/repositories/user_management_repository.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  var supabaseInitialized = false;
  String? initializationError;

  try {
    await SupabaseConfig.load();
    SupabaseConfig.validate();
    await Supabase.initialize(
      url: SupabaseConfig.supabaseUrl,
      publishableKey: SupabaseConfig.supabaseAnonKey,
    );
    supabaseInitialized = true;
  } catch (error) {
    initializationError = error.toString();
    debugPrint('Supabase initialization failed: $error');
  }

  runApp(
    LaundryTrackApp(
      supabaseInitialized: supabaseInitialized,
      initializationError: initializationError,
    ),
  );
}

/// Widget root aplikasi LaundryTrack yang mengintegrasikan Provider,
/// AppTheme, dan AppRouter dengan Route Guard berbasis role.
class LaundryTrackApp extends StatefulWidget {
  const LaundryTrackApp({
    super.key,
    this.supabaseInitialized = false,
    this.initializationError,
    this.connectivityProvider,
    this.authProvider,
    this.serviceProvider,
    this.customerOrderProvider,
    this.userManagementProvider,
    this.locationProvider,
    this.orderDraftProvider,
    this.petugasOrderProvider,
    this.paymentProvider,
    this.handoverProofProvider,
    this.adminDashboardProvider,
  });

  final bool supabaseInitialized;
  final String? initializationError;
  final ConnectivityProvider? connectivityProvider;
  final AuthProvider? authProvider;
  final ServiceProvider? serviceProvider;
  final CustomerOrderProvider? customerOrderProvider;
  final UserManagementProvider? userManagementProvider;
  final LocationProvider? locationProvider;
  final OrderDraftProvider? orderDraftProvider;
  final PetugasOrderProvider? petugasOrderProvider;
  final PaymentProvider? paymentProvider;
  final HandoverProofProvider? handoverProofProvider;
  final AdminDashboardProvider? adminDashboardProvider;

  @override
  State<LaundryTrackApp> createState() => _LaundryTrackAppState();
}

class _LaundryTrackAppState extends State<LaundryTrackApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final _RouteTrackerObserver _routeObserver = _RouteTrackerObserver();

  late final AuthProvider _authProvider;
  late final bool _ownsAuthProvider;

  @override
  void initState() {
    super.initState();
    _ownsAuthProvider = widget.authProvider == null;
    _authProvider =
        widget.authProvider ??
        AuthProvider(
          authRepository: SupabaseAuthRepository(),
          profileRepository: SupabaseProfileRepository(),
          isBackendReady: widget.supabaseInitialized,
          backendInitError: widget.initializationError,
        );
  }

  @override
  void dispose() {
    if (_ownsAuthProvider) {
      _authProvider.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appRouter = AppRouter(authProvider: _authProvider);

    return MultiProvider(
      providers: [
        if (widget.connectivityProvider != null)
          ChangeNotifierProvider<ConnectivityProvider>.value(
            value: widget.connectivityProvider!,
          )
        else
          ChangeNotifierProvider<ConnectivityProvider>(
            create: (_) => ConnectivityProvider(),
          ),
        ChangeNotifierProvider<AuthProvider>.value(value: _authProvider),
        if (widget.serviceProvider != null)
          ChangeNotifierProvider<ServiceProvider>.value(
            value: widget.serviceProvider!,
          )
        else
          ChangeNotifierProvider<ServiceProvider>(
            create: (_) => ServiceProvider(
              serviceRepository: SupabaseServiceRepository(),
            ),
          ),
        if (widget.customerOrderProvider != null)
          ChangeNotifierProvider<CustomerOrderProvider>.value(
            value: widget.customerOrderProvider!,
          )
        else
          ChangeNotifierProvider<CustomerOrderProvider>(
            create: (_) => CustomerOrderProvider(
              repository: SupabaseCustomerOrderRepository(),
            ),
          ),
        if (widget.userManagementProvider != null)
          ChangeNotifierProvider<UserManagementProvider>.value(
            value: widget.userManagementProvider!,
          )
        else
          ChangeNotifierProvider<UserManagementProvider>(
            create: (_) => UserManagementProvider(
              userManagementRepository: SupabaseUserManagementRepository(),
            ),
          ),
        if (widget.locationProvider != null)
          ChangeNotifierProvider<LocationProvider>.value(
            value: widget.locationProvider!,
          )
        else
          ChangeNotifierProvider<LocationProvider>(
            create: (_) => LocationProvider(
              locationRepository: DeviceLocationRepository(),
            ),
          ),
        if (widget.orderDraftProvider != null)
          ChangeNotifierProvider<OrderDraftProvider>.value(
            value: widget.orderDraftProvider!,
          )
        else
          ChangeNotifierProvider<OrderDraftProvider>(
            create: (_) => OrderDraftProvider(
              orderRepository: SupabaseOrderRepository(),
            ),
          ),
        if (widget.petugasOrderProvider != null)
          ChangeNotifierProvider<PetugasOrderProvider>.value(
            value: widget.petugasOrderProvider!,
          )
        else
          ChangeNotifierProvider<PetugasOrderProvider>(
            create: (_) => PetugasOrderProvider(
              repository: SupabasePetugasOrderRepository(),
            ),
          ),
        if (widget.paymentProvider != null)
          ChangeNotifierProvider<PaymentProvider>.value(
            value: widget.paymentProvider!,
          )
        else
          ChangeNotifierProvider<PaymentProvider>(
            create: (_) => PaymentProvider(
              repository: SupabasePaymentRepository(),
            ),
          ),
        if (widget.handoverProofProvider != null)
          ChangeNotifierProvider<HandoverProofProvider>.value(
            value: widget.handoverProofProvider!,
          )
        else
          ChangeNotifierProvider<HandoverProofProvider>(
            create: (_) => HandoverProofProvider(
              storageRepository: SupabaseStorageRepository(),
            ),
          ),
        if (widget.adminDashboardProvider != null)
          ChangeNotifierProvider<AdminDashboardProvider>.value(
            value: widget.adminDashboardProvider!,
          )
        else
          ChangeNotifierProvider<AdminDashboardProvider>(
            create: (_) => AdminDashboardProvider(
              repository: SupabaseAdminReportRepository(),
            ),
          ),
      ],
      child: _SessionScopeCoordinator(
        authProvider: _authProvider,
        navigatorKey: _navigatorKey,
        routeObserver: _routeObserver,
        child: MaterialApp(
          title: 'LaundryTrack',
          debugShowCheckedModeBanner: false,
          navigatorKey: _navigatorKey,
          navigatorObservers: [_routeObserver],
          theme: AppTheme.lightTheme,
          initialRoute: AppRoutes.splash,
          onGenerateRoute: appRouter.onGenerateRoute,
        ),
      ),
    );
  }
}

/// Menjamin state seluruh Provider yang terkait sesi pengguna dibersihkan
/// ketika pengguna logout atau berganti akun, sekaligus mengembalikan navigasi
/// ke `/login` bila sesi berakhir di halaman terproteksi.
class _SessionScopeCoordinator extends StatefulWidget {
  const _SessionScopeCoordinator({
    required this.authProvider,
    required this.navigatorKey,
    required this.routeObserver,
    required this.child,
  });

  final AuthProvider authProvider;
  final GlobalKey<NavigatorState> navigatorKey;
  final _RouteTrackerObserver routeObserver;
  final Widget child;

  @override
  State<_SessionScopeCoordinator> createState() =>
      _SessionScopeCoordinatorState();
}

class _SessionScopeCoordinatorState extends State<_SessionScopeCoordinator> {
  late bool _wasAuthenticated;
  String? _lastUserId;

  @override
  void initState() {
    super.initState();
    _wasAuthenticated = widget.authProvider.isAuthenticated;
    _lastUserId = widget.authProvider.profile?.id;
    widget.authProvider.addListener(_onAuthChanged);
  }

  @override
  void didUpdateWidget(covariant _SessionScopeCoordinator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.authProvider, widget.authProvider)) {
      oldWidget.authProvider.removeListener(_onAuthChanged);
      _wasAuthenticated = widget.authProvider.isAuthenticated;
      _lastUserId = widget.authProvider.profile?.id;
      widget.authProvider.addListener(_onAuthChanged);
    }
  }

  @override
  void dispose() {
    widget.authProvider.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _resetSessionScopedProviders() {
    if (!mounted) return;
    context.read<ServiceProvider>().reset();
    context.read<CustomerOrderProvider>().reset();
    context.read<OrderDraftProvider>().startNewOrder();
    context.read<LocationProvider>().clearLocation();
    context.read<PetugasOrderProvider>().reset();
    context.read<PaymentProvider>().reset();
    context.read<HandoverProofProvider>().reset();
    context.read<AdminDashboardProvider>().reset();
    context.read<UserManagementProvider>().reset();
  }

  void _onAuthChanged() {
    if (!mounted) return;
    final isNowAuthenticated = widget.authProvider.isAuthenticated;
    final currentUserId = widget.authProvider.profile?.id;

    final didLogOut = _wasAuthenticated && !isNowAuthenticated;
    final didSwitchAccount =
        _wasAuthenticated &&
        isNowAuthenticated &&
        _lastUserId != null &&
        currentUserId != null &&
        _lastUserId != currentUserId;

    if (didLogOut || didSwitchAccount) {
      _resetSessionScopedProviders();
    }

    // Jika sesi aktif berakhir atau akun dinonaktifkan saat berada di halaman
    // terproteksi, arahkan kembali ke /login tanpa memicu redirect loop atau
    // navigasi ganda setelah layar mengeksekusi signOut().
    if (didLogOut) {
      final currentRoute = widget.routeObserver.currentRouteName;
      final isPublicPage =
          currentRoute == AppRoutes.splash ||
          currentRoute == AppRoutes.login ||
          currentRoute == AppRoutes.register ||
          currentRoute == AppRoutes.about;
      if (!isPublicPage) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || widget.authProvider.isAuthenticated) return;
          final latestRoute = widget.routeObserver.currentRouteName;
          if (latestRoute == AppRoutes.login ||
              latestRoute == AppRoutes.register) {
            return;
          }
          widget.navigatorKey.currentState?.pushNamedAndRemoveUntil(
            AppRoutes.login,
            (_) => false,
          );
        });
      }
    }

    _wasAuthenticated = isNowAuthenticated;
    _lastUserId = currentUserId;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _RouteTrackerObserver extends NavigatorObserver {
  String? currentRouteName = AppRoutes.splash;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    currentRouteName = route.settings.name;
    super.didPush(route, previousRoute);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    currentRouteName = newRoute?.settings.name;
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    currentRouteName = previousRoute?.settings.name;
    super.didPop(route, previousRoute);
  }
}
