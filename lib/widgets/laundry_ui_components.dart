import 'package:flutter/material.dart';
import 'package:laundry_track/theme/app_theme.dart';
import 'package:laundry_track/widgets/laundry_brand_visuals.dart';
import 'package:laundry_track/widgets/laundry_track_logo.dart';

/// Tombol aksi utama bertipe [FilledButton] dengan micro-interaction tekan,
/// sudut 14 px, bayangan lembut, dan indikator loading teranimasi.
class LaundryPrimaryButton extends StatefulWidget {
  const LaundryPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.loadingLabel = 'Memproses...',
    this.backgroundColor,
    this.foregroundColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final String loadingLabel;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  State<LaundryPrimaryButton> createState() => _LaundryPrimaryButtonState();
}

class _LaundryPrimaryButtonState extends State<LaundryPrimaryButton> {
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (_isPressed == value || !mounted) return;
    setState(() => _isPressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = prefersReducedMotion(context);
    final enabled = !widget.isLoading && widget.onPressed != null;
    final bgColor = widget.backgroundColor ?? AppTheme.primaryColor;

    return Listener(
      onPointerDown: enabled ? (_) => _setPressed(true) : null,
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: (enabled && _isPressed && !reducedMotion) ? 0.97 : 1.0,
        duration: reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: AnimatedContainer(
          duration: reducedMotion
              ? Duration.zero
              : const Duration(milliseconds: 180),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppTheme.radiusButton),
            boxShadow: !enabled
                ? const <BoxShadow>[]
                : <BoxShadow>[
                    BoxShadow(
                      color: bgColor.withValues(alpha: _isPressed ? 0.14 : 0.26),
                      blurRadius: _isPressed ? 6 : 14,
                      offset: Offset(0, _isPressed ? 2 : 5),
                    ),
                  ],
          ),
          child: FilledButton(
            onPressed: widget.isLoading ? null : widget.onPressed,
            style: FilledButton.styleFrom(
              backgroundColor: bgColor,
              foregroundColor: widget.foregroundColor ?? Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTheme.radiusButton),
              ),
            ),
            child: AnimatedSwitcher(
              duration: reducedMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              child: widget.isLoading
                  ? Row(
                      key: const ValueKey<String>('primary-btn-loading'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(child: Text(widget.loadingLabel)),
                      ],
                    )
                  : widget.icon != null
                  ? Row(
                      key: ValueKey<String>('primary-btn-icon-${widget.label}'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(widget.icon, size: 19),
                        const SizedBox(width: 8),
                        Flexible(child: Text(widget.label)),
                      ],
                    )
                  : Text(
                      widget.label,
                      key: ValueKey<String>('primary-btn-${widget.label}'),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tombol sekunder bertipe [OutlinedButton] dengan micro-interaction tekan.
class LaundrySecondaryButton extends StatefulWidget {
  const LaundrySecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.foregroundColor,
    this.borderColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? foregroundColor;
  final Color? borderColor;

  @override
  State<LaundrySecondaryButton> createState() => _LaundrySecondaryButtonState();
}

class _LaundrySecondaryButtonState extends State<LaundrySecondaryButton> {
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (_isPressed == value || !mounted) return;
    setState(() => _isPressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = prefersReducedMotion(context);
    final enabled = widget.onPressed != null;

    return Listener(
      onPointerDown: enabled ? (_) => _setPressed(true) : null,
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: (enabled && _isPressed && !reducedMotion) ? 0.97 : 1.0,
        duration: reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: OutlinedButton(
          onPressed: widget.onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: widget.foregroundColor ?? AppTheme.primaryDarkColor,
            side: BorderSide(color: widget.borderColor ?? AppTheme.borderColor),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.radiusButton),
            ),
          ),
          child: widget.icon != null
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(widget.icon, size: 19),
                    const SizedBox(width: 8),
                    Flexible(child: Text(widget.label)),
                  ],
                )
              : Text(widget.label),
        ),
      ),
    );
  }
}

/// Input teks modern dengan animasi sorotan fokus dan radius konsisten 14 px.
class LaundryTextField extends StatefulWidget {
  const LaundryTextField({
    super.key,
    required this.controller,
    required this.labelText,
    this.hintText,
    this.prefixIcon,
    this.suffixIcon,
    this.enabled = true,
    this.obscureText = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.autofillHints,
    this.maxLines = 1,
    this.validator,
    this.onFieldSubmitted,
    this.onChanged,
  });

