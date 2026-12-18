/// Model metadata bukti penyerahan laundry sesuai tabel `public.handover_proofs`
/// pada `supabase/migrations/001_init.sql`.
///
/// Menyimpan `storagePath` (`<order_id>/<filename>`) sebagai referensi permanen
/// file pada bucket privat `handover-proofs`, tanpa menyimpan Signed URL
/// sementara sebagai sumber data permanen.
class HandoverProof {
  const HandoverProof({
    required this.id,
    required this.orderId,
    required this.uploadedBy,
    required this.storagePath,
    this.uploadedAt,
  });

  final String id;
  final String orderId;
  final String uploadedBy;
  final String storagePath;
  final DateTime? uploadedAt;

  /// Nama file yang diekstrak dari [storagePath] berformat `<order_id>/<filename>`.
  String get fileName {
    final segments = storagePath.split('/');
    if (segments.length >= 2) {
      return segments.last;
    }
    return storagePath;
  }

  /// Memvalidasi apakah [storagePath] memenuhi constraint database
  /// `handover_proofs_storage_path_matches_order` (`<order_id>/<filename>`).
  bool get hasValidStoragePath {
    final segments = storagePath.split('/');
    return segments.length == 2 &&
        segments[0] == orderId &&
        segments[1].trim().isNotEmpty;
  }

  /// Membentuk [HandoverProof] dari JSON hasil query tabel `public.handover_proofs`.
  factory HandoverProof.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] as String?)?.trim() ?? '';
    final orderId = (json['order_id'] as String?)?.trim() ?? '';
    final uploadedBy = (json['uploaded_by'] as String?)?.trim() ?? '';
    final storagePath = (json['storage_path'] as String?)?.trim() ?? '';

    if (id.isEmpty) {
      throw const FormatException(
        'Metadata bukti penyerahan tidak memiliki ID yang valid.',
      );
    }
    if (orderId.isEmpty) {
      throw const FormatException(
        'Metadata bukti penyerahan tidak memiliki order_id yang valid.',
      );
    }
    if (uploadedBy.isEmpty) {
      throw const FormatException(
        'Metadata bukti penyerahan tidak memiliki uploaded_by yang valid.',
      );
    }
    if (storagePath.isEmpty) {
      throw const FormatException(
        'Metadata bukti penyerahan tidak memiliki storage_path yang valid.',
      );
    }

    final segments = storagePath.split('/');
    if (segments.length != 2 ||
        segments[0] != orderId ||
        segments[1].trim().isEmpty) {
      throw const FormatException(
        'Format storage_path bukti penyerahan tidak sesuai dengan order_id.',
      );
    }

    final rawUploadedAt = json['uploaded_at'];
    return HandoverProof(
      id: id,
      orderId: orderId,
      uploadedBy: uploadedBy,
      storagePath: storagePath,
      uploadedAt: (rawUploadedAt is String && rawUploadedAt.isNotEmpty)
          ? DateTime.tryParse(rawUploadedAt)
          : null,
    );
  }

  /// Mengonversi [HandoverProof] ke Map JSON sesuai kolom tabel `public.handover_proofs`.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'order_id': orderId,
      'uploaded_by': uploadedBy,
      'storage_path': storagePath,
      'uploaded_at': uploadedAt?.toIso8601String(),
    };
  }

  HandoverProof copyWith({
    String? id,
    String? orderId,
    String? uploadedBy,
    String? storagePath,
    DateTime? uploadedAt,
  }) {
    return HandoverProof(
      id: id ?? this.id,
      orderId: orderId ?? this.orderId,
      uploadedBy: uploadedBy ?? this.uploadedBy,
      storagePath: storagePath ?? this.storagePath,
      uploadedAt: uploadedAt ?? this.uploadedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is HandoverProof &&
        other.id == id &&
        other.orderId == orderId &&
        other.uploadedBy == uploadedBy &&
        other.storagePath == storagePath &&
        other.uploadedAt == uploadedAt;
  }

  @override
  int get hashCode =>
      Object.hash(id, orderId, uploadedBy, storagePath, uploadedAt);
}

