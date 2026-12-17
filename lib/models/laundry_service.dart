/// Memformat nominal angka menjadi format mata uang Rupiah (contoh: `Rp 8.000`).
String formatRupiah(num amount) {
  final isNegative = amount < 0;
  final fixed = amount.abs().toStringAsFixed(2);
  final parts = fixed.split('.');
  final integerPart = parts[0];
  final decimalPart = parts[1];

  final buffer = StringBuffer();
  for (var i = 0; i < integerPart.length; i++) {
    final reverseIndex = integerPart.length - i;
    buffer.write(integerPart[i]);
    if (reverseIndex > 1 && reverseIndex % 3 == 1) {
      buffer.write('.');
    }
  }

  final prefix = isNegative ? '-Rp ' : 'Rp ';
  if (decimalPart != '00') {
    return '$prefix${buffer.toString()},$decimalPart';
  }
  return '$prefix${buffer.toString()}';
}

/// Model layanan laundry sesuai tabel `public.services` pada
/// `supabase/migrations/001_init.sql`.
class LaundryService {
  const LaundryService({
    required this.id,
    required this.name,
    this.description,
    required this.unit,
    required this.price,
    required this.isActive,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String? description;
  final String unit;
  final double price;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Membentuk [LaundryService] dari JSON hasil query Supabase `public.services`.
  factory LaundryService.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String?)?.trim() ?? '';
    final name = (json['name'] as String?)?.trim() ?? '';
    final rawUnit = (json['unit'] as String?)?.trim();
    final parsedPrice = _parsePrice(json['price']);
    final rawIsActive = json['is_active'];

    if (id.isEmpty) {
      throw const FormatException('Data layanan tidak memiliki ID yang valid.');
    }
    if (name.isEmpty) {
      throw const FormatException('Nama layanan tidak valid atau kosong.');
    }
    if (rawUnit == null || rawUnit.isEmpty) {
      throw const FormatException('Satuan (unit) layanan tidak valid.');
    }
    if (parsedPrice == null || parsedPrice < 0) {
      throw const FormatException('Harga layanan tidak valid.');
    }
    if (rawIsActive is! bool) {
      throw const FormatException('Status aktif layanan tidak valid.');
    }

    final rawDescription = (json['description'] as String?)?.trim();

    return LaundryService(
      id: id,
      name: name,
      description: (rawDescription != null && rawDescription.isNotEmpty)
          ? rawDescription
          : null,
      unit: rawUnit,
      price: parsedPrice,
      isActive: rawIsActive,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  /// Mengonversi instance [LaundryService] menjadi Map JSON sesuai kolom tabel.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'description': description,
      'unit': unit,
      'price': price,
      'is_active': isActive,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  LaundryService copyWith({
    String? id,
    String? name,
    String? description,
    bool clearDescription = false,
    String? unit,
    double? price,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return LaundryService(
      id: id ?? this.id,
      name: name ?? this.name,
      description: clearDescription ? null : (description ?? this.description),
      unit: unit ?? this.unit,
      price: price ?? this.price,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static double? _parsePrice(Object? value) {
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return null;
      return double.tryParse(trimmed);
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
    return other is LaundryService &&
        other.id == id &&
        other.name == name &&
        other.description == description &&
        other.unit == unit &&
        other.price == price &&
        other.isActive == isActive;
  }

  @override
  int get hashCode =>
      Object.hash(id, name, description, unit, price, isActive);
}
