import 'package:flutter/material.dart';
import 'package:laundry_track/models/user_profile.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/user_management_provider.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/laundry_character_illustration.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';
import 'package:laundry_track/widgets/laundry_ui_components.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';
import 'package:provider/provider.dart';

/// Halaman pengelolaan akun Customer dan Petugas oleh Admin (`/admin/users`).
///
/// Hanya berkomunikasi dengan [UserManagementProvider] dan [AuthProvider]
/// sesuai arsitektur wajib Screen → Provider → Repository → Supabase.
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<UserManagementProvider>().loadUsers();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refreshUsers() {
    return context.read<UserManagementProvider>().refreshUsers();
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    await auth.signOut();
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  Future<void> _openCreatePetugasSheet() async {
    final provider = context.read<UserManagementProvider>();
    if (provider.isSubmitting) return;

    final savedMessage = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _CreatePetugasSheet(),
    );

    if (!mounted || savedMessage == null) return;
    _showSnackBar(savedMessage, isError: false);
  }

  Future<void> _openEditUserSheet(UserProfile user) async {
    final provider = context.read<UserManagementProvider>();
    if (provider.isSubmitting) return;

    final savedMessage = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _EditUserSheet(user: user),
    );

    if (!mounted || savedMessage == null) return;
    _showSnackBar(savedMessage, isError: false);
  }

  Future<void> _toggleUserStatus(UserProfile user, bool nextIsActive) async {
    final provider = context.read<UserManagementProvider>();
    if (provider.isSubmitting) return;

    final currentAdminId = context.read<AuthProvider>().profile?.id;

    if (!nextIsActive) {
      final confirmed = await _confirmDeactivation(user);
      if (!mounted || !confirmed) return;
    }

    final success = await provider.toggleUserActiveStatus(
      userId: user.id,
      isActive: nextIsActive,
      currentAdminId: currentAdminId,
    );

    if (!mounted) return;
    if (success) {
      final actionLabel = nextIsActive ? 'diaktifkan kembali' : 'dinonaktifkan';
      _showSnackBar(
        'Akun "${user.fullName}" berhasil $actionLabel.',
        isError: false,
      );
    } else {
      _showSnackBar(
        provider.errorMessage ?? 'Gagal mengubah status akun pengguna.',
        isError: true,
      );
    }
  }

  Future<bool> _confirmDeactivation(UserProfile user) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Nonaktifkan Akun Pengguna?'),
          content: Text(
            'Akun "${user.fullName}" (${user.email}) tidak akan dapat login maupun mengakses data LaundryTrack sampai diaktifkan kembali. Data akun dan riwayatnya tetap tersimpan.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.warningColor,
              ),
              child: const Text('Nonaktifkan'),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  void _showSnackBar(String message, {required bool isError}) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.errorColor : AppTheme.successColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final provider = context.watch<UserManagementProvider>();
    final users = provider.users;
    final filteredUsers = provider.filteredUsers;

    return Scaffold(
      appBar: LaundryAppBar(
        title: 'Kelola Pengguna',
        subtitle: 'Akun Customer & Petugas Laundry',
        actions: [
          IconButton(
            tooltip: 'Muat Ulang Pengguna',
            onPressed: provider.isLoading || provider.isSubmitting
                ? null
                : _refreshUsers,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Tentang Aplikasi',
            onPressed: auth.isSubmitting
                ? null
                : () => Navigator.of(context).pushNamed(AppRoutes.about),
            icon: const Icon(Icons.info_outline_rounded),
          ),
          IconButton(
            tooltip: 'Keluar',
            onPressed: auth.isSubmitting ? null : _logout,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const NetworkErrorBanner(),
            Expanded(
              child: _buildBody(
                context: context,
                provider: provider,
                users: users,
                filteredUsers: filteredUsers,
                currentAdminId: auth.profile?.id,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required UserManagementProvider provider,
    required List<UserProfile> users,
    required List<UserProfile> filteredUsers,
    required String? currentAdminId,
  }) {
    if (provider.isLoading && users.isEmpty) {
      return const LaundryLoadingSkeleton(
        message: 'Memuat daftar pengguna...',
      );
    }

    if (provider.hasError && users.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: const BoxDecoration(
                        color: AppTheme.errorSurfaceColor,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.error_outline_rounded,
                        color: AppTheme.errorColor,
                        size: 30,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Gagal Memuat Pengguna',
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      provider.errorMessage ??
                          'Terjadi gangguan saat mengambil data pengguna.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: provider.isLoading ? null : _refreshUsers,
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (users.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refreshUsers,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: EmptyStateWidget(
                  icon: Icons.manage_accounts_outlined,
                  title: 'Belum Ada Pengguna Terdaftar',
                  description:
                      'Daftar akun Customer dan Petugas masih kosong. Anda dapat menambahkan akun Petugas baru sekarang.',
                  actionLabel: 'Tambah Petugas',
                  onAction: _openCreatePetugasSheet,
                ),
              ),
            );
          },
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _refreshUsers,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _AdminUsersHeaderCard(
            isBusy: provider.isSubmitting,
            onAddPetugas: _openCreatePetugasSheet,
          ),
          const SizedBox(height: 12),
          _UserSummaryCard(
            totalCustomers: provider.totalCustomers,
            totalPetugas: provider.totalPetugas,
            activeCount: provider.activeUsersCount,
            inactiveCount: provider.inactiveUsersCount,
          ),
          const SizedBox(height: 12),
          _SearchAndFilterCard(
            searchController: _searchController,
            provider: provider,
          ),
          const SizedBox(height: 16),
          if (filteredUsers.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    const Icon(
                      Icons.person_search_outlined,
                      size: 36,
                      color: AppTheme.textSecondaryColor,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Tidak Ada Pengguna Cocok',
                      style: Theme.of(context).textTheme.titleMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Ubah kata kunci pencarian atau reset filter untuk melihat seluruh akun.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: () {
                        _searchController.clear();
                        provider.resetFilters();
                      },
                      icon: const Icon(Icons.filter_alt_off_outlined),
                      label: const Text('Reset Filter'),
                    ),
                  ],
                ),
              ),
            )
          else
            for (var i = 0; i < filteredUsers.length; i++) ...[
              _UserAccountCard(
                user: filteredUsers[i],
                isBusy: provider.isSubmitting,
                isUpdatingThis: provider.isUpdatingUser(filteredUsers[i].id),
                isCurrentUser:
                    currentAdminId != null &&
                    currentAdminId == filteredUsers[i].id,
                onEdit: () => _openEditUserSheet(filteredUsers[i]),
                onToggleStatus: (value) =>
                    _toggleUserStatus(filteredUsers[i], value),
              ),
              if (i < filteredUsers.length - 1) const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _AdminUsersHeaderCard extends StatelessWidget {
  const _AdminUsersHeaderCard({
    required this.isBusy,
    required this.onAddPetugas,
  });

  final bool isBusy;
  final VoidCallback onAddPetugas;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: AppTheme.brandGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const LaundryTrackLogo(size: 36),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Kelola Pengguna',
                      style: textTheme.titleLarge?.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Kelola akun Customer dan Petugas Laundry, tambah akun Petugas baru, serta atur status aktif.',
                      style: textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.92),
                      ),
                    ),
                  ],
                ),
              ),
              const LaundryCharacterIllustration(
                pose: LaundryCharacterPose.info,
                size: 60,
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: isBusy ? null : onAddPetugas,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppTheme.primaryDarkColor,
            ),
            icon: const Icon(Icons.person_add_alt_1_rounded),
            label: const Text('Tambah Petugas'),
          ),
        ],
      ),
    );
  }
}

