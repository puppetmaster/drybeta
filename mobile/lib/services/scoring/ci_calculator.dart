import 'dart:math' as math;

import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:meteogrimpe_app/services/scoring/scoring_math.dart';
import 'package:meteogrimpe_app/services/scoring/season_service.dart';

const Map<String, double> _exposureFactors = <String, double>{
  'sheltered': 0.4,
  'moderate': 1.0,
  'exposed': 1.5,
};

/// Confort et ses trois parts.
class ComfortScore {
  const ComfortScore({
    required this.thermal,
    required this.wind,
    required this.sun,
  });

  final double thermal;
  final double wind;
  final double sun;

  double get total => clampScore(thermal * 0.45 + wind * 0.30 + sun * 0.25);
}

/// Ressenti au vent (NOAA 2001), si le service météo ne donne pas le sien.
double windChill(double temp, double windKmh) {
  if (temp >= 10 || windKmh <= 4.8) return temp;
  final factor = math.pow(windKmh, 0.16).toDouble();
  return 13.12 + 0.6215 * temp - 11.37 * factor + 0.3965 * temp * factor;
}

double thermalScore(
  double feltTemp,
  ClimberProfile profile,
  SeasonAdjustment season,
) {
  final tolerance = profile.thermalTolerance;
  final cold = feltTemp + (10 - season.minClimbingTemp) + tolerance;
  if (cold < 10) {
    return interpolate(cold, const [(-15, 0), (-10, 1), (0, 5), (10, 10)]);
  }
  return interpolate(feltTemp - tolerance, const [
    (22, 10),
    (30, 6),
    (38, 2),
    (40, 1),
  ]);
}

/// [windEffect] : voir `GeometryScore.windEffect`.
double windScore(double windKmh, String exposure, double windEffect) {
  return interpolate(
    windKmh * (_exposureFactors[exposure] ?? 1.0) * windEffect,
    const [(10, 10), (25, 8), (40, 5), (60, 2), (80, 0)],
  );
}

/// Soleil bienvenu au froid, gênant au chaud ; un fort indice UV pénalise.
double sunScore({
  required double sunHours,
  required double tempAir,
  required double uvIndex,
  required double sunlitShare,
  required SeasonAdjustment season,
}) {
  final cold = clampScore(sunHours / 6 * 10);
  final hot = clampScore(10 - sunHours * 1.5 * season.sunPenaltyMultiplier);
  final heat = ((tempAir - 15) / 10).clamp(0.0, 1.0);
  final uvPenalty = math.max(0, uvIndex - 5) * sunlitShare;
  return clampScore(cold * (1 - heat) + hot * heat - uvPenalty);
}
