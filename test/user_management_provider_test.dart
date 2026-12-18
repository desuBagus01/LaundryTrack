import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/providers/user_management_provider.dart';
import 'package:laundry_track/repositories/auth_repository.dart';
import 'package:laundry_track/repositories/profile_repository.dart';
import 'package:laundry_track/repositories/user_management_repository.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/screens/admin/admin_users_screen.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';
import 'package:provider/provider.dart';

class _FakeUserManagementRepository implements UserManagementRepository {
  Future<List<UserProfile>> Function()? onFetchManagedUsers;
  Future<UserProfile?> Function(String userId)? onFetchUserById;
  Future<UserProfile> Function({
    required String fullName,
    required String email,
    String? phone,
    required String password,
  })?
  onCreatePetugasAccount;
  Future<UserProfile> Function({
    required String userId,
    required String fullName,
    String? phone,
    required UserRole role,
  })?
  onUpdateUserProfile;
  Future<UserProfile> Function({required String userId, required bool isActive})?
  onSetUserActiveStatus;

  final List<UserProfile> storedUsers = <UserProfile>[];
  int fetchCallCount = 0;
  int createCallCount = 0;
  int updateCallCount = 0;
  int toggleCallCount = 0;

  @override
  Future<List<UserProfile>> fetchManagedUsers() async {
    fetchCallCount++;
    if (onFetchManagedUsers != null) {
      return onFetchManagedUsers!();
    }
    return List<UserProfile>.from(storedUsers);
  }

  @override
  Future<UserProfile?> fetchUserById(String userId) async {
    if (onFetchUserById != null) {
      return onFetchUserById!(userId);
    }
    for (final user in storedUsers) {
      if (user.id == userId) return user;
    }
    return null;
  }

  @override
  Future<UserProfile> createPetugasAccount({
    required String fullName,
    required String email,
    String? phone,
    required String password,
  }) async {
    createCallCount++;
    if (onCreatePetugasAccount != null) {
      return onCreatePetugasAccount!(
        fullName: fullName,
        email: email,
        phone: phone,
        password: password,
      );
    }
    final created = UserProfile(
      id: 'petugas-${storedUsers.length + 1}',
      email: email,
      fullName: fullName,
      phone: phone,
      role: UserRole.petugas,
      isActive: true,
    );
    storedUsers.add(created);
    return created;
  }

  @override
  Future<UserProfile> updateUserProfile({
    required String userId,
    required String fullName,
    String? phone,
    required UserRole role,
  }) async {
    updateCallCount++;
    if (onUpdateUserProfile != null) {
      return onUpdateUserProfile!(
        userId: userId,
        fullName: fullName,
        phone: phone,
        role: role,
      );
    }
    final index = storedUsers.indexWhere((u) => u.id == userId);
    if (index == -1) {
      throw const UserManagementFailureException('Pengguna tidak ditemukan.');
    }
    final updated = storedUsers[index].copyWith(
      fullName: fullName,
      phone: phone,
      clearPhone: phone == null || phone.trim().isEmpty,
      role: role,
    );
    storedUsers[index] = updated;
    return updated;
  }

  @override
  Future<UserProfile> setUserActiveStatus({
    required String userId,
    required bool isActive,
  }) async {
    toggleCallCount++;
    if (onSetUserActiveStatus != null) {
      return onSetUserActiveStatus!(userId: userId, isActive: isActive);
    }
    final index = storedUsers.indexWhere((u) => u.id == userId);
    if (index == -1) {
      throw const UserManagementFailureException('Pengguna tidak ditemukan.');
    }
    final updated = storedUsers[index].copyWith(isActive: isActive);
    storedUsers[index] = updated;
    return updated;
  }
}

UserProfile _makeUser({
  required String id,
  required String email,
  required String fullName,
  String? phone,
  UserRole role = UserRole.customer,
  bool isActive = true,
}) {
  return UserProfile(
    id: id,
    email: email,
    fullName: fullName,
    phone: phone,
    role: role,
    isActive: isActive,
  );
}

