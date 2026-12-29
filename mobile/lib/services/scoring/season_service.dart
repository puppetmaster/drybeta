enum Season {
  winter('Hiver'),
  spring('Printemps'),
  summer('Été'),
  autumn('Automne');

  const Season(this.label);

  final String label;
}

/// Corrections de saison. Premier réglage, à confronter au terrain.
class SeasonAdjustment {
  const SeasonAdjustment({
    required this.season,
    this.drynessWeightDelta = 0,
    this.frictionWeightDelta = 0,
    this.comfortWeightDelta = 0,
    this.optimalFrictionTemp = 13,
    this.humiditySpan = 35,
    this.sunPenaltyMultiplier = 1,
    this.minClimbingTemp = 10,
  });

  final Season season;
  final double drynessWeightDelta;
  final double frictionWeightDelta;
  final double comfortWeightDelta;

  /// Température du rocher où l'adhérence est la meilleure (°C).
  final double optimalFrictionTemp;

  /// Tolérance à l'humidité (points de %) : plus petite, l'air humide pèse plus.
  final double humiditySpan;

  /// Pénalité du soleil par temps chaud.
  final double sunPenaltyMultiplier;

  /// Ressenti à partir duquel il ne fait plus froid (°C).
  final double minClimbingTemp;
}

/// Saisons météorologiques de l'hémisphère nord.
class SeasonService {
  const SeasonService();

  static const _adjustments = <Season, SeasonAdjustment>{
    Season.winter: SeasonAdjustment(
      season: Season.winter,
      drynessWeightDelta: -0.05,
      comfortWeightDelta: 0.10,
      optimalFrictionTemp: 8,
      humiditySpan: 30,
      minClimbingTemp: 5,
    ),
    Season.spring: SeasonAdjustment(season: Season.spring),
    Season.summer: SeasonAdjustment(
      season: Season.summer,
      frictionWeightDelta: 0.05,
      optimalFrictionTemp: 15,
      sunPenaltyMultiplier: 1.5,
    ),
    Season.autumn: SeasonAdjustment(season: Season.autumn),
  };

  Season seasonOf(DateTime date) => switch (date.month) {
    12 || 1 || 2 => Season.winter,
    3 || 4 || 5 => Season.spring,
    6 || 7 || 8 => Season.summer,
    _ => Season.autumn,
  };

  SeasonAdjustment adjustmentFor(DateTime date) =>
      _adjustments[seasonOf(date)]!;
}
