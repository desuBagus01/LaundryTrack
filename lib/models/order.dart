/// Daftar 10 status resmi pesanan sesuai PRD 6.3 dan constraint CHECK pada
/// tabel `public.orders` di `supabase/migrations/001_init.sql`.
enum OrderStatus {
  menungguKonfirmasi('Menunggu Konfirmasi'),
  dikonfirmasi('Dikonfirmasi'),
  menungguDiantarKeLaundry('Menunggu Diantar ke Laundry'),
  diterimaLaundry('Diterima Laundry'),
  sedangDiproses('Sedang Diproses'),
  siapDiambilAtauDiantar('Siap Diambil / Siap Diantar'),
  dalamPengantaran('Dalam Pengantaran'),
  diserahkan('Diserahkan'),
  selesai('Selesai'),
  ditolak('Ditolak');

  const OrderStatus(this.value);

  /// Nilai string persis yang disimpan di kolom `orders.status`.
  final String value;

  static OrderStatus? tryParse(String? rawStatus) {
    if (rawStatus == null) return null;
    final trimmed = rawStatus.trim();
    for (final status in OrderStatus.values) {
      if (status.value == trimmed) {
        return status;
      }
    }
    return null;
  }
}

/// Metode pengambilan hasil laundry sesuai PRD 6.2 dan constraint CHECK pada
/// kolom `orders.delivery_method` di `supabase/migrations/001_init.sql`.
enum DeliveryMethod {
  ambilSendiri('ambil_sendiri', 'Ambil Sendiri di Toko'),
  diantarPetugas('diantar_petugas', 'Diantar oleh Petugas');

  const DeliveryMethod(this.value, this.label);

  /// Nilai string persis yang disimpan di kolom `orders.delivery_method`.
  final String value;

  /// Label ramah pengguna untuk antarmuka.
  final String label;

  static DeliveryMethod? tryParse(String? rawMethod) {
    if (rawMethod == null) return null;
    final normalized = rawMethod.trim().toLowerCase();
    for (final method in DeliveryMethod.values) {
      if (method.value == normalized) {
        return method;
      }
    }
    return null;
  }
}

