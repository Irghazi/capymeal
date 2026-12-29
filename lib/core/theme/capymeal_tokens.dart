import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Palet 1 ("Holst") Color Tokens, Spacing, Radii & Motion System for CapyMeal V2.
abstract final class CapyColors {
  // Core Holst Surfaces
  static const Color bgCanvas = Color(0xFFF7F3EA);
  static const Color surfaceCard = Color(0xFFFCFBF7);
  static const Color surfaceRaised = Color(0xFFEFECE3);
  static const Color surfaceSageTint = Color(0xFFE7ECE4);
  static const Color borderHairline = Color(0xFFE2DED2);

  // Brand Forest & Sage
  static const Color primaryForest = Color(0xFF314C3B);
  static const Color primaryForestDeep = Color(0xFF1A2B20);
  static const Color accentMoss = Color(0xFF4C6B55);
  static const Color textMuted = Color(0xFF56725C); // >= 4.5:1 contrast on light surfaces
  static const Color softSage = Color(0xFF6D8C73);
  static const Color trackSage = Color(0xFF92AA97);
  static const Color onDarkMuted = Color(0xFFBDC9B8);

  // Mascot & Semantic Accents (muted to harmonize with Holst)
  static const Color mascotOat = Color(0xFFC49666);
  static const Color mascotCocoa = Color(0xFFA4764B);
  static const Color inkPine = Color(0xFF223629);

  static const Color recoveryBg = Color(0xFFFDF5E8);
  static const Color recoveryAccent = Color(0xFFC88A3B);
  static const Color recoveryText = Color(0xFF8A5A1E);

  static const Color alertBg = Color(0xFFFAEEEC);
  static const Color alertAccent = Color(0xFFB55449);
  static const Color alertText = Color(0xFF8D3E35);
}

abstract final class CapySpacing {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s10 = 10;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;

  static const double pageHorizontal = 16;
  static const double bentoGutter = 10;
  static const double minTouchTarget = 48;
}

abstract final class CapyRadii {
  static const double chip = 13;
  static const double input = 16;
  static const double button = 18;
  static const double tile = 22;
  static const double card = 26;
  static const double dock = 28;
}

abstract final class CapyMotion {
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration nav = Duration(milliseconds: 220);
  static const Duration base = Duration(milliseconds: 260);
  static const Duration reorder = Duration(milliseconds: 280);
  static const Duration data = Duration(milliseconds: 320);
  static const Duration colorMorph = Duration(milliseconds: 350);
  static const Duration pathDraw = Duration(milliseconds: 450);

  static const Curve enter = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve exit = Curves.easeIn;

  /// Respects OS Reduce Motion setting (`MediaQuery.disableAnimations`).
  static Duration resolve(BuildContext context, Duration normal) {
    final disable = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return disable ? Duration.zero : normal;
  }
}

abstract final class CapyMealTheme {
  static TextStyle tabular(TextStyle style) =>
      style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);

  static ThemeData light({bool useGoogleFonts = true}) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: CapyColors.bgCanvas,
      colorScheme: const ColorScheme.light(
        primary: CapyColors.primaryForest,
        onPrimary: CapyColors.bgCanvas,
        secondary: CapyColors.accentMoss,
        onSecondary: CapyColors.bgCanvas,
        surface: CapyColors.surfaceCard,
        onSurface: CapyColors.primaryForest,
        error: CapyColors.alertAccent,
        onError: CapyColors.bgCanvas,
        outline: CapyColors.borderHairline,
      ),
      dividerColor: CapyColors.borderHairline,
    );

    final textTheme = useGoogleFonts
        ? GoogleFonts.figtreeTextTheme(base.textTheme)
        : base.textTheme;

    return base.copyWith(
      textTheme: textTheme.apply(
        bodyColor: CapyColors.primaryForest,
        displayColor: CapyColors.primaryForest,
      ),
    );
  }
}
