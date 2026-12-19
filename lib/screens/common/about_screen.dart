import 'package:flutter/material.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/laundry_brand_visuals.dart';
import 'package:laundry_track/widgets/laundry_character_illustration.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';
import 'package:laundry_track/widgets/laundry_ui_components.dart';
import 'package:laundry_track/widgets/network_error_banner.dart';

/// Data identitas anggota kelompok pengembang LaundryTrack (`AGENTS.md` Bab 8).
class _TeamMember {
  const _TeamMember({
    required this.number,
    required this.name,
    required this.nim,
    required this.roleLabel,
  });

  final int number;
  final String name;
  final String nim;
  final String roleLabel;
}

/// Halaman informasi aplikasi dan daftar anggota kelompok (`/about`).
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryController;

  static const List<_TeamMember> _members = <_TeamMember>[
    _TeamMember(
      number: 1,
      name: 'Gede Supadma',
      nim: '2415051014',
      roleLabel: 'Ketua & Integrator',
    ),
    _TeamMember(
      number: 2,
      name: 'Putu Agus Dedy Putra Adnyana',
      nim: '2415051104',
      roleLabel: 'Pengembang Fitur',
    ),
    _TeamMember(
      number: 3,
      name: 'Komang Candra Aryadinata',
      nim: '2415051085',
      roleLabel: 'Pengembang Fitur',
    ),
    _TeamMember(
      number: 4,
      name: 'I Putu Eka Bawa Utama',
      nim: '2415051008',
      roleLabel: 'Pengembang Fitur',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (prefersReducedMotion(context)) {
      _entryController.value = 1.0;
    } else if (_entryController.status == AnimationStatus.dismissed) {
      _entryController.forward();
    }
  }

  @override
  void dispose() {
    _entryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: const LaundryAppBar(
        title: 'Tentang LaundryTrack',
      ),
      body: SafeArea(
        child: Column(
          children: [
            const NetworkErrorBanner(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          StaggeredFadeSlide(
                            animation: _entryController,
                            interval: const Interval(0.0, 0.55),
                            child: Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                gradient: AppTheme.brandGradient,
                                borderRadius: BorderRadius.circular(22),
                                boxShadow: AppTheme.softShadow,
                              ),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(18),
                                        ),
                                        child: const LaundryTrackLogo(size: 54),
                                      ),
                                      const SizedBox(width: 14),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'LaundryTrack',
                                              style: textTheme.headlineSmall
                                                  ?.copyWith(
                                                    color: Colors.white,
                                                  ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              'Clean Clothes, Fresh Experience.',
                                              style: textTheme.bodySmall
                                                  ?.copyWith(
                                                    color: Colors.white
                                                        .withValues(
                                                          alpha: 0.92,
                                                        ),
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const LaundryCharacterIllustration(
                                        pose: LaundryCharacterPose.info,
                                        size: 80,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: Colors.white.withValues(
                                          alpha: 0.24,
                                        ),
                                      ),
                                    ),
                                    child: Text(
                                      'Aplikasi mobile untuk membantu pemesanan, '
                                      'pengelolaan proses laundry, dokumentasi '
                                      'bukti penyerahan, dan pencatatan pembayaran '
                                      'tunai bagi Customer, Petugas Laundry, dan Admin.',
                                      style: textTheme.bodyMedium?.copyWith(
                                        color: Colors.white.withValues(
                                          alpha: 0.95,
                                        ),
                                        height: 1.45,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                          StaggeredFadeSlide(
                            animation: _entryController,
                            interval: const Interval(0.20, 0.72),
                            child: const LaundrySectionHeader(
                              title: 'Anggota Kelompok Pengembang',
                              subtitle: 'Tim pengembang aplikasi LaundryTrack',
                              icon: Icons.groups_outlined,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (var i = 0; i < _members.length; i++) ...[
                            StaggeredFadeSlide(
                              animation: _entryController,
                              interval: Interval(
                                (0.28 + i * 0.10).clamp(0.0, 0.85),
                                (0.68 + i * 0.08).clamp(0.3, 1.0),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: LaundryCard(
                                  withShadow: true,
                                  padding: const EdgeInsets.all(14),
                                  child: _MemberTile(member: _members[i]),
                                ),
                              ),
                            ),
                          ],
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
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            gradient: AppTheme.brandGradient,
            borderRadius: BorderRadius.circular(13),
          ),
          alignment: Alignment.center,
          child: Text(
            '${member.number}',
            style: textTheme.titleMedium?.copyWith(color: Colors.white),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                member.name,
                style: textTheme.bodyLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'NIM: ${member.nim}',
                    style: AppTheme.tabular(textTheme.bodyMedium),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.lightBlueColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      member.roleLabel,
                      style: textTheme.labelSmall?.copyWith(
                        color: AppTheme.primaryDarkColor,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
