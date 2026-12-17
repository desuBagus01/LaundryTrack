import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/repositories/auth_repository.dart';
import 'package:laundry_track/repositories/profile_repository.dart';
import 'package:laundry_track/routes/app_router.dart';

class _FakeAuthRepository implements AuthRepository {
  AuthSessionUser? _currentUser;
  final StreamController<AuthSessionEvent> _controller =
      StreamController<AuthSessionEvent>.broadcast();

  int signOutCallCount = 0;
  Future<AuthSessionUser> Function(String email, String password)?
  onSignInHandler;
  Future<SignUpResult> Function(String fullName, String email, String password)?
  onSignUpHandler;

  void setCurrentUser(AuthSessionUser? user) {
    _currentUser = user;
  }

  void emitEvent(AuthSessionEvent event) {
    _currentUser = event.user;
    _controller.add(event);
  }

  @override
  AuthSessionUser? get currentUser => _currentUser;

  @override
  Stream<AuthSessionEvent> get onAuthStateChange => _controller.stream;

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async {
    if (onSignInHandler != null) {
      final user = await onSignInHandler!(email, password);
      _currentUser = user;
      return user;
    }
    throw const AuthFailureException('Email atau password tidak sesuai.');
  }

  @override
  Future<SignUpResult> signUpCustomer({
    required String fullName,
    required String email,
    required String password,
  }) async {
    if (onSignUpHandler != null) {
      return onSignUpHandler!(fullName, email, password);
    }
    return SignUpResult(
      user: AuthSessionUser(id: 'new-user', email: email),
      hasActiveSession: false,
    );
  }

  @override
  Future<void> signOut() async {
    signOutCallCount++;
    _currentUser = null;
  }

  Future<void> close() => _controller.close();
}

class _FakeProfileRepository implements ProfileRepository {
  Future<UserProfile?> Function()? onFetchProfile;

  @override
  Future<UserProfile?> fetchCurrentUserProfile() async {
    if (onFetchProfile != null) {
      return onFetchProfile!();
    }
    return null;
  }

  @override
  bool isAccountActive(UserProfile profile) => profile.isActive;
}

UserProfile _makeProfile({
  String id = 'user-1',
  String email = 'user@laundrytrack.id',
  String fullName = 'Pengguna Uji',
  UserRole role = UserRole.customer,
  bool isActive = true,
}) {
  return UserProfile(
    id: id,
    email: email,
    fullName: fullName,
    role: role,
    isActive: isActive,
  );
}

