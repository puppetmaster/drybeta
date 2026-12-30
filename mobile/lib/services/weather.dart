import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Premier code WMO d'orage. Open-Meteo ne renseigne pas
/// `thunderstorm_probability` en France : on se fie au code météo.
const int thunderstormWeatherCode = 95;

/// Le temps de [time] à l'heure suivante.
class HourlyWeather {
  const HourlyWeather({
    required this.time,
    required this.temperature,
    required this.humidity,
    required this.precipitation,
    required this.uvIndex,
    required this.precipitationProbability,
    required this.windSpeed,
    required this.directRadiation,
    this.diffuseRadiation = 0,
    this.weatherCode = 0,
    this.apparentTemperature,
    this.windDirection,
    this.cloudCover = 0,
    this.cape = 0,
  });

  final DateTime time;
  final double temperature;
  final double humidity;
  final double precipitation;
  final double uvIndex;
  final double precipitationProbability;
  final double windSpeed;

  /// Soleil direct reçu par un sol plat (W/m²).
  final double directRadiation;

  /// Lumière du ciel et des nuages reçue par un sol plat (W/m²).
  final double diffuseRadiation;

  /// Code météo WMO (0 : ciel clair ; 95 et plus : orage).
  final int weatherCode;

  /// Ressenti (°C) : vent, humidité et soleil compris.
  final double? apparentTemperature;

  /// D'où vient le vent (degrés depuis le nord).
  final double? windDirection;

  /// Couverture nuageuse (%).
  final double cloudCover;

  /// Instabilité de l'air (J/kg) : élevée, elle précède les orages.
  final double cape;

  bool get isThunderstorm => weatherCode >= thunderstormWeatherCode;
}

/// Prévision d'un lieu, heure par heure, jours passés compris.
class WeatherData {
  const WeatherData({
    required this.hourly,
    this.utcOffset = const Duration(hours: 1),
  });

  final List<HourlyWeather> hourly;

  /// Avance de l'heure de la prévision sur l'heure universelle.
  final Duration utcOffset;
}

class WeatherFetchException implements Exception {
  const WeatherFetchException(this.message);

  final String message;
}

