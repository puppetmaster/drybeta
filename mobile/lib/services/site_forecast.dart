import 'dart:math' as math;

import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/scoring.dart';
import 'package:meteogrimpe_app/services/scoring/si_calculator.dart';
import 'package:meteogrimpe_app/services/solar_calculator.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:meteogrimpe_app/utils/format.dart';

/// Première et dernière heure que l'appli propose pour grimper.
const int firstClimbingHour = 6;
const int lastClimbingHour = 21;

/// Une note à partir de laquelle on conseille d'y aller.
const double goodScore = 6;

/// Risque de pluie (%) à partir duquel la phrase du jour prévient.
const double rainRiskToTell = 40;

/// Une heure de prévision et sa note.
class HourForecast {
  const HourForecast(this.weather, this.score);

  final HourlyWeather weather;
  final CCSResult score;

  DateTime get time => weather.time;

  int get hour => weather.time.hour;

  bool get isRaining => weather.precipitation > 0.1;

  bool get isWet => score.drying.isWet;
}

/// Une journée sur un site : ses heures et le meilleur moment.
class DayForecast {
  /// Au-delà, la prévision change souvent : l'appli le dit.
  static const int reliableDays = 3;

  /// Un jour d'orage prévu, un créneau plus court ne vaut pas le risque.
  static const Duration _minStormWindow = Duration(hours: 2);

  DayForecast._(
    this.date,
    this.hours,
    this.upcoming,
    this._remaining,
    this.window, {
    required this.isClosed,
  });

  final DateTime date;

  /// Toutes les heures du jour, dans l'ordre.
  final List<HourForecast> hours;

  /// Heures de grimpe au jour qui restent : toutes, sauf aujourd'hui.
  final List<HourForecast> upcoming;

  /// Comme [upcoming], nuit comprise : un orage y compte encore.
  final List<HourForecast> _remaining;

  /// Meilleur créneau parmi [upcoming] ; null si aucune heure n'atteint 4 ou
  /// si l'accès est interdit. Un orage plafonne les heures qui l'entourent.
  final ClimbingWindow? window;

  /// Accès interdit ce jour-là : on ne conseille aucun créneau.
  final bool isClosed;

  bool get isGood => (window?.ccs ?? 0) >= goodScore;

  /// Un orage prévu ou pressenti ne laisse aucun créneau utile.
  bool get _isLostToStorm => !isClosed && window == null && stormRisk != null;

  /// Note du jour : la meilleure de ses heures, ou 0 si l'orage la condamne.
  double get best => _isLostToStorm
      ? 0
      : upcoming.fold(0, (best, h) => math.max(best, h.score.ccs));

  /// Premier orage prévu à venir.
  HourForecast? get storm =>
      _remaining.where((h) => h.weather.isThunderstorm).firstOrNull;

  /// Premier orage à venir, prévu ou pressenti.
  HourForecast? get stormRisk =>
      _remaining.where((h) => isStormy(h.weather)).firstOrNull;

  /// La pluie qui compte pour grimper : la première après le début du créneau,
  /// sinon la première après le séchage du matin.
  HourForecast? get rain {
    HourForecast? after(DateTime? from) => from == null
        ? null
        : upcoming
              .where((h) => h.isRaining && !h.time.isBefore(from))
              .firstOrNull;
    return after(window?.start) ??
        after(upcoming.where((h) => !h.isWet).firstOrNull?.time);
  }

  /// Plus fort risque de pluie (%) à partir du début du créneau.
  double get rainRisk {
    final from = window?.start;
    return upcoming
        .where((h) => from == null || !h.time.isBefore(from))
        .fold(0, (max, h) => math.max(max, h.weather.precipitationProbability));
  }

  Iterable<HourForecast> get climbing => hours.where(
    (h) => h.hour >= firstClimbingHour && h.hour <= lastClimbingHour,
  );

  /// L'heure [hour], ou la plus proche : il en manque une au passage à l'heure
  /// d'été.
  HourForecast at(int hour) => hours.reduce(
    (a, b) => (b.hour - hour).abs() < (a.hour - hour).abs() ? b : a,
  );

  /// L'heure à montrer en ouvrant la fiche.
  int get startHour {
    final window = this.window;
    if (window != null) return window.start.hour;
    if (upcoming.isEmpty) return lastClimbingHour;
    return upcoming.first.hour.clamp(12, lastClimbingHour);
  }

  double get rainMm => hours.fold(0, (sum, h) => sum + h.weather.precipitation);

  double get tempMin =>
      hours.map((h) => h.weather.temperature).reduce(math.min);

  double get tempMax =>
      hours.map((h) => h.weather.temperature).reduce(math.max);

  /// Le temps de la journée de grimpe : « 2° à 14°, vent 12 km/h, pluie 3 mm ».
  String get weatherSummary {
    final day = climbing.isEmpty ? hours : climbing;
    final temperatures = day.map((h) => h.weather.temperature);
    final low = temperatures.reduce(math.min).round();
    final high = temperatures.reduce(math.max).round();
    final wind = day.map((h) => h.weather.windSpeed).reduce(math.max).round();
    final rain = day.fold(0.0, (sum, h) => sum + h.weather.precipitation);
    return [
      low == high ? '$high°' : '$low° à $high°',
      'vent $wind\u00a0km/h',
      if (rain >= 0.1) 'pluie ${fr(rain)}\u00a0mm',
    ].join(', ');
  }

