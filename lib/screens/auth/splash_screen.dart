import 'dart:async';

import 'package:flutter/material.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';
import 'package:provider/provider.dart';

/// Halaman pembuka (`/`) yang memeriksa session aktif dan mengarahkan pengguna
/// ke `/login` atau dashboard sesuai role.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _hasNavigated = false;
  bool _startedInit = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_startedInit) {
      _startedInit = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_initializeAndRoute());
      });
    }
  }

  Future<void> _initializeAndRoute() async {
    final auth = context.read<AuthProvider>();
    await auth.initialize();
    if (!mounted) return;
    _navigateIfReady(auth);
  }

  void _navigateIfReady(AuthProvider auth) {
    if (_hasNavigated || !mounted) return;

    if (auth.status == AuthStatus.initial || auth.status == AuthStatus.loading) {
      return;
    }

    if (!auth.isBackendReady) {
      return;
    }

    final targetRoute = auth.isAuthenticated
        ? AppRoutes.homeForRole(auth.currentRole!)
        : AppRoutes.login;

    _hasNavigated = true;
    Navigator.of(context).pushReplacementNamed(targetRoute);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final showConfigError =
        auth.status == AuthStatus.error && !auth.isBackendReady;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const NetworkErrorBanner(),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const LaundryTrackLogo(size: 120),
                        const SizedBox(height: 20),
                        Text(
                          'LaundryTrack',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Pemesanan dan pemantauan layanan laundry',
                          style: Theme.of(context).textTheme.bodyMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 28),
                        if (showConfigError) ...[
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                children: [
                                  const Icon(
                                    Icons.settings_ethernet_rounded,
                                    color: AppTheme.errorColor,
                                    size: 28,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    auth.errorMessage ??
                                        'Konfigurasi Supabase belum lengkap.',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodyMedium,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    onPressed: () => Navigator.of(
                                      context,
                                    ).pushNamed(AppRoutes.about),
                                    icon: const Icon(Icons.info_outline),
                                    label: const Text('Tentang Aplikasi'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ] else ...[
                          const CircularProgressIndicator(),
                          const SizedBox(height: 14),
                          Text(
                            'Memeriksa sesi pengguna...',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
