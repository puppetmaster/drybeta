import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/weather.dart';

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
/// [storms] comptent les heures depuis minuit, le jour de [testNow].
WeatherData testWeather({
  Map<int, double> rain = const {},
  Set<int> storms = const {},
}) {
  final hourly = [
    for (var h = -7 * 24; h < 16 * 24; h++)
      HourlyWeather(
        time: DateTime(testNow.year, testNow.month, testNow.day, h),
        temperature: 9 + 7 * _sun(h),
        humidity: 75 - 30 * _sun(h),
        precipitation: rain[h] ?? 0,
        uvIndex: 5 * _sun(h),
        precipitationProbability: rain.containsKey(h) ? 85 : 5,
        windSpeed: 9,
        windDirection: 220,
        directRadiation: 600 * _sun(h),
        weatherCode: storms.contains(h) ? 95 : 1,
      ),
  ];
  return WeatherData(
    temperature: 13,
    humidity: 55,
    precipitation24h: 0,
    currentPrecipitation: 0,
    uvIndex: 3,
    windSpeed: 9,
    directRadiation: 300,
    precipitationProbability: 5,
    tempMax: 16,
    tempMin: 9,
    daily: const [],
    hourly: hourly,
  );
}

double _sun(int h) => math.max(0, math.sin((h % 24 - 6.5) / 14 * math.pi));

/// Rend toujours [weather], ou échoue si elle est null.
class FakeWeather extends WeatherService {
  FakeWeather(this.weather);

  WeatherData? weather;
  final List<(double, double)> calls = [];

  @override
  Future<WeatherData> fetchWeather(double lat, double lon) async {
    calls.add((lat, lon));
    return weather ?? (throw const WeatherFetchException('Pas de réseau.'));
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
