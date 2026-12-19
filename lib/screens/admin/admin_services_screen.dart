import 'package:flutter/material.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/providers/auth_provider.dart';
import 'package:laundry_track/providers/service_provider.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/laundry_brand_visuals.dart';
import 'package:laundry_track/widgets/laundry_character_illustration.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';
import 'package:laundry_track/widgets/laundry_ui_components.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';
import 'package:provider/provider.dart';

/// Halaman pengelolaan layanan laundry oleh Admin (`/admin/services`).
///
/// Mendukung penampilan seluruh layanan (aktif dan nonaktif), penambahan
/// layanan baru, pembaruan data & harga, serta aktivasi/nonaktivasi
/// (`is_active`) sebagai soft delete tanpa menghapus record secara permanen.
class AdminServicesScreen extends StatefulWidget {
  const AdminServicesScreen({super.key});

  @override
  State<AdminServicesScreen> createState() => _AdminServicesScreenState();
}

class _AdminServicesScreenState extends State<AdminServicesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ServiceProvider>().loadAllServices();
    });
  }

  Future<void> _refreshServices() {
    return context.read<ServiceProvider>().loadAllServices();
  }

  Future<void> _logout() async {
    final auth = context.read<AuthProvider>();
    await auth.signOut();
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  }

  Future<void> _openServiceForm({LaundryService? service}) async {
    final provider = context.read<ServiceProvider>();
    if (provider.isSubmitting) return;

    final savedMessage = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ServiceFormSheet(existingService: service),
    );

    if (!mounted || savedMessage == null) return;
    _showSnackBar(savedMessage, isError: false);
  }

  Future<void> _toggleServiceStatus(
    LaundryService service,
    bool nextIsActive,
  ) async {
    final provider = context.read<ServiceProvider>();
    if (provider.isSubmitting) return;

    if (!nextIsActive) {
      final confirmed = await _confirmDeactivation(service);
      if (!mounted || !confirmed) return;
    }

    final success = await provider.toggleServiceStatus(
      id: service.id,
      isActive: nextIsActive,
    );

    if (!mounted) return;
    if (success) {
      final statusLabel = nextIsActive ? 'diaktifkan' : 'dinonaktifkan';
      _showSnackBar(
        'Layanan "${service.name}" berhasil $statusLabel.',
        isError: false,
      );
    } else {
      _showSnackBar(
        provider.errorMessage ?? 'Gagal mengubah status layanan.',
        isError: true,
      );
    }
  }

  Future<bool> _confirmDeactivation(LaundryService service) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Nonaktifkan Layanan?'),
          content: Text(
            'Layanan "${service.name}" akan disembunyikan dari katalog Customer, namun data tetap tersimpan di database.',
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
    final serviceProvider = context.watch<ServiceProvider>();
    final services = serviceProvider.services;

    return Scaffold(
      appBar: LaundryAppBar(
        title: 'Kelola Layanan',
        actions: [
          IconButton(
            tooltip: 'Muat Ulang Layanan',
            onPressed:
                serviceProvider.isLoading || serviceProvider.isSubmitting
                ? null
                : _refreshServices,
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
                serviceProvider: serviceProvider,
                services: services,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required ServiceProvider serviceProvider,
    required List<LaundryService> services,
  }) {
    if (serviceProvider.isLoading && services.isEmpty) {
      return const LaundryLoadingSkeleton(
        message: 'Memuat daftar layanan...',
      );
    }

    if (serviceProvider.hasError && services.isEmpty) {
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
                      'Gagal Memuat Layanan',
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      serviceProvider.errorMessage ??
                          'Terjadi gangguan saat mengambil daftar layanan.',
                      style: Theme.of(context).textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: serviceProvider.isLoading
                          ? null
                          : _refreshServices,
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

    if (services.isEmpty) {
      return RefreshIndicator(
        onRefresh: _refreshServices,
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: EmptyStateWidget(
                  icon: Icons.design_services_outlined,
                  title: 'Belum Ada Layanan',
                  description:
                      'Tambahkan layanan laundry beserta satuan dan harganya agar dapat dilihat oleh Customer.',
                  actionLabel: 'Tambah Layanan',
                  onAction: () => _openServiceForm(),
                ),
              ),
            );
          },
        ),
      );
    }

    final activeCount = services.where((s) => s.isActive).length;
    final inactiveCount = services.length - activeCount;

    return RefreshIndicator(
      onRefresh: _refreshServices,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        children: [
          _AdminHeaderCard(
            isBusy: serviceProvider.isSubmitting,
            onAddService: () => _openServiceForm(),
          ),
          const SizedBox(height: 6),
          _AdminServiceSummaryCard(
            totalCount: services.length,
            activeCount: activeCount,
            inactiveCount: inactiveCount,
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < services.length; i++) ...[
            _AdminServiceCard(
              service: services[i],
              isBusy: serviceProvider.isSubmitting,
              isTogglingThis: serviceProvider.isUpdatingService(services[i].id),
              onEdit: () => _openServiceForm(service: services[i]),
              onToggleStatus: (value) =>
                  _toggleServiceStatus(services[i], value),
            ),
            if (i < services.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _AdminHeaderCard extends StatelessWidget {
  const _AdminHeaderCard({
    required this.isBusy,
    required this.onAddService,
  });

  final bool isBusy;
  final VoidCallback onAddService;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: AppTheme.brandGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: AppTheme.softShadow,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const LaundryTrackLogo(size: 34),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Kelola Layanan',
                  style: textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Atur layanan, harga, dan status katalog.',
                  style: textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: isBusy ? null : onAddService,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    backgroundColor: Colors.white,
                    foregroundColor: AppTheme.primaryDarkColor,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Tambah Layanan'),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const LaundryCharacterIllustration(
            pose: LaundryCharacterPose.helping,
            size: 62,
          ),
        ],
      ),
    );
  }
}

