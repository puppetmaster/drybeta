import 'dart:math' as math;

import 'package:meteogrimpe_app/services/scoring/scoring_math.dart';
import 'package:meteogrimpe_app/services/weather.dart';

enum WeatherTrend {
  improving('Amélioration'),
  stable('Stable'),
  degrading('Dégradation');

  const WeatherTrend(this.label);

  final String label;
}

/// Stabilité du temps sur les 24 h qui viennent.
class StabilityScore {
  const StabilityScore({
    required this.total,
    required this.trend,
    required this.confidence,
    this.stormAt,
  });

  final double total;
  final WeatherTrend trend;

  /// Confiance dans la tendance (0 à 1).
  final double confidence;

  /// Premier risque d'orage dans les 24 h, prévu ou pressenti.
  final DateTime? stormAt;
}

/// Risque d'orage (0 à 1) à partir duquel on le dit.
const double stormRiskToTell = 0.35;

/// Risque d'orage de l'heure : 1 s'il est prévu ; sinon il monte peu à peu avec
/// l'instabilité de l'air et la probabilité de pluie, sans seuil brutal.
double stormRiskOf(HourlyWeather hour) => hour.isThunderstorm
    ? 1
    : math.min(
        interpolate(hour.cape, const [(400, 0), (1200, 1)]),
        interpolate(hour.precipitationProbability, const [(20, 0), (60, 1)]),
      );

/// Orage prévu ou pressenti.
bool isStormy(HourlyWeather hour) => stormRiskOf(hour) >= stormRiskToTell;

/// Heures sans grimper avant et après un orage possible. S'il est prévu, la note
/// tombe à 0 dès 6 h avant (voir `ScoringService`).
const int _hoursBeforeStorm = 3;
const int _hoursAfterStorm = 6;

/// Note maximale d'une heure entourée d'orages ; null si rien ne la limite.
double? stormCap(List<HourlyWeather> hourly, int index) {
  final time = hourly[index].time;
  var risk = 0.0;
  for (
    var i = math.max(0, index - _hoursAfterStorm);
    i < hourly.length && i <= index + _hoursBeforeStorm;
    i++
  ) {
    final gap = hourly[i].time.difference(time).inHours;
    if (gap < -_hoursAfterStorm || gap > _hoursBeforeStorm) continue;
    risk = math.max(risk, stormRiskOf(hourly[i]));
  }
  final cap = interpolate(risk, const [(0.2, 10), (0.5, 3)]);
  return cap < 10 ? cap : null;
}

double _periodScore(Iterable<HourlyWeather> hours) {
  if (hours.isEmpty) return 10;
  final rain = hours.map((h) => h.precipitationProbability).reduce(math.max);
  final storm = hours.map(stormRiskOf).reduce(math.max);
  return math.min(clampScore(10 - rain / 10), 10 - 8 * storm);
}

double _meanRain(List<HourlyWeather> hours) => hours.isEmpty
    ? 0
    : hours.fold<double>(0, (sum, h) => sum + h.precipitationProbability) /
          hours.length;

/// [next] : heures à venir, la première étant l'heure évaluée.
StabilityScore computeSI(List<HourlyWeather> next) {
  final day = next.take(24).toList();
  final total =
      _periodScore(day.take(6)) * 0.5 +
      _periodScore(day.take(12)) * 0.3 +
      _periodScore(day) * 0.2;

  // Six heures à venir contre les six suivantes.
  final change = day.length < 12
      ? 0.0
      : _meanRain(day.sublist(6, 12)) - _meanRain(day.sublist(0, 6));
  final trend = change >= 15
      ? WeatherTrend.degrading
      : change <= -15
      ? WeatherTrend.improving
      : WeatherTrend.stable;

  DateTime? stormAt;
  for (final hour in day) {
    if (isStormy(hour)) {
      stormAt = hour.time;
      break;
    }
  }

  return StabilityScore(
    total: clampScore(total),
    trend: trend,
    confidence: trend == WeatherTrend.stable
        ? 1 - change.abs() / 30
        : math.min(1, change.abs() / 50),
    stormAt: stormAt,
  );
}
