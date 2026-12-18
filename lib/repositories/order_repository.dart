import 'dart:async';

import 'package:laundry_track/models/laundry_service.dart';
import 'package:laundry_track/models/location_point.dart';
import 'package:laundry_track/models/order.dart';
import 'package:laundry_track/models/order_item.dart';
import 'package:laundry_track/repositories/service_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Exception saat mengambil layanan atau mengirim pesanan Customer ke Supabase.
class OrderFailureException implements Exception {
  const OrderFailureException(
    this.message, {
    this.partialOrderId,
    this.isUncertainTimeout = false,
  });

  final String message;

  /// Terisi apabila row `orders` sempat tercatat namun penyimpanan `order_items`
  /// gagal, agar UI mencegah pengiriman ulang membabi-buta.
  final String? partialOrderId;

  /// Bernilai `true` apabila timeout terjadi saat menulis ke server sehingga
  /// status pencatatan di backend belum dapat dipastikan.
  final bool isUncertainTimeout;

  @override
  String toString() => message;
}

/// Payload minimal item yang dipilih Customer untuk dikirim ke backend.
class OrderItemRequest {
  const OrderItemRequest({
    required this.serviceId,
    required this.estimatedQty,
  });

  final String serviceId;
  final double estimatedQty;
}

/// Payload pengiriman pesanan baru oleh Customer.
class CreateOrderRequest {
  const CreateOrderRequest({
    required this.items,
    required this.deliveryMethod,
    this.location = LocationPoint.empty,
    this.customerNotes,
  });

  final List<OrderItemRequest> items;
  final DeliveryMethod deliveryMethod;
  final LocationPoint location;
  final String? customerNotes;
}

/// Hasil pembuatan pesanan yang berisi data otoritatif `orders` dan
/// `order_items` dari database Supabase.
class OrderSubmissionResult {
  const OrderSubmissionResult({
    required this.order,
    required this.items,
  });

  final Order order;
  final List<OrderItem> items;
}

/// Kontrak repository pembuatan pesanan Customer sesuai arsitektur
/// Screen → Provider → Repository → Supabase.
abstract class OrderRepository {
  Future<List<LaundryService>> fetchActiveServices();

  Future<OrderSubmissionResult> createOrder(CreateOrderRequest request);
}

/// Implementasi [OrderRepository] menggunakan `supabase_flutter` dan
/// [ServiceRepository] dari T04.
class SupabaseOrderRepository implements OrderRepository {
  SupabaseOrderRepository({
    SupabaseClient? client,
    ServiceRepository? serviceRepository,
    Duration requestTimeout = const Duration(seconds: 20),
  }) : _client = client,
       _serviceRepository =
           serviceRepository ?? SupabaseServiceRepository(client: client),
       _requestTimeout = requestTimeout;

  final SupabaseClient? _client;
  final ServiceRepository _serviceRepository;
  final Duration _requestTimeout;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const String _orderColumns =
      'id, customer_id, confirmed_by, status, delivery_method, address, '
      'latitude, longitude, customer_notes, staff_notes, rejection_reason, '
      'estimated_total, final_total, created_at, updated_at';

  static const String _orderItemColumns =
      'id, order_id, service_id, service_name, unit_price, estimated_qty, '
      'actual_qty, subtotal, created_at, updated_at';

  @override
  Future<List<LaundryService>> fetchActiveServices() async {
    try {
      return await _serviceRepository.fetchActiveServices();
    } on ServiceFailureException catch (error) {
      throw OrderFailureException(error.message);
    } catch (_) {
      throw const OrderFailureException(
        'Gagal memuat daftar layanan aktif. Periksa koneksi jaringan Anda.',
      );
    }
  }