  final TextEditingController controller;
  final String labelText;
  final String? hintText;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final bool enabled;
  final bool obscureText;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final Iterable<String>? autofillHints;
  final int maxLines;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onFieldSubmitted;
  final ValueChanged<String>? onChanged;

  @override
  State<LaundryTextField> createState() => _LaundryTextFieldState();
}

class _LaundryTextFieldState extends State<LaundryTextField> {
  final FocusNode _focusNode = FocusNode();
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (!mounted) return;
    setState(() => _hasFocus = _focusNode.hasFocus);
  }

  @override
  void dispose() {
    _focusNode
      ..removeListener(_onFocusChange)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = prefersReducedMotion(context);

    return AnimatedContainer(
      duration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusInput),
        boxShadow: _hasFocus
            ? <BoxShadow>[
                BoxShadow(
                  color: AppTheme.primaryColor.withValues(alpha: 0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ]
            : const <BoxShadow>[],
      ),
      child: TextFormField(
        focusNode: _focusNode,
        controller: widget.controller,
        enabled: widget.enabled,
        obscureText: widget.obscureText,
        keyboardType: widget.keyboardType,
        textInputAction: widget.textInputAction,
        textCapitalization: widget.textCapitalization,
        autofillHints: widget.autofillHints,
        maxLines: widget.maxLines,
        validator: widget.validator,
        onFieldSubmitted: widget.onFieldSubmitted,
        onChanged: widget.onChanged,
        decoration: InputDecoration(
          labelText: widget.labelText,
          hintText: widget.hintText,
          fillColor: _hasFocus ? Colors.white : const Color(0xFFF6F9FC),
          prefixIcon: widget.prefixIcon != null ? Icon(widget.prefixIcon) : null,
          suffixIcon: widget.suffixIcon,
        ),
      ),
    );
  }
}

/// AppBar modern LaundryTrack yang membungkus [AppBar] standar agar kompatibel
/// dengan struktur navigasi serta menampilkan badge logo secara opsional.
class LaundryAppBar extends StatelessWidget implements PreferredSizeWidget {
  const LaundryAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.showLogo = false,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
  });

  final String title;
  final String? subtitle;
  final bool showLogo;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 2);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return AppBar(
      automaticallyImplyLeading: automaticallyImplyLeading,
      leading: leading,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      titleSpacing: showLogo ? 12 : null,
      title: Row(
        children: [
          if (showLogo) ...[
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppTheme.lightBlueColor,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: const Color(0xFFBAE6FD)),
              ),
              child: const LaundryTrackLogo(size: 28),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppTheme.textSecondaryColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: actions,
      bottom: const PreferredSize(
        preferredSize: Size.fromHeight(1),
        child: Divider(height: 1, thickness: 1, color: AppTheme.borderColor),
      ),
    );
  }
}

/// Item konfigurasi untuk [LaundryBottomNavigation].
class LaundryNavItem {
  const LaundryNavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final VoidCallback onTap;
}