void main() {
  late _FakeAuthRepository authRepo;
  late _FakeProfileRepository profileRepo;

  setUp(() {
    authRepo = _FakeAuthRepository();
    profileRepo = _FakeProfileRepository();
  });

  tearDown(() async {
    await authRepo.close();
  });

  group('AuthProvider', () {
    test('1. Session kosong menghasilkan state unauthenticated', () async {
      authRepo.setCurrentUser(null);
      final provider = AuthProvider(
        authRepository: authRepo,
        profileRepository: profileRepo,
      );
      addTearDown(provider.dispose);

      await provider.initialize();

      expect(provider.status, AuthStatus.unauthenticated);
      expect(provider.isAuthenticated, isFalse);
      expect(provider.profile, isNull);
    });

    test('2. Login berhasil dengan profil aktif', () async {
      final expectedProfile = _makeProfile(role: UserRole.customer);
      authRepo.onSignInHandler = (email, _) async =>
          AuthSessionUser(id: expectedProfile.id, email: email);
      profileRepo.onFetchProfile = () async => expectedProfile;

      final provider = AuthProvider(
        authRepository: authRepo,
        profileRepository: profileRepo,
      );
      addTearDown(provider.dispose);

      await provider.initialize();
      final result = await provider.signIn(
        email: expectedProfile.email,
        password: 'password123',
      );

      expect(result, isTrue);
      expect(provider.status, AuthStatus.authenticated);
      expect(provider.isAuthenticated, isTrue);
      expect(provider.profile, expectedProfile);
      expect(provider.errorMessage, isNull);
    });

    test('3. Login gagal karena kredensial salah menghasilkan error', () async {
      authRepo.onSignInHandler = (_, _) async =>
          throw const AuthFailureException('Email atau password tidak sesuai.');

      final provider = AuthProvider(
        authRepository: authRepo,
        profileRepository: profileRepo,
      );
      addTearDown(provider.dispose);

      await provider.initialize();
      final result = await provider.signIn(
        email: 'salah@laundrytrack.id',
        password: 'wrong',
      );

      expect(result, isFalse);
      expect(provider.status, AuthStatus.error);
      expect(provider.isAuthenticated, isFalse);
      expect(provider.profile, isNull);
      expect(provider.errorMessage, 'Email atau password tidak sesuai.');
    });

    test('4. Profil tidak ditemukan menolak akses dan melakukan logout', () async {
      authRepo.onSignInHandler = (email, _) async =>
          AuthSessionUser(id: 'ghost-uid', email: email);
      profileRepo.onFetchProfile = () async => null;

      final provider = AuthProvider(
        authRepository: authRepo,
        profileRepository: profileRepo,
      );
      addTearDown(provider.dispose);

      await provider.initialize();
      final result = await provider.signIn(
        email: 'ghost@laundrytrack.id',
        password: 'password123',
      );

      expect(result, isFalse);
      expect(provider.status, AuthStatus.error);
      expect(provider.isAuthenticated, isFalse);
      expect(provider.profile, isNull);
      expect(authRepo.signOutCallCount, 1);
      expect(provider.errorMessage, contains('Profil pengguna tidak ditemukan'));
    });

    test('5. Akun is_active = false ditolak dan sesi dihentikan', () async {
      final inactiveProfile = _makeProfile(
        role: UserRole.customer,
        isActive: false,
      );
      authRepo.setCurrentUser(
        AuthSessionUser(id: inactiveProfile.id, email: inactiveProfile.email),
      );
      profileRepo.onFetchProfile = () async => inactiveProfile;

      final provider = AuthProvider(
        authRepository: authRepo,
        profileRepository: profileRepo,
      );
      addTearDown(provider.dispose);

      await provider.initialize();

      expect(provider.status, AuthStatus.error);
      expect(provider.isAuthenticated, isFalse);
      expect(provider.profile, isNull);
      expect(authRepo.signOutCallCount, 1);
      expect(provider.errorMessage, contains('tidak aktif'));
    });

    test('6. Role customer dikenali dan diarahkan ke /customer/home', () async {
      final profile = _makeProfile(role: UserRole.customer);
      authRepo.setCurrentUser(
        AuthSessionUser(id: profile.id, email: profile.email),
      );
      profileRepo.onFetchProfile = () async => profile;

      final provider = AuthProvider(
        authRepository: authRepo,
        profileRepository: profileRepo,
      );
      addTearDown(provider.dispose);

      await provider.initialize();

      expect(provider.isAuthenticated, isTrue);
      expect(provider.currentRole, UserRole.customer);
      expect(
        AppRoutes.homeForRole(provider.currentRole!),
        AppRoutes.customerHome,
      );
    });

    test('7. Role petugas dikenali dan diarahkan ke /petugas/orders', () async {
      final profile = _makeProfile(role: UserRole.petugas);
      authRepo.setCurrentUser(
        AuthSessionUser(id: profile.id, email: profile.email),
      );
      profileRepo.onFetchProfile = () async => profile;

      final provider = AuthProvider(
        authRepository: authRepo,
        profileRepository: profileRepo,
      );
      addTearDown(provider.dispose);

      await provider.initialize();

      expect(provider.isAuthenticated, isTrue);
      expect(provider.currentRole, UserRole.petugas);
      expect(
        AppRoutes.homeForRole(provider.currentRole!),
        AppRoutes.petugasOrders,
      );
    });

    test('8. Role admin dikenali dan diarahkan ke /admin/dashboard', () async {
      final profile = _makeProfile(role: UserRole.admin);
      authRepo.setCurrentUser(
        AuthSessionUser(id: profile.id, email: profile.email),
      );
      profileRepo.onFetchProfile = () async => profile;

      final provider = AuthProvider(
        authRepository: authRepo,
        profileRepository: profileRepo,
      );
      addTearDown(provider.dispose);

      await provider.initialize();

      expect(provider.isAuthenticated, isTrue);
      expect(provider.currentRole, UserRole.admin);
      expect(
        AppRoutes.homeForRole(provider.currentRole!),
        AppRoutes.adminDashboard,
      );
    });

    test('9. Logout mengubah state menjadi unauthenticated', () async {
      final profile = _makeProfile(role: UserRole.customer);
      authRepo.setCurrentUser(
        AuthSessionUser(id: profile.id, email: profile.email),
      );
      profileRepo.onFetchProfile = () async => profile;

      final provider = AuthProvider(
        authRepository: authRepo,
        profileRepository: profileRepo,
      );
      addTearDown(provider.dispose);

      await provider.initialize();
      expect(provider.isAuthenticated, isTrue);

      await provider.signOut();

      expect(provider.status, AuthStatus.unauthenticated);
      expect(provider.isAuthenticated, isFalse);
      expect(provider.profile, isNull);
      expect(authRepo.signOutCallCount, 1);
    });

    test('10. Error saat mengambil profil ditangani tanpa mengasumsikan role', () async {
      authRepo.setCurrentUser(
        const AuthSessionUser(id: 'u-err', email: 'err@laundrytrack.id'),
      );
      profileRepo.onFetchProfile = () async =>
          throw const ProfileFailureException(
            'Gagal membaca data profil pengguna dari server.',
          );

      final provider = AuthProvider(
        authRepository: authRepo,
        profileRepository: profileRepo,
      );
      addTearDown(provider.dispose);

      await provider.initialize();

      expect(provider.status, AuthStatus.error);
      expect(provider.isAuthenticated, isFalse);
      expect(provider.profile, isNull);
      expect(provider.currentRole, isNull);
      expect(authRepo.signOutCallCount, 1);
      expect(
        provider.errorMessage,
        'Gagal membaca data profil pengguna dari server.',
      );
    });

    test('Registrasi tanpa session menuntut verifikasi email dan tidak login otomatis', () async {
      authRepo.onSignUpHandler = (fullName, email, _) async => SignUpResult(
        user: AuthSessionUser(id: 'new-1', email: email),
        hasActiveSession: false,
      );

      final provider = AuthProvider(
        authRepository: authRepo,
        profileRepository: profileRepo,
      );
      addTearDown(provider.dispose);

      await provider.initialize();
      final outcome = await provider.signUpCustomer(
        fullName: 'Budi Santoso',
        email: 'budi@laundrytrack.id',
        password: 'password123',
      );

      expect(outcome, SignUpOutcome.requiresEmailConfirmation);
      expect(provider.status, AuthStatus.unauthenticated);
      expect(provider.isAuthenticated, isFalse);
      expect(provider.infoMessage, contains('verifikasi'));
    });

    test('Route Guard mengisolasi akses role dan mencegah akses anonim ke dashboard', () async {
      final customerProvider = AuthProvider(
        authRepository: authRepo,
        profileRepository: profileRepo,
      );
      addTearDown(customerProvider.dispose);

      // Belum login: dashboard ditolak ke /login, public routes diizinkan.
      await customerProvider.initialize();
      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.customerHome,
          auth: customerProvider,
        ),
        AppRoutes.login,
      );
      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.about,
          auth: customerProvider,
        ),
        AppRoutes.about,
      );

      // Login sebagai Customer: dilarang ke /admin/dashboard dan /petugas/orders.
      profileRepo.onFetchProfile = () async =>
          _makeProfile(role: UserRole.customer);
      authRepo.onSignInHandler = (email, _) async =>
          AuthSessionUser(id: 'user-1', email: email);
      await customerProvider.signIn(
        email: 'user@laundrytrack.id',
        password: 'password123',
      );

      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.adminDashboard,
          auth: customerProvider,
        ),
        AppRoutes.customerHome,
      );
      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.petugasOrders,
          auth: customerProvider,
        ),
        AppRoutes.customerHome,
      );
      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.login,
          auth: customerProvider,
        ),
        AppRoutes.customerHome,
      );
      expect(
        AppRouter.resolveGuardedRoute(
          requestedRoute: AppRoutes.customerOrderCreate,
          auth: customerProvider,
        ),
        AppRoutes.customerOrderCreate,
      );
    });

    test('UserProfile.fromJson menolak role tidak dikenal atau null', () {
      expect(
        () => UserProfile.fromJson(<String, dynamic>{
          'id': 'u1',
          'email': 'u1@test.com',
          'full_name': 'User 1',
          'role': 'superadmin',
          'is_active': true,
        }),
        throwsFormatException,
      );
    });
  });
}
