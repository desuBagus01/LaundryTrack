/// Model representasi titik lokasi dan alamat manual untuk aplikasi LaundryTrack.
///
/// Mendukung penyimpanan alamat manual tanpa koordinat GPS (`latitude` dan
/// `longitude` bernilai `null`) sesuai ketentuan fallback US07-AC2 dan PRD 7.4.
class LocationPoint {
  const LocationPoint({
    this.latitude,
    this.longitude,
    this.address,
  });

  /// Nilai kosong tanpa koordinat GPS maupun alamat manual.
  static const LocationPoint empty = LocationPoint();

  final double? latitude;
  final double? longitude;
  final String? address;

  /// Mengembalikan alamat yang sudah di-trim, atau `null` jika kosong.
  String? get normalizedAddress {
    final trimmed = address?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return null;
    }
    return trimmed;
  }

  /// Bernilai `true` apabila alamat manual terisi (tidak kosong setelah trim).
  bool get hasAddress => normalizedAddress != null;

  /// Bernilai `true` apabila kedua koordinat (`latitude` dan `longitude`) tersedia.
  bool get hasCoordinates => latitude != null && longitude != null;

  /// Bernilai `true` apabila koordinat tersedia, finite, dan berada dalam
  /// rentang geografis yang sah (`latitude`: -90..90, `longitude`: -180..180).
  bool get hasValidCoordinates =>
      latitude != null &&
      longitude != null &&
      latitude!.isFinite &&
      longitude!.isFinite &&
      latitude! >= -90 &&
      latitude! <= 90 &&
      longitude! >= -180 &&
      longitude! <= 180;

  /// Bernilai `true` apabila baik koordinat maupun alamat manual sama-sama kosong.
  bool get isEmpty => !hasValidCoordinates && !hasAddress;

  /// Bernilai `true` apabila lokasi memiliki alamat manual yang dapat dipakai
  /// untuk metode pengantaran (`diantar_petugas`).
  bool get isValidForDelivery => hasAddress;

  /// Format ringkas koordinat untuk ditampilkan di antarmuka (6 angka desimal).
  String get formattedCoordinates {
    if (!hasValidCoordinates) return '';
    return '${latitude!.toStringAsFixed(6)}, ${longitude!.toStringAsFixed(6)}';
  }

  /// Membentuk [LocationPoint] dari JSON (misalnya kolom tabel `public.orders`).
  factory LocationPoint.fromJson(Map<String, dynamic> json) {
    final parsedLat = _parseCoordinate(
      json['latitude'],
      min: -90,
      max: 90,
      fieldName: 'latitude',
    );
    final parsedLng = _parseCoordinate(
      json['longitude'],
      min: -180,
      max: 180,
      fieldName: 'longitude',
    );

    final hasCompletePair = parsedLat != null && parsedLng != null;
    final rawAddress = json['address'];
    String? normalizedAddr;
    if (rawAddress is String) {
      final trimmed = rawAddress.trim();
      if (trimmed.isNotEmpty) {
        normalizedAddr = trimmed;
      }
    } else if (rawAddress != null) {
      throw const FormatException('Format alamat lokasi tidak valid.');
    }

    return LocationPoint(
      latitude: hasCompletePair ? parsedLat : null,
      longitude: hasCompletePair ? parsedLng : null,
      address: normalizedAddr,
    );
  }

  /// Mengonversi [LocationPoint] ke Map JSON sesuai kolom lokasi pada `orders`.
  Map<String, dynamic> toJson() {
    final validCoords = hasValidCoordinates;
    return <String, dynamic>{
      'latitude': validCoords ? latitude : null,
      'longitude': validCoords ? longitude : null,
      'address': normalizedAddress,
    };
  }

  LocationPoint copyWith({
    double? latitude,
    double? longitude,
    bool clearCoordinates = false,
    String? address,
    bool clearAddress = false,
  }) {
    return LocationPoint(
      latitude: clearCoordinates ? null : (latitude ?? this.latitude),
      longitude: clearCoordinates ? null : (longitude ?? this.longitude),
      address: clearAddress ? null : (address ?? this.address),
    );
  }

  static double? _parseCoordinate(
    Object? value, {
    required double min,
    required double max,
    required String fieldName,
  }) {
    if (value == null) return null;

    double? parsed;
    if (value is num) {
      parsed = value.toDouble();
    } else if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) return null;
      parsed = double.tryParse(trimmed);
    }

    if (parsed == null || !parsed.isFinite || parsed < min || parsed > max) {
      throw FormatException('Nilai koordinat $fieldName tidak valid.');
    }
    return parsed;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LocationPoint &&
        other.latitude == latitude &&
        other.longitude == longitude &&
        other.normalizedAddress == normalizedAddress;
  }

  @override
  int get hashCode => Object.hash(latitude, longitude, normalizedAddress);

  @override
  String toString() =>
      'LocationPoint(latitude: $latitude, longitude: $longitude, address: $normalizedAddress)';
}