/// Model pesanan laundry sesuai tabel `public.orders` pada
/// `supabase/migrations/001_init.sql`.
class Order {
  const Order({
    required this.id,
    required this.customerId,
    this.confirmedBy,
    required this.status,
    required this.deliveryMethod,
    this.address,
    this.latitude,
    this.longitude,
    this.customerNotes,
    this.staffNotes,
    this.rejectionReason,
    required this.estimatedTotal,
    this.finalTotal,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String customerId;
  final String? confirmedBy;
  final OrderStatus status;
  final DeliveryMethod deliveryMethod;
  final String? address;
  final double? latitude;
  final double? longitude;
  final String? customerNotes;
  final String? staffNotes;
  final String? rejectionReason;
  final double estimatedTotal;
  final double? finalTotal;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Membentuk [Order] dari JSON hasil query tabel `public.orders`.
  factory Order.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String?)?.trim() ?? '';
    final customerId = (json['customer_id'] as String?)?.trim() ?? '';
    final status = OrderStatus.tryParse(json['status'] as String?);
    final deliveryMethod = DeliveryMethod.tryParse(
      json['delivery_method'] as String?,
    );
    final estimatedTotal = _parseDouble(json['estimated_total']);
    final finalTotal = json['final_total'] == null
        ? null
        : _parseDouble(json['final_total']);
    final latitude = json['latitude'] == null
        ? null
        : _parseDouble(json['latitude']);
    final longitude = json['longitude'] == null
        ? null
        : _parseDouble(json['longitude']);

    if (id.isEmpty) {
      throw const FormatException('Data pesanan tidak memiliki ID valid.');
    }
    if (customerId.isEmpty) {
      throw const FormatException(
        'Data pesanan tidak memiliki customer_id valid.',
      );
    }
    if (status == null) {
      throw const FormatException('Status pesanan tidak valid.');
    }
    if (deliveryMethod == null) {
      throw const FormatException('Metode pengambilan pesanan tidak valid.');
    }
    if (estimatedTotal == null || estimatedTotal < 0) {
      throw const FormatException('Estimasi total pesanan tidak valid.');
    }
    if (json['final_total'] != null && (finalTotal == null || finalTotal < 0)) {
      throw const FormatException('Total akhir pesanan tidak valid.');
    }
    if (json['latitude'] != null &&
        (latitude == null || latitude < -90 || latitude > 90)) {
      throw const FormatException('Koordinat latitude pesanan tidak valid.');
    }
    if (json['longitude'] != null &&
        (longitude == null || longitude < -180 || longitude > 180)) {
      throw const FormatException('Koordinat longitude pesanan tidak valid.');
    }

    return Order(
      id: id,
      customerId: customerId,
      confirmedBy: _normalizeOptionalText(json['confirmed_by']),
      status: status,
      deliveryMethod: deliveryMethod,
      address: _normalizeOptionalText(json['address']),
      latitude: latitude,
      longitude: longitude,
      customerNotes: _normalizeOptionalText(json['customer_notes']),
      staffNotes: _normalizeOptionalText(json['staff_notes']),
      rejectionReason: _normalizeOptionalText(json['rejection_reason']),
      estimatedTotal: estimatedTotal,
      finalTotal: finalTotal,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  /// Mengonversi [Order] menjadi Map JSON sesuai kolom tabel `public.orders`.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'customer_id': customerId,
      'confirmed_by': confirmedBy,
      'status': status.value,
      'delivery_method': deliveryMethod.value,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'customer_notes': customerNotes,
      'staff_notes': staffNotes,
      'rejection_reason': rejectionReason,
      'estimated_total': estimatedTotal,
      'final_total': finalTotal,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  Order copyWith({
    String? id,
    String? customerId,
    String? confirmedBy,
    bool clearConfirmedBy = false,
    OrderStatus? status,
    DeliveryMethod? deliveryMethod,
    String? address,
    bool clearAddress = false,
    double? latitude,
    double? longitude,
    bool clearCoordinates = false,
    String? customerNotes,
    bool clearCustomerNotes = false,
    String? staffNotes,
    bool clearStaffNotes = false,
    String? rejectionReason,
    bool clearRejectionReason = false,
    double? estimatedTotal,
    double? finalTotal,
    bool clearFinalTotal = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Order(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      confirmedBy: clearConfirmedBy ? null : (confirmedBy ?? this.confirmedBy),
      status: status ?? this.status,
      deliveryMethod: deliveryMethod ?? this.deliveryMethod,
      address: clearAddress ? null : (address ?? this.address),
      latitude: clearCoordinates ? null : (latitude ?? this.latitude),
      longitude: clearCoordinates ? null : (longitude ?? this.longitude),
      customerNotes: clearCustomerNotes
          ? null
          : (customerNotes ?? this.customerNotes),
      staffNotes: clearStaffNotes ? null : (staffNotes ?? this.staffNotes),
      rejectionReason: clearRejectionReason
          ? null
          : (rejectionReason ?? this.rejectionReason),
      estimatedTotal: estimatedTotal ?? this.estimatedTotal,
      finalTotal: clearFinalTotal ? null : (finalTotal ?? this.finalTotal),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static String? _normalizeOptionalText(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static double? _parseDouble(Object? value) {
    if (value is num) {
      final result = value.toDouble();
      return result.isFinite ? result : null;
    }
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return null;
      final parsed = double.tryParse(trimmed);
      return (parsed != null && parsed.isFinite) ? parsed : null;
    }
    return null;
  }

  static DateTime? _parseDateTime(Object? value) {
    if (value is String && value.isNotEmpty) {
      return DateTime.tryParse(value);
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Order &&
        other.id == id &&
        other.customerId == customerId &&
        other.confirmedBy == confirmedBy &&
        other.status == status &&
        other.deliveryMethod == deliveryMethod &&
        other.address == address &&
        other.latitude == latitude &&
        other.longitude == longitude &&
        other.customerNotes == customerNotes &&
        other.staffNotes == staffNotes &&
        other.rejectionReason == rejectionReason &&
        other.estimatedTotal == estimatedTotal &&
        other.finalTotal == finalTotal;
  }

  @override
  int get hashCode => Object.hash(
    id,
    customerId,
    confirmedBy,
    status,
    deliveryMethod,
    address,
    latitude,
    longitude,
    customerNotes,
    staffNotes,
    rejectionReason,
    estimatedTotal,
    finalTotal,
  );
}

