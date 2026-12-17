import 'package:flutter/material.dart';
import 'package:laundry_track/config/supabase_config.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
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
/// AppTheme, dan AppRouter.
class LaundryTrackApp extends StatelessWidget {
  const LaundryTrackApp({
    super.key,
    this.supabaseInitialized = false,
    this.initializationError,
    this.connectivityProvider,
  });

  final bool supabaseInitialized;
  final String? initializationError;
  final ConnectivityProvider? connectivityProvider;

  @override
  Widget build(BuildContext context) {
    final appRouter = AppRouter(
      supabaseInitialized: supabaseInitialized,
      initializationError: initializationError,
    );

    return MultiProvider(
      providers: [
        if (connectivityProvider != null)
          ChangeNotifierProvider<ConnectivityProvider>.value(
            value: connectivityProvider!,
          )
        else
          ChangeNotifierProvider<ConnectivityProvider>(
            create: (_) => ConnectivityProvider(),
          ),
      ],
      child: MaterialApp(
        title: 'LaundryTrack',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        initialRoute: AppRoutes.splash,
        onGenerateRoute: appRouter.onGenerateRoute,
      ),
    );
  }
}
