import 'package:flutter/foundation.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/repositories/user_management_repository.dart';

/// Provider pengelolaan akun Customer dan Petugas untuk Admin sesuai pola
/// arsitektur Screen → Provider → Repository → Supabase.
class UserManagementProvider extends ChangeNotifier {
  UserManagementProvider({
    required UserManagementRepository userManagementRepository,
  }) : _repository = userManagementRepository;

  final UserManagementRepository _repository;

  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _phoneRegex = RegExp(r'^[0-9+\-\s()]{8,20}$');

  List<UserProfile> _users = <UserProfile>[];
  bool _isLoading = false;
  bool _isSubmitting = false;
  bool _hasLoaded = false;
  String? _updatingUserId;
  String? _errorMessage;
  bool _isDisposed = false;

  String _searchQuery = '';
  UserRole? _roleFilter;
  bool? _activeFilter;

  /// Seluruh akun yang dikelola (Customer dan Petugas).
  List<UserProfile> get users => List.unmodifiable(_users);

  /// Daftar akun setelah menerapkan filter pencarian, role, dan status aktif.
  List<UserProfile> get filteredUsers {
    final query = _searchQuery.trim().toLowerCase();
    return List.unmodifiable(
      _users.where((user) {
        if (_roleFilter != null && user.role != _roleFilter) {
          return false;
        }
        if (_activeFilter != null && user.isActive != _activeFilter) {
          return false;
        }
        if (query.isNotEmpty) {
          final matchesName = user.fullName.toLowerCase().contains(query);
          final matchesEmail = user.email.toLowerCase().contains(query);
          final matchesPhone = (user.phone ?? '').toLowerCase().contains(query);
          if (!matchesName && !matchesEmail && !matchesPhone) {
            return false;
          }
        }
        return true;
      }),
    );
  }

  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  bool get hasLoaded => _hasLoaded;
  String? get updatingUserId => _updatingUserId;
  String? get errorMessage => _errorMessage;
  bool get hasError => _errorMessage != null;

  String get searchQuery => _searchQuery;
  UserRole? get roleFilter => _roleFilter;
  bool? get activeFilter => _activeFilter;
  bool get hasActiveFilters =>
      _searchQuery.trim().isNotEmpty ||
      _roleFilter != null ||
      _activeFilter != null;

  int get totalUsers => _users.length;
  int get totalCustomers => _users.where((u) => u.isCustomer).length;
  int get totalPetugas => _users.where((u) => u.isPetugas).length;
  int get activeUsersCount => _users.where((u) => u.isActive).length;
  int get inactiveUsersCount => _users.where((u) => !u.isActive).length;

  bool isUpdatingUser(String userId) =>
      _isSubmitting && _updatingUserId == userId;

