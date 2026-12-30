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
    required this.thunderstormAlert,
    required this.limitingFactor,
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
    required this.calculation,
  });

  final double ccs;
  final double rdi;
  final double fi;
  final double ci;
  final double si;
  final bool thunderstormAlert;
  final String limitingFactor;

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
  final ScoreCalculation calculation;
}

/// Les étapes entre les quatre critères et la note, dans l'ordre.
class ScoreCalculation {
  const ScoreCalculation({
    required this.average,
    required this.ceiling,
    required this.ceilingCriterion,
    required this.rainPenalty,
    required this.wetCap,
    required this.stormCap,
    required this.dayFactor,
  });

  /// Moyenne des critères selon les poids du profil et de la saison.
  final double average;

  /// Note maximale permise par le critère [ceilingCriterion] (RDI, FI, CI, SI).
  final double ceiling;
  final String ceilingCriterion;

  /// Points retirés quand il pleut.
  final double rainPenalty;

  /// Plafond d'un rocher mouillé ; null s'il est sec.
  final double? wetCap;

  /// Plafond autour d'un orage possible ; null si rien ne menace.
  final double? stormCap;

  /// 1 de jour, 0,5 à 6 h et 21 h, 0 la nuit.
  final double dayFactor;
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
