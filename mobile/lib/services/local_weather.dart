import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/location_service.dart';
import 'package:meteogrimpe_app/services/scoring/si_calculator.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:meteogrimpe_app/utils/format.dart';
import 'package:meteogrimpe_app/utils/site_time.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Le temps en un mot et une image.
enum Sky {
  clear('Ciel dégagé', Icons.wb_sunny_rounded),
  partly('Éclaircies', Icons.wb_cloudy_outlined),
  cloudy('Couvert', Icons.cloud_rounded),
  fog('Brouillard', Icons.foggy),
  rain('Pluie', Icons.water_drop_rounded),
  snow('Neige', Icons.ac_unit_rounded),
  storm('Orage', Icons.thunderstorm_rounded);

  const Sky(this.label, this.icon);

  final String label;
  final IconData icon;

  /// La pluie vient de la quantité prévue, le reste du code météo WMO.
  static Sky of(HourlyWeather hour) {
    final code = hour.weatherCode;
    if (hour.isThunderstorm) return storm;
    if (isWet(hour)) {
      final isSnow = (code >= 71 && code <= 77) || code == 85 || code == 86;
      return isSnow || hour.temperature <= 0 ? snow : rain;
    }
    if (code == 45 || code == 48) return fog;
    if (code <= 1) return clear;
    if (code == 2) return partly;
    if (code == 3) return cloudy;
    // un code de pluie, mais rien à cette heure-ci
    return hour.cloudCover < 70 ? partly : cloudy;
  }

  static bool isWet(HourlyWeather hour) => hour.precipitation >= 0.1;
}

/// Une journée de prévision, de minuit à minuit.
class LocalDay {
  LocalDay(this.date, this.hours);

  final DateTime date;
  final List<HourlyWeather> hours;

  /// L'heure [hour], ou la plus proche : il en manque une au passage à l'heure
  /// d'été.
  HourlyWeather at(int hour) => hours.reduce(
    (a, b) => (b.time.hour - hour).abs() < (a.time.hour - hour).abs() ? b : a,
  );

  late final double low = hours.map((h) => h.temperature).reduce(math.min);
  late final double high = hours.map((h) => h.temperature).reduce(math.max);
  late final double windMax = hours.map((h) => h.windSpeed).reduce(math.max);
  late final double rainMm = hours.fold(0, (sum, h) => sum + h.precipitation);

  /// Le temps qui marque la journée : l'orage, puis 1 mm de pluie ou plus, puis
  /// le ciel le plus fréquent entre 7 h et 20 h.
  late final Sky sky = () {
    final day = [
      for (final h in hours)
        if (h.time.hour >= 7 && h.time.hour <= 20) h,
    ];
    final counts = <Sky, int>{};
    for (final h in day.isEmpty ? hours : day) {
      counts.update(Sky.of(h), (n) => n + 1, ifAbsent: () => 1);
    }
    int count(Sky sky) => counts[sky] ?? 0;
    if (count(Sky.storm) > 0) return Sky.storm;
    if (rainMm >= 1 && count(Sky.rain) + count(Sky.snow) > 0) {
      return count(Sky.snow) > count(Sky.rain) ? Sky.snow : Sky.rain;
    }
    return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }();
}

/// La prévision d'un lieu, à l'heure de ce lieu.
class LocalForecast {
  LocalForecast(this.weather, DateTime now)
    : now = DateTime(now.year, now.month, now.day, now.hour) {
    final byDay = <DateTime, List<HourlyWeather>>{};
    for (final h in weather.hourly) {
      final date = DateTime(h.time.year, h.time.month, h.time.day);
      if (date.isBefore(DateTime(now.year, now.month, now.day))) continue;
      byDay.putIfAbsent(date, () => []).add(h);
    }
    days = [for (final e in byDay.entries) LocalDay(e.key, e.value)];
    next = [
      for (final h in weather.hourly)
        if (!h.time.isBefore(this.now)) h,
    ].take(24).toList();
  }

  final WeatherData weather;

  /// L'heure pleine en cours, là-bas.
  final DateTime now;

  late final List<LocalDay> days;

  /// L'heure en cours et les 23 suivantes.
  late final List<HourlyWeather> next;

  HourlyWeather get current => next.first;

  /// Il fait nuit quand le ciel n'éclaire plus.
  static bool isNight(HourlyWeather h) =>
      h.directRadiation + h.diffuseRadiation <= 0;

