import 'dart:async';

import 'package:flutter/material.dart';
import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/providers/customer_order_provider.dart';
import 'package:laundry_track/providers/location_provider.dart';
import 'package:laundry_track/providers/order_draft_provider.dart';
import 'package:laundry_track/providers/service_provider.dart';
import 'package:laundry_track/repositories/location_repository.dart';
import 'package:laundry_track/repositories/order_repository.dart';
import 'package:laundry_track/routes/app_router.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';
import 'package:laundry_track/widgets/laundry_brand_visuals.dart';
import 'package:laundry_track/widgets/laundry_character_illustration.dart';
import 'package:laundry_track/widgets/laundry_ui_components.dart';
import 'package:laundry_track/widgets/location_picker_section.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';
import 'package:provider/provider.dart';

/// Halaman pembuatan pesanan Customer (`/customer/order/create`) yang
/// mengintegrasikan katalog layanan aktif (T04), pengelolaan draft lokal,
/// pemilihan metode pengambilan, dan modul lokasi (T12).
class CreateOrderScreen extends StatefulWidget {
  const CreateOrderScreen({
    super.key,
    this.draftProvider,
    this.locationProvider,
    this.serviceProvider,
    this.connectivityProvider,
  });

  final OrderDraftProvider? draftProvider;
  final LocationProvider? locationProvider;
  final ServiceProvider? serviceProvider;
  final ConnectivityProvider? connectivityProvider;

  @override
  State<CreateOrderScreen> createState() => _CreateOrderScreenState();
}

class _CreateOrderScreenState extends State<CreateOrderScreen> {
  final _formKey = GlobalKey<FormState>();
  final _notesController = TextEditingController();

  OrderDraftProvider? _draftProvider;
  bool _ownsDraftProvider = false;

  LocationProvider? _locationProvider;
  bool _ownsLocationProvider = false;

  ServiceProvider? _serviceProvider;
  ConnectivityProvider? _connectivityProvider;
  bool _hasRequestedInitialServices = false;
  bool _hasCheckedInitialDraftState = false;
  bool _isPreparingNewOrderSession = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    _serviceProvider ??=
        widget.serviceProvider ?? _tryReadProvider<ServiceProvider>();
    _connectivityProvider ??=
        widget.connectivityProvider ?? _tryReadProvider<ConnectivityProvider>();

    if (_draftProvider == null) {
      final providedDraft =
          widget.draftProvider ?? _tryReadProvider<OrderDraftProvider>();
      if (providedDraft != null) {
        _draftProvider = providedDraft;
        _ownsDraftProvider = false;
      } else {
        _draftProvider = OrderDraftProvider(
          orderRepository: SupabaseOrderRepository(),
        );
        _ownsDraftProvider = true;
      }
      if (_notesController.text != _draftProvider!.customerNotes) {
        _notesController.text = _draftProvider!.customerNotes;
      }
    }

    if (_locationProvider == null) {
      final providedLocation =
          widget.locationProvider ?? _tryReadProvider<LocationProvider>();
      if (providedLocation != null) {
        _locationProvider = providedLocation;
        _ownsLocationProvider = false;
      } else {
        _locationProvider = LocationProvider(
          locationRepository: DeviceLocationRepository(),
          initialLocation: _draftProvider!.location,
        );
        _ownsLocationProvider = true;
      }
    }

