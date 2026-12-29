import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:meteogrimpe_app/services/scoring/ci_calculator.dart';
import 'package:meteogrimpe_app/services/scoring/hydric_memory.dart';
import 'package:meteogrimpe_app/services/scoring/scoring_weights.dart';
import 'package:meteogrimpe_app/services/scoring/season_service.dart';
import 'package:meteogrimpe_app/services/scoring/si_calculator.dart';

/// Note d'une heure, et ce qui l'explique.
class CCSResult {
  const CCSResult({
    required this.ccs,
    required this.rdi,
    required this.fi,
    required this.ci,
    required this.si,
    required this.rating,
    required this.thunderstormAlert,
    required this.limitingFactor,
    required this.summaryMessage,
    required this.advice,
    required this.evaluatedAt,
    required this.profile,
    required this.season,
    required this.weights,
    required this.drying,
    required this.rockTemperature,
    required this.dewPoint,
    required this.hasCondensation,
    required this.feltTemperature,
    required this.sunHours,
    required this.comfort,
    required this.stability,
  });

  final double ccs;
  final double rdi;
  final double fi;
  final double ci;
  final double si;
  final String rating;
  final bool thunderstormAlert;
  final String limitingFactor;
  final String summaryMessage;

  /// Conseil selon le profil et ce qui limite la note.
  final String advice;
  final DateTime evaluatedAt;

  final ClimberProfile profile;
  final Season season;

  /// Poids du profil, corrigés pour la saison.
  final ScoringWeights weights;

  final DryingState drying;
  final double rockTemperature;
  final double dewPoint;
  final bool hasCondensation;
  final double feltTemperature;

  /// Heures de soleil sur la paroi dans la journée, nuages déduits.
  final double sunHours;
  final ComfortScore comfort;
  final StabilityScore stability;
}

class DailyForecastResult {
  const DailyForecastResult({
    required this.date,
    required this.ccs,
    required this.rating,
    required this.precipProbMax,
    required this.tempMax,
    required this.tempMin,
    required this.windSpeed,
    required this.uvIndex,
    required this.thunderstormRisk,
    required this.isLowConfidence,
  });

  final DateTime date;
  final double ccs;
  final String rating;
  final double precipProbMax;
  final double tempMax;
  final double tempMin;

  /// Vent en km/h sur le meilleur créneau de la journée.
  final double windSpeed;

  /// Indice UV sur le meilleur créneau de la journée.
  final double uvIndex;
  final bool thunderstormRisk;

  /// Vrai pour J+8 et au-delà : fiabilité réduite du modèle météo.
  final bool isLowConfidence;
}

/// Créneau d'un seul tenant où la note reste proche de la meilleure.
class ClimbingWindow {
  const ClimbingWindow({
    required this.start,
    required this.end,
    required this.ccs,
  });

  final DateTime start;
  final DateTime end;
  final double ccs;
}
