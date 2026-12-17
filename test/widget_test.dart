import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laundry_track/config/supabase_config.dart';
import 'package:laundry_track/main.dart';
import 'package:laundry_track/providers/connectivity_provider.dart';
import 'package:laundry_track/widgets/empty_state_widget.dart';

void main() {
  testWidgets('LaundryTrackApp menampilkan fondasi T01 dan banner offline reaktif', (
    WidgetTester tester,
  ) async {
    final controller = StreamController<List<ConnectivityResult>>();
    addTearDown(controller.close);

    final connectivityProvider = ConnectivityProvider(
      autoInitialize: false,
      checkConnectivity: () async => const <ConnectivityResult>[
        ConnectivityResult.none,
      ],
      onConnectivityChanged: () => controller.stream,
    );
    await connectivityProvider.initialize();

    await tester.pumpWidget(
      LaundryTrackApp(
        supabaseInitialized: false,
        connectivityProvider: connectivityProvider,
      ),
    );

    expect(find.text('LaundryTrack'), findsOneWidget);
    expect(find.text('Fondasi LaundryTrack Siap'), findsOneWidget);
    expect(
      find.text(
        'Perangkat tidak terhubung ke jaringan. Periksa Wi-Fi atau data seluler Anda.',
      ),
      findsOneWidget,
    );

    controller.add(const <ConnectivityResult>[ConnectivityResult.wifi]);
    await tester.pump();

    expect(
      find.text(
        'Perangkat tidak terhubung ke jaringan. Periksa Wi-Fi atau data seluler Anda.',
      ),
      findsNothing,
    );
  });

  test('SupabaseConfig.validate melempar StateError saat dart-define kosong', () {
    if (!SupabaseConfig.isConfigured) {
      expect(() => SupabaseConfig.validate(), throwsStateError);
    }
  });

  testWidgets('EmptyStateWidget merender ikon, judul, deskripsi, dan tombol aksi', (
    WidgetTester tester,
  ) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EmptyStateWidget(
            icon: Icons.inbox_outlined,
            title: 'Data Kosong',
            description: 'Belum ada data tersedia.',
            actionLabel: 'Muat Ulang',
            onAction: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Data Kosong'), findsOneWidget);
    expect(find.text('Belum ada data tersedia.'), findsOneWidget);
    await tester.tap(find.text('Muat Ulang'));
    expect(tapped, isTrue);
  });
}