    if (!_hasCheckedInitialDraftState) {
      _hasCheckedInitialDraftState = true;
      if (_draftProvider!.isDraftLocked) {
        // Pesanan sebelumnya sudah terkirim dan dikunci; siapkan sesi baru
        // yang bersih saat halaman dibuka kembali tanpa menghapus draft yang
        // belum dikirim atau mereset saat rebuild biasa.
        _isPreparingNewOrderSession = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _startFreshOrderSession();
          setState(() {
            _isPreparingNewOrderSession = false;
          });
        });
      }
    }

    if (!_hasRequestedInitialServices && _serviceProvider != null) {
      _hasRequestedInitialServices = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final serviceProv = _serviceProvider!;
        if (!serviceProv.hasLoaded && !serviceProv.isLoading) {
          serviceProv.loadActiveServices().then((ok) {
            if (ok && mounted) {
              _draftProvider?.syncServicesFromCatalog(
                serviceProv.activeServices,
              );
            }
          });
        } else if (serviceProv.hasLoaded) {
          _draftProvider?.syncServicesFromCatalog(serviceProv.activeServices);
        }
      });
    }
  }

  T? _tryReadProvider<T>() {
    try {
      return context.read<T>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    if (_ownsDraftProvider) {
      _draftProvider?.dispose();
    }
    if (_ownsLocationProvider) {
      _locationProvider?.dispose();
    }
    super.dispose();
  }

  void _startFreshOrderSession() {
    _draftProvider?.startNewOrder();
    _locationProvider?.clearLocation();
    _notesController.clear();
  }

  Future<void> _reloadServices() async {
    final serviceProv = _serviceProvider;
    if (serviceProv == null) return;
    final ok = await serviceProv.loadActiveServices();
    if (ok && mounted) {
      _draftProvider?.syncServicesFromCatalog(serviceProv.activeServices);
    }
  }

  Future<void> _editItemQuantity(OrderDraftItem item) async {
    final draft = _draftProvider!;
    if (draft.isSubmitting || draft.isDraftLocked) return;

    final controller = TextEditingController(
      text: _formatQty(item.estimatedQty),
    );
    final dialogFormKey = GlobalKey<FormState>();

    final newQty = await showDialog<double>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Ubah Jumlah (${item.service.name})'),
          content: Form(
            key: dialogFormKey,
            child: TextFormField(
              controller: controller,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Estimasi (${item.service.unit})',
                hintText: 'Contoh: 2 atau 1.5',
              ),
              validator: (value) {
                final normalized = (value ?? '').trim().replaceAll(',', '.');
                final parsed = double.tryParse(normalized);
                if (parsed == null || !parsed.isFinite || parsed <= 0) {
                  return 'Masukkan angka lebih dari 0.';
                }
                return null;
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () {
                if (!dialogFormKey.currentState!.validate()) return;
                final parsed = double.parse(
                  controller.text.trim().replaceAll(',', '.'),
                );
                Navigator.of(dialogContext).pop(parsed);
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );

    controller.dispose();
    if (!mounted || newQty == null) return;
    draft.updateItemQuantity(item.service.id, newQty);
  }

  Future<void> _submitOrder() async {
    FocusScope.of(context).unfocus();
    final draft = _draftProvider!;
    final locationProv = _locationProvider!;
    if (draft.isSubmitting || draft.isDraftLocked) return;

    if (draft.requiresAddress) {
      draft.updateLocation(locationProv.location);
    }

    final isFormValid = _formKey.currentState?.validate() ?? true;
    if (!isFormValid) {
      if (draft.requiresAddress && !locationProv.hasAddress) {
        ScaffoldMessenger.maybeOf(context)
          ?..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Lengkapi alamat pengantaran terlebih dahulu sebelum mengirim pesanan.',
              ),
              backgroundColor: AppTheme.errorColor,
            ),
          );
      }
      return;
    }

    final hasConnection = _connectivityProvider?.hasNetworkConnection ?? true;
    final success = await draft.submitOrder(
      hasNetworkConnection: hasConnection,
    );
    if (!mounted) return;

    if (success) {
      _notesController.clear();
      locationProv.clearLocation();
      final orderProvider = _tryReadProvider<CustomerOrderProvider>();
      if (orderProvider != null) {
        unawaited(orderProvider.refreshOrders());
      }
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Pesanan berhasil dikirim!'),
            backgroundColor: AppTheme.successColor,
          ),
        );
    } else if (draft.errorMessage != null) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(draft.errorMessage!),
            backgroundColor: AppTheme.errorColor,
          ),
        );
    }
  }

  String _formatQty(double qty) {
    if (qty == qty.roundToDouble()) {
      return qty.toInt().toString();
    }
    return qty.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draftProvider!;
    final locationProv = _locationProvider!;
    final serviceProv = _serviceProvider;

    final listenable = serviceProv != null
        ? Listenable.merge(<Listenable>[draft, locationProv, serviceProv])
        : Listenable.merge(<Listenable>[draft, locationProv]);

    return Scaffold(
      appBar: const LaundryAppBar(
        title: 'Buat Pesanan',
        subtitle: 'Lengkapi layanan, metode, dan estimasi total',
      ),
      body: SafeArea(
        child: Column(
          children: [
            const NetworkErrorBanner(),
            Expanded(
              child: _isPreparingNewOrderSession
                  ? const LaundryLoadingSkeleton(
                      message: 'Menyiapkan form pesanan...',
                    )
                  : AnimatedBuilder(
                      animation: listenable,
                      builder: (context, _) {
                        if (draft.isSubmitted && draft.submittedOrder != null) {
                          return _SubmittedOrderSummaryView(
                            submission: draft.submittedOrder!,
                            formatQty: _formatQty,
                            onStartNewOrder: _startFreshOrderSession,
                            onDone: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              } else {
                                Navigator.of(
                                  context,
                                ).pushReplacementNamed(AppRoutes.customerHome);
                              }
                            },
                          );
                        }

                        return Form(
                          key: _formKey,
                          child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              _CreateOrderHeroCard(
                                itemCount: draft.itemCount,
                                estimatedTotal: draft.estimatedTotal,
                              ),
                              const SizedBox(height: 16),
                              _ServiceCatalogSection(
                                serviceProvider: serviceProv,
                                draftProvider: draft,
                                onRetry: _reloadServices,
                                formatQty: _formatQty,
                              ),
                              const SizedBox(height: 16),
                              _DraftItemsSection(
                                draftProvider: draft,
                                formatQty: _formatQty,
                                onEditQuantity: _editItemQuantity,
                              ),
                              const SizedBox(height: 16),
                              _DeliveryMethodSection(
                                draftProvider: draft,
                                locationProvider: locationProv,
                              ),
                              const SizedBox(height: 16),
                              _CustomerNotesSection(
                                controller: _notesController,
                                enabled:
                                    !draft.isSubmitting &&
                                    !draft.isDraftLocked,
                                onChanged: draft.updateCustomerNotes,
                              ),
                              const SizedBox(height: 16),
                              _OrderSummarySection(
                                draftProvider: draft,
                                onSubmit: _submitOrder,
                              ),
                              const SizedBox(height: 24),
                            ],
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

class _CreateOrderHeroCard extends StatelessWidget {
  const _CreateOrderHeroCard({
    required this.itemCount,
    required this.estimatedTotal,
  });

  final int itemCount;
  final double estimatedTotal;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppTheme.brandGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: AppTheme.softShadow,
      ),
      child: Row(
        children: [
          const LaundryCharacterIllustration(
            pose: LaundryCharacterPose.helping,
            size: 74,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Buat Pesanan Baru',
                  style: textTheme.titleLarge?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 4),
                Text(
                  itemCount == 0
                      ? 'Pilih layanan laundry dan tentukan estimasi berat atau jumlahnya.'
                      : '$itemCount layanan terpilih • Estimasi ${formatRupiah(estimatedTotal)}',
                  style: textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceCatalogSection extends StatelessWidget {
  const _ServiceCatalogSection({
    required this.serviceProvider,
    required this.draftProvider,
    required this.onRetry,
    required this.formatQty,
  });

  final ServiceProvider? serviceProvider;
  final OrderDraftProvider draftProvider;
  final VoidCallback onRetry;
  final String Function(double) formatQty;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final services = serviceProvider?.activeServices ?? const <LaundryService>[];
    final isLoading = serviceProvider?.isLoading ?? false;
    final hasError = serviceProvider?.hasError ?? false;
    final errorMessage = serviceProvider?.errorMessage;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.local_laundry_service_outlined,
                  color: AppTheme.primaryColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '1. Pilih Layanan Laundry',
                    style: textTheme.titleMedium,
                  ),
                ),
                if (serviceProvider != null)
                  IconButton(
                    tooltip: 'Muat Ulang Layanan',
                    onPressed: isLoading ? null : onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 20),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (isLoading && services.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (hasError && services.isEmpty)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.errorSurfaceColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      errorMessage ?? 'Gagal memuat daftar layanan aktif.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: isLoading ? null : onRetry,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Coba Lagi'),
                      ),
                    ),
                  ],
                ),
              )
            else if (services.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Belum ada layanan laundry aktif yang tersedia saat ini.',
                  style: textTheme.bodyMedium,
                ),
              )
            else
              for (var i = 0; i < services.length; i++) ...[
                if (i > 0) const Divider(height: 20),
                _SelectableServiceRow(
                  service: services[i],
                  qtyInDraft: draftProvider.quantityForService(services[i].id),
                  enabled:
                      !draftProvider.isSubmitting &&
                      !draftProvider.isDraftLocked &&
                      services[i].isActive,
                  formatQty: formatQty,
                  onAdd: () => draftProvider.addService(services[i]),
                ),
              ],
          ],
        ),
      ),
    );
  }
}

