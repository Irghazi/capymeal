import 'package:material_ui/material_ui.dart';

import '../../core/services/sound_haptic_service.dart';
import '../../core/theme/capymeal_tokens.dart';

enum ClaySurfaceVariant { light, dark, sageTint, oat, recovery, alert }

enum ClayButtonVariant { primary, secondary, sage, danger }

/// Reusable tactile Claymorphism Bento container matching FigCraft V2 tokens.
class ClayCard extends StatefulWidget {
  final Widget child;
  final ClaySurfaceVariant variant;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final VoidCallback? onTap;
  final SoundHapticService? soundService;
  final double? height;
  final double? width;

  const ClayCard({
    super.key,
    required this.child,
    this.variant = ClaySurfaceVariant.light,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = CapyRadii.card,
    this.onTap,
    this.soundService,
    this.height,
    this.width,
  });

  @override
  State<ClayCard> createState() => _ClayCardState();
}

class _ClayCardState extends State<ClayCard> {
  bool _pressed = false;

  (Color bg, Color topHighlight, Color bottomShade, Color dropShadow) _palette() =>
      switch (widget.variant) {
        ClaySurfaceVariant.light => (
            CapyColors.surfaceCard,
            const Color(0xFFFFFFFF),
            const Color(0xFFF1ECE1),
            const Color(0x1F314C3B),
          ),
        ClaySurfaceVariant.dark => (
            CapyColors.primaryForest,
            const Color(0xFF3E5E4A),
            const Color(0xFF253B2D),
            const Color(0x3D314C3B),
          ),
        ClaySurfaceVariant.sageTint => (
            CapyColors.surfaceSageTint,
            const Color(0xFFF3F6F1),
            const Color(0xFFD9E2D6),
            const Color(0x18314C3B),
          ),
        ClaySurfaceVariant.oat => (
            CapyColors.surfaceRaised,
            const Color(0xFFF8F5EE),
            const Color(0xFFE3DDD0),
            const Color(0x14314C3B),
          ),
        ClaySurfaceVariant.recovery => (
            CapyColors.recoveryBg,
            const Color(0xFFFFFBF3),
            const Color(0xFFF5E6CC),
            const Color(0x22C88A3B),
          ),
        ClaySurfaceVariant.alert => (
            CapyColors.alertBg,
            const Color(0xFFFFF7F6),
            const Color(0xFFF2DDD9),
            const Color(0x1FB55449),
          ),
      };

  @override
  Widget build(BuildContext context) {
    final (bg, topHi, botShade, shadow) = _palette();
    final radius = BorderRadius.circular(widget.borderRadius);
    final duration = CapyMotion.resolve(context, CapyMotion.fast);

    final box = AnimatedContainer(
      duration: CapyMotion.resolve(context, CapyMotion.colorMorph),
      curve: CapyMotion.enter,
      width: widget.width,
      height: widget.height,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topHi, bg, botShade],
          stops: const [0.0, 0.45, 1.0],
        ),
        border: Border.all(
          color: widget.variant == ClaySurfaceVariant.dark
              ? const Color(0x336D8C73)
              : const Color(0xCCFFFFFF),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: shadow,
            offset: Offset(0, _pressed ? 4 : 10),
            blurRadius: _pressed ? 10 : 20,
            spreadRadius: -2,
          ),
        ],
      ),
      child: widget.child,
    );

    if (widget.onTap == null) return box;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: () {
        (widget.soundService ?? SoundHapticService.instance).playClick();
        widget.onTap?.call();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.975 : 1.0,
        duration: duration,
        curve: CapyMotion.enter,
        child: box,
      ),
    );
  }
}

/// Tactile Claymorphism CTA Button (touch target >= 48dp, click SFX + micro-press).
class ClayButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final ClayButtonVariant variant;
  final double height;
  final bool isLoading;
  final Widget? leading;
  final SoundHapticService? soundService;

  const ClayButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = ClayButtonVariant.primary,
    this.height = 50,
    this.isLoading = false,
    this.leading,
    this.soundService,
  }) : assert(
          height >= CapySpacing.minTouchTarget,
          'Button touch height must be at least 48dp',
        );

  @override
  State<ClayButton> createState() => _ClayButtonState();
}