class _UserSummaryCard extends StatelessWidget {
  const _UserSummaryCard({
    required this.totalCustomers,
    required this.totalPetugas,
    required this.activeCount,
    required this.inactiveCount,
  });

  final int totalCustomers;
  final int totalPetugas;
  final int activeCount;
  final int inactiveCount;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                _SummaryStatTile(
                  label: 'Customer',
                  value: '$totalCustomers',
                  color: AppTheme.secondaryColor,
                ),
                const SizedBox(width: 12),
                _SummaryStatTile(
                  label: 'Petugas',
                  value: '$totalPetugas',
                  color: AppTheme.primaryDarkColor,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _SummaryStatTile(
                  label: 'Akun Aktif',
                  value: '$activeCount',
                  color: AppTheme.successColor,
                ),
                const SizedBox(width: 12),
                _SummaryStatTile(
                  label: 'Akun Nonaktif',
                  value: '$inactiveCount',
                  color: AppTheme.errorColor,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryStatTile extends StatelessWidget {
  const _SummaryStatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: AppTheme.scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchAndFilterCard extends StatelessWidget {
  const _SearchAndFilterCard({
    required this.searchController,
    required this.provider,
  });

  final TextEditingController searchController;
  final UserManagementProvider provider;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: searchController,
              onChanged: provider.setSearchQuery,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Cari nama atau email pengguna...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: provider.searchQuery.isNotEmpty
                    ? IconButton(
                        tooltip: 'Hapus pencarian',
                        onPressed: () {
                          searchController.clear();
                          provider.setSearchQuery('');
                        },
                        icon: const Icon(Icons.close_rounded),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Semua Role'),
                  selected: provider.roleFilter == null,
                  onSelected: (_) => provider.setRoleFilter(null),
                ),
                ChoiceChip(
                  label: const Text('Customer'),
                  selected: provider.roleFilter == UserRole.customer,
                  onSelected: (_) => provider.setRoleFilter(UserRole.customer),
                ),
                ChoiceChip(
                  label: const Text('Petugas'),
                  selected: provider.roleFilter == UserRole.petugas,
                  onSelected: (_) => provider.setRoleFilter(UserRole.petugas),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Semua Status'),
                  selected: provider.activeFilter == null,
                  onSelected: (_) => provider.setActiveFilter(null),
                ),
                ChoiceChip(
                  label: const Text('Aktif'),
                  selected: provider.activeFilter == true,
                  onSelected: (_) => provider.setActiveFilter(true),
                ),
                ChoiceChip(
                  label: const Text('Nonaktif'),
                  selected: provider.activeFilter == false,
                  onSelected: (_) => provider.setActiveFilter(false),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _UserAccountCard extends StatelessWidget {
  const _UserAccountCard({
    required this.user,
    required this.isBusy,
    required this.isUpdatingThis,
    required this.isCurrentUser,
    required this.onEdit,
    required this.onToggleStatus,
  });

  final UserProfile user;
  final bool isBusy;
  final bool isUpdatingThis;
  final bool isCurrentUser;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggleStatus;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isActive = user.isActive;
    final hasPhone = user.phone != null && user.phone!.trim().isNotEmpty;
    final initials = _buildInitials(user.fullName);

    final avatarBg = isActive
        ? (user.isPetugas
              ? AppTheme.surfaceTintSubtle
              : const Color(0xFFCCFBF1))
        : const Color(0xFFE2E8F0);
    final avatarFg = isActive
        ? (user.isPetugas ? AppTheme.primaryDarkColor : AppTheme.secondaryColor)
        : AppTheme.textSecondaryColor;

    return Card(
      color: isActive ? AppTheme.surfaceColor : const Color(0xFFF8FAFC),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: avatarBg,
                  child: Text(
                    initials,
                    style: textTheme.titleMedium?.copyWith(
                      color: avatarFg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.fullName,
                        style: textTheme.titleMedium?.copyWith(
                          color: isActive
                              ? AppTheme.textPrimaryColor
                              : AppTheme.textSecondaryColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        user.email,
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.phone_outlined,
                            size: 15,
                            color: AppTheme.textSecondaryColor,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              hasPhone
                                  ? user.phone!
                                  : 'Nomor telepon belum diisi',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppTheme.textSecondaryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _RoleBadge(role: user.role),
                _AccountStatusBadge(isActive: isActive),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: isBusy ? null : onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Ubah'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 42),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                ),
                const Spacer(),
                if (isUpdatingThis)
                  const Padding(
                    padding: EdgeInsets.only(right: 12),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                Text(
                  isActive ? 'Aktif' : 'Nonaktif',
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: isActive
                        ? AppTheme.successColor
                        : AppTheme.errorColor,
                  ),
                ),
                const SizedBox(width: 8),
                Switch(
                  value: isActive,
                  onChanged: (isBusy || isCurrentUser || user.isAdmin)
                      ? null
                      : onToggleStatus,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _buildInitials(String fullName) {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge({required this.role});

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final isPetugas = role == UserRole.petugas;
    final bgColor = isPetugas
        ? AppTheme.surfaceTintSubtle
        : const Color(0xFFCCFBF1);
    final fgColor = isPetugas
        ? AppTheme.primaryDarkColor
        : AppTheme.secondaryColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        role.displayName,
        style: TextStyle(
          color: fgColor,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _AccountStatusBadge extends StatelessWidget {
  const _AccountStatusBadge({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final bgColor = isActive
        ? const Color(0xFFDCFCE7)
        : AppTheme.errorSurfaceColor;
    final fgColor = isActive ? AppTheme.successColor : AppTheme.errorColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isActive ? 'Aktif' : 'Nonaktif',
        style: TextStyle(
          color: fgColor,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _CreatePetugasSheet extends StatefulWidget {
  const _CreatePetugasSheet();

  @override
  State<_CreatePetugasSheet> createState() => _CreatePetugasSheetState();
}

class _CreatePetugasSheetState extends State<_CreatePetugasSheet> {
  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _phoneRegex = RegExp(r'^[0-9+\-\s()]{8,20}$');

  final _formKey = GlobalKey<FormState>();
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  String? _formError;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final provider = context.read<UserManagementProvider>();
    if (provider.isSubmitting) return;

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _formError = null;
    });

    final fullName = _fullNameController.text.trim();
    final email = _emailController.text.trim().toLowerCase();
    final phone = _phoneController.text.trim();
    final password = _passwordController.text;

    final success = await provider.createPetugas(
      fullName: fullName,
      email: email,
      phone: phone.isEmpty ? null : phone,
      password: password,
    );

    if (!mounted) return;
    if (success) {
      _fullNameController.clear();
      _emailController.clear();
      _phoneController.clear();
      _passwordController.clear();
      Navigator.of(context).pop(
        'Akun Petugas "$fullName" berhasil dibuat.',
      );
    } else {
      setState(() {
        _formError =
            provider.errorMessage ?? 'Gagal membuat akun Petugas.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSubmitting = context.watch<UserManagementProvider>().isSubmitting;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tambah Akun Petugas',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceTintSubtle,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.verified_user_outlined,
                      size: 18,
                      color: AppTheme.primaryDarkColor,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Akun baru dibuat melalui server dengan role Petugas Laundry.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.primaryDarkColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (_formError != null) ...[
                _FormErrorBox(message: _formError!),
                const SizedBox(height: 14),
              ],
              TextFormField(
                controller: _fullNameController,
                enabled: !isSubmitting,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Lengkap *',
                  hintText: 'Contoh: Made Petugas',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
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
              const SizedBox(height: 14),
              TextFormField(
                controller: _emailController,
                enabled: !isSubmitting,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Email *',
                  hintText: 'petugas@laundrytrack.id',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) {
                    return 'Email wajib diisi.';
                  }
                  if (!_emailRegex.hasMatch(text)) {
                    return 'Format email tidak valid.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phoneController,
                enabled: !isSubmitting,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Nomor Telepon',
                  hintText: 'Contoh: 081234567890',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return null;
                  if (!_phoneRegex.hasMatch(text)) {
                    return 'Format nomor telepon tidak valid (8-20 karakter).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _passwordController,
                enabled: !isSubmitting,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Password Awal *',
                  hintText: 'Minimal 6 karakter',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    tooltip: _obscurePassword
                        ? 'Tampilkan password'
                        : 'Sembunyikan password',
                    onPressed: isSubmitting
                        ? null
                        : () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (value) {
                  final text = value ?? '';
                  if (text.isEmpty || text.trim().isEmpty) {
                    return 'Password awal wajib diisi dan tidak boleh hanya spasi.';
                  }
                  if (text.length < 6) {
                    return 'Password minimal 6 karakter.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: isSubmitting ? null : _submit,
                      child: isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Buat Akun'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditUserSheet extends StatefulWidget {
  const _EditUserSheet({required this.user});

  final UserProfile user;

  @override
  State<_EditUserSheet> createState() => _EditUserSheetState();
}

class _EditUserSheetState extends State<_EditUserSheet> {
  static final RegExp _phoneRegex = RegExp(r'^[0-9+\-\s()]{8,20}$');

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fullNameController;
  late final TextEditingController _phoneController;
  late UserRole _selectedRole;
  String? _formError;

  @override
  void initState() {
    super.initState();
    _fullNameController = TextEditingController(text: widget.user.fullName);
    _phoneController = TextEditingController(text: widget.user.phone ?? '');
    _selectedRole = widget.user.role == UserRole.petugas
        ? UserRole.petugas
        : UserRole.customer;
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final provider = context.read<UserManagementProvider>();
    if (provider.isSubmitting) return;

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _formError = null;
    });

    final fullName = _fullNameController.text.trim();
    final phone = _phoneController.text.trim();

    final success = await provider.updateUser(
      userId: widget.user.id,
      fullName: fullName,
      phone: phone.isEmpty ? null : phone,
      role: _selectedRole,
    );

    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop(
        'Data akun "$fullName" berhasil diperbarui.',
      );
    } else {
      setState(() {
        _formError =
            provider.errorMessage ?? 'Gagal memperbarui data pengguna.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSubmitting = context.watch<UserManagementProvider>().isSubmitting;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Ubah Data Pengguna',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: isSubmitting
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                widget.user.email,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 14),
              if (_formError != null) ...[
                _FormErrorBox(message: _formError!),
                const SizedBox(height: 14),
              ],
              TextFormField(
                controller: _fullNameController,
                enabled: !isSubmitting,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Lengkap *',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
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
              const SizedBox(height: 14),
              TextFormField(
                controller: _phoneController,
                enabled: !isSubmitting,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Nomor Telepon',
                  hintText: 'Contoh: 081234567890',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return null;
                  if (!_phoneRegex.hasMatch(text)) {
                    return 'Format nomor telepon tidak valid (8-20 karakter).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<UserRole>(
                initialValue: _selectedRole,
                decoration: const InputDecoration(
                  labelText: 'Role Pengguna *',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                items: const <DropdownMenuItem<UserRole>>[
                  DropdownMenuItem<UserRole>(
                    value: UserRole.customer,
                    child: Text('Customer'),
                  ),
                  DropdownMenuItem<UserRole>(
                    value: UserRole.petugas,
                    child: Text('Petugas Laundry'),
                  ),
                ],
                onChanged: isSubmitting
                    ? null
                    : (value) {
                        if (value == null || value == UserRole.admin) return;
                        setState(() {
                          _selectedRole = value;
                        });
                      },
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: isSubmitting ? null : _submit,
                      child: isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Simpan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FormErrorBox extends StatelessWidget {
  const _FormErrorBox({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.errorSurfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.errorColor.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppTheme.errorColor,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppTheme.textPrimaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
