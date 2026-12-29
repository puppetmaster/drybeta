import 'dart:math' as math;

import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/scoring/scoring_math.dart';
import 'package:meteogrimpe_app/services/solar_calculator.dart';

/// Effets de la forme du site, moyennés sur ses orientations selon la part des
/// voies ([Site.sectors]).
class GeometryScore {
  GeometryScore(this.site, {this.solar = const SolarCalculator()});

  final Site site;
  final SolarCalculator solar;

  // demandés plusieurs fois par heure de prévision
  late final List<MapEntry<double, double>> _sectors = site.sectors.entries
      .toList();
  final Map<DateTime, SolarPosition> _sunAt = <DateTime, SolarPosition>{};

  /// Vitesse de séchage : 1,8 au sud, 0,5 au nord ; un dévers sèche plus vite.
  double get dryingEfficiency =>
      _average((azimuth) => 1.15 + 0.65 * math.cos(degToRad(azimuth - 180))) *
      (0.5 + 1.5 / (1 + math.exp(-(site.wallAngle - 90) / 30)));

  /// Part du rayonnement direct reçue par la paroi (0 à 1).
  double sunExposure(DateTime date) {
    final sun = _sun(date);
    if (sun.elevation <= 0) return 0;
    final height = math.sin(degToRad(sun.elevation));
    return _average((azimuth) {
      final gap = angularDifference(sun.azimuth, azimuth);
      return gap >= 90 ? 0 : math.cos(degToRad(gap)) * height;
    });
  }

  /// Part des voies au soleil (0 à 1), sans compter les nuages.
  double sunlitShare(DateTime date) {
    final sun = _sun(date);
    if (sun.elevation <= 0) return 0;
    return _average(
      (azimuth) => angularDifference(sun.azimuth, azimuth) < 90 ? 1 : 0,
    );
  }

  /// 1 : vent de face ; 0,5 : paroi à l'abri du vent. [direction] : d'où il
  /// vient.
  double windEffect(double? direction) {
    if (direction == null) return 1;
    return _average(
      (azimuth) => 0.75 + 0.25 * math.cos(degToRad(direction - azimuth)),
    );
  }

  SolarPosition _sun(DateTime date) =>
      _sunAt[date] ??= solar.solarPosition(site.latitude, site.longitude, date);

  double _average(double Function(double azimuth) value) =>
      _sectors.fold(0, (sum, sector) => sum + value(sector.key) * sector.value);
}
