import 'package:flutter/material.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/laundry_brand_visuals.dart';
import 'package:laundry_track/widgets/laundry_character_illustration.dart';
import 'package:laundry_track/widgets/laundry_ui_components.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';
import 'package:provider/provider.dart';

/// Halaman registrasi mandiri (`/register`) khusus untuk akun Customer.
///
/// Tidak menyediakan pilihan role; penetapan role `customer` ditegakkan oleh
/// trigger `handle_new_user()` di backend Supabase.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late final AnimationController _entryController;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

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
  }

  @override
  void dispose() {
    _entryController.dispose();
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final auth = context.read<AuthProvider>();
    final outcome = await auth.signUpCustomer(
      fullName: _fullNameController.text,
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (!mounted) return;

    if (outcome == SignUpOutcome.authenticated && auth.isAuthenticated) {
      final homeRoute = AppRoutes.homeForRole(auth.currentRole!);
      Navigator.of(context).pushNamedAndRemoveUntil(homeRoute, (_) => false);
      return;
    }

    if (outcome == SignUpOutcome.requiresEmailConfirmation) {
      Navigator.of(context).pushReplacementNamed(AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final isBusy = auth.isSubmitting;
    final reducedMotion = prefersReducedMotion(context);
    final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: const LaundryAppBar(
        title: 'Daftar Akun Customer',
        showLogo: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            const NetworkErrorBanner(),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact =
                      isKeyboardOpen || constraints.maxHeight < 430;

                  return SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AnimatedSize(
                              duration: reducedMotion
                                  ? Duration.zero
                                  : const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              child: compact
                                  ? const SizedBox.shrink()
                                  : Padding(
                                      padding: const EdgeInsets.only(bottom: 16),
                                      child: StaggeredFadeSlide(
                                        animation: _entryController,
                                        interval: const Interval(
                                          0.0,
                                          0.55,
                                          curve: Curves.easeOutCubic,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.all(16),
                                          decoration: BoxDecoration(
                                            gradient: AppTheme.brandGradient,
                                            borderRadius:
                                                BorderRadius.circular(20),
                                            boxShadow: AppTheme.softShadow,
                                          ),
                                          child: Row(
                                            children: [
                                              Container(
                                                padding: const EdgeInsets.all(
                                                  4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white.withValues(
                                                    alpha: 0.18,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(18),
                                                ),
                                                child:
                                                    const LaundryCharacterIllustration(
                                                      pose: LaundryCharacterPose
                                                          .welcome,
                                                      size: 82,
                                                    ),
                                              ),
                                              const SizedBox(width: 14),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      'Buat Akun Customer',
                                                      style: textTheme
                                                          .titleLarge
                                                          ?.copyWith(
                                                            color: Colors.white,
                                                          ),
                                                    ),
                                                    const SizedBox(height: 6),
                                                    Text(
                                                      'Pendaftaran mandiri hanya untuk pelanggan (Customer). '
                                                      'Akun Petugas dibuat oleh Admin.',
                                                      style: textTheme.bodySmall
                                                          ?.copyWith(
                                                            color: Colors.white
                                                                .withValues(
                                                                  alpha: 0.92,
                                                                ),
                                                            height: 1.4,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                            LaundryCard(
                              withShadow: true,
                              padding: const EdgeInsets.all(22),
                              child: Form(
                                key: _formKey,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (compact) ...[
                                      Text(
                                        'Buat Akun Customer',
                                        style: textTheme.titleLarge,
                                      ),
                                      const SizedBox(height: 12),
                                    ],
                                    AnimatedSwitcher(
                                      duration: reducedMotion
                                          ? Duration.zero
                                          : const Duration(milliseconds: 220),
                                      child: auth.errorMessage != null
                                          ? Padding(
                                              key: ValueKey<String>(
                                                'reg-err-${auth.errorMessage}',
                                              ),
                                              padding: const EdgeInsets.only(
                                                bottom: 16,
                                              ),
                                              child: Container(
                                                padding: const EdgeInsets.all(
                                                  12,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: AppTheme
                                                      .errorSurfaceColor,
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                  border: Border.all(
                                                    color: AppTheme.errorColor
                                                        .withValues(alpha: 0.3),
                                                  ),
                                                ),
                                                child: Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    const Icon(
                                                      Icons.error_outline,
                                                      color:
                                                          AppTheme.errorColor,
                                                      size: 20,
                                                    ),
                                                    const SizedBox(width: 10),
                                                    Expanded(
                                                      child: Text(
                                                        auth.errorMessage!,
                                                        style: textTheme
                                                            .bodyMedium
                                                            ?.copyWith(
                                                              color: AppTheme
                                                                  .textPrimaryColor,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500,
                                                            ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            )
                                          : const SizedBox.shrink(),
                                    ),
                                    StaggeredFadeSlide(
                                      animation: _entryController,
                                      interval: const Interval(0.15, 0.60),
                                      child: LaundryTextField(
                                        controller: _fullNameController,
                                        enabled: !isBusy,
                                        textInputAction: TextInputAction.next,
                                        textCapitalization:
                                            TextCapitalization.words,
                                        labelText: 'Nama Lengkap',
                                        hintText: 'Masukkan nama lengkap Anda',
                                        prefixIcon: Icons.person_outline,
                                        validator: (value) {
                                          final text = value?.trim() ?? '';
                                          if (text.isEmpty) {
                                            return 'Nama lengkap wajib diisi.';
                                          }
                                          if (text.length < 2) {
                                            return 'Nama lengkap minimal 2 karakter.';
                                          }
                                          return null;
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    StaggeredFadeSlide(
                                      animation: _entryController,
                                      interval: const Interval(0.24, 0.70),
                                      child: LaundryTextField(
                                        controller: _emailController,
                                        enabled: !isBusy,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                        autofillHints: const [
                                          AutofillHints.email,
                                        ],
                                        labelText: 'Email',
                                        hintText: 'contoh@email.com',
                                        prefixIcon: Icons.email_outlined,
                                        validator: (value) {
                                          final text = value?.trim() ?? '';
                                          if (text.isEmpty) {
                                            return 'Email wajib diisi.';
                                          }
                                          if (!text.contains('@') ||
                                              !text.contains('.')) {
                                            return 'Format email tidak valid.';
                                          }
                                          return null;
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    StaggeredFadeSlide(
                                      animation: _entryController,
                                      interval: const Interval(0.32, 0.80),
                                      child: LaundryTextField(
                                        controller: _passwordController,
                                        enabled: !isBusy,
                                        obscureText: _obscurePassword,
                                        textInputAction: TextInputAction.next,
                                        labelText: 'Password',
                                        prefixIcon: Icons.lock_outline,
                                        suffixIcon: IconButton(
                                          tooltip: _obscurePassword
                                              ? 'Tampilkan password'
                                              : 'Sembunyikan password',
                                          onPressed: isBusy
                                              ? null
                                              : () {
                                                  setState(() {
                                                    _obscurePassword =
                                                        !_obscurePassword;
                                                  });
                                                },
                                          icon: AnimatedSwitcher(
                                            duration: reducedMotion
                                                ? Duration.zero
                                                : const Duration(
                                                    milliseconds: 180,
                                                  ),
                                            child: Icon(
                                              _obscurePassword
                                                  ? Icons.visibility_outlined
                                                  : Icons
                                                        .visibility_off_outlined,
                                              key: ValueKey<bool>(
                                                _obscurePassword,
                                              ),
                                            ),
                                          ),
                                        ),
                                        validator: (value) {
                                          final text = value ?? '';
                                          if (text.isEmpty) {
                                            return 'Password wajib diisi.';
                                          }
                                          if (text.length < 6) {
                                            return 'Password minimal 6 karakter.';
                                          }
                                          return null;
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    StaggeredFadeSlide(
                                      animation: _entryController,
                                      interval: const Interval(0.42, 0.88),
                                      child: LaundryTextField(
                                        controller: _confirmPasswordController,
                                        enabled: !isBusy,
                                        obscureText: _obscureConfirmPassword,
                                        textInputAction: TextInputAction.done,
                                        onFieldSubmitted: (_) => _submit(),
                                        labelText: 'Konfirmasi Password',
                                        prefixIcon: Icons.lock_reset_outlined,
                                        suffixIcon: IconButton(
                                          tooltip: _obscureConfirmPassword
                                              ? 'Tampilkan password'
                                              : 'Sembunyikan password',
                                          onPressed: isBusy
                                              ? null
                                              : () {
                                                  setState(() {
                                                    _obscureConfirmPassword =
                                                        !_obscureConfirmPassword;
                                                  });
                                                },
                                          icon: AnimatedSwitcher(
                                            duration: reducedMotion
                                                ? Duration.zero
                                                : const Duration(
                                                    milliseconds: 180,
                                                  ),
                                            child: Icon(
                                              _obscureConfirmPassword
                                                  ? Icons.visibility_outlined
                                                  : Icons
                                                        .visibility_off_outlined,
                                              key: ValueKey<bool>(
                                                _obscureConfirmPassword,
                                              ),
                                            ),
                                          ),
                                        ),
                                        validator: (value) {
                                          if ((value ?? '').isEmpty) {
                                            return 'Konfirmasi password wajib diisi.';
                                          }
                                          if (value !=
                                              _passwordController.text) {
                                            return 'Konfirmasi password tidak cocok.';
                                          }
                                          return null;
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: 22),
                                    StaggeredFadeSlide(
                                      animation: _entryController,
                                      interval: const Interval(0.52, 0.96),
                                      child: LaundryPrimaryButton(
                                        label: 'Daftar',
                                        isLoading: isBusy,
                                        onPressed: _submit,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    StaggeredFadeSlide(
                                      animation: _entryController,
                                      interval: const Interval(0.60, 1.0),
                                      child: TextButton(
                                        onPressed: isBusy
                                            ? null
                                            : () {
                                                auth.clearMessages();
                                                Navigator.of(
                                                  context,
                                                ).pushReplacementNamed(
                                                  AppRoutes.login,
                                                );
                                              },
                                        child: const Text(
                                          'Sudah punya akun? Masuk di sini',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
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
    );
  }
}
