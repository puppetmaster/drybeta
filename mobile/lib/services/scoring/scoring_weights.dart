import 'dart:math' as math;

import 'package:meteogrimpe_app/services/scoring/season_service.dart';

/// Poids des quatre critères dans la note.
class ScoringWeights {
  const ScoringWeights({
    required this.dryness,
    required this.friction,
    required this.comfort,
    required this.stability,
  });

  static const ScoringWeights reference = ScoringWeights(
    dryness: 0.35,
    friction: 0.30,
    comfort: 0.20,
    stability: 0.15,
  );

  /// Écart permis au-dessus du critère le plus mauvais.
  static const double _worstCriterionMargin = 2;

  final double dryness;
  final double friction;
  final double comfort;
  final double stability;

  /// Poids corrigés pour la saison, ramenés à un total de 1.
  ScoringWeights forSeason(SeasonAdjustment season) {
    final d = dryness + season.drynessWeightDelta;
    final f = friction + season.frictionWeightDelta;
    final c = comfort + season.comfortWeightDelta;
    final total = d + f + c + stability;
    return ScoringWeights(
      dryness: d / total,
      friction: f / total,
      comfort: c / total,
      stability: stability / total,
    );
  }

  double average({
    required double rdi,
    required double fi,
    required double ci,
    required double si,
  }) => rdi * dryness + fi * friction + ci * comfort + si * stability;

  /// Note maximale permise : une moyenne rattraperait un critère rédhibitoire.
  /// Le critère qui compte peu pour ce profil plafonne moins.
  double ceiling({
    required double rdi,
    required double fi,
    required double ci,
    required double si,
  }) {
    double cap(double score, double weight, double referenceWeight) =>
        score + _worstCriterionMargin * referenceWeight / weight;
    return <double>[
      cap(rdi, dryness, reference.dryness),
      cap(fi, friction, reference.friction),
      cap(ci, comfort, reference.comfort),
      cap(si, stability, reference.stability),
    ].reduce(math.min);
  }
}
