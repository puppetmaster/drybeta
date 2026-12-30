import 'dart:math' as math;

import 'package:meteogrimpe_app/services/scoring/fi_calculator.dart';
import 'package:meteogrimpe_app/services/scoring/geometry_score.dart';
import 'package:meteogrimpe_app/services/scoring/scoring_math.dart';
import 'package:meteogrimpe_app/services/weather.dart';

/// Comment une roche garde l'eau.
class RockWater {
  const RockWater({
    required this.surfaceMm,
    required this.dailyRetention,
    required this.seepageMm,
  });

  /// La plus grande lame d'eau retenue à la surface ; le reste ruisselle.
  final double surfaceMm;

  /// Part de l'eau du massif qui y est encore le lendemain.
  final double dailyRetention;

  /// Eau du massif au-delà de laquelle il suinte.
  final double seepageMm;

  static const Map<String, RockWater> _byRock = {
    // le calcaire se vide lentement, par ses fissures
    'limestone': RockWater(surfaceMm: 1, dailyRetention: 0.88, seepageMm: 30),
    'granite': RockWater(surfaceMm: 0.6, dailyRetention: 0.8, seepageMm: 25),
    'gneiss': RockWater(surfaceMm: 0.8, dailyRetention: 0.8, seepageMm: 25),
    'basalt': RockWater(surfaceMm: 0.7, dailyRetention: 0.8, seepageMm: 25),
    // le grès boit l'eau
    'sandstone': RockWater(surfaceMm: 3, dailyRetention: 0.85, seepageMm: 25),
  };

  static RockWater of(String rockType) =>
      _byRock[rockType] ?? _byRock['gneiss']!;
}

/// État de séchage du rocher à une heure donnée.
class DryingState {
  const DryingState({
    required this.waterMm,
    this.saturationMm = 0,
    this.snowMm = 0,
    this.isOozing = false,
    this.isFrozen = false,
    this.dryAt,
    this.hoursToDry,
  });

  /// Rien dans les données : rocher supposé sec.
  static const DryingState dry = DryingState(waterMm: 0, hoursToDry: 0);

  /// Eau restée à la surface.
  final double waterMm;

  /// Eau gardée par le massif après plusieurs jours de pluie.
  final double saturationMm;

  /// Neige posée en haut et sur les vires, en mm d'eau.
  final double snowMm;

  /// Le massif est assez plein pour suinter.
  final bool isOozing;

  /// L'eau de la surface est prise en glace.
  final bool isFrozen;

  /// Heure estimée où le rocher sera sec ; null s'il ne l'est pas avant la fin
  /// des prévisions.
  final DateTime? dryAt;

  /// Heures d'attente avant un rocher sec (0 : déjà sec) ; null si inconnu.
  final double? hoursToDry;

  /// Une heure de tolérance : la prévision n'est pas plus précise.
  bool get isWet => hoursToDry == null || hoursToDry! > 1;

  /// Surface sèche ou presque, mais massif gorgé d'eau.
  bool get isSeeping => isWet && waterMm <= HydricMemory.dryMm && isOozing;
}

/// Mémoire de l'eau : la surface sèche en heures, le massif en jours.
/// Seuils de premier réglage, à confronter à ce qu'on constate en falaise.
abstract final class HydricMemory {
  static const double dryMm = 0.1; // reste à la surface : sec
  static const double snowToTellMm = 3; // neige en haut : on prévient
  static const double _maxInfiltrationMm = 5; // par heure ; le reste ruisselle
  static const double _maxDrying = 1.2; // mm/h : ce que le soleil peut fournir
  static const double _minDrying = 0.01; // mm/h : air saturé, ou glace
  static const double _snowBelow = 0.5; // °C
  static const double _maxSnowMm = 60;
  static const double _meltPerDegree = 0.17; // mm/h par degré : 4 mm/jour

  /// Séchage possible de la surface en une heure (mm), à la façon de Penman :
  /// ce que le soleil évapore, plus ce que l'air sec et le vent emportent.
  static double hourlyDrying(HourlyWeather hour, GeometryScore geometry) =>
      _drying(hour, geometry.wallRadiation(hour));

  static double _drying(HourlyWeather hour, double wallRadiation) {
    if (_isFreezing(hour, wallRadiation)) return _minDrying;
    final deficit =
        saturationPressure(hour.temperature) *
        (1 - hour.humidity.clamp(0, 100) / 100);
    final sun = 0.00062 * wallRadiation;
    final air = 0.109 * (1 + 0.149 * hour.windSpeed) * deficit;
    return (sun + air).clamp(_minDrying, _maxDrying);
  }

  static bool _isFreezing(HourlyWeather hour, double wallRadiation) =>
      hour.temperature + sunHeating(wallRadiation, hour.windSpeed) <= 0;

  /// État du rocher à chaque heure, pluie de l'heure comprise. Son séchage ne
  /// compte que pour l'heure suivante.
  static List<DryingState> timeline(
    List<HourlyWeather> hourly,
    GeometryScore geometry,
  ) {
    final rock = RockWater.of(geometry.site.rockType);
    final hourlyRetention = math.pow(rock.dailyRetention, 1 / 24).toDouble();

    var left = 0.0;
    var massif = 0.0;
    var snow = 0.0;
    final levels =
        <({double surface, double massif, double snow, bool isFrozen})>[];
    for (final hour in hourly) {
      final radiation = geometry.wallRadiation(hour);
      final isSnowing = hour.temperature <= _snowBelow;
      final melt = math.min(
        snow,
        _meltPerDegree * math.max(0, hour.temperature),
      );
      snow = math.min(
        _maxSnowMm,
        snow - melt + (isSnowing ? hour.precipitation : 0),
      );
      final water = melt + (isSnowing ? 0 : hour.precipitation);
      final surface = math.min(
        rock.surfaceMm,
        left + water * geometry.rainCatch,
      );
      massif = massif * hourlyRetention + math.min(_maxInfiltrationMm, water);
      levels.add((
        surface: surface,
        massif: massif,
        snow: snow,
        isFrozen: surface > dryMm && _isFreezing(hour, radiation),
      ));
      left = math.max(0, surface - _drying(hour, radiation));
    }

    DateTime? dryAt;
    final states = List<DryingState>.filled(hourly.length, DryingState.dry);
    for (var i = hourly.length - 1; i >= 0; i--) {
      final level = levels[i];
      final isOozing = level.massif > rock.seepageMm;
      if (level.surface <= dryMm && !isOozing) dryAt = hourly[i].time;
      states[i] = DryingState(
        waterMm: level.surface,
        saturationMm: level.massif,
        snowMm: level.snow,
        isOozing: isOozing,
        isFrozen: level.isFrozen,
        dryAt: dryAt,
        hoursToDry: dryAt == null
            ? null
            : dryAt.difference(hourly[i].time).inMinutes / 60,
      );
    }
    return states;
  }
}