/// Navigasi bawah modern berbentuk pill lembut dengan indikator aktif teranimasi.
class LaundryBottomNavigation extends StatelessWidget {
  const LaundryBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.items,
  });

  final int currentIndex;
  final List<LaundryNavItem> items;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = prefersReducedMotion(context);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppTheme.borderColor)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 14,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: _BottomNavButton(
                    item: items[i],
                    selected: i == currentIndex,
                    reducedMotion: reducedMotion,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavButton extends StatelessWidget {
  const _BottomNavButton({
    required this.item,
    required this.selected,
    required this.reducedMotion,
  });

  final LaundryNavItem item;
  final bool selected;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppTheme.primaryDarkColor
        : AppTheme.textSecondaryColor;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: selected ? null : item.onTap,
      child: AnimatedContainer(
        duration: reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppTheme.lightBlueColor : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? item.activeIcon : item.icon,
              size: 21,
              color: color,
            ),
            const SizedBox(height: 3),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu permukaan standar LaundryTrack dengan dukungan micro-interaction tekan.
class LaundryCard extends StatefulWidget {
  const LaundryCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.backgroundColor = Colors.white,
    this.borderColor = AppTheme.borderColor,
    this.withShadow = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color backgroundColor;
  final Color borderColor;
  final bool withShadow;

  @override
  State<LaundryCard> createState() => _LaundryCardState();
}

class _LaundryCardState extends State<LaundryCard> {
  bool _isPressed = false;

  void _setPressed(bool value) {
    if (_isPressed == value || !mounted) return;
    setState(() => _isPressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = prefersReducedMotion(context);
    final isInteractive = widget.onTap != null;

    final cardBody = AnimatedContainer(
      duration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        color: widget.backgroundColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(
          color: _isPressed
              ? AppTheme.primaryColor.withValues(alpha: 0.5)
              : widget.borderColor,
        ),
        boxShadow: widget.withShadow ? AppTheme.softShadow : const <BoxShadow>[],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        child: isInteractive
            ? InkWell(
                borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                onTap: widget.onTap,
                child: Padding(padding: widget.padding, child: widget.child),
              )
            : Padding(padding: widget.padding, child: widget.child),
      ),
    );

    if (!isInteractive) {
      return cardBody;
    }

    return Listener(
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: (_isPressed && !reducedMotion) ? 0.985 : 1.0,
        duration: reducedMotion
            ? Duration.zero
            : const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: cardBody,
      ),
    );
  }
}

/// Kartu statistik ringkas dengan animasi count-up untuk dashboard operasional.
class LaundryStatCard extends StatelessWidget {
  const LaundryStatCard({
    super.key,
    required this.label,
    required this.icon,
    required this.accentColor,
    this.numericValue,
    this.valueText,
    this.subtitle,
    this.onTap,
  }) : assert(
         numericValue != null || valueText != null,
         'Isi numericValue atau valueText pada LaundryStatCard.',
       );

  final String label;
  final IconData icon;
  final Color accentColor;
  final int? numericValue;
  final String? valueText;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final reducedMotion = prefersReducedMotion(context);

    return LaundryCard(
      onTap: onTap,
      withShadow: true,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 20, color: accentColor),
          ),
          const SizedBox(height: 12),
          if (numericValue != null)
            TweenAnimationBuilder<int>(
              tween: IntTween(
                begin: reducedMotion ? numericValue! : 0,
                end: numericValue!,
              ),
              duration: reducedMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 520),
              curve: Curves.easeOutCubic,
              builder: (context, animatedValue, _) {
                return Text(
                  valueText ?? '$animatedValue',
                  style: AppTheme.tabular(
                    textTheme.headlineSmall?.copyWith(color: accentColor),
                  ),
                );
              },
            )
          else
            Text(
              valueText!,
              style: AppTheme.tabular(
                textTheme.titleLarge?.copyWith(color: accentColor),
              ),
            ),
          const SizedBox(height: 4),
          Text(
            label,
            style: textTheme.bodyMedium?.copyWith(
              color: AppTheme.textPrimaryColor,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: textTheme.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}

/// Header bagian halaman dengan ikon berlatar lembut dan opsional aksi kanan.
class LaundrySectionHeader extends StatelessWidget {
  const LaundrySectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppTheme.lightBlueColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: AppTheme.primaryDarkColor),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: textTheme.titleLarge),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: textTheme.bodySmall),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

/// Skeleton loading modern dengan indikator proses yang ramah test maupun UX.
class LaundryLoadingSkeleton extends StatelessWidget {
  const LaundryLoadingSkeleton({
    super.key,
    this.message = 'Memuat data...',
    this.cardCount = 3,
  });

  final String message;
  final int cardCount;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.3),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    message,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textPrimaryColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        for (var i = 0; i < cardCount; i++) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
              border: Border.all(color: AppTheme.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppTheme.lightBlueColor,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 14,
                            width: 160,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            height: 11,
                            width: 110,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  height: 12,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

/// Transisi halaman halus berbasis [PageRouteBuilder] yang menghormati
/// pengaturan `prefers-reduced-motion`.
class LaundryPageTransition {
  const LaundryPageTransition._();

  static Route<T> route<T>({
    required WidgetBuilder builder,
    RouteSettings? settings,
  }) {
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, _, _) => builder(context),
      transitionsBuilder: (context, animation, _, child) {
        if (prefersReducedMotion(context)) {
          return child;
        }
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
}