class WeatherService {
  WeatherService({
    http.Client? client,
    Duration timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client(),
       _timeout = timeout;

  static const String _baseUrl = 'https://api.open-meteo.com/v1/forecast';

  final http.Client _client;
  final Duration _timeout;

  /// Météo d'un site, à l'heure de Paris.
  Future<WeatherData> fetchWeather(double lat, double lon) =>
      // 21 jours : un massif calcaire se vide lentement
      _fetch(lat, lon, pastDays: 21, timezone: 'Europe/Paris');

  /// Météo d'un lieu quelconque, à l'heure de ce lieu.
  Future<WeatherData> fetchLocalWeather(double lat, double lon) =>
      _fetch(lat, lon, pastDays: 0, timezone: 'auto');

  Future<WeatherData> _fetch(
    double lat,
    double lon, {
    required int pastDays,
    required String timezone,
  }) async {
    final uri = Uri.parse(_baseUrl).replace(
      queryParameters: <String, String>{
        'latitude': lat.toString(),
        'longitude': lon.toString(),
        'hourly':
            'temperature_2m,relative_humidity_2m,precipitation,'
            'precipitation_probability,weather_code,'
            'direct_radiation,diffuse_radiation,wind_speed_10m,uv_index,'
            'apparent_temperature,wind_direction_10m,cloud_cover,cape',
        'past_days': '$pastDays',
        'forecast_days': '16',
        'timezone': timezone,
      },
    );

    try {
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode == 429) {
        final retryAfter =
            int.tryParse(response.headers['retry-after'] ?? '') ?? 60;
        throw WeatherFetchException(
          'Limite de requêtes atteinte. Réessaie dans $retryAfter secondes.',
        );
      }
      if (response.statusCode != 200) {
        throw WeatherFetchException(
          'Le service météo a répondu avec le code ${response.statusCode}.',
        );
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return WeatherData(
        hourly: _parseHourly(json['hourly'] as Map<String, dynamic>?),
        utcOffset: Duration(
          seconds: json['utc_offset_seconds'] as int? ?? 3600,
        ),
      );
    } on TimeoutException {
      throw const WeatherFetchException(
        'Délai dépassé pendant le chargement de la météo.',
      );
    } on http.ClientException {
      throw const WeatherFetchException(
        'Impossible de contacter le service météo.',
      );
    } on FormatException {
      throw const WeatherFetchException('Réponse météo invalide.');
    } on TypeError {
      throw const WeatherFetchException('Données météo incompatibles.');
    }
  }

  List<HourlyWeather> _parseHourly(Map<String, dynamic>? hourlyJson) {
    if (hourlyJson == null) {
      return const <HourlyWeather>[];
    }

    final times = (hourlyJson['time'] as List<dynamic>? ?? const <dynamic>[])
        .cast<String>();
    final temperatures = _asNullableDoubleList(hourlyJson['temperature_2m']);
    final humidities = _asNullableDoubleList(
      hourlyJson['relative_humidity_2m'],
    );
    final precipitations = _asNullableDoubleList(hourlyJson['precipitation']);
    final uvIndexes = _asNullableDoubleList(hourlyJson['uv_index']);
    final precipitationProbabilities = _asNullableDoubleList(
      hourlyJson['precipitation_probability'],
    );
    final weatherCodes = _asNullableDoubleList(hourlyJson['weather_code']);
    final directRadiations = _asNullableDoubleList(
      hourlyJson['direct_radiation'],
    );
    final diffuseRadiations = _asNullableDoubleList(
      hourlyJson['diffuse_radiation'],
    );
    final windSpeeds = _asNullableDoubleList(hourlyJson['wind_speed_10m']);
    final feltTemperatures = _asNullableDoubleList(
      hourlyJson['apparent_temperature'],
    );
    final windDirections = _asNullableDoubleList(
      hourlyJson['wind_direction_10m'],
    );
    final cloudCovers = _asNullableDoubleList(hourlyJson['cloud_cover']);
    final capes = _asNullableDoubleList(hourlyJson['cape']);

    // Open-Meteo date la pluie, son risque et le rayonnement par l'heure qui
    // se termine : ce qui tombe de 14 h à 15 h est rangé à 15 h
    double? during(List<double?> values, int index) =>
        values.elementAtOrNull(index + 1);

    // une heure sans température, humidité ou pluie ne se note pas : lue comme
    // zéro, elle passerait pour du temps sec
    bool isKnown(int index) =>
        temperatures.elementAtOrNull(index) != null &&
        humidities.elementAtOrNull(index) != null &&
        during(precipitations, index) != null;

    return [
      for (var index = 0; index < times.length; index++)
        if (isKnown(index))
          HourlyWeather(
            time: DateTime.parse(times[index]),
            temperature: _valueAt(temperatures, index),
            humidity: _valueAt(humidities, index),
            precipitation: during(precipitations, index) ?? 0,
            uvIndex: _valueAt(uvIndexes, index),
            precipitationProbability:
                during(precipitationProbabilities, index) ?? 0,
            weatherCode: _valueAt(weatherCodes, index).toInt(),
            windSpeed: _valueAt(windSpeeds, index),
            directRadiation: during(directRadiations, index) ?? 0,
            diffuseRadiation: during(diffuseRadiations, index) ?? 0,
            apparentTemperature: feltTemperatures.elementAtOrNull(index),
            windDirection: windDirections.elementAtOrNull(index),
            cloudCover: _valueAt(cloudCovers, index),
            cape: _valueAt(capes, index),
          ),
    ];
  }

  List<double?> _asNullableDoubleList(Object? values) {
    final list = values as List<dynamic>? ?? const <dynamic>[];
    return list.map((value) {
      if (value == null) {
        return null;
      }
      if (value is num) {
        return value.toDouble();
      }
      return double.tryParse(value.toString());
    }).toList();
  }

  double _valueAt(List<double?> values, int index) {
    if (index >= values.length) {
      return 0;
    }
    return values[index] ?? 0;
  }
}
