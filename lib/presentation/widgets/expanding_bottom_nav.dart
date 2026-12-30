import 'package:material_ui/material_ui.dart';

import '../../core/services/sound_haptic_service.dart';
import '../../core/theme/capymeal_tokens.dart';
import 'clay_components.dart';

enum CapyNavTab { beranda, pola, scan, resep, kapi, atur }

class _NavItemSpec {
  final CapyNavTab tab;
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const _NavItemSpec({
    required this.tab,
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}

/// Floating Claymorphism Bottom Navigation Bar with smooth Expanding Label Pill.
///
/// Always displays 5 primary slots (`Beranda`, `Pola`, `Scan`, `Resep`, `Kapi`).
/// When `activeTab == CapyNavTab.atur` (on Pengaturan screen), the 5th slot smoothly
/// reflects the active `Atur` expanding pill matching our FigCraft V2 mockup.
class ExpandingBottomNav extends StatelessWidget {
  final CapyNavTab activeTab;
  final ValueChanged<CapyNavTab> onSelect;
  final SoundHapticService? soundService;

  const ExpandingBottomNav({
    super.key,
    required this.activeTab,
    required this.onSelect,
    this.soundService,
  });

  List<_NavItemSpec> _items() {
    final fifthSlot = activeTab == CapyNavTab.atur
        ? const _NavItemSpec(
            tab: CapyNavTab.atur,
            label: 'Atur',
            icon: Icons.settings_outlined,
            activeIcon: Icons.settings_rounded,
          )
        : const _NavItemSpec(
            tab: CapyNavTab.kapi,
            label: 'Kapi',
            icon: Icons.chat_bubble_outline_rounded,
            activeIcon: Icons.chat_bubble_rounded,
          );

    return [
      const _NavItemSpec(
        tab: CapyNavTab.beranda,
        label: 'Beranda',
        icon: Icons.home_outlined,
        activeIcon: Icons.home_rounded,
      ),
      const _NavItemSpec(
        tab: CapyNavTab.pola,
        label: 'Pola',
        icon: Icons.bar_chart_rounded,
        activeIcon: Icons.bar_chart_rounded,
      ),
      const _NavItemSpec(
        tab: CapyNavTab.scan,
        label: 'Scan',
        icon: Icons.camera_alt_outlined,
        activeIcon: Icons.camera_alt_rounded,
      ),
      const _NavItemSpec(
        tab: CapyNavTab.resep,
        label: 'Resep',
        icon: Icons.menu_book_outlined,
        activeIcon: Icons.menu_book_rounded,
      ),
      fifthSlot,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final items = _items();
    final duration = CapyMotion.resolve(context, CapyMotion.nav);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(CapyRadii.dock),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFFFFFFFF),
                CapyColors.surfaceCard,
                Color(0xFFF0EBE0),
              ],
            ),
            border: Border.all(color: const Color(0xCCFFFFFF), width: 1.2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x24314C3B),
                offset: Offset(0, 10),
                blurRadius: 20,
                spreadRadius: -2,
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              const inactiveWidth = 48.0;
              const minGapsTotal = 12.0; // 4 gaps * 3px minimum
              final maxActiveWidth =
                  (constraints.maxWidth - (inactiveWidth * 4) - minGapsTotal)
                      .clamp(inactiveWidth, 122.0);

              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: items.map((item) {
                  final isSelected = item.tab == activeTab;
                  return Semantics(
                    button: true,
                    selected: isSelected,
                    label: item.label,
                    child: ClayPressable(
                      onTap: () => onSelect(item.tab),
                      soundService: soundService,
                      pressedScale: 0.91,
                      pressedTranslateY: 2.0,
                      builder: (context, pressed) => AnimatedContainer(
                        duration: duration,
                        curve: CapyMotion.enter,
                        width: isSelected ? maxActiveWidth : inactiveWidth,
                        height: 48,
                        padding: EdgeInsets.symmetric(
                          horizontal: isSelected ? 12 : 0,
                        ),
                        decoration: BoxDecoration(
                          borderRadius:
                              BorderRadius.circular(isSelected ? 22 : 20),
                          gradient: isSelected
                              ? LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: pressed
                                      ? const [
                                          Color(0xFF203427),
                                          CapyColors.primaryForest,
                                          Color(0xFF3E5E4A),
                                        ]
                                      : const [
                                          Color(0xFF3E5E4A),
                                          CapyColors.primaryForest,
                                          Color(0xFF203427),
                                        ],
                                )
                              : LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: pressed
                                      ? const [
                                          Color(0xFFE5DFD2),
                                          CapyColors.surfaceRaised,
                                          Color(0xFFF6F3EB),
                                        ]
                                      : const [
                                          Color(0xFFF6F3EB),
                                          CapyColors.surfaceRaised,
                                          Color(0xFFE5DFD2),
                                        ],
                                ),
                          boxShadow: isSelected && !pressed
                              ? const [
                                  BoxShadow(
                                    color: Color(0x38314C3B),
                                    offset: Offset(0, 6),
                                    blurRadius: 12,
                                  ),
                                ]
                              : const [],
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isSelected ? item.activeIcon : item.icon,
                              size: 20,
                              color: isSelected
                                  ? CapyColors.bgCanvas
                                  : CapyColors.textMuted,
                            ),
                            if (isSelected)
                              Flexible(
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: Text(
                                    item.label,
                                    maxLines: 1,
                                    softWrap: false,
                                    overflow: TextOverflow.fade,
                                    style: const TextStyle(
                                      color: CapyColors.bgCanvas,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ),
      ),
    );
  }
}
