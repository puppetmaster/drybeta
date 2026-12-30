import 'dart:math' as math;

import 'package:meteogrimpe_app/services/scoring/scoring_math.dart';

/// Adhérence propre à la roche, à température et humidité égales.
const Map<String, double> rockFrictionFactor = <String, double>{
  'granite': 1.05,
  'gneiss': 1.0,
  'basalt': 0.95,
  'limestone': 0.95,
  'sandstone': 0.90,
};

/// Demi-vie de la chaleur du rocher (heures) : un granit dense la garde plus
/// longtemps qu'un grès.
const Map<String, double> rockThermalHalfLife = <String, double>{
  'granite': 2.5,
  'basalt': 2.5,
  'gneiss': 2.2,
  'limestone': 2.0,
  'sandstone': 1.5,
};

/// Températures du rocher entre lesquelles l'adhérence est la meilleure (°C).
const double coldRock = 2;
const double warmRock = 12;

/// Échauffement de la surface au soleil (°C) : il gagne ce que la roche absorbe
/// et perd ce que l'air et le vent emportent. La moitié passe dans la masse.
double sunHeating(double wallRadiation, double windSpeed) =>
    math.min(15, 0.5 * 0.6 * wallRadiation / (11.2 + 1.06 * windSpeed));

/// Température de surface du rocher : air et rayonnement déjà lissés par
/// l'inertie, moins le refroidissement à l'ombre.
double rockSurfaceTemperature({
  required double laggedAirTemperature,
  required double laggedWallRadiation,
  required double humidity,
  required double windSpeed,
  required double precipitation,
}) {
  final heating = sunHeating(laggedWallRadiation, windSpeed);
  final shade = 1 - (laggedWallRadiation / 250).clamp(0.0, 1.0);
  final cooling =
      (0.6 +
          (1 - humidity / 100).clamp(0.0, 1.0) +
          (windSpeed / 25).clamp(0.0, 1.0) * 0.8 +
          precipitation * 0.3) *
      shade;
  return laggedAirTemperature + heating - math.min(3, cooling);
}

/// Adhérence : la température du rocher, puis l'humidité. La saison n'y change
/// rien : seul compte l'état du rocher et de l'air.
double computeFI({
  required double rockTemperature,
  required double airTemperature,
  required double humidity,
  required bool hasCondensation,
  required bool isRaining,
  required String rockType,
}) {
  if (isRaining) return 0.5;
  // trop froid, les doigts ne sentent plus ; trop chaud, ils transpirent
  final temperature = interpolate(rockTemperature, const [
    (-10, 4),
    (-3, 7.5),
    (coldRock, 10),
    (warmRock, 10),
    (18, 8.8),
    (24, 6.2),
    (30, 3.5),
    (36, 1.5),
    (45, 0),
  ]);
  // au contact d'un rocher tiède l'air s'assèche, d'un rocher froid il s'humecte
  final atRock =
      humidity *
      saturationPressure(airTemperature) /
      saturationPressure(rockTemperature);
  final loss = interpolate((humidity + atRock) / 2, const [
    (45, 0),
    (60, 0.12),
    (75, 0.45),
    (85, 0.7),
    (100, 0.95),
  ]);
  // l'air froid contient peu d'eau, même proche de la saturation
  final weight = interpolate(rockTemperature, const [(0, 0.5), (8, 1)]);
  final score =
      temperature * (1 - loss * weight) * (rockFrictionFactor[rockType] ?? 1.0);
  return clampScore(hasCondensation ? score * 0.3 : score);
}
