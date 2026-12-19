import 'dart:async';

import 'package:flutter/material.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/screens/auth/login_screen.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/laundry_brand_visuals.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';
import 'package:provider/provider.dart';

/// Tag Hero bersama antara [SplashScreen] dan [LoginScreen] untuk logo utama.
const String kBrandLogoHeroTag = 'laundrytrack-brand-logo-hero';

/// Halaman pembuka (`/`) dengan identitas Clean & Fresh Utility yang memeriksa
/// session aktif dan mengarahkan pengguna ke `/login` atau dashboard role.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryController;
  late final Animation<double> _bgFadeAnimation;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  bool _hasNavigated = false;
  bool _startedInit = false;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    _bgFadeAnimation = CurvedAnimation(
      parent: _entryController,
      curve: const Interval(0.0, 0.48, curve: Curves.easeOut),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _entryController,
      curve: const Interval(0.0, 0.72, curve: Curves.easeOutCubic),
    );
    _scaleAnimation = Tween<double>(begin: 0.84, end: 1.0).animate(
      CurvedAnimation(
        parent: _entryController,
        curve: const Interval(0.0, 0.76, curve: Curves.easeOutBack),
      ),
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

    if (!_startedInit) {
      _startedInit = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_initializeAndRoute());
      });
    }
  }

  @override
  void dispose() {
    _entryController.dispose();
    super.dispose();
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

    _hasNavigated = true;

    if (auth.isAuthenticated && auth.currentRole != null) {
      final targetRoute = AppRoutes.homeForRole(auth.currentRole!);
      Navigator.of(context).pushReplacementNamed(targetRoute);
      return;
    }

    final reducedMotion = prefersReducedMotion(context);
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        settings: const RouteSettings(name: AppRoutes.login),
        transitionDuration: reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 480),
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (_, _, _) => const LoginScreen(),
        transitionsBuilder: (_, animation, _, child) {
          if (reducedMotion) return child;
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.03),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final showConfigError =
        auth.status == AuthStatus.error && !auth.isBackendReady;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F9FC),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFFF6F9FC),
              Color(0xFFEAF6FC),
              Color(0xFFE6FBF8),
            ],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: FadeTransition(
                opacity: _bgFadeAnimation,
                child: const SoapBubblesBackground(
                  bubbleColor: AppTheme.primaryColor,
                  accentColor: AppTheme.secondaryColor,
                  opacity: 0.14,
                  bubbleCount: 9,
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  const NetworkErrorBanner(),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return SingleChildScrollView(
                          padding: const EdgeInsets.all(24),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: (constraints.maxHeight - 48).clamp(
                                0,
                                double.infinity,
                              ),
                            ),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 380),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      alignment: Alignment.center,
                                      children: [
                                        FadeTransition(
                                          opacity: _fadeAnimation,
                                          child: ScaleTransition(
                                            scale: _scaleAnimation,
                                            child: Container(
                                              width: 148,
                                              height: 148,
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: const Color(0xFFBAE6FD),
                                                  width: 1.5,
                                                ),
                                                boxShadow: <BoxShadow>[
                                                  BoxShadow(
                                                    color: AppTheme.primaryColor
                                                        .withValues(alpha: 0.14),
                                                    blurRadius: 28,
                                                    offset: const Offset(0, 12),
                                                  ),
                                                ],
                                              ),
                                              child: const Center(
                                                child: Hero(
                                                  tag: kBrandLogoHeroTag,
                                                  child: LaundryTrackLogo(
                                                    size: 102,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          right: -14,
                                          bottom: -6,
                                          child: StaggeredFadeSlide(
                                            animation: _entryController,
                                            interval: const Interval(
                                              0.18,
                                              0.84,
                                              curve: Curves.easeOutBack,
                                            ),
                                            beginOffset: const Offset(0, 0.18),
                                            child: Container(
                                              padding: const EdgeInsets.all(6),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(18),
                                                border: Border.all(
                                                  color: AppTheme.borderColor,
                                                ),
                                                boxShadow: <BoxShadow>[
                                                  BoxShadow(
                                                    color: AppTheme
                                                        .primaryDarkColor
                                                        .withValues(alpha: 0.12),
                                                    blurRadius: 14,
                                                    offset: const Offset(0, 5),
                                                  ),
                                                ],
                                              ),
                                              child:
                                                  const WashingMachineIllustration(
                                                    size: 50,
                                                    isSpinningFast: true,
                                                    floatDistance: 3.0,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 24),
                                    StaggeredFadeSlide(
                                      animation: _entryController,
                                      interval: const Interval(
                                        0.24,
                                        0.88,
                                        curve: Curves.easeOutCubic,
                                      ),
                                      beginOffset: const Offset(0, 0.1),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'LaundryTrack',
                                            style: textTheme.headlineMedium
                                                ?.copyWith(
                                                  color:
                                                      AppTheme.textPrimaryColor,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: -0.4,
                                                ),
                                            textAlign: TextAlign.center,
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            'Clean Clothes, Fresh Experience.',
                                            style: textTheme.bodyMedium
                                                ?.copyWith(
                                                  color:
                                                      AppTheme.primaryDarkColor,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 28),
                                    StaggeredFadeSlide(
                                      animation: _entryController,
                                      interval: const Interval(
                                        0.38,
                                        1.0,
                                        curve: Curves.easeOutCubic,
                                      ),
                                      beginOffset: const Offset(0, 0.08),
                                      child: AnimatedSwitcher(
                                        duration: prefersReducedMotion(context)
                                            ? Duration.zero
                                            : const Duration(
                                                milliseconds: 280,
                                              ),
                                        child: showConfigError
                                            ? _SplashConfigErrorCard(
                                                message:
                                                    auth.errorMessage ??
                                                    'Konfigurasi Supabase belum lengkap.',
                                              )
                                            : const _SplashLoadingPill(),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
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

class _SplashLoadingPill extends StatelessWidget {
  const _SplashLoadingPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey<String>('splash-loading'),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.borderColor),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.primaryColor.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2.4),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              'Memeriksa sesi pengguna...',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppTheme.textPrimaryColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SplashConfigErrorCard extends StatelessWidget {
  const _SplashConfigErrorCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const ValueKey<String>('splash-config-error'),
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
              message,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () =>
                  Navigator.of(context).pushNamed(AppRoutes.about),
              icon: const Icon(Icons.info_outline),
              label: const Text('Tentang Aplikasi'),
            ),
          ],
        ),
      ),
    );
  }
}
