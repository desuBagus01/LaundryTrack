import 'package:flutter/material.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';

/// Data identitas anggota kelompok pengembang LaundryTrack (`AGENTS.md` Bab 8).
class _TeamMember {
  const _TeamMember({
    required this.number,
    required this.name,
    required this.nim,
  });

  final int number;
  final String name;
  final String nim;
}

/// Halaman informasi aplikasi dan daftar anggota kelompok (`/about`).
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const List<_TeamMember> _members = <_TeamMember>[
    _TeamMember(number: 1, name: 'Gede Supadma', nim: '2415051014'),
    _TeamMember(
      number: 2,
      name: 'Putu Agus Dedy Putra Adnyana',
      nim: '2415051104',
    ),
    _TeamMember(
      number: 3,
      name: 'Komang Candra Aryadinata',
      nim: '2415051085',
    ),
    _TeamMember(number: 4, name: 'I Putu Eka Bawa Utama', nim: '2415051008'),
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Tentang LaundryTrack')),
      body: SafeArea(
        child: Column(
          children: [
            const NetworkErrorBanner(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                children: [
                                  const LaundryTrackLogo(size: 88),
                                  const SizedBox(height: 12),
                                  Text(
                                    'LaundryTrack',
                                    style: textTheme.headlineSmall,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Aplikasi mobile untuk membantu pemesanan, '
                                    'pengelolaan proses laundry, dokumentasi '
                                    'bukti penyerahan, dan pencatatan pembayaran '
                                    'tunai bagi Customer, Petugas Laundry, dan Admin.',
                                    style: textTheme.bodyMedium,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Anggota Kelompok Pengembang',
                                    style: textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 12),
                                  for (var i = 0; i < _members.length; i++) ...[
                                    if (i > 0) const Divider(height: 20),
                                    _MemberTile(member: _members[i]),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.member});

  final _TeamMember member;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: AppTheme.surfaceTintSubtle,
          child: Text(
            '${member.number}',
            style: const TextStyle(
              color: AppTheme.primaryDarkColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                member.name,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'NIM: ${member.nim}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
