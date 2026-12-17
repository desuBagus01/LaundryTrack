import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';

void main() {
  group('ConnectivityProvider', () {
    test('kondisi awal sebelum inisialisasi dan setelah cek awal wifi', () async {
      final controller = StreamController<List<ConnectivityResult>>();
      addTearDown(controller.close);

      final provider = ConnectivityProvider(
        autoInitialize: false,
        checkConnectivity: () async => const <ConnectivityResult>[
          ConnectivityResult.wifi,
        ],
        onConnectivityChanged: () => controller.stream,
      );

      expect(provider.hasChecked, isFalse);
      expect(provider.isChecking, isFalse);
      expect(provider.hasError, isFalse);
      expect(provider.hasNetworkConnection, isTrue);
      expect(provider.results, isEmpty);

      await provider.initialize();

      expect(provider.hasChecked, isTrue);
      expect(provider.isChecking, isFalse);
      expect(provider.hasError, isFalse);
      expect(provider.hasNetworkConnection, isTrue);
      expect(provider.results, equals(const [ConnectivityResult.wifi]));

      provider.dispose();
    });

    test('memperbarui status ketika konektivitas berubah offline lalu online', () async {
      final controller = StreamController<List<ConnectivityResult>>();
      addTearDown(controller.close);

      final provider = ConnectivityProvider(
        autoInitialize: false,
        checkConnectivity: () async => const <ConnectivityResult>[
          ConnectivityResult.mobile,
        ],
        onConnectivityChanged: () => controller.stream,
      );

      var notifyCount = 0;
      provider.addListener(() => notifyCount++);

      await provider.initialize();
      expect(provider.hasNetworkConnection, isTrue);

      controller.add(const <ConnectivityResult>[ConnectivityResult.none]);
      await Future<void>.delayed(Duration.zero);

      expect(provider.hasNetworkConnection, isFalse);
      expect(provider.results, equals(const [ConnectivityResult.none]));

      controller.add(const <ConnectivityResult>[ConnectivityResult.wifi]);
      await Future<void>.delayed(Duration.zero);

      expect(provider.hasNetworkConnection, isTrue);
      expect(provider.results, equals(const [ConnectivityResult.wifi]));
      expect(notifyCount, greaterThanOrEqualTo(3));

      provider.dispose();
    });

    test('menangani error saat cek awal dan error dari stream tanpa melempar exception', () async {
      final controller = StreamController<List<ConnectivityResult>>();
      addTearDown(controller.close);

      var shouldThrow = true;
      final provider = ConnectivityProvider(
        autoInitialize: false,
        checkConnectivity: () async {
          if (shouldThrow) {
            throw Exception('Platform channel error');
          }
          return const <ConnectivityResult>[ConnectivityResult.wifi];
        },
        onConnectivityChanged: () => controller.stream,
      );

      await provider.initialize();
      expect(provider.hasChecked, isTrue);
      expect(provider.hasError, isTrue);
      expect(provider.errorMessage, isNotNull);
      expect(provider.isChecking, isFalse);

      shouldThrow = false;
      await provider.refreshStatus();
      expect(provider.hasError, isFalse);
      expect(provider.hasNetworkConnection, isTrue);

      controller.addError(Exception('Stream failure'));
      await Future<void>.delayed(Duration.zero);
      expect(provider.hasError, isTrue);
      expect(provider.errorMessage, isNotNull);

      provider.dispose();
    });

    test('membatalkan stream subscription dan aman saat dispose', () async {
      var subscriptionCanceled = false;
      final controller = StreamController<List<ConnectivityResult>>(
        onCancel: () {
          subscriptionCanceled = true;
        },
      );
      addTearDown(controller.close);

      final provider = ConnectivityProvider(
        autoInitialize: false,
        checkConnectivity: () async => const <ConnectivityResult>[
          ConnectivityResult.wifi,
        ],
        onConnectivityChanged: () => controller.stream,
      );

      await provider.initialize();
      expect(controller.hasListener, isTrue);
      expect(subscriptionCanceled, isFalse);

      provider.dispose();
      await Future<void>.delayed(Duration.zero);

      expect(subscriptionCanceled, isTrue);
      expect(controller.hasListener, isFalse);

      // Memastikan refreshStatus setelah dispose tidak memicu error.
      await provider.refreshStatus();
    });
  });
}
