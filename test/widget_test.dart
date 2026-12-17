import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_track/config/supabase_config.dart';
import 'package:laundry_track/main.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/repositories/auth_repository.dart';
import 'package:laundry_track/repositories/profile_repository.dart';
import 'package:laundry_track/screens/auth/splash_screen.dart';
import 'package:laundry_track/screens/common/about_screen.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';

class _TestAuthRepository implements AuthRepository {
  final _controller = StreamController<AuthSessionEvent>.broadcast();

  @override
  AuthSessionUser? get currentUser => null;

  @override
  Stream<AuthSessionEvent> get onAuthStateChange => _controller.stream;

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async {
    throw const AuthFailureException('Email atau password tidak sesuai.');
  }

  @override
  Future<SignUpResult> signUpCustomer({
    required String fullName,
    required String email,
    required String password,
  }) async {
    return const SignUpResult(hasActiveSession: false);
  }

  @override
  Future<void> signOut() async {}

  Future<void> close() => _controller.close();
}

class _TestProfileRepository implements ProfileRepository {
  @override
  Future<UserProfile?> fetchCurrentUserProfile() async => null;

  @override
  bool isAccountActive(UserProfile profile) => profile.isActive;
}

void main() {
  testWidgets(
    'SplashScreen mengalihkan sesi kosong ke LoginScreen dan menampilkan banner offline reaktif',
    (WidgetTester tester) async {
      final connectivityController =
          StreamController<List<ConnectivityResult>>();
      addTearDown(connectivityController.close);

      final connectivityProvider = ConnectivityProvider(
        autoInitialize: false,
        checkConnectivity: () async => const <ConnectivityResult>[
          ConnectivityResult.none,
        ],
        onConnectivityChanged: () => connectivityController.stream,
      );
      await connectivityProvider.initialize();

      final testAuthRepo = _TestAuthRepository();
      addTearDown(testAuthRepo.close);

      final authProvider = AuthProvider(
        authRepository: testAuthRepo,
        profileRepository: _TestProfileRepository(),
      );
      addTearDown(authProvider.dispose);

      await tester.pumpWidget(
        LaundryTrackApp(
          supabaseInitialized: true,
          connectivityProvider: connectivityProvider,
          authProvider: authProvider,
        ),
      );

      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.byType(LaundryTrackLogo), findsOneWidget);

      await tester.pumpAndSettle();

      expect(find.byType(LaundryTrackLogo), findsOneWidget);
      expect(find.text('Masuk'), findsWidgets);
      expect(find.text('Daftar Akun Customer'), findsOneWidget);
      expect(
        find.text(
          'Perangkat tidak terhubung ke jaringan. Periksa Wi-Fi atau data seluler Anda.',
        ),
        findsOneWidget,
      );

      connectivityController.add(const <ConnectivityResult>[
        ConnectivityResult.wifi,
      ]);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Perangkat tidak terhubung ke jaringan. Periksa Wi-Fi atau data seluler Anda.',
        ),
        findsNothing,
      );
    },
  );

  testWidgets('RegisterScreen tidak memiliki pilihan role dan memvalidasi konfirmasi password', (
    WidgetTester tester,
  ) async {
    final connectivityController = StreamController<List<ConnectivityResult>>();
    addTearDown(connectivityController.close);

    final connectivityProvider = ConnectivityProvider(
      autoInitialize: false,
      checkConnectivity: () async => const <ConnectivityResult>[
        ConnectivityResult.wifi,
      ],
      onConnectivityChanged: () => connectivityController.stream,
    );
    await connectivityProvider.initialize();
    addTearDown(connectivityProvider.dispose);

    final testAuthRepo = _TestAuthRepository();
    addTearDown(testAuthRepo.close);
    final authProvider = AuthProvider(
      authRepository: testAuthRepo,
      profileRepository: _TestProfileRepository(),
    );
    addTearDown(authProvider.dispose);

    await tester.pumpWidget(
      LaundryTrackApp(
        supabaseInitialized: true,
        connectivityProvider: connectivityProvider,
        authProvider: authProvider,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Daftar Akun Customer'));
    await tester.pumpAndSettle();

    expect(find.text('Buat Akun Customer'), findsOneWidget);
    expect(find.byType(LaundryTrackLogo), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<UserRole>), findsNothing);
    expect(find.text('Petugas Laundry'), findsNothing);
    expect(find.text('Admin'), findsNothing);

    await tester.enterText(find.byType(TextFormField).at(0), 'Sinta Dewi');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'sinta@laundrytrack.id',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'rahasia123');
    await tester.enterText(find.byType(TextFormField).at(3), 'berbeda123');
    await tester.ensureVisible(find.text('Daftar'));
    await tester.tap(find.text('Daftar'));
    await tester.pump();

    expect(find.text('Konfirmasi password tidak cocok.'), findsOneWidget);
  });

  testWidgets('AboutScreen menampilkan nama aplikasi dan 4 anggota kelompok', (
    WidgetTester tester,
  ) async {
    final connectivityController = StreamController<List<ConnectivityResult>>();
    addTearDown(connectivityController.close);

    final connectivityProvider = ConnectivityProvider(
      autoInitialize: false,
      checkConnectivity: () async => const <ConnectivityResult>[
        ConnectivityResult.wifi,
      ],
      onConnectivityChanged: () => connectivityController.stream,
    );
    await connectivityProvider.initialize();
    addTearDown(connectivityProvider.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (_) => const SizedBox.shrink(),
        ),
      ),
    );

    final testAuthRepo = _TestAuthRepository();
    addTearDown(testAuthRepo.close);
    final authProvider = AuthProvider(
      authRepository: testAuthRepo,
      profileRepository: _TestProfileRepository(),
    );
    addTearDown(authProvider.dispose);

    await tester.pumpWidget(
      LaundryTrackApp(
        supabaseInitialized: true,
        connectivityProvider: connectivityProvider,
        authProvider: authProvider,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tentang Aplikasi & Tim'));
    await tester.pumpAndSettle();

    expect(find.byType(AboutScreen), findsOneWidget);
    expect(find.byType(LaundryTrackLogo), findsOneWidget);
    expect(find.text('Gede Supadma'), findsOneWidget);
    expect(find.text('NIM: 2415051014'), findsOneWidget);
    expect(find.text('Putu Agus Dedy Putra Adnyana'), findsOneWidget);
    expect(find.text('NIM: 2415051104'), findsOneWidget);
    expect(find.text('Komang Candra Aryadinata'), findsOneWidget);
    expect(find.text('NIM: 2415051085'), findsOneWidget);
    expect(find.text('I Putu Eka Bawa Utama'), findsOneWidget);
    expect(find.text('NIM: 2415051008'), findsOneWidget);
  });

  test('SupabaseConfig.validate melempar StateError saat dart-define kosong', () {
    if (!SupabaseConfig.isConfigured) {
      expect(() => SupabaseConfig.validate(), throwsStateError);
    }
  });

  testWidgets('EmptyStateWidget merender ikon, judul, deskripsi, dan tombol aksi', (
    WidgetTester tester,
  ) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmptyStateWidget(
            icon: Icons.inbox_outlined,
            title: 'Data Kosong',
            description: 'Belum ada data tersedia.',
            actionLabel: 'Muat Ulang',
            onAction: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Data Kosong'), findsOneWidget);
    expect(find.text('Belum ada data tersedia.'), findsOneWidget);
    await tester.tap(find.text('Muat Ulang'));
    expect(tapped, isTrue);
  });
}