class _ClayButtonState extends State<ClayButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  (Color top, Color mid, Color bot, Color fg, Color shadow) _colors() =>
      switch (widget.variant) {
        ClayButtonVariant.primary => (
            const Color(0xFF3E5E4A),
            CapyColors.primaryForest,
            const Color(0xFF213629),
            CapyColors.bgCanvas,
            const Color(0x40314C3B),
          ),
        ClayButtonVariant.secondary => (
            const Color(0xFFF7F4ED),
            CapyColors.surfaceRaised,
            const Color(0xFFE2DCD0),
            CapyColors.primaryForest,
            const Color(0x18314C3B),
          ),
        ClayButtonVariant.sage => (
            const Color(0xFFF1F5EF),
            CapyColors.surfaceSageTint,
            const Color(0xFFD7E0D4),
            CapyColors.primaryForest,
            const Color(0x18314C3B),
          ),
        ClayButtonVariant.danger => (
            const Color(0xFFFFF6F5),
            CapyColors.alertBg,
            const Color(0xFFF0DAD6),
            CapyColors.alertAccent,
            const Color(0x1FB55449),
          ),
      };

  @override
  Widget build(BuildContext context) {
    final (top, mid, bot, fg, shadow) = _colors();
    final duration = CapyMotion.resolve(context, CapyMotion.fast);

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.label,
      child: GestureDetector(
        onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
        onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
        onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
        onTap: _enabled
            ? () {
                (widget.soundService ?? SoundHapticService.instance)
                    .playClick();
                widget.onPressed?.call();
              }
            : null,
        child: AnimatedScale(
          scale: _pressed ? 0.97 : 1.0,
          duration: duration,
          curve: CapyMotion.enter,
          child: AnimatedOpacity(
            opacity: _enabled ? 1.0 : 0.55,
            duration: duration,
            child: Container(
              height: widget.height,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(CapyRadii.button),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [top, mid, bot],
                ),
                border: Border.all(
                  color: widget.variant == ClayButtonVariant.primary
                      ? const Color(0x446D8C73)
                      : const Color(0xCCFFFFFF),
                  width: 1.1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: shadow,
                    offset: Offset(0, _pressed ? 3 : 8),
                    blurRadius: _pressed ? 8 : 16,
                    spreadRadius: -2,
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.max,
                children: [
                  if (widget.isLoading)
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(fg),
                      ),
                    )
                  else ...[
                    if (widget.leading != null) ...[
                      widget.leading!,
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: fg,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Recessed Clay Input Field with mandatory visible label above input (WCAG / ui-ux-pro-max).
class ClayInput extends StatelessWidget {
  final String label;
  final TextEditingController? controller;
  final String? hintText;
  final bool obscureText;
  final TextInputType? keyboardType;
  final Widget? labelTrailing;
  final Widget? suffix;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;

  const ClayInput({
    super.key,
    required this.label,
    this.controller,
    this.hintText,
    this.obscureText = false,
    this.keyboardType,
    this.labelTrailing,
    this.suffix,
    this.errorText,
    this.onChanged,
    this.autofillHints,
    this.textInputAction,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: CapyColors.primaryForest,
                ),
              ),
            ),
            ?labelTrailing,
          ],
        ),
        const SizedBox(height: 6),
        Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(CapyRadii.input),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFE6E1D5),
                CapyColors.surfaceRaised,
                Color(0xFFF6F3EB),
              ],
            ),
            border: Border.all(
              color: errorText != null
                  ? CapyColors.alertAccent
                  : CapyColors.borderHairline,
              width: 1.1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  obscureText: obscureText,
                  keyboardType: keyboardType,
                  autofillHints: autofillHints,
                  textInputAction: textInputAction,
                  onChanged: onChanged,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: CapyColors.primaryForest,
                  ),
                  decoration: InputDecoration(
                    hintText: hintText,
                    hintStyle: const TextStyle(
                      fontSize: 14,
                      color: CapyColors.softSage,
                    ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                ),
              ),
              ?suffix,
            ],
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: 4),
          Text(
            errorText!,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: CapyColors.alertText,
            ),
          ),
        ],
      ],
    );
  }
}