  /// Heures de rocher sec entre 7 h et 20 h.
  int get dryHours => hours
      .where((h) => h.hour >= 7 && h.hour <= 20 && !h.isWet && !h.isRaining)
      .length;

  /// La journée en une phrase : « Mouillé jusqu'à 9 h, idéal de 11 h à 15 h ».
  String get sentence {
    if (isClosed) return 'Accès interdit';
    if (upcoming.isEmpty) return 'Journée terminée';

    final storm = this.storm;
    final window = this.window;
    final stormRisk = this.stormRisk;
    if (_isLostToStorm) {
      return '${storm == null ? 'Orage possible' : 'Orage'} '
          'vers ${hourText((storm ?? stormRisk!).hour)}, journée déconseillée';
    }

    final parts = <String>[];
    final startsWet = upcoming.first.isWet;
    final dry = upcoming.where((h) => !h.isWet).firstOrNull;
    if (dry == null) {
      parts.add('mouillé toute la journée');
    } else if (startsWet) {
      parts.add('mouillé jusqu’à ${hourText(dry.hour)}');
    }

    if (window != null && (isGood || !startsWet)) {
      parts.add(
        '${isGood ? 'idéal' : 'moyen'} de ${hourText(window.start.hour)} '
        'à ${hourText(window.end.hour)}',
      );
    }

    if (storm != null) {
      parts.add('orage vers ${hourText(storm.hour)}');
    } else if (stormRisk != null) {
      parts.add('orage possible vers ${hourText(stormRisk.hour)}');
    }
    final rain = this.rain;
    if (rain != null) {
      parts.add('pluie vers ${hourText(rain.hour)}');
    } else if (window != null && rainRisk >= rainRiskToTell) {
      parts.add('risque de pluie ${rainRisk.round()}\u00a0%');
    }

    if (parts.isEmpty) parts.add('sec, mais conditions médiocres');
    return capitalize(parts.join(', '));
  }
}

/// La prévision notée d'un site, calculée une fois pour tous les écrans.
class SiteForecast {
  SiteForecast({
    required this.site,
    required this.weather,
    required this.profile,
    required DateTime now,
  }) : now = DateTime(now.year, now.month, now.day, now.hour) {
    final scoring = ScoringService(profile: profile);
    final scores = scoring.computeHourly(weather, site);
    hours = [
      for (var i = 0; i < scores.length; i++)
        HourForecast(weather.hourly[i], scores[i]),
    ];

    final byDay = <DateTime, List<HourForecast>>{};
    for (final h in hours) {
      final date = DateTime(h.time.year, h.time.month, h.time.day);
      byDay.putIfAbsent(date, () => []).add(h);
    }
    final today = DateTime(now.year, now.month, now.day);
    days = [
      for (final MapEntry(key: date, value: hours) in byDay.entries)
        if (!date.isBefore(today)) _day(scoring, date, hours),
    ];
  }

  final Site site;
  final WeatherData weather;
  final ClimberProfile profile;

  /// L'heure pleine du calcul.
  final DateTime now;

  /// Toutes les heures connues, jours passés compris.
  late final List<HourForecast> hours;

  /// Les jours à partir d'aujourd'hui.
  late final List<DayForecast> days;

  /// Le jour à montrer d'abord : 0, ou 1 quand il fait nuit.
  int get nextDay => days.length > 1 && days.first.upcoming.isEmpty ? 1 : 0;

  DayForecast _day(
    ScoringService scoring,
    DateTime date,
    List<HourForecast> hours,
  ) {
    final from = date.isBefore(now) ? now : date;
    // à la demi-heure près, comme les créneaux tombent sur des heures pleines
    final sun = const SolarCalculator().sunriseSunset(
      site.latitude,
      site.longitude,
      date,
    );
    bool isDaylight(HourForecast h) {
      final middle = h.time.add(const Duration(minutes: 30));
      return !middle.isBefore(sun.sunrise) && !middle.isAfter(sun.sunset);
    }

    final remaining = [
      for (final h in hours)
        if (h.hour >= firstClimbingHour &&
            h.hour <= lastClimbingHour &&
            !h.time.isBefore(from))
          h,
    ];
    final upcoming = remaining.where(isDaylight).toList();
    final isClosed = site.isClosedOn(date);
    final window = isClosed
        ? null
        : scoring.bestWindow([for (final h in upcoming) h.score], from);
    final isTooShort =
        window != null &&
        window.end.difference(window.start) < DayForecast._minStormWindow &&
        remaining.any((h) => h.weather.isThunderstorm);
    return DayForecast._(
      date,
      hours,
      upcoming,
      remaining,
      isTooShort ? null : window,
      isClosed: isClosed,
    );
  }

  /// Première heure où le rocher n'est plus mouillé après [from].
  DateTime? dryAfter(DateTime from) => hours
      .where((h) => h.time.isAfter(from) && !h.isWet)
      .map((h) => h.time)
      .firstOrNull;
}
