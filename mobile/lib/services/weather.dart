import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:meteogrimpe_app/utils/site_time.dart';

/// Premier code WMO d'orage. Open-Meteo ne renseigne pas
/// `thunderstorm_probability` en France : on se fie au code météo.
const int thunderstormWeatherCode = 95;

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
  final double directRadiation;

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

class DailyWeather {
  const DailyWeather({
    required this.date,
    required this.tempMax,
    required this.tempMin,
    this.precipitationProbabilityMax = 0,
  });

  final DateTime date;
  final double tempMax;
  final double tempMin;
  final double precipitationProbabilityMax;
}

class WeatherData {
  const WeatherData({
    required this.temperature,
    required this.humidity,
    required this.precipitation24h,
    required this.currentPrecipitation,
    required this.uvIndex,
    required this.windSpeed,
    required this.directRadiation,
    required this.precipitationProbability,
    this.weatherCode = 0,
    this.apparentTemperature,
    this.windDirection,
    this.cloudCover = 0,
    required this.tempMax,
    required this.tempMin,
    required this.daily,
    required this.hourly,
  });

  factory WeatherData.empty() {
    return const WeatherData(
      temperature: 0,
      humidity: 0,
      precipitation24h: 0,
      currentPrecipitation: 0,
      uvIndex: 0,
      windSpeed: 0,
      directRadiation: 0,
      precipitationProbability: 0,
      tempMax: 0,
      tempMin: 0,
      daily: <DailyWeather>[],
      hourly: <HourlyWeather>[],
    );
  }

  final double temperature;
  final double humidity;
  final double precipitation24h;
  final double currentPrecipitation;
  final double uvIndex;
  final double windSpeed;
  final double directRadiation;
  final double precipitationProbability;
  final int weatherCode;
  final double? apparentTemperature;
  final double? windDirection;
  final double cloudCover;
  final double tempMax;
  final double tempMin;
  final List<DailyWeather> daily;
  final List<HourlyWeather> hourly;

  /// Conditions actuelles, sous la forme d'une heure de prévision.
  HourlyWeather currentAt(DateTime time) => HourlyWeather(
    time: time,
    temperature: temperature,
    humidity: humidity,
    precipitation: currentPrecipitation,
    uvIndex: uvIndex,
    precipitationProbability: precipitationProbability,
    windSpeed: windSpeed,
    directRadiation: directRadiation,
    weatherCode: weatherCode,
    apparentTemperature: apparentTemperature,
    windDirection: windDirection,
    cloudCover: cloudCover,
  );

  bool get isThunderstorm => weatherCode >= thunderstormWeatherCode;
}

class WeatherFetchException implements Exception {
  const WeatherFetchException(this.message);

  final String message;
}