/// Tactile selectable Clay Chip (Pantangan, Bahan Isi Kulkas, Filter Cepat).
class ClayChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final SoundHapticService? soundService;

  const ClayChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.soundService,
  });

  @override
  Widget build(BuildContext context) {
    final duration = CapyMotion.resolve(context, CapyMotion.fast);

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        onTap: () {
          (soundService ?? SoundHapticService.instance).playClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: duration,
          curve: CapyMotion.enter,
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? CapyColors.primaryForest : CapyColors.surfaceRaised,
            borderRadius: BorderRadius.circular(CapyRadii.chip),
            border: Border.all(
              color: selected
                  ? const Color(0x446D8C73)
                  : const Color(0xCCFFFFFF),
            ),
            boxShadow: selected
                ? const [
                    BoxShadow(
                      color: Color(0x33314C3B),
                      offset: Offset(0, 4),
                      blurRadius: 8,
                    ),
                  ]
                : const [],
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? CapyColors.bgCanvas : CapyColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

/// Tactile Clay Toggle Switch for Pengaturan (Sound Click, Sound Kapi AI, etc.).
class ClayToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? semanticLabel;
  final SoundHapticService? soundService;

  const ClayToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
    this.soundService,
  });

  @override
  Widget build(BuildContext context) {
    final duration = CapyMotion.resolve(context, CapyMotion.fast);

    return Semantics(
      toggled: value,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          (soundService ?? SoundHapticService.instance).playClick();
          onChanged(!value);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: AnimatedContainer(
            duration: duration,
            curve: CapyMotion.enter,
            width: 48,
            height: 28,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: value ? CapyColors.primaryForest : const Color(0xFFD5CFC2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: AnimatedAlign(
              duration: duration,
              curve: CapyMotion.enter,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 22,
                height: 22,
                decoration: const BoxDecoration(
                  color: CapyColors.surfaceCard,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x33314C3B),
                      offset: Offset(0, 2),
                      blurRadius: 4,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fluid horizontal progress bar with Reduce Motion support.
class ClayProgressBar extends StatelessWidget {
  final double progress;
  final Color fillColor;
  final Color trackColor;
  final double height;

  const ClayProgressBar({
    super.key,
    required this.progress,
    this.fillColor = CapyColors.accentMoss,
    this.trackColor = CapyColors.borderHairline,
    this.height = 10,
  });

  @override
  Widget build(BuildContext context) {
    final clamped = progress.clamp(0.0, 1.0);
    final duration = CapyMotion.resolve(context, CapyMotion.data);

    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: Container(
        height: height,
        width: double.infinity,
        color: trackColor,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: clamped),
          duration: duration,
          curve: CapyMotion.enter,
          builder: (context, value, _) {
            return FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: value,
              child: Container(
                decoration: BoxDecoration(
                  color: fillColor,
                  borderRadius: BorderRadius.circular(height / 2),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Smooth rolling integer counter (Odometer Tween) with `tabular-nums`.
class RollingNumberText extends StatelessWidget {
  final int value;
  final TextStyle style;
  final String suffix;

  const RollingNumberText({
    super.key,
    required this.value,
    required this.style,
    this.suffix = '',
  });

  @override
  Widget build(BuildContext context) {
    final duration = CapyMotion.resolve(context, CapyMotion.data);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value.toDouble()),
      duration: duration,
      curve: CapyMotion.enter,
      builder: (context, animatedValue, _) {
        return Text(
          '${animatedValue.round()}$suffix',
          style: CapyMealTheme.tabular(style),
        );
      },
    );
  }
}
