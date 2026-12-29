import 'package:meteogrimpe_app/services/scoring/scoring_weights.dart';

/// Profil du grimpeur : ce qui compte le plus dans la note.
enum ClimberProfile {
  beginner(
    label: 'Débutant',
    description: 'Le confort compte davantage',
    weights: ScoringWeights(
      dryness: 0.30,
      friction: 0.25,
      comfort: 0.30,
      stability: 0.15,
    ),
    thermalTolerance: -2,
  ),
  intermediate(
    label: 'Intermédiaire',
    description: 'Équilibre entre les quatre critères',
    weights: ScoringWeights.reference,
    thermalTolerance: 0,
  ),
  advanced(
    label: 'Confirmé',
    description: 'Rocher sec et adhérence d’abord',
    weights: ScoringWeights(
      dryness: 0.40,
      friction: 0.35,
      comfort: 0.15,
      stability: 0.10,
    ),
    thermalTolerance: 3,
  ),
  boulderer(
    label: 'Bloc',
    description: 'L’adhérence avant tout',
    weights: ScoringWeights(
      dryness: 0.30,
      friction: 0.50,
      comfort: 0.15,
      stability: 0.05,
    ),
    thermalTolerance: 3,
  ),
  multipitch(
    label: 'Grande voie',
    description: 'La stabilité du temps est critique',
    weights: ScoringWeights(
      dryness: 0.30,
      friction: 0.25,
      comfort: 0.15,
      stability: 0.30,
    ),
    thermalTolerance: 0,
  );

  const ClimberProfile({
    required this.label,
    required this.description,
    required this.weights,
    required this.thermalTolerance,
  });

  final String label;
  final String description;
  final ScoringWeights weights;

  /// Degrés de froid ou de chaud supportés en plus (ou en moins) sans perte de
  /// confort.
  final double thermalTolerance;
}
