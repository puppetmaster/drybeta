import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meteogrimpe_app/services/weather.dart';

void main() {
  group('WeatherService.fetchWeather', () {
    test('parse une reponse valide', () async {
      final now = DateTime(2026, 4, 23, 14);
      final service = WeatherService(
        client: MockClient((request) async {
          expect(request.url.scheme, 'https');
          expect(request.url.host, 'api.open-meteo.com');
          expect(request.url.queryParameters['timezone'], 'Europe/Paris');
          expect(request.url.queryParameters['past_days'], '21');
          final hourly = request.url.queryParameters['hourly']!.split(',');
          expect(hourly, contains('weather_code'));
          expect(hourly, contains('diffuse_radiation'));
          expect(hourly, isNot(contains('thunderstorm_probability')));
          return http.Response(_jsonPayload(now), 200);
        }),
      );

      final weather = await service.fetchWeather(47.0, 6.0);

      // la dernière des 49 heures n'a pas encore sa pluie
      expect(weather.hourly, hasLength(48));
      final last = weather.hourly.last;
      expect(last.time, now.subtract(const Duration(hours: 1)));
      expect(last.temperature, 17.5);
      expect(last.humidity, 57);
      expect(last.windSpeed, 11);
      expect(last.uvIndex, 5.2);
      expect(last.cape, 900);
      expect(last.isThunderstorm, isTrue);
      expect(last.precipitation, 0.7);
      expect(last.precipitationProbability, 40);
      expect(last.directRadiation, 650);
    });

    test('météo d’un lieu : à son heure, sans les jours passés', () async {
      final service = WeatherService(
        client: MockClient((request) async {
          expect(request.url.queryParameters['timezone'], 'auto');
          expect(request.url.queryParameters['past_days'], '0');
          final json = jsonDecode(_jsonPayload(DateTime(2026, 4, 23, 14)));
          return http.Response(
            jsonEncode({...json as Map, 'utc_offset_seconds': -14400}),
            200,
          );
        }),
      );

      final weather = await service.fetchLocalWeather(45.5, -73.57);
      expect(weather.utcOffset, const Duration(hours: -4));
      expect(weather.hourly, isNotEmpty);
    });

    test(
      'range pluie, risque et rayonnement à l’heure où ils commencent',
      () async {
        final now = DateTime(2026, 4, 23, 14);
        final payload = jsonEncode(<String, dynamic>{
          'hourly': <String, dynamic>{
            'time': [
              for (var h = 0; h < 3; h++)
                _formatHour(now.add(Duration(hours: h))),
            ],
            'temperature_2m': <double>[14, 15, 16],
            'relative_humidity_2m': <double>[50, 50, 50],
            // tombée de 14 h à 15 h
            'precipitation': <double>[0, 4, 0],
            'precipitation_probability': <double>[5, 90, 10],
            'direct_radiation': <double>[300, 20, 100],
          },
        });
        final service = WeatherService(
          client: MockClient((_) async => http.Response(payload, 200)),
        );

        final hourly = (await service.fetchWeather(47.0, 6.0)).hourly;

        // la dernière heure n'a pas encore sa pluie
        expect(hourly.map((h) => h.time.hour), [14, 15]);
        expect(hourly.map((h) => h.temperature), [14, 15]);
        expect(hourly.map((h) => h.precipitation), [4, 0]);
        expect(hourly.map((h) => h.precipitationProbability), [90, 10]);
        expect(hourly.map((h) => h.directRadiation), [20, 100]);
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
        'hourly': <String, dynamic>{
          'time': <String>[
            _formatHour(now.subtract(const Duration(hours: 1))),
            _formatHour(now),
            _formatHour(now.add(const Duration(hours: 1))),
          ],
          'temperature_2m': <double>[16.0, 17.0, 17.0],
          'relative_humidity_2m': <double>[60.0, 61.0, 61.0],
          'precipitation': <double>[0.2, 0.0, 0.0],
          'uv_index': <double?>[null, 3.2],
          'precipitation_probability': <double?>[null, null, 35.0],
          'weather_code': <int?>[null, null],
          'direct_radiation': <double?>[null, null],
          'wind_speed_10m': <double>[8.0, 9.0],
        },
      });

      final service = WeatherService(
        client: MockClient((_) async => http.Response(payload, 200)),
      );

      final weather = await service.fetchWeather(47.0, 6.0);

      expect(weather.hourly, hasLength(2));
      expect(weather.hourly.first.uvIndex, 0);
      expect(weather.hourly.last.precipitationProbability, 35);
      expect(weather.hourly.last.weatherCode, 0);
    });

    test('écarte les heures sans température, humidité ou pluie', () async {
      final now = DateTime(2026, 4, 23, 14);
      final payload = jsonEncode(<String, dynamic>{
        'hourly': <String, dynamic>{
          'time': [
            for (var h = 0; h < 5; h++)
              _formatHour(now.add(Duration(hours: h))),
          ],
          'temperature_2m': <double?>[16, null, 16, 16, 16],
          'relative_humidity_2m': <double?>[60, 60, null, 60, 60],
          // tableau plus court que les autres
          'precipitation': <double?>[0, 0, 0, null],
        },
      });
      final service = WeatherService(
        client: MockClient((_) async => http.Response(payload, 200)),
      );

      final weather = await service.fetchWeather(47.0, 6.0);

      expect(weather.hourly.single.time, now);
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

  temperatures[47] = 17.5;
  humidities[47] = 57;
  weatherCodes[47] = 95;
  windSpeeds[47] = 11;
  uvIndexes[47] = 5.2;

  temperatures[48] = 18.5;
  humidities[48] = 55;
  precipitationProbabilities[48] = 40;
  weatherCodes[48] = 95;
  directRadiations[48] = 650;
  windSpeeds[48] = 12;
  uvIndexes[48] = 5.8;

  return jsonEncode(<String, dynamic>{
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
  });
}

String _formatHour(DateTime dateTime) {
  final month = dateTime.month.toString().padLeft(2, '0');
  final day = dateTime.day.toString().padLeft(2, '0');
  final hour = dateTime.hour.toString().padLeft(2, '0');
  return '${dateTime.year}-$month-$day'
      'T$hour:00';
}
