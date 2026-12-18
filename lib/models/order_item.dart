/// Model item layanan pada pesanan sesuai tabel `public.order_items` di
/// `supabase/migrations/001_init.sql`.
///
/// Snapshot `service_name`, `unit_price`, dan `subtotal` diisi secara
/// otoritatif oleh trigger `prepare_order_item_insert()` di PostgreSQL dari
/// tabel `public.services`.
class OrderItem {
  const OrderItem({
    required this.id,
    required this.orderId,
    required this.serviceId,
    required this.serviceName,
    required this.unitPrice,
    required this.estimatedQty,
    this.actualQty,
    required this.subtotal,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String orderId;
  final String serviceId;
  final String serviceName;
  final double unitPrice;
  final double estimatedQty;
  final double? actualQty;
  final double subtotal;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Membentuk [OrderItem] dari JSON hasil query tabel `public.order_items`.
  factory OrderItem.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String?)?.trim() ?? '';
    final orderId = (json['order_id'] as String?)?.trim() ?? '';
    final serviceId = (json['service_id'] as String?)?.trim() ?? '';
    final serviceName = (json['service_name'] as String?)?.trim() ?? '';
    final unitPrice = _parseDouble(json['unit_price']);
    final estimatedQty = _parseDouble(json['estimated_qty']);
    final actualQty = json['actual_qty'] == null
        ? null
        : _parseDouble(json['actual_qty']);
    final subtotal = _parseDouble(json['subtotal']);

    if (id.isEmpty) {
      throw const FormatException('Data item pesanan tidak memiliki ID valid.');
    }
    if (orderId.isEmpty) {
      throw const FormatException(
        'Data item pesanan tidak memiliki order_id valid.',
      );
    }
    if (serviceId.isEmpty) {
      throw const FormatException(
        'Data item pesanan tidak memiliki service_id valid.',
      );
    }
    if (serviceName.isEmpty) {
      throw const FormatException('Nama layanan pada item pesanan kosong.');
    }
    if (unitPrice == null || unitPrice < 0) {
      throw const FormatException('Harga satuan item pesanan tidak valid.');
    }
    if (estimatedQty == null || estimatedQty <= 0) {
      throw const FormatException('Jumlah estimasi item pesanan tidak valid.');
    }
    if (json['actual_qty'] != null && (actualQty == null || actualQty <= 0)) {
      throw const FormatException('Jumlah aktual item pesanan tidak valid.');
    }
    if (subtotal == null || subtotal < 0) {
      throw const FormatException('Subtotal item pesanan tidak valid.');
    }

    return OrderItem(
      id: id,
      orderId: orderId,
      serviceId: serviceId,
      serviceName: serviceName,
      unitPrice: unitPrice,
      estimatedQty: estimatedQty,
      actualQty: actualQty,
      subtotal: subtotal,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  /// Mengonversi [OrderItem] ke Map JSON sesuai kolom tabel `public.order_items`.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'order_id': orderId,
      'service_id': serviceId,
      'service_name': serviceName,
      'unit_price': unitPrice,
      'estimated_qty': estimatedQty,
      'actual_qty': actualQty,
      'subtotal': subtotal,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  OrderItem copyWith({
    String? id,
    String? orderId,
    String? serviceId,
    String? serviceName,
    double? unitPrice,
    double? estimatedQty,
    double? actualQty,
    bool clearActualQty = false,
    double? subtotal,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return OrderItem(
      id: id ?? this.id,
      orderId: orderId ?? this.orderId,
      serviceId: serviceId ?? this.serviceId,
      serviceName: serviceName ?? this.serviceName,
      unitPrice: unitPrice ?? this.unitPrice,
      estimatedQty: estimatedQty ?? this.estimatedQty,
      actualQty: clearActualQty ? null : (actualQty ?? this.actualQty),
      subtotal: subtotal ?? this.subtotal,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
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
    return other is OrderItem &&
        other.id == id &&
        other.orderId == orderId &&
        other.serviceId == serviceId &&
        other.serviceName == serviceName &&
        other.unitPrice == unitPrice &&
        other.estimatedQty == estimatedQty &&
        other.actualQty == actualQty &&
        other.subtotal == subtotal;
  }

  @override
  int get hashCode => Object.hash(
    id,
    orderId,
    serviceId,
    serviceName,
    unitPrice,
    estimatedQty,
    actualQty,
    subtotal,
  );
}