class _SelectableServiceRow extends StatelessWidget {
  const _SelectableServiceRow({
    required this.service,
    required this.qtyInDraft,
    required this.enabled,
    required this.formatQty,
    required this.onAdd,
  });

  final LaundryService service;
  final double qtyInDraft;
  final bool enabled;
  final String Function(double) formatQty;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasDescription =
        service.description != null && service.description!.isNotEmpty;
    final isSelected = qtyInDraft > 0;
    final reducedMotion = prefersReducedMotion(context);

    return AnimatedContainer(
      duration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isSelected ? AppTheme.lightBlueColor : const Color(0xFFF8FBFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected ? AppTheme.primaryColor : AppTheme.borderColor,
          width: isSelected ? 1.4 : 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(service.name, style: textTheme.titleMedium),
                if (hasDescription) ...[
                  const SizedBox(height: 2),
                  Text(service.description!, style: textTheme.bodyMedium),
                ],
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${formatRupiah(service.price)} / ${service.unit}',
                      style: AppTheme.tabular(
                        textTheme.bodyLarge?.copyWith(
                          color: AppTheme.primaryDarkColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: reducedMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      child: isSelected
                          ? Chip(
                              key: ValueKey<String>(
                                'draft-chip-${service.id}-$qtyInDraft',
                              ),
                              label: Text(
                                'Di draft: ${formatQty(qtyInDraft)} ${service.unit}',
                              ),
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.icon(
            onPressed: enabled ? onAdd : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            ),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Tambah'),
          ),
        ],
      ),
    );
  }
}

