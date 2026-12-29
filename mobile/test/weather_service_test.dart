import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meteogrimpe_app/services/weather.dart';

void main() {
  group('WeatherData.empty', () {
    test('initialise tous les champs a zero', () {
      final weather = WeatherData.empty();

      expect(weather.temperature, 0);
      expect(weather.humidity, 0);
      expect(weather.precipitation24h, 0);
      expect(weather.currentPrecipitation, 0);
      expect(weather.uvIndex, 0);
      expect(weather.windSpeed, 0);
      expect(weather.directRadiation, 0);
      expect(weather.precipitationProbability, 0);
      expect(weather.weatherCode, 0);
      expect(weather.tempMax, 0);
      expect(weather.tempMin, 0);
      expect(weather.daily, isEmpty);
      expect(weather.hourly, isEmpty);
    });
  });

  group('WeatherService.fetchWeather', () {
    test('extrait la precipitation courante depuis l heure actuelle', () async {
      final now = DateTime(2026, 4, 23, 14);
      final service = WeatherService(
        client: MockClient((_) async => http.Response(_jsonPayload(now), 200)),
        now: () => now,
      );

      final weather = await service.fetchWeather(47.0, 6.0);

      expect(weather.currentPrecipitation, 0.7);
      expect(weather.uvIndex, 5.8);
      expect(weather.precipitationProbability, 40);
      expect(weather.weatherCode, 95);
      expect(weather.isThunderstorm, isTrue);
      expect(weather.apparentTemperature, 16);
      expect(weather.windDirection, 250);
      expect(weather.cloudCover, 30);
      expect(weather.hourly.last.cape, 900);
    });

    test('cumule correctement les 24 dernieres heures', () async {
      final now = DateTime(2026, 4, 23, 14);
      final service = WeatherService(
        client: MockClient((_) async => http.Response(_jsonPayload(now), 200)),
        now: () => now,
      );

      final weather = await service.fetchWeather(47.0, 6.0);

      expect(weather.precipitation24h, closeTo(3.4, 0.0001));
    });

    test('parse une reponse valide', () async {
      final now = DateTime(2026, 4, 23, 14);
      final service = WeatherService(
        client: MockClient((request) async {
          expect(request.url.scheme, 'https');
          expect(request.url.host, 'api.open-meteo.com');
          expect(request.url.queryParameters['timezone'], 'Europe/Paris');
          expect(request.url.queryParameters['past_days'], '7');
          final hourly = request.url.queryParameters['hourly']!.split(',');
          expect(hourly, contains('weather_code'));
          expect(hourly, isNot(contains('thunderstorm_probability')));
          return http.Response(_jsonPayload(now), 200);
        }),
        now: () => now,
      );

      final weather = await service.fetchWeather(47.0, 6.0);

      expect(weather.temperature, 18.5);
      expect(weather.humidity, 55);
      expect(weather.windSpeed, 12);
      expect(weather.directRadiation, 650);
      expect(weather.uvIndex, 5.8);
      expect(weather.tempMax, 22);
      expect(weather.tempMin, 9);
      expect(weather.daily, hasLength(3));
      expect(weather.hourly, hasLength(49));
    });

    test(
      'les extremes du jour sont ceux d aujourd hui, pas du premier jour passe',
      () async {
        final now = DateTime(2026, 4, 24, 14);
        final service = WeatherService(
          client: MockClient(
            (_) async => http.Response(_jsonPayload(now), 200),
          ),
          now: () => now,
        );

        final weather = await service.fetchWeather(47.0, 6.0);

        expect(weather.tempMax, 23);
        expect(weather.tempMin, 10);
      },
    );

    test('leve une exception en cas de timeout', () async {
      final service = WeatherService(
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          return http.Response('{}', 200);
        }),
        timeout: const Duration(milliseconds: 10),
      );

      await expectLater(
        service.fetchWeather(47.0, 6.0),
        throwsA(isA<WeatherFetchException>()),
      );
    });

    test('tolere des variables horaires absentes ou nulles', () async {
      final now = DateTime(2026, 4, 23, 14);
      final payload = jsonEncode(<String, dynamic>{
        'current': <String, dynamic>{
          'time': _formatHour(now),
          'temperature_2m': 17.0,
          'relative_humidity_2m': 61,
          'precipitation': 0.0,
          'uv_index': 3.2,
          'wind_speed_10m': 9.0,
        },
        'hourly': <String, dynamic>{
          'time': <String>[
            _formatHour(now.subtract(const Duration(hours: 1))),
            _formatHour(now),
          ],
          'temperature_2m': <double>[16.0, 17.0],
          'relative_humidity_2m': <double>[60.0, 61.0],
          'precipitation': <double>[0.2, 0.0],
          'uv_index': <double?>[null, 3.2],
          'precipitation_probability': <double?>[null, 35.0],
          'weather_code': <int?>[null, null],
          'direct_radiation': <double?>[null, null],
          'wind_speed_10m': <double>[8.0, 9.0],
        },
        'daily': <String, dynamic>{
          'time': <String>['2026-04-23'],
          'temperature_2m_max': <double>[20],
          'temperature_2m_min': <double>[8],
        },
      });

      final service = WeatherService(
        client: MockClient((_) async => http.Response(payload, 200)),
        now: () => now,
      );

      final weather = await service.fetchWeather(47.0, 6.0);

      expect(weather.temperature, 17.0);
      expect(weather.humidity, 61.0);
      expect(weather.windSpeed, 9.0);
      expect(weather.uvIndex, 3.2);
      expect(weather.directRadiation, 0.0);
      expect(weather.precipitationProbability, 35.0);
      expect(weather.weatherCode, 0);
      expect(weather.daily.single.tempMax, 20.0);
      expect(weather.hourly, hasLength(2));
    });
  });
}

