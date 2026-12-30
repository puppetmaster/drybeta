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
    this.isTopo = false,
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

  /// Un topo imprimé vers 1955 : deux encres, noire et rouge, sur papier jauni.
  static const DryColors topo = DryColors(
    sky: Color(0xFFF0E6CE),
    ink: Color(0xFF201C18),
    ground: Color(0xFFF0E6CE),
    onGround: Color(0xFF201C18),
    soft: Color(0xFF5E5344),
    rule: Color(0xFFB9AB8C),
    rockLight: Color(0xFFF0E6CE),
    rockMid: Color(0xFFF0E6CE),
    rockDark: Color(0xFFF0E6CE),
    wet: Color(0xFF201C18),
    wetDeep: Color(0xFF201C18),
    disc: Color(0xFFB52D1A),
    hill: Color(0xFFB9AB8C),
    barWet: Color(0xFF201C18),
    barIdeal: Color(0xFFB52D1A),
    lineRock: Color(0xFFB52D1A),
    lineWater: Color(0xFF2C5876),
    barSun: Color(0xFFB07A1E),
    criteria: [
      Color(0xFF2C5876),
      Color(0xFFB52D1A),
      Color(0xFF5F6B2D),
      Color(0xFF201C18),
    ],
    isTopo: true,
  );

  /// Style d'imprimé : police, angles droits, hachures et dessin à la plume.
  final bool isTopo;

  /// Couleur de la note en grand.
  Color get figure => isTopo ? barIdeal : ink;

  BorderRadius get corner =>
      isTopo ? BorderRadius.zero : const BorderRadius.all(Radius.circular(6));

  /// Texte dans la police du thème. Les deux polices sont variables : la
  /// graisse ([weight], 100 à 900) et la largeur ([width], 62 à 125, Archivo
  /// seulement) passent par leurs axes, pas par `fontWeight`, qui épaissirait
  /// le trait une seconde fois.
  TextStyle textStyle(
    double size, {
    double weight = 500,
    double width = 100,
    double? height,
    double? spacing,
    Color? color,
  }) => TextStyle(
    fontFamily: isTopo ? 'Besley' : 'Archivo',
    // Besley est plus large et n'a pas de version étroite
    fontSize: isTopo ? size * (width < 85 ? 0.84 : 0.94) : size,
    fontWeight: FontWeight.w400,
    fontVariations: [
      FontVariation('wght', isTopo ? weight.clamp(400, 900) : weight),
      if (!isTopo) FontVariation('wdth', width),
    ],
    // le zéro à chasse fixe de Besley reste maigre à toutes les graisses
    fontFeatures: isTopo ? null : const [FontFeature.tabularFigures()],
    height: height,
    letterSpacing: spacing,
    color: color,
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

  /// Voir [DryColors.textStyle].
  TextStyle type(
    double size, {
    double weight = 500,
    double width = 100,
    double? height,
    double? spacing,
    Color? color,
  }) => dry.textStyle(
    size,
    weight: weight,
    width: width,
    height: height,
    spacing: spacing,
    color: color,
  );
}

/// Vrai si le téléphone agrandit assez le texte pour qu'une ligne à plusieurs
/// colonnes doive s'empiler.
bool isLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > 1.25;

ThemeData dryTheme(DryColors c) {
  final isDark = c == DryColors.night;
  final brightness = isDark ? Brightness.dark : Brightness.light;
  final accent = isDark ? c.disc : c.onGround;
  final onAccent = isDark ? c.sky : c.ground;
  final shape = RoundedRectangleBorder(borderRadius: c.corner);

  return ThemeData(
    brightness: brightness,
    scaffoldBackgroundColor: c.ground,
    fontFamily: c.isTopo ? 'Besley' : 'Archivo',
    colorScheme: ColorScheme(
      brightness: brightness,
      primary: accent,
      onPrimary: onAccent,
      secondary: accent,
      onSecondary: onAccent,
      error: c.isTopo ? c.barIdeal : c.barWet,
      onError: c.ground,
      surface: c.ground,
      onSurface: c.onGround,
      onSurfaceVariant: c.soft,
      outline: c.rule,
    ),
    dividerColor: c.rule,
    textTheme: TextTheme(
      bodyLarge: c.textStyle(16, color: c.onGround),
      bodyMedium: c.textStyle(15, color: c.onGround),
      bodySmall: c.textStyle(14, color: c.soft),
      titleMedium: c.textStyle(18, weight: 800, color: c.onGround),
      titleLarge: c.textStyle(20, weight: 800, color: c.onGround),
      labelLarge: c.textStyle(16, weight: 700, color: c.onGround),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: shape,
        textStyle: c.textStyle(16, weight: 700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: c.onGround,
        side: BorderSide(color: c.onGround, width: 2),
        shape: shape,
        textStyle: c.textStyle(16, weight: 700),
      ),
    ),
    bottomSheetTheme: c.isTopo
        ? const BottomSheetThemeData(shape: RoundedRectangleBorder())
        : null,
    extensions: [c],
  );
}