  @override
  Future<OrderSubmissionResult> createOrder(CreateOrderRequest request) async {
    final currentUser =
        _supabase.auth.currentSession?.user ?? _supabase.auth.currentUser;
    if (currentUser == null) {
      throw const OrderFailureException(
        'Sesi login Anda telah berakhir. Silakan masuk kembali.',
      );
    }

    if (request.items.isEmpty) {
      throw const OrderFailureException(
        'Pesanan harus memiliki minimal satu layanan.',
      );
    }

    for (final item in request.items) {
      if (item.serviceId.trim().isEmpty ||
          !item.estimatedQty.isFinite ||
          item.estimatedQty <= 0) {
        throw const OrderFailureException(
          'Jumlah atau estimasi berat layanan harus lebih besar dari 0.',
        );
      }
    }

    final isDelivery =
        request.deliveryMethod == DeliveryMethod.diantarPetugas;
    if (isDelivery && !request.location.hasAddress) {
      throw const OrderFailureException(
        'Alamat pengantaran wajib diisi untuk metode Diantar oleh Petugas.',
      );
    }

    // Ambil layanan aktif langsung dari database (melalui ServiceRepository T04)
    // untuk memverifikasi status aktif dan harga resmi layanan sebelum insert.
    final activeServices = await fetchActiveServices();
    final servicesById = <String, LaundryService>{
      for (final service in activeServices) service.id: service,
    };

    final verifiedServices = <String, LaundryService>{};
    for (final item in request.items) {
      final service = servicesById[item.serviceId];
      if (service == null || !service.isActive) {
        throw const OrderFailureException(
          'Salah satu layanan yang dipilih sudah tidak aktif atau tidak tersedia. '
          'Silakan perbarui katalog layanan.',
        );
      }
      verifiedServices[item.serviceId] = service;
    }

    final trimmedNotes = request.customerNotes?.trim();
    final normalizedNotes =
        (trimmedNotes != null && trimmedNotes.isNotEmpty) ? trimmedNotes : null;

    final hasValidCoords = isDelivery && request.location.hasValidCoordinates;
    final orderPayload = <String, dynamic>{
      'customer_id': currentUser.id,
      'status': OrderStatus.menungguKonfirmasi.value,
      'delivery_method': request.deliveryMethod.value,
      'address': isDelivery ? request.location.normalizedAddress : null,
      'latitude': hasValidCoords ? request.location.latitude : null,
      'longitude': hasValidCoords ? request.location.longitude : null,
      'customer_notes': normalizedNotes,
    };

    late final Order createdOrder;
    try {
      final orderRow = await _supabase
          .from('orders')
          .insert(orderPayload)
          .select(_orderColumns)
          .single()
          .timeout(_requestTimeout);
      createdOrder = Order.fromJson(Map<String, dynamic>.from(orderRow));
    } on TimeoutException {
      throw const OrderFailureException(
        'Waktu koneksi habis saat mengirim pesanan. Periksa riwayat pesanan '
        'Anda terlebih dahulu sebelum mencoba mengirim ulang.',
        isUncertainTimeout: true,
      );
    } on PostgrestException catch (error) {
      throw OrderFailureException(_mapPostgrestError(error));
    } on FormatException catch (error) {
      throw OrderFailureException(error.message);
    } catch (error) {
      throw OrderFailureException(_mapGenericNetworkError(error));
    }

    // Trigger database `prepare_order_item_insert()` akan melakukan snapshot
    // ulang `service_name`, `unit_price`, dan menghitung `subtotal` langsung
    // dari tabel `services`, lalu `sync_order_totals_from_items()` memperbarui
    // `orders.estimated_total` dan `payments.amount`.
    final itemPayloads = request.items.map((item) {
      final service = verifiedServices[item.serviceId]!;
      final normalizedQty = double.parse(item.estimatedQty.toStringAsFixed(2));
      final expectedSubtotal = double.parse(
        (service.price * normalizedQty).toStringAsFixed(2),
      );
      return <String, dynamic>{
        'order_id': createdOrder.id,
        'service_id': service.id,
        'service_name': service.name,
        'unit_price': service.price,
        'estimated_qty': normalizedQty,
        'subtotal': expectedSubtotal,
      };
    }).toList();

    late final List<OrderItem> createdItems;
    try {
      final itemRows = await _supabase
          .from('order_items')
          .insert(itemPayloads)
          .select(_orderItemColumns)
          .timeout(_requestTimeout);
      createdItems = itemRows
          .map(
            (row) => OrderItem.fromJson(Map<String, dynamic>.from(row as Map)),
          )
          .toList();
    } on TimeoutException {
      throw OrderFailureException(
        'Pesanan utama tercatat namun pengiriman item mengalami timeout. '
        'Jangan langsung mengirim ulang; periksa riwayat pesanan atau hubungi petugas/admin.',
        partialOrderId: createdOrder.id,
        isUncertainTimeout: true,
      );
    } on PostgrestException catch (error) {
      throw OrderFailureException(
        '${_mapPostgrestError(error)} Pesanan tercatat tanpa item layanan '
        '(ID: ${createdOrder.id}). Jangan kirim ulang pesanan yang sama; hubungi Admin.',
        partialOrderId: createdOrder.id,
      );
    } on FormatException catch (error) {
      throw OrderFailureException(
        '${error.message} (ID pesanan sementara: ${createdOrder.id})',
        partialOrderId: createdOrder.id,
      );
    } catch (error) {
      throw OrderFailureException(
        '${_mapGenericNetworkError(error)} Pesanan tercatat tanpa item layanan '
        '(ID: ${createdOrder.id}). Jangan kirim ulang; periksa riwayat pesanan.',
        partialOrderId: createdOrder.id,
      );
    }

    // Baca ulang pesanan dari server agar `estimated_total` mencerminkan hasil
    // kalkulasi trigger PostgreSQL `sync_order_totals_from_items()`.
    try {
      final refreshedRow = await _supabase
          .from('orders')
          .select(_orderColumns)
          .eq('id', createdOrder.id)
          .single()
          .timeout(_requestTimeout);
      final refreshedOrder = Order.fromJson(
        Map<String, dynamic>.from(refreshedRow),
      );
      return OrderSubmissionResult(order: refreshedOrder, items: createdItems);
    } catch (_) {
      final computedTotal = createdItems.fold<double>(
        0,
        (sum, item) => sum + item.subtotal,
      );
      return OrderSubmissionResult(
        order: createdOrder.copyWith(
          estimatedTotal: double.parse(computedTotal.toStringAsFixed(2)),
        ),
        items: createdItems,
      );
    }
  }