class _DraftItemsSection extends StatelessWidget {
  const _DraftItemsSection({
    required this.draftProvider,
    required this.formatQty,
    required this.onEditQuantity,
  });

  final OrderDraftProvider draftProvider;
  final String Function(double) formatQty;
  final Future<void> Function(OrderDraftItem) onEditQuantity;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final items = draftProvider.items;
    final isLockedOrBusy =
        draftProvider.isSubmitting || draftProvider.isDraftLocked;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.shopping_basket_outlined,
                  color: AppTheme.primaryColor,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '2. Draft Pesanan (${items.length} layanan)',
                    style: textTheme.titleMedium,
                  ),
                ),
                if (items.isNotEmpty)
                  TextButton(
                    onPressed: isLockedOrBusy
                        ? null
                        : draftProvider.clearDraft,
                    child: const Text('Kosongkan'),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (items.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppTheme.borderColor),
                ),
                child: Text(
                  'Draft pesanan masih kosong. Tambahkan minimal satu layanan dari katalog di atas.',
                  style: textTheme.bodyMedium,
                ),
              )
            else
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(height: 20),
                _DraftItemTile(
                  item: items[i],
                  enabled: !isLockedOrBusy,
                  formatQty: formatQty,
                  onDecrement: () =>
                      draftProvider.decrementItem(items[i].service.id),
                  onIncrement: () =>
                      draftProvider.incrementItem(items[i].service.id),
                  onEdit: () => onEditQuantity(items[i]),
                  onRemove: () => draftProvider.removeItem(items[i].service.id),
                ),
              ],
          ],
        ),
      ),
    );
  }
}

class _DraftItemTile extends StatelessWidget {
  const _DraftItemTile({
    required this.item,
    required this.enabled,
    required this.formatQty,
    required this.onDecrement,
    required this.onIncrement,
    required this.onEdit,
    required this.onRemove,
  });

