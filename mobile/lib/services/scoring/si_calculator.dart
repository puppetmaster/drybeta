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

// Air très instable et pluie probable : orage possible avant que le code météo
// ne l'annonce.
const double _stormCape = 800; // J/kg
const double _stormRainProbability = 40; // %

/// Orage prévu ou pressenti.
bool isStormy(HourlyWeather hour) =>
    hour.isThunderstorm ||
    (hour.cape >= _stormCape &&
        hour.precipitationProbability >= _stormRainProbability);

double _periodScore(Iterable<HourlyWeather> hours) {
  if (hours.isEmpty) return 10;
  final rain = hours.map((h) => h.precipitationProbability).reduce(math.max);
  final score = clampScore(10 - rain / 10);
  return hours.any(isStormy) ? math.min(score, 2) : score;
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
