import 'package:laundry_track/models/laundry_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Exception saat membaca atau mengelola data layanan laundry dari backend.
class ServiceFailureException implements Exception {
  const ServiceFailureException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Kontrak repository untuk akses data tabel `public.services`.
abstract class ServiceRepository {
  /// Mengambil daftar layanan dengan `is_active = true` untuk Customer.
  Future<List<LaundryService>> fetchActiveServices();

  /// Mengambil seluruh daftar layanan (aktif dan nonaktif) untuk Admin.
  Future<List<LaundryService>> fetchAllServices();

  /// Menambahkan layanan laundry baru (khusus Admin).
  Future<LaundryService> createService({
    required String name,
    String? description,
    required String unit,
    required double price,
    bool isActive = true,
  });

  /// Memperbarui informasi layanan laundry yang sudah ada (khusus Admin).
  Future<LaundryService> updateService({
    required String id,
    required String name,
    String? description,
    required String unit,
    required double price,
    required bool isActive,
  });

  /// Mengubah status `is_active` layanan (soft delete / reaktivasi oleh Admin).
  Future<LaundryService> toggleServiceStatus({
    required String id,
    required bool isActive,
  });
}

/// Implementasi [ServiceRepository] menggunakan `supabase_flutter`.
class SupabaseServiceRepository implements ServiceRepository {
  SupabaseServiceRepository({this._client});

  final SupabaseClient? _client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  static const String _selectColumns =
      'id, name, description, unit, price, is_active, created_at, updated_at';

  @override
  Future<List<LaundryService>> fetchActiveServices() {
    return _execute(
      () async {
        final rows = await _supabase
            .from('services')
            .select(_selectColumns)
            .eq('is_active', true)
            .order('name', ascending: true);
        return _mapServiceList(rows);
      },
      fallbackMessage:
          'Tidak dapat memuat katalog layanan. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<List<LaundryService>> fetchAllServices() {
    return _execute(
      () async {
        final rows = await _supabase
            .from('services')
            .select(_selectColumns)
            .order('name', ascending: true);
        return _mapServiceList(rows);
      },
      fallbackMessage:
          'Tidak dapat memuat daftar layanan. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<LaundryService> createService({
    required String name,
    String? description,
    required String unit,
    required double price,
    bool isActive = true,
  }) {
    final payload = _buildPayload(
      name: name,
      description: description,
      unit: unit,
      price: price,
      isActive: isActive,
    );

    return _execute(
      () async {
        final data = await _supabase
            .from('services')
            .insert(payload)
            .select(_selectColumns)
            .single();
        return LaundryService.fromJson(data);
      },
      fallbackMessage:
          'Gagal menambahkan layanan. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<LaundryService> updateService({
    required String id,
    required String name,
    String? description,
    required String unit,
    required double price,
    required bool isActive,
  }) {
    final payload = _buildPayload(
      name: name,
      description: description,
      unit: unit,
      price: price,
      isActive: isActive,
    );

    return _execute(
      () async {
        final data = await _supabase
            .from('services')
            .update(payload)
            .eq('id', id)
            .select(_selectColumns)
            .single();
        return LaundryService.fromJson(data);
      },
      fallbackMessage:
          'Gagal memperbarui layanan. Periksa koneksi jaringan Anda.',
    );
  }

  @override
  Future<LaundryService> toggleServiceStatus({
    required String id,
    required bool isActive,
  }) {
    return _execute(
      () async {
        final data = await _supabase
            .from('services')
            .update(<String, dynamic>{'is_active': isActive})
            .eq('id', id)
            .select(_selectColumns)
            .single();
        return LaundryService.fromJson(data);
      },
      fallbackMessage:
          'Gagal mengubah status layanan. Periksa koneksi jaringan Anda.',
    );
  }

  Future<T> _execute<T>(
    Future<T> Function() action, {
    required String fallbackMessage,
  }) async {
    try {
      return await action();
    } on ServiceFailureException {
      rethrow;
    } on FormatException catch (error) {
      throw ServiceFailureException(error.message);
    } on PostgrestException catch (error) {
      throw ServiceFailureException(_mapPostgrestError(error));
    } catch (_) {
      throw ServiceFailureException(fallbackMessage);
    }
  }

  List<LaundryService> _mapServiceList(List<dynamic> rows) {
    return rows
        .map(
          (row) => LaundryService.fromJson(
            Map<String, dynamic>.from(row as Map),
          ),
        )
        .toList();
  }

  Map<String, dynamic> _buildPayload({
    required String name,
    String? description,
    required String unit,
    required double price,
    required bool isActive,
  }) {
    final trimmedName = name.trim();
    final trimmedUnit = unit.trim();
    final trimmedDescription = description?.trim();

    return <String, dynamic>{
      'name': trimmedName,
      'description':
          (trimmedDescription != null && trimmedDescription.isNotEmpty)
          ? trimmedDescription
          : null,
      'unit': trimmedUnit,
      'price': double.parse(price.toStringAsFixed(2)),
      'is_active': isActive,
    };
  }

  String _mapPostgrestError(PostgrestException error) {
    final code = error.code ?? '';
    final message = error.message.toLowerCase();

    if (code == '42501' ||
        message.contains('row-level security') ||
        message.contains('permission denied')) {
      return 'Anda tidak memiliki izin untuk mengakses atau mengubah layanan ini.';
    }
    if (code == 'PGRST116') {
      return 'Data layanan tidak ditemukan atau akses ditolak.';
    }
    if (code == '23514' || message.contains('check constraint')) {
      return 'Data layanan tidak memenuhi ketentuan validasi sistem.';
    }
    if (message.contains('network') || message.contains('socket')) {
      return 'Koneksi jaringan bermasalah. Periksa internet Anda dan coba lagi.';
    }
    return 'Gagal memproses data layanan pada server.';
  }
}
