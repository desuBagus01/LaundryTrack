import 'package:flutter/material.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/laundry_character_illustration.dart';
import 'package:laundry_track/widgets/laundry_ui_components.dart';

/// Alias Global Design System untuk [EmptyStateWidget].
typedef LaundryEmptyState = EmptyStateWidget;

/// Widget reusable untuk menampilkan kondisi data kosong atau gagal muat pada
/// halaman Customer, Petugas Laundry, maupun Admin dengan maskot petugas ramah.
class EmptyStateWidget extends StatelessWidget {
  const EmptyStateWidget({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
    this.characterPose = LaundryCharacterPose.empty,
    this.showCharacter = true,
  }) : assert(
         (actionLabel == null) == (onAction == null),
         'actionLabel dan onAction harus diisi bersamaan atau keduanya null.',
       );

  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final LaundryCharacterPose characterPose;
  final bool showCharacter;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: LaundryCard(
            withShadow: true,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (showCharacter)
                  Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      LaundryCharacterIllustration(
                        pose: characterPose,
                        size: 98,
                      ),
                      Positioned(
                        right: -2,
                        bottom: 2,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppTheme.borderColor),
                            boxShadow: AppTheme.softShadow,
                          ),
                          child: Icon(
                            icon,
                            size: 18,
                            color: AppTheme.primaryDarkColor,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(
                      color: AppTheme.lightBlueColor,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      icon,
                      size: 32,
                      color: AppTheme.primaryDarkColor,
                    ),
                  ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  description,
                  style: textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: LaundryPrimaryButton(
                      label: actionLabel!,
                      onPressed: onAction,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
