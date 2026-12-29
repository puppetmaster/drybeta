import 'dart:math' as math;

import 'package:meteogrimpe_app/services/scoring/scoring_math.dart';
import 'package:meteogrimpe_app/services/scoring/season_service.dart';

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

const double _heatingPerRadiationUnit = 0.010;
const double _maxHeating = 10;
const double _optimalHumidity = 45;
const double _temperatureSpan = 15;

/// Température de surface du rocher : air et rayonnement déjà lissés par
/// l'inertie, moins le refroidissement à l'ombre.
double rockSurfaceTemperature({
  required double laggedAirTemperature,
  required double laggedWallRadiation,
  required double humidity,
  required double windSpeed,
  required double precipitation,
}) {
  final heating = math.min(
    _maxHeating,
    laggedWallRadiation * _heatingPerRadiationUnit,
  );
  final shade = 1 - (laggedWallRadiation / 250).clamp(0.0, 1.0);
  final cooling =
      (0.6 +
          (1 - humidity / 100).clamp(0.0, 1.0) +
          (windSpeed / 25).clamp(0.0, 1.0) * 0.8 +
          precipitation * 0.3) *
      shade;
  return laggedAirTemperature + heating - math.min(3, cooling);
}

/// Adhérence : distance au point idéal (température du rocher, humidité).
double computeFI({
  required double rockTemperature,
  required double humidity,
  required bool hasCondensation,
  required bool isRaining,
  required String rockType,
  required SeasonAdjustment season,
}) {
  if (isRaining) return 0.5;
  final temperatureGap =
      (rockTemperature - season.optimalFrictionTemp) / _temperatureSpan;
  final humidityGap = (humidity - _optimalHumidity) / season.humiditySpan;
  final score =
      10 *
      math.exp(-(temperatureGap * temperatureGap + humidityGap * humidityGap)) *
      (rockFrictionFactor[rockType] ?? 1.0);
  return clampScore(hasCondensation ? score * 0.3 : score);
}