  final OrderDraftItem item;
  final bool enabled;
  final String Function(double) formatQty;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.service.name, style: textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    '${formatRupiah(item.service.price)} / ${item.service.unit}',
                    style: textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Hapus layanan dari draft',
              onPressed: enabled ? onRemove : null,
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: AppTheme.errorColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton.outlined(
              tooltip: 'Kurangi jumlah',
              onPressed: enabled ? onDecrement : null,
              icon: const Icon(Icons.remove_rounded, size: 18),
              visualDensity: VisualDensity.compact,
            ),
            InkWell(
              onTap: enabled ? onEdit : null,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Text(
                  '${formatQty(item.estimatedQty)} ${item.service.unit}',
                  style: textTheme.titleMedium?.copyWith(
                    color: AppTheme.primaryDarkColor,
                  ),
                ),
              ),
            ),
            IconButton.outlined(
              tooltip: 'Tambah jumlah',
              onPressed: enabled ? onIncrement : null,
              icon: const Icon(Icons.add_rounded, size: 18),
              visualDensity: VisualDensity.compact,
            ),
            const Spacer(),
            Text(
              formatRupiah(item.estimatedSubtotal),
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DeliveryMethodSection extends StatelessWidget {
  const _DeliveryMethodSection({
    required this.draftProvider,
    required this.locationProvider,
  });

  final OrderDraftProvider draftProvider;
  final LocationProvider locationProvider;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final enabled = !draftProvider.isSubmitting && !draftProvider.isDraftLocked;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.local_shipping_outlined,
                      color: AppTheme.primaryColor,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '3. Metode Pengambilan Hasil',
                      style: textTheme.titleMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _DeliveryOptionTile(
                  title: DeliveryMethod.ambilSendiri.label,
                  subtitle:
                      'Antar pakaian ke toko dan ambil sendiri saat sudah selesai.',
                  selected:
                      draftProvider.deliveryMethod ==
                      DeliveryMethod.ambilSendiri,
                  enabled: enabled,
                  onTap: () => draftProvider.setDeliveryMethod(
                    DeliveryMethod.ambilSendiri,
                  ),
                ),
                const SizedBox(height: 8),
                _DeliveryOptionTile(
                  title: DeliveryMethod.diantarPetugas.label,
                  subtitle:
                      'Antar pakaian ke toko, lalu hasil laundry diantar petugas ke alamat Anda.',
                  selected:
                      draftProvider.deliveryMethod ==
                      DeliveryMethod.diantarPetugas,
                  enabled: enabled,
                  onTap: () => draftProvider.setDeliveryMethod(
                    DeliveryMethod.diantarPetugas,
                  ),
                ),
                if (!draftProvider.requiresAddress) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceTintSubtle,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Lokasi pengantaran dan GPS tidak wajib untuk metode Ambil Sendiri di Toko.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppTheme.textPrimaryColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (draftProvider.requiresAddress) ...[
          const SizedBox(height: 12),
          LocationPickerSection(
            isAddressRequired: true,
            provider: locationProvider,
            enabled: enabled,
            title: 'Lokasi & Alamat Pengantaran',
            helperText:
                'Gunakan GPS perangkat atau masukkan alamat secara manual.',
            onLocationChanged: draftProvider.updateLocation,
          ),
        ],
      ],
    );
  }
}