class _AdminServiceSummaryCard extends StatelessWidget {
  const _AdminServiceSummaryCard({
    required this.totalCount,
    required this.activeCount,
    required this.inactiveCount,
  });

  final int totalCount;
  final int activeCount;
  final int inactiveCount;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            _SummaryStat(
              label: 'Total',
              value: '$totalCount',
              color: AppTheme.primaryDarkColor,
            ),
            const SizedBox(width: 8),
            _SummaryStat(
              label: 'Aktif',
              value: '$activeCount',
              color: AppTheme.successColor,
            ),
            const SizedBox(width: 8),
            _SummaryStat(
              label: 'Nonaktif',
              value: '$inactiveCount',
              color: AppTheme.textSecondaryColor,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({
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
        padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 8),
        decoration: BoxDecoration(
          color: AppTheme.scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.borderColor),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              value,
              style: AppTheme.tabular(
                Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminServiceCard extends StatelessWidget {
  const _AdminServiceCard({
    required this.service,
    required this.isBusy,
    required this.isTogglingThis,
    required this.onEdit,
    required this.onToggleStatus,
  });

  final LaundryService service;
  final bool isBusy;
  final bool isTogglingThis;
  final VoidCallback onEdit;
  final ValueChanged<bool> onToggleStatus;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasDescription =
        service.description != null && service.description!.isNotEmpty;
    final isActive = service.isActive;
    final reducedMotion = prefersReducedMotion(context);

    return AnimatedContainer(
      duration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: isActive ? AppTheme.surfaceColor : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(
          color: isActive ? AppTheme.borderColor : const Color(0xFFCBD5E1),
        ),
        boxShadow: isActive ? AppTheme.softShadow : const <BoxShadow>[],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        service.name,
                        style: textTheme.titleMedium?.copyWith(
                          color: isActive
                              ? AppTheme.textPrimaryColor
                              : AppTheme.textSecondaryColor,
                        ),
                      ),
                      if (hasDescription) ...[
                        const SizedBox(height: 2),
                        Text(service.description!, style: textTheme.bodySmall),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _StatusBadge(isActive: isActive),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${formatRupiah(service.price)} / ${service.unit}',
              style: AppTheme.tabular(
                textTheme.titleMedium?.copyWith(
                  color: isActive
                      ? AppTheme.primaryDarkColor
                      : AppTheme.textSecondaryColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Divider(),
            const SizedBox(height: 4),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: isBusy ? null : onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Ubah'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                  ),
                ),
                const Spacer(),
                if (isTogglingThis)
                  const Padding(
                    padding: EdgeInsets.only(right: 12),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                AnimatedSwitcher(
                  duration: reducedMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  child: Text(
                    isActive ? 'Aktif' : 'Nonaktif',
                    key: ValueKey<bool>(isActive),
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isActive
                          ? AppTheme.successColor
                          : AppTheme.textSecondaryColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Switch(
                  value: isActive,
                  onChanged: isBusy ? null : onToggleStatus,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.isActive});

  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final bgColor = isActive
        ? const Color(0xFFDCFCE7)
        : const Color(0xFFE2E8F0);
    final fgColor = isActive
        ? AppTheme.successColor
        : AppTheme.textSecondaryColor;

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

class _ServiceFormSheet extends StatefulWidget {
  const _ServiceFormSheet({this.existingService});

  final LaundryService? existingService;

  @override
  State<_ServiceFormSheet> createState() => _ServiceFormSheetState();
}

class _ServiceFormSheetState extends State<_ServiceFormSheet> {
  static const List<String> _unitPresets = <String>[
    'kg',
    'pcs',
    'pasang',
    'meter',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _unitController;
  late final TextEditingController _priceController;
  late bool _isActive;
  String? _formError;

  bool get _isEditing => widget.existingService != null;

  @override
  void initState() {
    super.initState();
    final service = widget.existingService;
    _nameController = TextEditingController(text: service?.name ?? '');
    _descriptionController = TextEditingController(
      text: service?.description ?? '',
    );
    _unitController = TextEditingController(text: service?.unit ?? 'kg');
    _priceController = TextEditingController(
      text: service != null ? _formatInitialPrice(service.price) : '',
    );
    _isActive = service?.isActive ?? true;
  }

  String _formatInitialPrice(double price) {
    if (price == price.truncateToDouble()) {
      return price.toInt().toString();
    }
    return price.toString();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _unitController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  double? _parsePriceInput(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final normalized = trimmed.replaceAll(',', '.');
    return double.tryParse(normalized);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final provider = context.read<ServiceProvider>();
    if (provider.isSubmitting) return;

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _formError = null;
    });

    final parsedPrice = _parsePriceInput(_priceController.text)!;
    final name = _nameController.text.trim();
    final description = _descriptionController.text.trim();
    final unit = _unitController.text.trim();

    final bool success;
    if (_isEditing) {
      success = await provider.updateService(
        id: widget.existingService!.id,
        name: name,
        description: description.isEmpty ? null : description,
        unit: unit,
        price: parsedPrice,
        isActive: _isActive,
      );
    } else {
      success = await provider.createService(
        name: name,
        description: description.isEmpty ? null : description,
        unit: unit,
        price: parsedPrice,
        isActive: _isActive,
      );
    }

    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop(
        _isEditing
            ? 'Layanan "$name" berhasil diperbarui.'
            : 'Layanan "$name" berhasil ditambahkan.',
      );
    } else {
      setState(() {
        _formError =
            provider.errorMessage ?? 'Gagal menyimpan data layanan.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSubmitting = context.watch<ServiceProvider>().isSubmitting;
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
                      _isEditing ? 'Ubah Layanan' : 'Tambah Layanan Baru',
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
              const SizedBox(height: 12),
              if (_formError != null) ...[
                Container(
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
                          _formError!,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppTheme.textPrimaryColor),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _nameController,
                enabled: !isSubmitting,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Nama Layanan *',
                  hintText: 'Contoh: Cuci Komplit + Setrika',
                ),
                validator: (value) {
                  if ((value?.trim() ?? '').isEmpty) {
                    return 'Nama layanan wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _priceController,
                enabled: !isSubmitting,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Harga (Rp) *',
                  hintText: 'Contoh: 8000',
                  prefixText: 'Rp ',
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return 'Harga wajib diisi.';
                  }
                  final parsed = _parsePriceInput(trimmed);
                  if (parsed == null) {
                    return 'Harga harus berupa angka yang valid.';
                  }
                  if (parsed <= 0) {
                    return 'Harga harus lebih besar dari 0.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _unitController,
                enabled: !isSubmitting,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Satuan (Unit) *',
                  hintText: 'Contoh: kg, pcs',
                ),
                validator: (value) {
                  if ((value?.trim() ?? '').isEmpty) {
                    return 'Satuan layanan wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _unitPresets.map((preset) {
                  return ActionChip(
                    label: Text(preset),
                    onPressed: isSubmitting
                        ? null
                        : () {
                            _unitController.text = preset;
                          },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descriptionController,
                enabled: !isSubmitting,
                maxLines: 3,
                minLines: 2,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi (Opsional)',
                  hintText: 'Keterangan singkat layanan laundry',
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Layanan Aktif'),
                subtitle: Text(
                  _isActive
                      ? 'Ditampilkan di katalog Customer'
                      : 'Disembunyikan dari katalog Customer',
                ),
                value: _isActive,
                onChanged: isSubmitting
                    ? null
                    : (value) {
                        setState(() {
                          _isActive = value;
                        });
                      },
              ),
              const SizedBox(height: 16),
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
                          : Text(_isEditing ? 'Simpan' : 'Tambah'),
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
