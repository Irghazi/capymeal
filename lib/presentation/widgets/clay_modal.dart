import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../core/services/sound_haptic_service.dart';
import '../../core/theme/capymeal_tokens.dart';
import 'clay_components.dart';

/// Centered Claymorphism modal with dimmed blurred backdrop
/// (CapyMeal Holst adaptation of SmartFi Mobile's blurred detail modal).
abstract final class ClayModal {
  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    required Widget child,
    bool barrierDismissible = true,
    SoundHapticService? soundService,
  }) {
    final sfx = soundService ?? SoundHapticService.instance;
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: title,
      barrierColor: const Color(0x661A2B20),
      transitionDuration: CapyMotion.resolve(context, CapyMotion.nav),
      pageBuilder: (dialogCtx, _, _) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Material(
                color: Colors.transparent,
                child: ClayCard(
                  padding: const EdgeInsets.all(18),
                  borderRadius: CapyRadii.dock,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: CapyColors.primaryForest,
                              ),
                            ),
                          ),
                          if (barrierDismissible) ...[
                            const SizedBox(width: 8),
                            ClayPressable(
                              soundService: sfx,
                              pressedScale: 0.9,
                              pressedTranslateY: 1.5,
                              onTap: () => Navigator.of(dialogCtx).pop(),
                              builder: (_, pressed) => Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: pressed
                                      ? CapyColors.borderHairline
                                      : CapyColors.surfaceRaised,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: CapyColors.primaryForest,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 14),
                      Flexible(
                        child: SingleChildScrollView(child: child),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim, _, dialog) {
        final reduceMotion = MediaQuery.maybeDisableAnimationsOf(ctx) ?? false;
        final curved = CurvedAnimation(parent: anim, curve: CapyMotion.enter);
        final blurSigma = reduceMotion ? 0.0 : 5.0 * curved.value;
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(
                begin: reduceMotion ? 1.0 : 0.96,
                end: 1.0,
              ).animate(curved),
              child: dialog,
            ),
          ),
        );
      },
    );
  }
}