class _DeliveryOptionTile extends StatelessWidget {
  const _DeliveryOptionTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final reducedMotion = prefersReducedMotion(context);

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? AppTheme.lightBlueColor : AppTheme.surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.primaryColor : AppTheme.borderColor,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected
                  ? AppTheme.primaryColor
                  : AppTheme.textSecondaryColor,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(subtitle, style: textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomerNotesSection extends StatelessWidget {
  const _CustomerNotesSection({
    required this.controller,
    required this.enabled,
    required this.onChanged,
  });

  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '4. Catatan Pesanan (Opsional)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: controller,
              enabled: enabled,
              minLines: 2,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Catatan untuk Petugas',
                hintText: 'Contoh: Pisahkan pakaian putih, jangan disetrika uap',
                alignLabelWithHint: true,
              ),
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderSummarySection extends StatelessWidget {
  const _OrderSummarySection({
    required this.draftProvider,
    required this.onSubmit,
  });

  final OrderDraftProvider draftProvider;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final canSubmit =
        !draftProvider.isSubmitting && !draftProvider.isDraftLocked;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Ringkasan Pesanan', style: textTheme.titleMedium),
            const SizedBox(height: 12),
            _SummaryRow(
              label: 'Jumlah Layanan',
              value: '${draftProvider.itemCount} jenis layanan',
            ),
            const SizedBox(height: 6),
            _SummaryRow(
              label: 'Metode Pengambilan',
              value: draftProvider.deliveryMethod.label,
            ),
            if (draftProvider.requiresAddress) ...[
              const SizedBox(height: 6),
              _SummaryRow(
                label: 'Alamat Pengantaran',
                value: draftProvider.location.hasAddress
                    ? draftProvider.location.normalizedAddress!
                    : 'Belum diisi',
              ),
            ],
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(),
            ),
            Row(
              children: [
                Expanded(
                  child: Text('Estimasi Total', style: textTheme.titleMedium),
                ),
                AnimatedSwitcher(
                  duration: prefersReducedMotion(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  child: Text(
                    formatRupiah(draftProvider.estimatedTotal),
                    key: ValueKey<double>(draftProvider.estimatedTotal),
                    style: AppTheme.tabular(
                      textTheme.headlineSmall?.copyWith(
                        color: AppTheme.primaryDarkColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Nominal di atas adalah estimasi awal; total akhir dikonfirmasi petugas setelah penimbangan/pemeriksaan.',
              style: textTheme.bodySmall?.copyWith(
                color: AppTheme.textSecondaryColor,
              ),
            ),
            if (draftProvider.errorMessage != null) ...[
              const SizedBox(height: 12),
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
                        draftProvider.errorMessage!,
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppTheme.textPrimaryColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: canSubmit ? onSubmit : null,
              icon: draftProvider.isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(
                draftProvider.isSubmitting
                    ? 'Mengirim Pesanan...'
                    : 'Kirim Pesanan',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: Text(label, style: textTheme.bodyMedium)),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _SubmittedOrderSummaryView extends StatelessWidget {
  const _SubmittedOrderSummaryView({
    required this.submission,
    required this.formatQty,
    required this.onStartNewOrder,
    required this.onDone,
  });

  final OrderSubmissionResult submission;
  final String Function(double) formatQty;
  final VoidCallback onStartNewOrder;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final order = submission.order;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        EmptyStateWidget(
          icon: Icons.check_circle_outline_rounded,
          characterPose: LaundryCharacterPose.success,
          title: 'Pesanan Berhasil Dikirim',
          description:
              'Pesanan Anda tercatat dengan status "${order.status.value}". '
              'Detail pesanan yang sudah dikirim tidak dapat diubah lagi oleh Customer.',
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Detail Pesanan Terkirim', style: textTheme.titleMedium),
                const SizedBox(height: 10),
                _SummaryRow(label: 'ID Pesanan', value: order.id),
                const SizedBox(height: 6),
                _SummaryRow(label: 'Status', value: order.status.value),
                const SizedBox(height: 6),
                _SummaryRow(
                  label: 'Metode Pengambilan',
                  value: order.deliveryMethod.label,
                ),
                if (order.address != null) ...[
                  const SizedBox(height: 6),
                  _SummaryRow(label: 'Alamat', value: order.address!),
                ],
                if (order.latitude != null && order.longitude != null) ...[
                  const SizedBox(height: 6),
                  _SummaryRow(
                    label: 'Koordinat GPS',
                    value:
                        '${order.latitude!.toStringAsFixed(6)}, ${order.longitude!.toStringAsFixed(6)}',
                  ),
                ],
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(),
                ),
                for (final item in submission.items) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _SummaryRow(
                      label:
                          '${item.serviceName} (${formatQty(item.estimatedQty)} × ${formatRupiah(item.unitPrice)})',
                      value: formatRupiah(item.subtotal),
                    ),
                  ),
                ],
                const Divider(height: 20),
                _SummaryRow(
                  label: 'Estimasi Total',
                  value: formatRupiah(order.estimatedTotal),
                ),
                const SizedBox(height: 6),
                const _SummaryRow(
                  label: 'Status Pembayaran',
                  value: 'Belum Dibayar (Tunai)',
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: onDone,
                  child: const Text('Kembali'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pushReplacementNamed(
                      AppRoutes.customerOrderDetail(order.id),
                    );
                  },
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('Lihat Detail Pesanan'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: onStartNewOrder,
                  child: const Text('Buat Pesanan Baru'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
