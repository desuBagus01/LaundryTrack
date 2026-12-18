import 'package:flutter/material.dart';
import 'package:laundry_track/config/supabase_config.dart';
import 'package:laundry_track/providers/admin_dashboard_provider.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/providers/handover_proof_provider.dart';
import 'package:laundry_track/providers/location_provider.dart';
import 'package:laundry_track/providers/order_draft_provider.dart';
import 'package:laundry_track/providers/payment_provider.dart';
import 'package:laundry_track/providers/petugas_order_provider.dart';
import 'package:laundry_track/providers/service_provider.dart';
import 'package:laundry_track/providers/user_management_provider.dart';
import 'package:laundry_track/repositories/admin_report_repository.dart';
import 'package:laundry_track/repositories/auth_repository.dart';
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
  bool _wasAuthenticated = false;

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
    _wasAuthenticated = _authProvider.isAuthenticated;
    _authProvider.addListener(_onAuthChanged);
  }

  @override
  void dispose() {
    _authProvider.removeListener(_onAuthChanged);
    if (_ownsAuthProvider) {
      _authProvider.dispose();
    }
    super.dispose();
  }

  void _onAuthChanged() {
    final isNowAuthenticated = _authProvider.isAuthenticated;
    final currentRoute = _routeObserver.currentRouteName;

    // Jika sesi aktif berakhir atau akun dinonaktifkan saat berada di halaman
    // terproteksi, arahkan kembali ke /login tanpa memicu redirect loop.
    if (_wasAuthenticated && !isNowAuthenticated) {
      final isPublicPage =
          currentRoute == AppRoutes.splash ||
          currentRoute == AppRoutes.login ||
          currentRoute == AppRoutes.register ||
          currentRoute == AppRoutes.about;
      if (!isPublicPage) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _navigatorKey.currentState?.pushNamedAndRemoveUntil(
            AppRoutes.login,
            (_) => false,
          );
        });
      }
    }

    _wasAuthenticated = isNowAuthenticated;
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
      child: MaterialApp(
        title: 'LaundryTrack',
        debugShowCheckedModeBanner: false,
        navigatorKey: _navigatorKey,
        navigatorObservers: [_routeObserver],
        theme: AppTheme.lightTheme,
        initialRoute: AppRoutes.splash,
        onGenerateRoute: appRouter.onGenerateRoute,
      ),
    );
  }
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