void main() {
  late _FakeUserManagementRepository repo;

  setUp(() {
    repo = _FakeUserManagementRepository();
  });

  group('UserManagementProvider', () {
    test('1. Berhasil mengambil daftar pengguna', () async {
      repo.storedUsers.addAll(<UserProfile>[
        _makeUser(
          id: 'u-2',
          email: 'budi@laundrytrack.id',
          fullName: 'Budi Customer',
          phone: '081234567890',
          role: UserRole.customer,
          isActive: true,
        ),
        _makeUser(
          id: 'u-1',
          email: 'andi@laundrytrack.id',
          fullName: 'Andi Petugas',
          phone: '081298765432',
          role: UserRole.petugas,
          isActive: true,
        ),
      ]);

      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);

      final success = await provider.loadUsers();

      expect(success, isTrue);
      expect(provider.hasLoaded, isTrue);
      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.users.length, 2);
      expect(
        provider.users.map((u) => u.fullName).toList(),
        <String>['Andi Petugas', 'Budi Customer'],
      );
      expect(provider.totalCustomers, 1);
      expect(provider.totalPetugas, 1);
      expect(provider.activeUsersCount, 2);
      expect(provider.inactiveUsersCount, 0);
    });

    test('2. Hanya mengambil Customer dan Petugas (mengabaikan Admin)', () async {
      repo.storedUsers.addAll(<UserProfile>[
        _makeUser(
          id: 'adm-1',
          email: 'admin@laundrytrack.id',
          fullName: 'Admin Utama',
          role: UserRole.admin,
        ),
        _makeUser(
          id: 'cust-1',
          email: 'sinta@laundrytrack.id',
          fullName: 'Sinta Dewi',
          role: UserRole.customer,
        ),
        _makeUser(
          id: 'pet-1',
          email: 'made@laundrytrack.id',
          fullName: 'Made Petugas',
          role: UserRole.petugas,
        ),
      ]);

      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);

      final success = await provider.loadUsers();

      expect(success, isTrue);
      expect(provider.users.length, 2);
      expect(provider.users.any((u) => u.isAdmin), isFalse);
      expect(provider.totalCustomers, 1);
      expect(provider.totalPetugas, 1);
    });

    test('3. Berhasil membuat akun Petugas dan memperbarui state', () async {
      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);

      final success = await provider.createPetugas(
        fullName: 'Komang Petugas',
        email: 'komang.petugas@laundrytrack.id',
        phone: '081234567891',
        password: 'Password123!',
      );

      expect(success, isTrue);
      expect(provider.isSubmitting, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.users.length, 1);
      expect(provider.users.single.role, UserRole.petugas);
      expect(provider.users.single.fullName, 'Komang Petugas');
      expect(provider.users.single.phone, '081234567891');
      expect(provider.users.single.isActive, isTrue);
      expect(repo.createCallCount, 1);
    });

    test('4. Gagal membuat akun karena email tidak valid', () async {
      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);

      final success = await provider.createPetugas(
        fullName: 'Made Petugas',
        email: 'email-tidak-valid',
        phone: '081234567891',
        password: 'Password123',
      );

      expect(success, isFalse);
      expect(provider.hasError, isTrue);
      expect(provider.errorMessage, 'Format email tidak valid.');
      expect(repo.createCallCount, 0);
      expect(provider.users, isEmpty);
    });

    test('5. Gagal membuat akun karena email sudah digunakan', () async {
      repo.onCreatePetugasAccount = ({
        required fullName,
        required email,
        phone,
        required password,
      }) async {
        throw const UserManagementFailureException(
          'Email sudah terdaftar. Gunakan alamat email lain.',
        );
      };

      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);

      final success = await provider.createPetugas(
        fullName: 'Made Petugas',
        email: 'existing@laundrytrack.id',
        phone: '081234567891',
        password: 'Password123',
      );

      expect(success, isFalse);
      expect(provider.isSubmitting, isFalse);
      expect(
        provider.errorMessage,
        'Email sudah terdaftar. Gunakan alamat email lain.',
      );
    });

    test('6. Gagal membuat akun ketika Edge Function menolak akses', () async {
      repo.onCreatePetugasAccount = ({
        required fullName,
        required email,
        phone,
        required password,
      }) async {
        throw const UserManagementFailureException(
          'Akses ditolak. Hanya Admin aktif yang dapat membuat akun Petugas.',
        );
      };

      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);

      final success = await provider.createPetugas(
        fullName: 'Made Petugas',
        email: 'made@laundrytrack.id',
        password: 'Password123',
      );

      expect(success, isFalse);
      expect(provider.isSubmitting, isFalse);
      expect(
        provider.errorMessage,
        'Akses ditolak. Hanya Admin aktif yang dapat membuat akun Petugas.',
      );
    });

    test('7. Berhasil mengubah nama pengguna', () async {
      repo.storedUsers.add(
        _makeUser(
          id: 'u-1',
          email: 'user@laundrytrack.id',
          fullName: 'Nama Lama',
          phone: '081234567890',
          role: UserRole.customer,
        ),
      );

      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);
      await provider.loadUsers();

      final success = await provider.updateUser(
        userId: 'u-1',
        fullName: 'Nama Baru',
        phone: '081234567890',
        role: UserRole.customer,
      );

      expect(success, isTrue);
      expect(provider.users.single.fullName, 'Nama Baru');
      expect(provider.errorMessage, isNull);
    });

    test('8. Berhasil mengubah nomor telepon (termasuk mengosongkan)', () async {
      repo.storedUsers.add(
        _makeUser(
          id: 'u-1',
          email: 'user@laundrytrack.id',
          fullName: 'Budi Santoso',
          phone: '081234567890',
          role: UserRole.customer,
        ),
      );

      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);
      await provider.loadUsers();

      final updatedPhone = await provider.updateUser(
        userId: 'u-1',
        fullName: 'Budi Santoso',
        phone: '089911223344',
        role: UserRole.customer,
      );
      expect(updatedPhone, isTrue);
      expect(provider.users.single.phone, '089911223344');

      final clearedPhone = await provider.updateUser(
        userId: 'u-1',
        fullName: 'Budi Santoso',
        phone: '   ',
        role: UserRole.customer,
      );
      expect(clearedPhone, isTrue);
      expect(provider.users.single.phone, isNull);
    });

    test('9. Berhasil mengubah role yang diizinkan (Customer <-> Petugas)', () async {
      repo.storedUsers.add(
        _makeUser(
          id: 'u-1',
          email: 'user@laundrytrack.id',
          fullName: 'Dian Customer',
          role: UserRole.customer,
        ),
      );

      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);
      await provider.loadUsers();

      final toPetugas = await provider.updateUser(
        userId: 'u-1',
        fullName: 'Dian Customer',
        role: UserRole.petugas,
      );
      expect(toPetugas, isTrue);
      expect(provider.users.single.role, UserRole.petugas);
      expect(provider.totalPetugas, 1);
      expect(provider.totalCustomers, 0);

      final toCustomer = await provider.updateUser(
        userId: 'u-1',
        fullName: 'Dian Customer',
        role: UserRole.customer,
      );
      expect(toCustomer, isTrue);
      expect(provider.users.single.role, UserRole.customer);
    });

    test('10. Menolak perubahan role menjadi Admin', () async {
      repo.storedUsers.add(
        _makeUser(
          id: 'u-1',
          email: 'user@laundrytrack.id',
          fullName: 'Dian Customer',
          role: UserRole.customer,
        ),
      );

      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);
      await provider.loadUsers();

      final success = await provider.updateUser(
        userId: 'u-1',
        fullName: 'Dian Customer',
        role: UserRole.admin,
      );

      expect(success, isFalse);
      expect(provider.hasError, isTrue);
      expect(
        provider.errorMessage,
        'Role Admin tidak dapat diberikan melalui pengelolaan pengguna.',
      );
      expect(repo.updateCallCount, 0);
      expect(provider.users.single.role, UserRole.customer);
    });

    test('11. Berhasil menonaktifkan akun dan menolak menonaktifkan akun sendiri', () async {
      repo.storedUsers.add(
        _makeUser(
          id: 'u-1',
          email: 'petugas@laundrytrack.id',
          fullName: 'Made Petugas',
          role: UserRole.petugas,
          isActive: true,
        ),
      );

      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);
      await provider.loadUsers();

      final selfDeactivate = await provider.toggleUserActiveStatus(
        userId: 'u-1',
        isActive: false,
        currentAdminId: 'u-1',
      );
      expect(selfDeactivate, isFalse);
      expect(repo.toggleCallCount, 0);

      final deactivated = await provider.toggleUserActiveStatus(
        userId: 'u-1',
        isActive: false,
        currentAdminId: 'admin-99',
      );

      expect(deactivated, isTrue);
      expect(provider.users.single.isActive, isFalse);
      expect(provider.inactiveUsersCount, 1);
      expect(provider.activeUsersCount, 0);
    });

    test('12. Berhasil mengaktifkan kembali akun', () async {
      repo.storedUsers.add(
        _makeUser(
          id: 'u-1',
          email: 'petugas@laundrytrack.id',
          fullName: 'Made Petugas',
          role: UserRole.petugas,
          isActive: false,
        ),
      );

      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);
      await provider.loadUsers();

      final reactivated = await provider.toggleUserActiveStatus(
        userId: 'u-1',
        isActive: true,
      );

      expect(reactivated, isTrue);
      expect(provider.users.single.isActive, isTrue);
      expect(provider.activeUsersCount, 1);
      expect(provider.inactiveUsersCount, 0);
    });

    test('13. Menangani kondisi data kosong dengan benar', () async {
      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);

      final success = await provider.loadUsers();

      expect(success, isTrue);
      expect(provider.hasLoaded, isTrue);
      expect(provider.users, isEmpty);
      expect(provider.filteredUsers, isEmpty);
      expect(provider.totalUsers, 0);
      expect(provider.errorMessage, isNull);
    });

    test('14. Menangani kegagalan koneksi dan exception tak terduga', () async {
      repo.onFetchManagedUsers = () async =>
          throw const UserManagementFailureException(
            'Tidak dapat memuat daftar pengguna. Periksa koneksi jaringan Anda.',
          );

      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);

      final loadFailed = await provider.loadUsers();
      expect(loadFailed, isFalse);
      expect(provider.isLoading, isFalse);
      expect(provider.hasError, isTrue);
      expect(
        provider.errorMessage,
        'Tidak dapat memuat daftar pengguna. Periksa koneksi jaringan Anda.',
      );

      repo.onFetchManagedUsers = () async => throw StateError('Unexpected');
      final unexpectedFailed = await provider.loadUsers();
      expect(unexpectedFailed, isFalse);
      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, isNotEmpty);
    });

    test('15. Loading state kembali normal, cegah request ganda, dan aman setelah dispose', () async {
      final loadCompleter = Completer<List<UserProfile>>();
      repo.onFetchManagedUsers = () => loadCompleter.future;

      final provider = UserManagementProvider(userManagementRepository: repo);
      final loadingStates = <bool>[];
      provider.addListener(() {
        loadingStates.add(provider.isLoading);
      });

      final firstLoad = provider.loadUsers();
      final duplicateLoad = await provider.loadUsers();

      expect(duplicateLoad, isFalse);
      expect(repo.fetchCallCount, 1);
      expect(provider.isLoading, isTrue);

      loadCompleter.complete(<UserProfile>[
        _makeUser(
          id: 'u-1',
          email: 'budi@laundrytrack.id',
          fullName: 'Budi',
        ),
      ]);
      expect(await firstLoad, isTrue);
      expect(provider.isLoading, isFalse);
      expect(loadingStates, <bool>[true, false]);

      // Cegah submit ganda createPetugas & uji notifyListeners setelah dispose
      final createCompleter = Completer<UserProfile>();
      repo.onCreatePetugasAccount = ({
        required fullName,
        required email,
        phone,
        required password,
      }) => createCompleter.future;

      final firstCreate = provider.createPetugas(
        fullName: 'Petugas Satu',
        email: 'satu@laundrytrack.id',
        password: 'Password123',
      );
      final duplicateCreate = await provider.createPetugas(
        fullName: 'Petugas Satu',
        email: 'satu@laundrytrack.id',
        password: 'Password123',
      );
      expect(duplicateCreate, isFalse);
      expect(repo.createCallCount, 1);

      var notificationsAfterDispose = 0;
      provider.addListener(() {
        notificationsAfterDispose++;
      });
      provider.dispose();

      createCompleter.complete(
        _makeUser(
          id: 'u-2',
          email: 'satu@laundrytrack.id',
          fullName: 'Petugas Satu',
          role: UserRole.petugas,
        ),
      );
      expect(await firstCreate, isFalse);
      expect(notificationsAfterDispose, 0);
    });

    test('16. Filter pencarian, role, dan status bekerja tanpa request tambahan', () async {
      repo.storedUsers.addAll(<UserProfile>[
        _makeUser(
          id: '1',
          email: 'andi@laundrytrack.id',
          fullName: 'Andi Customer',
          role: UserRole.customer,
          isActive: true,
        ),
        _makeUser(
          id: '2',
          email: 'budi@laundrytrack.id',
          fullName: 'Budi Petugas',
          role: UserRole.petugas,
          isActive: false,
        ),
      ]);

      final provider = UserManagementProvider(userManagementRepository: repo);
      addTearDown(provider.dispose);
      await provider.loadUsers();

      expect(repo.fetchCallCount, 1);

      provider.setSearchQuery('budi');
      expect(provider.filteredUsers.length, 1);
      expect(provider.filteredUsers.single.id, '2');

      provider.setSearchQuery('');
      provider.setRoleFilter(UserRole.customer);
      expect(provider.filteredUsers.length, 1);
      expect(provider.filteredUsers.single.id, '1');

      provider.setRoleFilter(null);
      provider.setActiveFilter(false);
      expect(provider.filteredUsers.length, 1);
      expect(provider.filteredUsers.single.id, '2');

      provider.resetFilters();
      expect(provider.filteredUsers.length, 2);
      expect(repo.fetchCallCount, 1);
    });
  });

  group('AdminUsersScreen & Route Guard T08', () {
    Widget wrapWithProviders({
      required Widget child,
      required UserManagementProvider userManagementProvider,
      UserProfile? currentProfile,
    }) {
      final connectivityProvider = ConnectivityProvider(
        autoInitialize: false,
        checkConnectivity: () async => const <ConnectivityResult>[
          ConnectivityResult.wifi,
        ],
        onConnectivityChanged: () =>
            const Stream<List<ConnectivityResult>>.empty(),
      );
      final authProvider = AuthProvider(
        authRepository: _StubAuthRepository(
          user: currentProfile != null
              ? AuthSessionUser(
                  id: currentProfile.id,
                  email: currentProfile.email,
                )
              : null,
        ),
        profileRepository: _StubProfileRepository(profile: currentProfile),
      );

      return MultiProvider(
        providers: [
          ChangeNotifierProvider<ConnectivityProvider>.value(
            value: connectivityProvider,
          ),
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider<UserManagementProvider>.value(
            value: userManagementProvider,
          ),
        ],
        child: MaterialApp(home: child),
      );
    }

    testWidgets(
      'AdminUsersScreen menampilkan ringkasan, daftar pengguna, form Tambah Petugas tanpa pilihan role, edit, dan konfirmasi nonaktifkan',
      (WidgetTester tester) async {
        repo.storedUsers.addAll(<UserProfile>[
          _makeUser(
            id: 'cust-1',
            email: 'sinta@laundrytrack.id',
            fullName: 'Sinta Customer',
            phone: '081234567890',
            role: UserRole.customer,
            isActive: true,
          ),
          _makeUser(
            id: 'pet-1',
            email: 'made@laundrytrack.id',
            fullName: 'Made Petugas',
            phone: '081299887766',
            role: UserRole.petugas,
            isActive: true,
          ),
        ]);

        final provider = UserManagementProvider(userManagementRepository: repo);
        addTearDown(provider.dispose);

        await tester.pumpWidget(
          wrapWithProviders(
            userManagementProvider: provider,
            currentProfile: _makeUser(
              id: 'admin-1',
              email: 'admin@laundrytrack.id',
              fullName: 'Admin Laundry',
              role: UserRole.admin,
              isActive: true,
            ),
            child: const AdminUsersScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(LaundryTrackLogo), findsOneWidget);
        expect(find.text('Kelola Pengguna'), findsWidgets);

        final listScrollable = find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first;

        // Scroll ke bawah untuk melihat daftar pengguna, lalu scroll kembali ke atas.
        await tester.drag(listScrollable, const Offset(0, -350));
        await tester.pumpAndSettle();
        expect(find.text('Made Petugas'), findsOneWidget);
        expect(find.text('Sinta Customer'), findsOneWidget);

        await tester.drag(listScrollable, const Offset(0, 350));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tambah Petugas'));
        await tester.pumpAndSettle();

        expect(find.text('Tambah Akun Petugas'), findsOneWidget);
        expect(find.byType(DropdownButtonFormField<UserRole>), findsNothing);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nama Lengkap *'),
          'Ketut Petugas',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Email *'),
          'ketut@laundrytrack.id',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nomor Telepon'),
          '081355667788',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Password Awal *'),
          'Rahasia123',
        );
        await tester.ensureVisible(find.text('Buat Akun'));
        await tester.tap(find.text('Buat Akun'));
        await tester.pumpAndSettle();

        expect(
          find.text('Akun Petugas "Ketut Petugas" berhasil dibuat.'),
          findsOneWidget,
        );
        expect(
          provider.users.any((u) => u.email == 'ketut@laundrytrack.id'),
          isTrue,
        );

        // Tunggu SnackBar tertutup sebelum interaksi Switch berikutnya.
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // Nonaktifkan akun pertama melalui Switch -> memunculkan dialog konfirmasi
        await tester.drag(listScrollable, const Offset(0, -350));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(Switch).first);
        await tester.pumpAndSettle();

        expect(find.text('Nonaktifkan Akun Pengguna?'), findsOneWidget);
        await tester.tap(find.text('Nonaktifkan'));
        await tester.pumpAndSettle();

        expect(provider.inactiveUsersCount, 1);

        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // Edit pengguna pertama -> verifikasi form edit tidak memuat role Admin
        await tester.ensureVisible(find.text('Ubah').first);
        await tester.tap(find.text('Ubah').first);
        await tester.pumpAndSettle();

        expect(find.text('Ubah Data Pengguna'), findsOneWidget);
        expect(find.byType(DropdownButtonFormField<UserRole>), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(DropdownButtonFormField<UserRole>),
            matching: find.text('Admin'),
          ),
          findsNothing,
        );

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Nama Lengkap *'),
          'Ketut Petugas Senior',
        );
        await tester.ensureVisible(find.text('Simpan'));
        await tester.tap(find.text('Simpan'));
        await tester.pumpAndSettle();

        expect(
          provider.users.any((u) => u.fullName == 'Ketut Petugas Senior'),
          isTrue,
        );
      },
    );

    testWidgets(
      'AdminUsersScreen menampilkan EmptyStateWidget saat daftar kosong dan tombol Coba Lagi saat error',
      (WidgetTester tester) async {
        final emptyProvider = UserManagementProvider(
          userManagementRepository: repo,
        );
        addTearDown(emptyProvider.dispose);

        await tester.pumpWidget(
          wrapWithProviders(
            userManagementProvider: emptyProvider,
            child: const AdminUsersScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(EmptyStateWidget), findsOneWidget);
        expect(find.text('Belum Ada Pengguna Terdaftar'), findsOneWidget);

        repo.onFetchManagedUsers = () async =>
            throw const UserManagementFailureException('Koneksi terputus.');
        final errorProvider = UserManagementProvider(
          userManagementRepository: repo,
        );
        addTearDown(errorProvider.dispose);

        await tester.pumpWidget(
          wrapWithProviders(
            userManagementProvider: errorProvider,
            child: AdminUsersScreen(key: UniqueKey()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Gagal Memuat Pengguna'), findsOneWidget);
        expect(find.text('Koneksi terputus.'), findsOneWidget);
        expect(find.text('Coba Lagi'), findsOneWidget);
      },
    );

    testWidgets(
      'AppRouter mengizinkan Admin aktif mengakses /admin/users dan menolak Customer & Petugas',
      (WidgetTester tester) async {
        final connectivityProvider = ConnectivityProvider(
          autoInitialize: false,
          checkConnectivity: () async => const <ConnectivityResult>[
            ConnectivityResult.wifi,
          ],
          onConnectivityChanged: () =>
              const Stream<List<ConnectivityResult>>.empty(),
        );
        await connectivityProvider.initialize();
        addTearDown(connectivityProvider.dispose);

        final customerAuth = AuthProvider(
          authRepository: _StubAuthRepository(
            user: const AuthSessionUser(
              id: 'cust-1',
              email: 'cust@laundrytrack.id',
            ),
          ),
          profileRepository: _StubProfileRepository(
            profile: _makeUser(
              id: 'cust-1',
              email: 'cust@laundrytrack.id',
              fullName: 'Customer',
              role: UserRole.customer,
              isActive: true,
            ),
          ),
        );
        await customerAuth.initialize();
        addTearDown(customerAuth.dispose);

        expect(
          AppRouter.resolveGuardedRoute(
            requestedRoute: AppRoutes.adminUsers,
            auth: customerAuth,
          ),
          AppRoutes.customerHome,
        );

        final petugasAuth = AuthProvider(
          authRepository: _StubAuthRepository(
            user: const AuthSessionUser(
              id: 'pet-1',
              email: 'pet@laundrytrack.id',
            ),
          ),
          profileRepository: _StubProfileRepository(
            profile: _makeUser(
              id: 'pet-1',
              email: 'pet@laundrytrack.id',
              fullName: 'Petugas',
              role: UserRole.petugas,
              isActive: true,
            ),
          ),
        );
        await petugasAuth.initialize();
        addTearDown(petugasAuth.dispose);

        expect(
          AppRouter.resolveGuardedRoute(
            requestedRoute: AppRoutes.adminUsers,
            auth: petugasAuth,
          ),
          AppRoutes.petugasOrders,
        );

        final adminAuth = AuthProvider(
          authRepository: _StubAuthRepository(
            user: const AuthSessionUser(
              id: 'admin-1',
              email: 'admin@laundrytrack.id',
            ),
          ),
          profileRepository: _StubProfileRepository(
            profile: _makeUser(
              id: 'admin-1',
              email: 'admin@laundrytrack.id',
              fullName: 'Admin',
              role: UserRole.admin,
              isActive: true,
            ),
          ),
        );
        await adminAuth.initialize();
        addTearDown(adminAuth.dispose);

        expect(
          AppRouter.resolveGuardedRoute(
            requestedRoute: AppRoutes.adminUsers,
            auth: adminAuth,
          ),
          AppRoutes.adminUsers,
        );

        final userManagementProvider = UserManagementProvider(
          userManagementRepository: repo,
        );
        addTearDown(userManagementProvider.dispose);

        final router = AppRouter(authProvider: adminAuth);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ConnectivityProvider>.value(
                value: connectivityProvider,
              ),
              ChangeNotifierProvider<AuthProvider>.value(value: adminAuth),
              ChangeNotifierProvider<UserManagementProvider>.value(
                value: userManagementProvider,
              ),
            ],
            child: MaterialApp(
              onGenerateRoute: router.onGenerateRoute,
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(
                        context,
                      ).pushNamed(AppRoutes.adminUsers),
                      child: const Text('Buka Kelola Pengguna'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Buka Kelola Pengguna'));
        await tester.pumpAndSettle();

        expect(find.byType(AdminUsersScreen), findsOneWidget);
      },
    );
  });
}

class _StubAuthRepository implements AuthRepository {
  _StubAuthRepository({this.user});

  final AuthSessionUser? user;

  @override
  AuthSessionUser? get currentUser => user;

  @override
  Stream<AuthSessionEvent> get onAuthStateChange =>
      const Stream<AuthSessionEvent>.empty();

  @override
  Future<AuthSessionUser> signInWithPassword({
    required String email,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<SignUpResult> signUpCustomer({
    required String fullName,
    required String email,
    required String password,
  }) async {
    throw UnimplementedError();
  }

  @override
  Future<void> signOut() async {}
}

class _StubProfileRepository implements ProfileRepository {
  _StubProfileRepository({this.profile});

  final UserProfile? profile;

  @override
  Future<UserProfile?> fetchCurrentUserProfile() async => profile;

  @override
  bool isAccountActive(UserProfile profile) => profile.isActive;
}