  /// Ce qui arrive dans les 24 h : l'orage d'abord, puis la pluie.
  String get outlook {
    String at(HourlyWeather h) =>
        '${isSameDay(h.time, now) ? '' : 'demain '}'
        'vers ${hourText(h.time.hour)}';
    final storm = next.where(isStormy).firstOrNull;
    if (storm != null) {
      return storm.isThunderstorm
          ? 'Orage ${at(storm)}'
          : 'Orage possible ${at(storm)}';
    }
    final isWetNow = Sky.isWet(current);
    final change = next.where((h) => Sky.isWet(h) != isWetNow).firstOrNull;
    final name = isWetNow || change == null
        ? Sky.of(current).label
        : Sky.of(change).label;
    if (change == null) {
      return isWetNow
          ? '$name encore 24\u00a0h au moins'
          : 'Pas de pluie dans les 24\u00a0h';
    }
    return isWetNow ? '$name, fin ${at(change)}' : '$name ${at(change)}';
  }
}

/// La météo là où est le téléphone. Rien n'est lu tant que le grimpeur ne l'a
/// pas demandé une fois.
class LocalWeatherController extends ChangeNotifier {
  LocalWeatherController({
    required WeatherService weatherService,
    required LocationService locationService,
    required DateTime Function() now,
  }) : _weatherService = weatherService,
       _locationService = locationService,
       _now = now;

  static const String _storageKey = 'local_weather';
  static const Duration _ttl = Duration(minutes: 30);

  final WeatherService _weatherService;
  final LocationService _locationService;

  /// L'heure de Paris.
  final DateTime Function() _now;

  WeatherData? _weather;
  LocalForecast? _forecast;
  DateTime? _loadedAt;
  Future<void>? _request;
  bool _isEnabled = false;
  bool _isDisposed = false;
  String? _error;

  bool get isEnabled => _isEnabled;

  bool get isLoading => _request != null;

  String? get error => _error;

  /// Null tant que rien n'est chargé, ou si la météo est trop vieille.
  LocalForecast? get forecast {
    final weather = _weather;
    if (weather == null) return null;
    final paris = _now();
    final gap = weather.utcOffset - siteUtcOffset(paris);
    final now = DateTime(
      paris.year,
      paris.month,
      paris.day,
      paris.hour,
      paris.minute + gap.inMinutes,
    );
    final cached = _forecast;
    if (cached != null &&
        identical(cached.weather, weather) &&
        cached.now == DateTime(now.year, now.month, now.day, now.hour)) {
      return cached;
    }
    final forecast = LocalForecast(weather, now);
    return _forecast = forecast.next.isEmpty ? null : forecast;
  }

  /// Au lancement : charge la météo si elle a déjà été demandée un jour.
  Future<void> start() async {
    final preferences = await SharedPreferences.getInstance();
    _isEnabled = preferences.getBool(_storageKey) ?? false;
    await refresh();
  }

  /// Recharge une météo vieille de plus de 30 minutes. Après un échec, attend
  /// que le grimpeur redemande : la question d'Android ne revient pas seule.
  Future<void> refresh({bool force = false}) async {
    if (!_isEnabled) return;
    final loadedAt = _loadedAt;
    final isFresh =
        loadedAt != null && DateTime.now().difference(loadedAt) < _ttl;
    if (!force && (isFresh || _error != null)) return;
    await load();
  }

  /// Demande la position, puis sa météo.
  Future<void> load() {
    final request = _request ??= _load().whenComplete(() {
      _request = null;
      _notify();
    });
    _notify();
    return request;
  }

  Future<void> _load() async {
    try {
      final position = await _locationService.currentPosition();
      _weather = await _weatherService.fetchLocalWeather(
        _round(position.latitude),
        _round(position.longitude),
      );
      _loadedAt = DateTime.now();
      _error = null;
      if (!_isEnabled) {
        _isEnabled = true;
        final preferences = await SharedPreferences.getInstance();
        await preferences.setBool(_storageKey, true);
      }
    } on LocationException catch (e) {
      _error = e.message;
    } on WeatherFetchException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Impossible de contacter le service météo.';
    }
  }

  /// À 1 km près : la météo n'en demande pas plus, et le service n'a pas à
  /// savoir où tu es exactement.
  static double _round(double degrees) => (degrees * 100).round() / 100;

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