String _jsonPayload(DateTime now) {
  final start = now.subtract(const Duration(hours: 48));
  final times = List<String>.generate(49, (index) {
    final date = start.add(Duration(hours: index));
    return _formatHour(date);
  });

  final temperatures = List<double>.filled(49, 15);
  final humidities = List<double>.filled(49, 50);
  final precipitations = List<double>.filled(49, 0);
  final precipitationProbabilities = List<double>.filled(49, 10);
  final weatherCodes = List<int>.filled(49, 0);
  final directRadiations = List<double>.filled(49, 200);
  final windSpeeds = List<double>.filled(49, 8);
  final uvIndexes = List<double>.filled(49, 0);

  for (var index = 1; index <= 24; index++) {
    precipitations[index] = 2.0 / 24.0;
  }
  for (var index = 25; index <= 47; index++) {
    precipitations[index] = 2.7 / 23.0;
  }
  precipitations[48] = 0.7;

  temperatures[48] = 18.5;
  humidities[48] = 55;
  precipitationProbabilities[48] = 40;
  weatherCodes[48] = 95;
  directRadiations[48] = 650;
  windSpeeds[48] = 12;
  uvIndexes[48] = 5.8;

  return jsonEncode(<String, dynamic>{
    'current': <String, dynamic>{
      'time': _formatHour(now),
      'temperature_2m': 18.5,
      'relative_humidity_2m': 55,
      'precipitation': 0.7,
      'uv_index': 5.8,
      'wind_speed_10m': 12,
      'direct_radiation': 650,
      'apparent_temperature': 16,
      'wind_direction_10m': 250,
      'cloud_cover': 30,
    },
    'hourly': <String, dynamic>{
      'time': times,
      'temperature_2m': temperatures,
      'relative_humidity_2m': humidities,
      'precipitation': precipitations,
      'uv_index': uvIndexes,
      'precipitation_probability': precipitationProbabilities,
      'weather_code': weatherCodes,
      'direct_radiation': directRadiations,
      'wind_speed_10m': windSpeeds,
      'cape': List<double>.filled(49, 900),
    },
    'daily': <String, dynamic>{
      'time': <String>['2026-04-23', '2026-04-24', '2026-04-25'],
      'temperature_2m_max': <double>[22, 23, 24],
      'temperature_2m_min': <double>[9, 10, 11],
    },
  });
}

String _formatHour(DateTime dateTime) {
  final month = dateTime.month.toString().padLeft(2, '0');
  final day = dateTime.day.toString().padLeft(2, '0');
  final hour = dateTime.hour.toString().padLeft(2, '0');
  return '${dateTime.year}-$month-$day'
      'T$hour:00';
}
