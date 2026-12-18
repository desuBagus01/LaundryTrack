/// Status resmi pembayaran tunai sesuai PRD 6.4 dan constraint CHECK pada
/// tabel `public.payments` di `supabase/migrations/001_init.sql`.
enum PaymentStatus {
  belumDibayar('Belum Dibayar'),
  sudahDibayar('Sudah Dibayar');

  const PaymentStatus(this.value);

  /// Nilai string persis pada kolom `payments.status` di database Supabase.
  final String value;

  static PaymentStatus? tryParse(String? rawStatus) {
    if (rawStatus == null) return null;
    final trimmed = rawStatus.trim();
    for (final status in PaymentStatus.values) {
      if (status.value == trimmed) {
        return status;
      }
    }
    return null;
  }
}

/// Metode pembayaran resmi LaundryTrack sesuai PRD 6.4 dan constraint CHECK
/// `method = 'tunai'` pada `public.payments`.
enum PaymentMethod {
  tunai('tunai', 'Tunai');

  const PaymentMethod(this.value, this.label);

  final String value;
  final String label;

  static PaymentMethod? tryParse(String? rawMethod) {
    if (rawMethod == null) return null;
    final normalized = rawMethod.trim().toLowerCase();
    for (final method in PaymentMethod.values) {
      if (method.value == normalized) {
        return method;
      }
    }
    return null;
  }
}

/// Model transaksi pembayaran tunai sesuai tabel `public.payments` pada
/// `supabase/migrations/001_init.sql`.
class Payment {
  const Payment({
    required this.id,
    required this.orderId,
    required this.amount,
    required this.method,
    required this.status,
    this.confirmedBy,
    this.confirmedAt,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String orderId;

  /// Nominal transaksi (`numeric(12, 2)` di PostgreSQL) dalam satuan sen/Rupiah
  /// dengan pembulatan 2 desimal (`amountInCents` tersedia untuk presisi).
  final double amount;
  final PaymentMethod method;
  final PaymentStatus status;
  final String? confirmedBy;
  final DateTime? confirmedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isPaid => status == PaymentStatus.sudahDibayar;
  bool get isUnpaid => status == PaymentStatus.belumDibayar;
  int get amountInCents => (amount * 100).round();

  /// Membentuk [Payment] dari JSON hasil query tabel `public.payments`.
  factory Payment.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String?)?.trim() ?? '';
    final orderId = (json['order_id'] as String?)?.trim() ?? '';
    final amount = _parseNumericAmount(json['amount']);
    final method = PaymentMethod.tryParse(json['method'] as String?);
    final status = PaymentStatus.tryParse(json['status'] as String?);

    if (id.isEmpty) {
      throw const FormatException('Data pembayaran tidak memiliki ID valid.');
    }
    if (orderId.isEmpty) {
      throw const FormatException(
        'Data pembayaran tidak memiliki order_id valid.',
      );
    }
    if (amount == null || amount < 0) {
      throw const FormatException('Nominal pembayaran tidak valid.');
    }
    if (method == null) {
      throw const FormatException('Metode pembayaran tidak valid.');
    }
    if (status == null) {
      throw const FormatException('Status pembayaran tidak valid.');
    }

    final rawConfirmedBy = (json['confirmed_by'] as String?)?.trim();
    final confirmedBy =
        (rawConfirmedBy != null && rawConfirmedBy.isNotEmpty)
        ? rawConfirmedBy
        : null;

    return Payment(
      id: id,
      orderId: orderId,
      amount: amount,
      method: method,
      status: status,
      confirmedBy: confirmedBy,
      confirmedAt: _parseDateTime(json['confirmed_at']),
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  /// Mengonversi [Payment] menjadi Map JSON sesuai kolom tabel `public.payments`.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'order_id': orderId,
      'amount': amount.toStringAsFixed(2),
      'method': method.value,
      'status': status.value,
      'confirmed_by': confirmedBy,
      'confirmed_at': confirmedAt?.toIso8601String(),
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  Payment copyWith({
    String? id,
    String? orderId,
    double? amount,
    PaymentMethod? method,
    PaymentStatus? status,
    String? confirmedBy,
    bool clearConfirmedBy = false,
    DateTime? confirmedAt,
    bool clearConfirmedAt = false,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Payment(
      id: id ?? this.id,
      orderId: orderId ?? this.orderId,
      amount: amount ?? this.amount,
      method: method ?? this.method,
      status: status ?? this.status,
      confirmedBy: clearConfirmedBy ? null : (confirmedBy ?? this.confirmedBy),
      confirmedAt: clearConfirmedAt ? null : (confirmedAt ?? this.confirmedAt),
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static double? _parseNumericAmount(Object? value) {
    if (value is num) {
      final parsed = value.toDouble();
      if (!parsed.isFinite) return null;
      return double.parse(parsed.toStringAsFixed(2));
    }
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return null;
      final parsed = double.tryParse(trimmed);
      if (parsed == null || !parsed.isFinite) return null;
      return double.parse(parsed.toStringAsFixed(2));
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
    return other is Payment &&
        other.id == id &&
        other.orderId == orderId &&
        other.amount == amount &&
        other.method == method &&
        other.status == status &&
        other.confirmedBy == confirmedBy &&
        other.confirmedAt == confirmedAt;
  }

  @override
  int get hashCode => Object.hash(
    id,
    orderId,
    amount,
    method,
    status,
    confirmedBy,
    confirmedAt,
  );
}
