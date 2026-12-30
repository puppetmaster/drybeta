import 'dart:math' as math;

import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/scoring/scoring_math.dart';
import 'package:meteogrimpe_app/services/solar_calculator.dart';
import 'package:meteogrimpe_app/services/weather.dart';

/// Effets de la forme du site, moyennés sur ses orientations selon la part des
/// voies ([Site.sectors]).
class GeometryScore {
  GeometryScore(this.site, {this.solar = const SolarCalculator()});

  final Site site;
  final SolarCalculator solar;

  /// Le soleil au ras de l'horizon : au-delà, la division par sa hauteur
  /// inventerait de l'énergie.
  static const double _maxBeam = 1000; // W/m²
  static const double _minSunHeight = 0.05;

  // demandés plusieurs fois par heure de prévision
  late final List<MapEntry<double, double>> _sectors = site.sectors.entries
      .toList();
  late final double _tiltSin = math.sin(degToRad(site.wallAngle));
  late final double _tiltCos = math.cos(degToRad(site.wallAngle));
  final Map<DateTime, SolarPosition> _sunAt = <DateTime, SolarPosition>{};

  /// Part de la pluie qui mouille la paroi : un dévers s'abrite lui-même.
  late final double rainCatch = interpolate(site.wallAngle, const [
    (45, 1),
    (70, 0.8),
    (90, 0.5),
    (105, 0.2),
    (120, 0.05),
  ]);

  /// Rayonnement reçu par la paroi pendant l'heure (W/m²) : le soleil direct,
  /// donné sur un sol plat, ramené à l'inclinaison de la paroi, et la part de
  /// ciel qu'elle voit.
  double wallRadiation(HourlyWeather hour) {
    final date = hour.time.add(const Duration(minutes: 30));
    final sky = hour.diffuseRadiation * (1 + _tiltCos) / 2;
    final height = math.sin(degToRad(_sun(date).elevation));
    if (height <= 0) return sky;
    final beam = math.min(
      _maxBeam,
      hour.directRadiation / math.max(_minSunHeight, height),
    );
    return sky + beam * _average((azimuth) => _incidence(date, azimuth));
  }

  /// Part des voies au soleil (0 à 1), sans compter les nuages.
  double sunlitShare(DateTime date) =>
      _average((azimuth) => _incidence(date, azimuth) > 0 ? 1 : 0);

  /// 1 : vent de face ; 0,5 : paroi à l'abri du vent. [direction] : d'où il
  /// vient.
  double windEffect(double? direction) {
    if (direction == null) return 1;
    return _average(
      (azimuth) => 0.75 + 0.25 * math.cos(degToRad(direction - azimuth)),
    );
  }

  /// Cosinus de l'angle entre le soleil et la face [azimuth] ; 0 à l'ombre.
  double _incidence(DateTime date, double azimuth) {
    final sun = _sun(date);
    if (sun.elevation <= 0) return 0;
    final elevation = degToRad(sun.elevation);
    final gap = degToRad(sun.azimuth - azimuth);
    return math.max(
      0,
      math.sin(elevation) * _tiltCos +
          math.cos(elevation) * _tiltSin * math.cos(gap),
    );
  }

  SolarPosition _sun(DateTime date) =>
      _sunAt[date] ??= solar.solarPosition(site.latitude, site.longitude, date);

  double _average(double Function(double azimuth) value) =>
      _sectors.fold(0, (sum, sector) => sum + value(sector.key) * sector.value);
}
