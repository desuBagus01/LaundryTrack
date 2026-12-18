/// Role pengguna resmi pada aplikasi LaundryTrack sesuai `docs/PRD.md`
/// dan `supabase/migrations/001_init.sql`.
enum UserRole {
  customer('customer', 'Customer'),
  petugas('petugas', 'Petugas Laundry'),
  admin('admin', 'Admin');

  const UserRole(this.value, this.displayName);

  /// Nilai string kolom `profiles.role` di database Supabase.
  final String value;

  /// Label role yang ramah pengguna.
  final String displayName;

  /// Mengonversi nilai string database menjadi [UserRole].
  ///
  /// Mengembalikan `null` apabila nilai tidak dikenali sehingga aplikasi tidak
  /// pernah menebak atau menaikkan role secara otomatis.
  static UserRole? tryParse(String? rawRole) {
    if (rawRole == null) return null;
    final normalized = rawRole.trim().toLowerCase();
    for (final role in UserRole.values) {
      if (role.value == normalized) {
        return role;
      }
    }
    return null;
  }
}

/// Model profil pengguna sesuai tabel `public.profiles` pada
/// `supabase/migrations/001_init.sql`.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    required this.isActive,
    this.phone,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String email;
  final String fullName;
  final String? phone;
  final UserRole role;
  final bool isActive;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isCustomer => role == UserRole.customer;
  bool get isPetugas => role == UserRole.petugas;
  bool get isAdmin => role == UserRole.admin;

  /// Membentuk [UserProfile] dari JSON hasil query Supabase `public.profiles`.
  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String?)?.trim() ?? '';
    final email = (json['email'] as String?)?.trim() ?? '';
    final fullName = (json['full_name'] as String?)?.trim() ?? '';
    final parsedRole = UserRole.tryParse(json['role'] as String?);
    final rawIsActive = json['is_active'];

    if (id.isEmpty) {
      throw const FormatException('Data profil tidak memiliki ID yang valid.');
    }
    if (parsedRole == null) {
      throw const FormatException('Role akun pada profil tidak valid.');
    }
    if (rawIsActive is! bool) {
      throw const FormatException('Status aktif akun pada profil tidak valid.');
    }

    final rawPhone = (json['phone'] as String?)?.trim();

    return UserProfile(
      id: id,
      email: email,
      fullName: fullName.isNotEmpty ? fullName : email,
      phone: (rawPhone != null && rawPhone.isNotEmpty) ? rawPhone : null,
      role: parsedRole,
      isActive: rawIsActive,
      createdAt: _parseDateTime(json['created_at']),
      updatedAt: _parseDateTime(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'email': email,
      'full_name': fullName,
      'phone': phone,
      'role': role.value,
      'is_active': isActive,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  UserProfile copyWith({
    String? id,
    String? email,
    String? fullName,
    String? phone,
    bool clearPhone = false,
    UserRole? role,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      phone: clearPhone ? null : (phone ?? this.phone),
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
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
    return other is UserProfile &&
        other.id == id &&
        other.email == email &&
        other.fullName == fullName &&
        other.phone == phone &&
        other.role == role &&
        other.isActive == isActive;
  }

  @override
  int get hashCode =>
      Object.hash(id, email, fullName, phone, role, isActive);
}
