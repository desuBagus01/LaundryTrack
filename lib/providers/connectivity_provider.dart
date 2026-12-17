import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

typedef ConnectivityCheckFn = Future<List<ConnectivityResult>> Function();
typedef ConnectivityStreamFn = Stream<List<ConnectivityResult>> Function();

/// Mengelola status konektivitas jaringan perangkat menggunakan `connectivity_plus`.
///
/// Catatan penting: `connectivity_plus` hanya mendeteksi jenis antarmuka
/// jaringan yang aktif pada perangkat (misalnya Wi-Fi atau seluler), bukan
/// jaminan bahwa akses internet atau server Supabase benar-benar dapat dijangkau.
class ConnectivityProvider extends ChangeNotifier {
  ConnectivityProvider({
    Connectivity? connectivity,
    ConnectivityCheckFn? checkConnectivity,
    ConnectivityStreamFn? onConnectivityChanged,
    bool autoInitialize = true,
  }) : _checkConnectivity =
           checkConnectivity ?? (connectivity ?? Connectivity()).checkConnectivity,
       _onConnectivityChanged =
           onConnectivityChanged ??
           (() => (connectivity ?? Connectivity()).onConnectivityChanged) {
    if (autoInitialize) {
      unawaited(initialize());
    }
  }

  final ConnectivityCheckFn _checkConnectivity;
  final ConnectivityStreamFn _onConnectivityChanged;

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  List<ConnectivityResult> _results = const <ConnectivityResult>[];
  bool _hasChecked = false;
  bool _isChecking = false;
  String? _errorMessage;
  bool _isDisposed = false;

  /// Daftar jenis konektivitas perangkat terakhir yang terdeteksi.
  List<ConnectivityResult> get results => List.unmodifiable(_results);

  /// Bernilai `true` setelah pemeriksaan awal konektivitas selesai minimal sekali.
  bool get hasChecked => _hasChecked;

  /// Bernilai `true` saat sedang memeriksa status konektivitas perangkat.
  bool get isChecking => _isChecking;

  /// Pesan kesalahan apabila pemeriksaan konektivitas perangkat gagal.
  String? get errorMessage => _errorMessage;

  /// Bernilai `true` apabila terjadi kegagalan saat membaca status konektivitas.
  bool get hasError => _errorMessage != null;

  /// Mengindikasikan apakah perangkat terhubung ke suatu antarmuka jaringan
  /// (misalnya Wi-Fi atau data seluler).
  ///
  /// Sebelum pemeriksaan awal selesai (`!hasChecked`), nilai default adalah
  /// `true` agar banner gangguan tidak berkedip saat aplikasi baru dibuka.
  bool get hasNetworkConnection {
    if (!_hasChecked) return true;
    return _results.any((result) => result != ConnectivityResult.none);
  }

  /// Memulai pemeriksaan awal dan mendengarkan perubahan konektivitas perangkat.
  Future<void> initialize() async {
    if (_isDisposed) return;

    _subscription ??= _onConnectivityChanged().listen(
      _handleConnectivityUpdate,
      onError: _handleConnectivityError,
    );

    await refreshStatus();
  }

  /// Memeriksa ulang status konektivitas jaringan perangkat saat ini.
  Future<void> refreshStatus() async {
    if (_isDisposed || _isChecking) return;

    _isChecking = true;
    _safeNotifyListeners();

    try {
      final current = await _checkConnectivity();
      if (_isDisposed) return;
      _results = List<ConnectivityResult>.from(current);
      _hasChecked = true;
      _errorMessage = null;
    } catch (error) {
      if (_isDisposed) return;
      _hasChecked = true;
      _errorMessage =
          'Gagal memeriksa status jaringan perangkat. Silakan coba lagi.';
      debugPrint('ConnectivityProvider refreshStatus error: $error');
    } finally {
      if (!_isDisposed) {
        _isChecking = false;
        _safeNotifyListeners();
      }
    }
  }

  void _handleConnectivityUpdate(List<ConnectivityResult> updated) {
    if (_isDisposed) return;
    _results = List<ConnectivityResult>.from(updated);
    _hasChecked = true;
    _errorMessage = null;
    _safeNotifyListeners();
  }

  void _handleConnectivityError(Object error) {
    if (_isDisposed) return;
    _hasChecked = true;
    _errorMessage =
        'Terjadi gangguan saat memantau konektivitas jaringan perangkat.';
    debugPrint('ConnectivityProvider stream error: $error');
    _safeNotifyListeners();
  }

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(_subscription?.cancel());
    _subscription = null;
    super.dispose();
  }
}