  /// Mengambil daftar akun Customer dan Petugas dari repository.
  Future<bool> loadUsers() async {
    if (_isDisposed || _isLoading) return false;

    _isLoading = true;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      final result = await _repository.fetchManagedUsers();
      if (_isDisposed) return false;

      _users = _sortedUsers(
        result.where((user) => user.role != UserRole.admin).toList(),
      );
      _hasLoaded = true;
      return true;
    } on UserManagementFailureException catch (error) {
      if (_isDisposed) return false;
      _errorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _errorMessage = 'Gagal memuat daftar pengguna. Silakan coba lagi.';
      return false;
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Memuat ulang daftar akun pengguna.
  Future<bool> refreshUsers() => loadUsers();

  /// Mengambil detail satu akun pengguna berdasarkan [userId].
  Future<UserProfile?> fetchUserDetail(String userId) async {
    if (_isDisposed) return null;

    _errorMessage = null;
    try {
      final user = await _repository.fetchUserById(userId);
      if (_isDisposed) return null;
      if (user != null && user.role != UserRole.admin) {
        _upsertUserInState(user);
        _safeNotifyListeners();
      }
      return user;
    } on UserManagementFailureException catch (error) {
      if (_isDisposed) return null;
      _errorMessage = error.message;
      _safeNotifyListeners();
      return null;
    } catch (_) {
      if (_isDisposed) return null;
      _errorMessage = 'Gagal memuat detail pengguna. Silakan coba lagi.';
      _safeNotifyListeners();
      return null;
    }
  }

  /// Membuat akun Petugas baru melalui Edge Function tanpa menyimpan password
  /// di dalam state Provider.
  Future<bool> createPetugas({
    required String fullName,
    required String email,
    String? phone,
    required String password,
  }) async {
    final trimmedName = fullName.trim();
    final normalizedEmail = email.trim().toLowerCase();
    final trimmedPhone = phone?.trim();
    final normalizedPhone =
        (trimmedPhone != null && trimmedPhone.isNotEmpty) ? trimmedPhone : null;

    if (trimmedName.length < 2) {
      _setValidationError('Nama lengkap wajib diisi minimal 2 karakter.');
      return false;
    }
    if (normalizedEmail.isEmpty || !_emailRegex.hasMatch(normalizedEmail)) {
      _setValidationError('Format email tidak valid.');
      return false;
    }
    if (password.trim().isEmpty || password.length < 6) {
      _setValidationError(
        'Password awal minimal 6 karakter dan tidak boleh hanya berisi spasi.',
      );
      return false;
    }
    if (normalizedPhone != null && !_phoneRegex.hasMatch(normalizedPhone)) {
      _setValidationError('Format nomor telepon tidak valid.');
      return false;
    }

    return _runMutation(
      action: () async {
        final createdUser = await _repository.createPetugasAccount(
          fullName: trimmedName,
          email: normalizedEmail,
          phone: normalizedPhone,
          password: password,
        );
        if (_isDisposed) return false;
        _upsertUserInState(createdUser);
        _hasLoaded = true;
        return true;
      },
      fallbackErrorMessage: 'Gagal membuat akun Petugas. Silakan coba lagi.',
    );
  }

  /// Memperbarui nama, nomor telepon, dan role (`customer` atau `petugas`).
  Future<bool> updateUser({
    required String userId,
    required String fullName,
    String? phone,
    required UserRole role,
  }) async {
    final trimmedName = fullName.trim();
    final trimmedPhone = phone?.trim();
    final normalizedPhone =
        (trimmedPhone != null && trimmedPhone.isNotEmpty) ? trimmedPhone : null;

    if (userId.trim().isEmpty) {
      _setValidationError('ID pengguna tidak valid.');
      return false;
    }
    if (trimmedName.length < 2) {
      _setValidationError('Nama lengkap wajib diisi minimal 2 karakter.');
      return false;
    }
    if (normalizedPhone != null && !_phoneRegex.hasMatch(normalizedPhone)) {
      _setValidationError('Format nomor telepon tidak valid.');
      return false;
    }
    if (role == UserRole.admin) {
      _setValidationError(
        'Role Admin tidak dapat diberikan melalui pengelolaan pengguna.',
      );
      return false;
    }

    final existing = _findUserById(userId);
    if (existing != null && existing.isAdmin) {
      _setValidationError(
        'Akun Admin tidak dapat diubah melalui menu pengelolaan pengguna.',
      );
      return false;
    }

    return _runMutation(
      targetUserId: userId,
      action: () async {
        final updated = await _repository.updateUserProfile(
          userId: userId,
          fullName: trimmedName,
          phone: normalizedPhone,
          role: role,
        );
        if (_isDisposed) return false;
        _upsertUserInState(updated);
        return true;
      },
      fallbackErrorMessage:
          'Gagal memperbarui data pengguna. Silakan coba lagi.',
    );
  }

  /// Mengaktifkan atau menonaktifkan akun Customer/Petugas.
  Future<bool> toggleUserActiveStatus({
    required String userId,
    required bool isActive,
    String? currentAdminId,
  }) async {
    if (userId.trim().isEmpty) {
      _setValidationError('ID pengguna tidak valid.');
      return false;
    }

    if (currentAdminId != null &&
        currentAdminId.trim() == userId.trim() &&
        !isActive) {
      _setValidationError(
        'Anda tidak dapat menonaktifkan akun Anda sendiri.',
      );
      return false;
    }

    final existing = _findUserById(userId);
    if (existing != null && existing.isAdmin) {
      _setValidationError(
        'Akun Admin tidak dapat dinonaktifkan melalui menu ini.',
      );
      return false;
    }

    return _runMutation(
      targetUserId: userId,
      action: () async {
        final updated = await _repository.setUserActiveStatus(
          userId: userId,
          isActive: isActive,
        );
        if (_isDisposed) return false;
        _upsertUserInState(updated);
        return true;
      },
      fallbackErrorMessage:
          'Gagal mengubah status akun pengguna. Silakan coba lagi.',
    );
  }

  void setSearchQuery(String query) {
    if (_isDisposed || _searchQuery == query) return;
    _searchQuery = query;
    _safeNotifyListeners();
  }

  void setRoleFilter(UserRole? role) {
    if (_isDisposed) return;
    final sanitized = role == UserRole.admin ? null : role;
    if (_roleFilter == sanitized) return;
    _roleFilter = sanitized;
    _safeNotifyListeners();
  }

  void setActiveFilter(bool? isActive) {
    if (_isDisposed || _activeFilter == isActive) return;
    _activeFilter = isActive;
    _safeNotifyListeners();
  }

  void resetFilters() {
    if (_isDisposed || !hasActiveFilters) return;
    _searchQuery = '';
    _roleFilter = null;
    _activeFilter = null;
    _safeNotifyListeners();
  }

  void clearError() {
    if (_isDisposed || _errorMessage == null) return;
    _errorMessage = null;
    _safeNotifyListeners();
  }

  /// Mengosongkan seluruh daftar & filter akun saat logout atau berganti akun.
  void reset() {
    if (_isDisposed) return;
    _users = <UserProfile>[];
    _isLoading = false;
    _isSubmitting = false;
    _hasLoaded = false;
    _updatingUserId = null;
    _errorMessage = null;
    _searchQuery = '';
    _roleFilter = null;
    _activeFilter = null;
    _safeNotifyListeners();
  }

  Future<bool> _runMutation({
    String? targetUserId,
    required Future<bool> Function() action,
    required String fallbackErrorMessage,
  }) async {
    if (_isDisposed || _isSubmitting) return false;

    _isSubmitting = true;
    _updatingUserId = targetUserId;
    _errorMessage = null;
    _safeNotifyListeners();

    try {
      return await action();
    } on UserManagementFailureException catch (error) {
      if (_isDisposed) return false;
      _errorMessage = error.message;
      return false;
    } catch (_) {
      if (_isDisposed) return false;
      _errorMessage = fallbackErrorMessage;
      return false;
    } finally {
      if (!_isDisposed) {
        _isSubmitting = false;
        _updatingUserId = null;
        _safeNotifyListeners();
      }
    }
  }

  void _setValidationError(String message) {
    if (_isDisposed) return;
    _errorMessage = message;
    _safeNotifyListeners();
  }

  UserProfile? _findUserById(String userId) {
    for (final user in _users) {
      if (user.id == userId) return user;
    }
    return null;
  }

  void _upsertUserInState(UserProfile user) {
    final index = _users.indexWhere((item) => item.id == user.id);
    if (index == -1) {
      _users = _sortedUsers(<UserProfile>[..._users, user]);
    } else {
      final next = List<UserProfile>.from(_users);
      next[index] = user;
      _users = _sortedUsers(next);
    }
  }

  List<UserProfile> _sortedUsers(List<UserProfile> items) {
    final sorted = List<UserProfile>.from(items);
    sorted.sort((a, b) {
      final nameCompare = a.fullName.toLowerCase().compareTo(
        b.fullName.toLowerCase(),
      );
      if (nameCompare != 0) return nameCompare;
      return a.email.toLowerCase().compareTo(b.email.toLowerCase());
    });
    return sorted;
  }

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
