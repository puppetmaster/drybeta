import 'dart:math' as math;

import 'package:meteogrimpe_app/services/scoring/scoring_math.dart';
import 'package:meteogrimpe_app/services/weather.dart';

const Map<String, double> rockWaterRetention = <String, double>{
  'limestone': 1.3,
  'granite': 0.7,
  'sandstone': 1.5,
  'gneiss': 1.0,
  'basalt': 0.8,
};

/// État de séchage du rocher à une heure donnée.
class DryingState {
  const DryingState({
    required this.waterMm,
    this.saturationMm = 0,
    this.dryAt,
    this.hoursToDry,
  });

  /// Rien dans les données : rocher supposé sec.
  static const DryingState dry = DryingState(waterMm: 0, hoursToDry: 0);

  /// Eau restée à la surface.
  final double waterMm;

  /// Eau gardée par le massif après plusieurs jours de pluie.
  final double saturationMm;

  /// Heure estimée où le rocher sera sec ; null s'il ne l'est pas avant la fin
  /// des prévisions.
  final DateTime? dryAt;

  /// Heures d'attente avant un rocher sec (0 : déjà sec) ; null si inconnu.
  final double? hoursToDry;

  /// Une heure de tolérance : la prévision n'est pas plus précise.
  bool get isWet => hoursToDry == null || hoursToDry! > 1;

  /// Surface sèche ou presque, mais massif gorgé d'eau.
  bool get isSeeping =>
      isWet &&
      waterMm <= HydricMemory.dryMm &&
      saturationMm > HydricMemory.seepageMm;
}

/// Mémoire de l'eau : la surface sèche en heures, le massif en jours.
/// Seuils de premier réglage, à confronter à ce qu'on constate en falaise.
abstract final class HydricMemory {
  static const double dryMm = 0.1; // reste à la surface : sec
  static const double seepageMm = 20; // massif : au-delà, suintements
  static const double maxSurfaceMm = 20; // surface : au-delà, l'eau ruisselle
  static const double _maxInfiltrationMm = 5; // par heure ; le reste ruisselle
  static const double dailyRetention = 0.8; // le massif perd 20 % par jour
  static const double _shadeDryingShare = 0.4; // séchage sans soleil
  static const double _fullSunRadiation = 200; // W/m² : séchage entier

  /// Évaporation horaire (mm), avant roche, inclinaison et orientation.
  static double hourlyEvaporation(HourlyWeather hour) {
    final gap = hour.temperature - dewPoint(hour.temperature, hour.humidity);
    final sun = (hour.directRadiation / _fullSunRadiation).clamp(0.0, 1.0);
    return math.max(0.05, 0.15 * gap * (1 + hour.windSpeed / 10)) *
        (_shadeDryingShare + (1 - _shadeDryingShare) * sun);
  }

  /// Séchage possible du site en une heure (mm).
  static double hourlyDrying(
    HourlyWeather hour, {
    required String rockType,
    required double dryingEfficiency,
  }) =>
      hourlyEvaporation(hour) *
      dryingEfficiency /
      (rockWaterRetention[rockType] ?? 1.0);

  /// État du rocher à chaque heure, pluie de l'heure comprise. Son séchage ne
  /// compte que pour l'heure suivante.
  static List<DryingState> timeline(
    List<HourlyWeather> hourly, {
    required String rockType,
    required double dryingEfficiency,
  }) {
    final hourlyRetention = math.pow(dailyRetention, 1 / 24).toDouble();

    var left = 0.0;
    var saturation = 0.0;
    final levels = <(double, double)>[];
    for (final hour in hourly) {
      final water = math.min(maxSurfaceMm, left + hour.precipitation);
      saturation =
          saturation * hourlyRetention +
          math.min(_maxInfiltrationMm, hour.precipitation);
      levels.add((water, saturation));
      left = math.max(
        0,
        water -
            hourlyDrying(
              hour,
              rockType: rockType,
              dryingEfficiency: dryingEfficiency,
            ),
      );
    }

    DateTime? dryAt;
    final states = List<DryingState>.filled(hourly.length, DryingState.dry);
    for (var i = hourly.length - 1; i >= 0; i--) {
      final (surface, massif) = levels[i];
      if (surface <= dryMm && massif <= seepageMm) {
        dryAt = hourly[i].time;
      }
      states[i] = DryingState(
        waterMm: surface,
        saturationMm: massif,
        dryAt: dryAt,
        hoursToDry: dryAt == null
            ? null
            : dryAt.difference(hourly[i].time).inMinutes / 60,
      );
    }
    return states;
  }
}
