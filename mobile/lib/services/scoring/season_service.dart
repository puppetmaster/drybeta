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
    this.sunPenaltyMultiplier = 1,
    this.minClimbingTemp = 10,
  });

  final Season season;
  final double drynessWeightDelta;
  final double frictionWeightDelta;
  final double comfortWeightDelta;

  /// Pénalité du soleil par temps chaud.
  final double sunPenaltyMultiplier;

  /// Ressenti à partir duquel il ne fait plus froid (°C).
  final double minClimbingTemp;

  /// Mélange avec [next] : [t] vaut 0 pour cette saison, 1 pour la suivante.
  SeasonAdjustment _towards(SeasonAdjustment next, double t, Season season) {
    double mix(double a, double b) => a + (b - a) * t;
    return SeasonAdjustment(
      season: season,
      drynessWeightDelta: mix(drynessWeightDelta, next.drynessWeightDelta),
      frictionWeightDelta: mix(frictionWeightDelta, next.frictionWeightDelta),
      comfortWeightDelta: mix(comfortWeightDelta, next.comfortWeightDelta),
      sunPenaltyMultiplier: mix(
        sunPenaltyMultiplier,
        next.sunPenaltyMultiplier,
      ),
      minClimbingTemp: mix(minClimbingTemp, next.minClimbingTemp),
    );
  }
}

/// Saisons météorologiques de l'hémisphère nord.
class SeasonService {
  const SeasonService();

  static const _adjustments = <Season, SeasonAdjustment>{
    Season.winter: SeasonAdjustment(
      season: Season.winter,
      drynessWeightDelta: -0.05,
      comfortWeightDelta: 0.10,
      minClimbingTemp: 5,
    ),
    Season.spring: SeasonAdjustment(season: Season.spring),
    Season.summer: SeasonAdjustment(
      season: Season.summer,
      frictionWeightDelta: 0.05,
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

  /// Demi-durée du passage d'une saison à l'autre (jours).
  static const int _halfTransition = 15;

  /// Les corrections glissent sur un mois : la note ne saute pas le 1er juin.
  SeasonAdjustment adjustmentFor(DateTime date) {
    final season = seasonOf(date);
    final here = _adjustments[season]!;
    final day = DateTime.utc(date.year, date.month, date.day);
    // le début de saison le plus proche : ce mois-ci ou le suivant
    for (final month in [date.month, date.month + 1]) {
      final start = DateTime.utc(date.year, month);
      if (start.month % 3 != 0) continue;
      final days = day.difference(start).inDays;
      if (days.abs() >= _halfTransition) continue;
      final before = seasonOf(DateTime.utc(date.year, month - 1));
      return _adjustments[before]!._towards(
        _adjustments[seasonOf(start)]!,
        (days + _halfTransition) / (2 * _halfTransition),
        season,
      );
    }
    return here;
  }
}