  String _mapPostgrestError(PostgrestException error) {
    final code = error.code ?? '';
    final message = error.message.toLowerCase();

    if (code == '42501' ||
        message.contains('row-level security') ||
        message.contains('permission denied')) {
      return 'Akses ditolak. Pastikan akun Customer Anda aktif dan sesi login masih berlaku.';
    }
    if (message.contains('does not exist or is inactive')) {
      return 'Layanan yang dipilih sudah tidak aktif. Muat ulang katalog layanan.';
    }
    if (code == '23514' || message.contains('check constraint')) {
      return 'Data pesanan tidak memenuhi ketentuan validasi sistem.';
    }
    if (code == '23503' || message.contains('foreign key')) {
      return 'Referensi layanan atau profil pengguna tidak ditemukan.';
    }
    if (code == 'PGRST301' ||
        message.contains('jwt') ||
        message.contains('expired')) {
      return 'Sesi login Anda telah kedaluwarsa. Silakan masuk kembali.';
    }
    if (message.contains('network') || message.contains('socket')) {
      return 'Koneksi jaringan bermasalah. Periksa internet Anda dan coba lagi.';
    }
    return 'Gagal menyimpan pesanan ke server. Silakan coba lagi.';
  }

  String _mapGenericNetworkError(Object error) {
    final msg = error.toString().toLowerCase();
    if (msg.contains('socket') ||
        msg.contains('network') ||
        msg.contains('failed host lookup') ||
        msg.contains('connection') ||
        msg.contains('clientexception')) {
      return 'Koneksi internet terputus atau server tidak terjangkau. Periksa jaringan Anda.';
    }
    return 'Terjadi kendala saat mengirim pesanan ke server. Silakan coba lagi.';
  }
}

