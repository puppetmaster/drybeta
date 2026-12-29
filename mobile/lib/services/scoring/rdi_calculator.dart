import 'dart:math' as math;

import 'package:meteogrimpe_app/services/scoring/hydric_memory.dart';
import 'package:meteogrimpe_app/services/scoring/scoring_math.dart';

/// Sécheresse du rocher : note selon les heures d'attente avant qu'il soit sec.
double computeRDI(DryingState drying, {required bool isRaining}) {
  final hours = drying.hoursToDry;
  if (isRaining || hours == null) return 0;
  if (hours <= 2) return 10 - hours * 1.5;
  if (hours <= 12) return clampScore(7 * math.exp(-(hours - 2) / 10));
  return clampScore(2.5 * math.exp(-(hours - 12) / 20));
}
