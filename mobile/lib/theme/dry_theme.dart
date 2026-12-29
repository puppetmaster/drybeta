import 'package:flutter/material.dart';

/// Couleurs de DryBeta, tirées de son icône : ciel, calcaire, eau, soleil.
class DryColors extends ThemeExtension<DryColors> {
  const DryColors({
    required this.sky,
    required this.ink,
    required this.ground,
    required this.onGround,
    required this.soft,
    required this.rule,
    required this.rockLight,
    required this.rockMid,
    required this.rockDark,
    required this.wet,
    required this.wetDeep,
    required this.disc,
    required this.hill,
    required this.barWet,
    required this.barIdeal,
    required this.lineRock,
    required this.lineWater,
    required this.barSun,
    required this.criteria,
  });

  static const DryColors day = DryColors(
    sky: Color(0xFF8FD0EC),
    ink: Color(0xFF221B15),
    ground: Color(0xFFFFFFFF),
    onGround: Color(0xFF221B15),
    soft: Color(0xFF5B5148),
    rule: Color(0xFFDCE3E6),
    rockLight: Color(0xFFF7EFE1),
    rockMid: Color(0xFFE3CBA5),
    rockDark: Color(0xFFC1935F),
    wet: Color(0xFF1F5C9E),
    wetDeep: Color(0xFF174A82),
    disc: Color(0xFFFFDA4A),
    hill: Color(0xFF6DB4D4),
    barWet: Color(0xFF1F5C9E),
    barIdeal: Color(0xFFFFC91F),
    lineRock: Color(0xFFC07A2C),
    lineWater: Color(0xFF2F7FC4),
    barSun: Color(0xFFE0A800),
    criteria: [
      Color(0xFF1F6FC0),
      Color(0xFFC07A2C),
      Color(0xFF1E8F7A),
      Color(0xFF8A4FA8),
    ],
  );

  static const DryColors night = DryColors(
    sky: Color(0xFF221B15),
    ink: Color(0xFFF7EFE1),
    ground: Color(0xFF33291F),
    onGround: Color(0xFFF7EFE1),
    soft: Color(0xFFCDBFAC),
    rule: Color(0xFF55473A),
    rockLight: Color(0xFFEBDCC2),
    rockMid: Color(0xFFCDAF84),
    rockDark: Color(0xFFA2774A),
    wet: Color(0xFF3E7FC4),
    wetDeep: Color(0xFF2F68A6),
    disc: Color(0xFFE8C34A),
    hill: Color(0xFF3A2F26),
    barWet: Color(0xFF5A9BE0),
    barIdeal: Color(0xFFE8C34A),
    lineRock: Color(0xFFC98A45),
    lineWater: Color(0xFF4F93DB),
    barSun: Color(0xFFE8C34A),
    criteria: [
      Color(0xFF4F93DB),
      Color(0xFFC98A45),
      Color(0xFF2FA08A),
      Color(0xFFB07ACB),
    ],
  );

  /// Fond et texte du haut d'écran.
  final Color sky;
  final Color ink;

  /// Fond et textes du bas d'écran.
  final Color ground;
  final Color onGround;
  final Color soft;
  final Color rule;

  final Color rockLight;
  final Color rockMid;
  final Color rockDark;
  final Color wet;
  final Color wetDeep;
  final Color disc;
  final Color hill;

  final Color barWet;
  final Color barIdeal;

  final Color lineRock;
  final Color lineWater;
  final Color barSun;

  /// Sécheresse, adhérence, confort, stabilité : quatre teintes distinctes,
  /// daltoniens compris.
  final List<Color> criteria;

  @override
  DryColors copyWith() => this;

  @override
  DryColors lerp(DryColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

extension DryColorsContext on BuildContext {
  DryColors get dry => Theme.of(this).extension<DryColors>()!;
}

/// Vrai si le téléphone agrandit assez le texte pour qu'une ligne à plusieurs
/// colonnes doive s'empiler.
bool isLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > 1.25;

/// Texte en Archivo. La police est variable : graisse ([weight], 100 à 900) et
/// largeur ([width], 62 à 125) passent par ses axes, pas par `fontWeight`, qui
/// épaissirait le trait une seconde fois.
TextStyle archivo(
  double size, {
  double weight = 500,
  double width = 100,
  double? height,
  double? spacing,
  Color? color,
}) => TextStyle(
  fontFamily: 'Archivo',
  fontSize: size,
  fontWeight: FontWeight.w400,
  fontVariations: [FontVariation('wght', weight), FontVariation('wdth', width)],
  fontFeatures: const [FontFeature.tabularFigures()],
  height: height,
  letterSpacing: spacing,
  color: color,
);

ThemeData dryTheme(Brightness brightness) {
  final isDark = brightness == Brightness.dark;
  final c = isDark ? DryColors.night : DryColors.day;
  final accent = isDark ? c.disc : c.onGround;
  final onAccent = isDark ? c.sky : c.ground;
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(6));

  return ThemeData(
    brightness: brightness,
    scaffoldBackgroundColor: c.ground,
    fontFamily: 'Archivo',
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: onAccent,
      secondary: accent,
      onSecondary: onAccent,
      error: c.barWet,
      onError: c.ground,
      surface: c.ground,
      onSurface: c.onGround,
      onSurfaceVariant: c.soft,
      outline: c.rule,
    ),
    dividerColor: c.rule,
    textTheme: TextTheme(
      bodyLarge: archivo(16, color: c.onGround),
      bodyMedium: archivo(15, color: c.onGround),
      bodySmall: archivo(14, color: c.soft),
      titleMedium: archivo(18, weight: 800, color: c.onGround),
      titleLarge: archivo(20, weight: 800, color: c.onGround),
      labelLarge: archivo(16, weight: 700, color: c.onGround),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: shape,
        textStyle: archivo(16, weight: 700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: c.onGround,
        side: BorderSide(color: c.onGround, width: 2),
        shape: shape,
        textStyle: archivo(16, weight: 700),
      ),
    ),
    extensions: [c],
  );
}
