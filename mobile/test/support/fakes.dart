import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:meteogrimpe_app/utils/site_time.dart';

/// Un samedi d'avril à 10 h 20, l'heure des tests d'écran.
final DateTime testNow = DateTime(2026, 4, 18, 10, 20);

const Site testSite = Site(
  nom: 'Falaise type',
  latitude: 47.13,
  longitude: 4.78,
  rockType: 'limestone',
  wallOrientations: ['sud', 'ouest'],
  wallAngle: 90,
  windExposure: 'moderate',
  department: '21',
  town: 'Dijon',
  climbingType: ['sportive'],
);

/// 7 jours passés et 16 à venir autour de [testNow]. Les clés de [rain] et
/// [storms] comptent les heures depuis minuit, le jour de [testNow] ou de [from].
WeatherData testWeather({
  Map<int, double> rain = const {},
  Set<int> storms = const {},
  double cape = 0,
  double rainRisk = 5,
  DateTime? from,
}) {
  final start = from ?? testNow;
  final hourly = [
    for (var h = -7 * 24; h < 16 * 24; h++)
      HourlyWeather(
        time: DateTime(start.year, start.month, start.day, h),
        temperature: 9 + 7 * _sun(h),
        humidity: 75 - 30 * _sun(h),
        precipitation: rain[h] ?? 0,
        uvIndex: 5 * _sun(h),
        precipitationProbability: rain.containsKey(h) ? 85 : rainRisk,
        windSpeed: 9,
        windDirection: 220,
        directRadiation: 600 * _sun(h),
        weatherCode: storms.contains(h) ? 95 : 1,
        cape: cape,
      ),
  ];
  return WeatherData(hourly: hourly, utcOffset: siteUtcOffset(from ?? testNow));
}

double _sun(int h) => math.max(0, math.sin((h % 24 - 6.5) / 14 * math.pi));

/// Rend [weather], ou la météo propre au lieu dans [byLatitude] ; échoue avec
/// [error] si elle est null.
class FakeWeather extends WeatherService {
  FakeWeather(this.weather, {this.byLatitude = const {}});

  WeatherData? weather;
  final Map<double, WeatherData> byLatitude;
  Exception error = const WeatherFetchException('Pas de réseau.');
  final List<(double, double)> calls = [];

  /// Météo du lieu où est le téléphone ; [weather] par défaut.
  WeatherData? localWeather;
  final List<(double, double)> localCalls = [];

  @override
  Future<WeatherData> fetchLocalWeather(double lat, double lon) async {
    localCalls.add((lat, lon));
    return localWeather ?? weather ?? (throw error);
  }

  @override
  Future<WeatherData> fetchWeather(double lat, double lon) async {
    calls.add((lat, lon));
    return byLatitude[lat] ?? weather ?? (throw error);
  }
}

/// La police de test a des lettres carrées, bien plus larges : avec la vraie,
/// un débordement signalé est un vrai débordement.
Future<void> loadAppFont() async {
  final bytes = File('assets/fonts/Archivo.ttf').readAsBytesSync();
  final loader = FontLoader('Archivo')
    ..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
}