class WeatherService {
  WeatherService({
    http.Client? client,
    DateTime Function()? now,
    Duration timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client(),
       _now = now ?? siteNow,
       _timeout = timeout;

  static const String _baseUrl = 'https://api.open-meteo.com/v1/forecast';

  final http.Client _client;
  final DateTime Function() _now;
  final Duration _timeout;

  Future<WeatherData> fetchWeather(double lat, double lon) async {
    final uri = Uri.parse(_baseUrl).replace(
      queryParameters: <String, String>{
        'latitude': lat.toString(),
        'longitude': lon.toString(),
        'hourly':
            'temperature_2m,relative_humidity_2m,precipitation,'
            'precipitation_probability,weather_code,'
            'direct_radiation,wind_speed_10m,uv_index,'
            'apparent_temperature,wind_direction_10m,cloud_cover,cape',
        'daily':
            'temperature_2m_max,temperature_2m_min,'
            'precipitation_probability_max',
        'current':
            'temperature_2m,relative_humidity_2m,precipitation,'
            'wind_speed_10m,direct_radiation,uv_index,'
            'apparent_temperature,wind_direction_10m,cloud_cover',
        // 7 jours : l'eau restée dans le rocher se suit heure par heure.
        'past_days': '7',
        'forecast_days': '16',
        'timezone': 'Europe/Paris',
      },
    );

    try {
      final response = await _client.get(uri).timeout(_timeout);
      if (response.statusCode == 429) {
        final retryAfter = int.tryParse(
              response.headers['retry-after'] ?? '',
            ) ??
            60;
        throw WeatherFetchException(
          'Limite de requêtes atteinte. Réessayez dans $retryAfter secondes.',
        );
      }
      if (response.statusCode != 200) {
        throw WeatherFetchException(
          'Le service météo a répondu avec le code ${response.statusCode}.',
        );
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final hourly = _parseHourly(json['hourly'] as Map<String, dynamic>?);
      final current = json['current'] as Map<String, dynamic>?;
      final daily = json['daily'] as Map<String, dynamic>?;
      final parsedDaily = _parseDaily(daily);

      return WeatherData(
        temperature: _currentValue(
          current: current,
          hourly: hourly,
          currentKey: 'temperature_2m',
          fallback: (item) => item.temperature,
        ),
        humidity: _currentValue(
          current: current,
          hourly: hourly,
          currentKey: 'relative_humidity_2m',
          fallback: (item) => item.humidity,
        ),
        precipitation24h: _sumPrecipitation(hourly, 24),
        currentPrecipitation: _getCurrentPrecipitation(hourly, current),
        uvIndex: _currentValue(
          current: current,
          hourly: hourly,
          currentKey: 'uv_index',
          fallback: (item) => item.uvIndex,
        ),
        windSpeed: _currentValue(
          current: current,
          hourly: hourly,
          currentKey: 'wind_speed_10m',
          fallback: (item) => item.windSpeed,
        ),
        directRadiation: _currentValue(
          current: current,
          hourly: hourly,
          currentKey: 'direct_radiation',
          fallback: (item) => item.directRadiation,
        ),
        precipitationProbability: _currentFromHourly(
          hourly,
          (item) => item.precipitationProbability,
        ),
        weatherCode: _currentFromHourly(
          hourly,
          (item) => item.weatherCode.toDouble(),
        ).toInt(),
        apparentTemperature: _optionalValue(current, 'apparent_temperature'),
        windDirection: _optionalValue(current, 'wind_direction_10m'),
        cloudCover: _currentValue(
          current: current,
          hourly: hourly,
          currentKey: 'cloud_cover',
          fallback: (item) => item.cloudCover,
        ),
        tempMax: _todayValue(parsedDaily, (item) => item.tempMax),
        tempMin: _todayValue(parsedDaily, (item) => item.tempMin),
        daily: parsedDaily,
        hourly: hourly,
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
    final windSpeeds = _asNullableDoubleList(hourlyJson['wind_speed_10m']);
    final feltTemperatures = _asNullableDoubleList(
      hourlyJson['apparent_temperature'],
    );
    final windDirections = _asNullableDoubleList(
      hourlyJson['wind_direction_10m'],
    );
    final cloudCovers = _asNullableDoubleList(hourlyJson['cloud_cover']);
    final capes = _asNullableDoubleList(hourlyJson['cape']);

    return List<HourlyWeather>.generate(times.length, (index) {
      return HourlyWeather(
        time: DateTime.parse(times[index]),
        temperature: _valueAt(temperatures, index),
        humidity: _valueAt(humidities, index),
        precipitation: _valueAt(precipitations, index),
        uvIndex: _valueAt(uvIndexes, index),
        precipitationProbability: _valueAt(precipitationProbabilities, index),
        weatherCode: _valueAt(weatherCodes, index).toInt(),
        windSpeed: _valueAt(windSpeeds, index),
        directRadiation: _valueAt(directRadiations, index),
        apparentTemperature: feltTemperatures.elementAtOrNull(index),
        windDirection: windDirections.elementAtOrNull(index),
        cloudCover: _valueAt(cloudCovers, index),
        cape: _valueAt(capes, index),
      );
    });
  }

  List<DailyWeather> _parseDaily(Map<String, dynamic>? dailyJson) {
    if (dailyJson == null) {
      return const <DailyWeather>[];
    }

    final times = (dailyJson['time'] as List<dynamic>? ?? const <dynamic>[])
        .cast<String>();
    final maxValues = _asNullableDoubleList(dailyJson['temperature_2m_max']);
    final minValues = _asNullableDoubleList(dailyJson['temperature_2m_min']);
    final precipProbMax = _asNullableDoubleList(
      dailyJson['precipitation_probability_max'],
    );

    return List<DailyWeather>.generate(times.length, (index) {
      return DailyWeather(
        date: DateTime.parse(times[index]),
        tempMax: _valueAt(maxValues, index),
        tempMin: _valueAt(minValues, index),
        precipitationProbabilityMax: _valueAt(precipProbMax, index),
      );
    });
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

  double _getCurrentPrecipitation(
    List<HourlyWeather> hourly,
    Map<String, dynamic>? current,
  ) {
    if (current case {'precipitation': final num precipitation}) {
      return precipitation.toDouble();
    }

    return _currentFromHourly(hourly, (item) => item.precipitation);
  }

  double _sumPrecipitation(List<HourlyWeather> hourly, int hoursBack) {
    final now = _truncateToHour(_now());
    final start = now.subtract(Duration(hours: hoursBack));

    return hourly
        .where((item) => item.time.isAfter(start) && !item.time.isAfter(now))
        .fold<double>(0, (sum, item) => sum + item.precipitation);
  }

  double _currentFromHourly(
    List<HourlyWeather> hourly,
    double Function(HourlyWeather weather) picker,
  ) {
    if (hourly.isEmpty) {
      return 0;
    }

    final now = _truncateToHour(_now());
    HourlyWeather? exactHour;
    HourlyWeather? closestPast;

    for (final item in hourly) {
      final itemHour = _truncateToHour(item.time);
      if (itemHour == now) {
        exactHour = item;
        break;
      }

      if (!itemHour.isAfter(now)) {
        if (closestPast == null || itemHour.isAfter(closestPast.time)) {
          closestPast = item;
        }
      }
    }

    return picker(exactHour ?? closestPast ?? hourly.last);
  }

  double _currentValue({
    required Map<String, dynamic>? current,
    required List<HourlyWeather> hourly,
    required String currentKey,
    required double Function(HourlyWeather weather) fallback,
  }) {
    final value = current?[currentKey];
    if (value is num) {
      return value.toDouble();
    }

    return _currentFromHourly(hourly, fallback);
  }

  double? _optionalValue(Map<String, dynamic>? current, String key) {
    final value = current?[key];
    return value is num ? value.toDouble() : null;
  }

  double _todayValue(
    List<DailyWeather> daily,
    double Function(DailyWeather weather) picker,
  ) {
    if (daily.isEmpty) {
      return 0;
    }

    // La liste commence par les jours passés.
    final now = _now();
    final today = daily.where(
      (item) =>
          item.date.year == now.year &&
          item.date.month == now.month &&
          item.date.day == now.day,
    );
    return picker(today.isEmpty ? daily.first : today.first);
  }

  DateTime _truncateToHour(DateTime dateTime) {
    return DateTime(dateTime.year, dateTime.month, dateTime.day, dateTime.hour);
  }
}
