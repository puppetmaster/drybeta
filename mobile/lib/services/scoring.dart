import 'dart:math' as math;

import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/solar_calculator.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:meteogrimpe_app/utils/app_utils.dart';

class CCSResult {
  const CCSResult({
    required this.ccs,
    required this.rdi,
    required this.fi,
    required this.ci,
    required this.si,
    required this.rating,
    required this.thunderstormAlert,
    required this.limitingFactor,
    required this.summaryMessage,
    required this.evaluatedAt,
  });

  final double ccs;
  final double rdi;
  final double fi;
  final double ci;
  final double si;
  final String rating;
  final bool thunderstormAlert;
  final String limitingFactor;
  final String summaryMessage;
  final DateTime evaluatedAt;
}

class DailyForecastResult {
  const DailyForecastResult({
    required this.date,
    required this.ccs,
    required this.rating,
    required this.precipProbMax,
    required this.tempMax,
    required this.tempMin,
    required this.windSpeed,
    required this.uvIndex,
    required this.thunderstormRisk,
    required this.isLowConfidence,
  });

  final DateTime date;
  final double ccs;
  final String rating;
  final double precipProbMax;
  final double tempMax;
  final double tempMin;

  /// Vent en km/h sur le meilleur créneau de la journée.
  final double windSpeed;

  /// Indice UV sur le meilleur créneau de la journée.
  final double uvIndex;
  final bool thunderstormRisk;

  /// Vrai pour J+8 et au-delà : fiabilité réduite du modèle météo.
  final bool isLowConfidence;
}

class ScoringService {
  static const double _rockHeatingPerRadiationUnit = 0.010;
  static const double _maxRockTemperatureDelta = 10.0;
  static const int _thermalMemoryHours = 4;
  static const double _thermalHalfLifeHours = 2.0;

  ScoringService({SolarCalculator? solarCalculator, DateTime Function()? now})
    : _solarCalculator = solarCalculator ?? const SolarCalculator(),
      _now = now ?? DateTime.now;

  static const Map<String, double> _rockFactors = <String, double>{
    'limestone': 1.3,
    'granite': 0.7,
    'sandstone': 1.5,
    'gneiss': 1.0,
    'basalt': 0.8,
  };

  static const Map<String, double> _exposureFactors = <String, double>{
    'sheltered': 0.4,
    'moderate': 1.0,
    'exposed': 1.5,
  };

  final SolarCalculator _solarCalculator;
  final DateTime Function() _now;

  double kInclination(double angle) {
    return 0.5 + 1.5 / (1 + math.exp(-(angle - 90) / 30));
  }

  double kOrientation(double azimuth) {
    return 1.15 + 0.65 * math.cos(_degToRad(azimuth - 180));
  }

  double dewPoint(double tempAir, double humidity) {
    final boundedHumidity = humidity.clamp(1, 100).toDouble();
    final gamma =
        math.log(boundedHumidity / 100) + 17.625 * tempAir / (243.04 + tempAir);
    return 243.04 * gamma / (17.625 - gamma);
  }

  double evaporationRate(double tempAir, double dewPointValue, double windKmh) {
    return math.max(
      0.05,
      0.15 * (tempAir - dewPointValue) * (1 + windKmh / 10),
    );
  }

  double computeRDI(WeatherData w, Site site) {
    if (w.currentPrecipitation > 0.1) {
      return 0;
    }

    final pEff = w.precipitation24h * 0.7 + w.precipitation48h * 0.3;
    if (pEff <= 0) {
      return 10;
    }

    final rockFactor = _rockFactors[site.rockType] ?? 1.0;
    final inclinationFactor = kInclination(site.wallAngle);
    final orientationFactor = kOrientation(site.primaryAzimuth);
    final dewPointValue = dewPoint(w.temperature, w.humidity);
    final evaporation = evaporationRate(
      w.temperature,
      dewPointValue,
      w.windSpeed,
    );
    final dryingTime =
        (pEff * rockFactor * (1 / inclinationFactor)) /
        (orientationFactor * evaporation);

    return _clampScore(10 * math.exp(-dryingTime / 8.0));
  }

  double wallSunExposureFactor(Site site, DateTime date) {
    final position = _solarCalculator.solarPosition(
      site.latitude,
      site.longitude,
      date,
    );

    if (position.elevation <= 0) {
      return 0;
    }

    final azimuthDelta = _angularDifference(
      position.azimuth,
      site.primaryAzimuth,
    );
    if (azimuthDelta >= 90) {
      return 0;
    }

    final azimuthFactor = math.cos(_degToRad(azimuthDelta)).clamp(0.0, 1.0);
    final elevationFactor = math
        .sin(_degToRad(position.elevation))
        .clamp(0.0, 1.0);

    return (azimuthFactor * elevationFactor).toDouble();
  }

  double rockTemperature(double tempAir, double radiation, double sunFactor) {
    final heatingDelta = (radiation * _rockHeatingPerRadiationUnit * sunFactor)
        .clamp(0.0, _maxRockTemperatureDelta)
        .toDouble();
    return tempAir + heatingDelta;
  }

  double estimateRockTemperature(
    WeatherData weather,
    Site site,
    DateTime date,
  ) {
    final effectiveRadiation = effectiveWallRadiation(weather, site, date);
    final heatingDelta = (effectiveRadiation * _rockHeatingPerRadiationUnit)
        .clamp(0.0, _maxRockTemperatureDelta)
        .toDouble();
    final coolingDelta = _estimatedCoolingDelta(weather, effectiveRadiation);

    return (weather.temperature + heatingDelta - coolingDelta)
        .clamp(
          weather.temperature - 3.0,
          weather.temperature + _maxRockTemperatureDelta,
        )
        .toDouble();
  }

  double effectiveWallRadiation(WeatherData weather, Site site, DateTime date) {
    return _thermalInertiaAdjustedRadiation(weather, site, date);
  }

  double scoreFrictionTemp(double rockTemp) {
    final sigma = rockTemp < 13 ? 12.0 : 8.0;
    return _clampScore(
      10 * math.exp(-math.pow(rockTemp - 13, 2) / (2 * math.pow(sigma, 2))),
    );
  }

  double scoreFrictionHumidity(double humidity) {
    return _clampScore(math.max(0, (90 - humidity) / 40) * 10);
  }

  double computeFI(WeatherData w, Site site, {DateTime? date}) {
    if (w.currentPrecipitation > 0.1) {
      return 0.5;
    }

    final evaluationDate = date ?? _now();
    var tempScore = scoreFrictionTemp(
      estimateRockTemperature(w, site, evaluationDate),
    );
    var humidityScore = scoreFrictionHumidity(w.humidity);
    final dewPointValue = dewPoint(w.temperature, w.humidity);

    if (w.temperature - dewPointValue < 3) {
      tempScore = math.min(tempScore, 2);
      humidityScore = math.min(humidityScore, 2);
    }

    return _clampScore(math.sqrt(tempScore * humidityScore));
  }

  double windChill(double temp, double windKmh) {
    if (temp >= 10 || windKmh <= 4.8) {
      return temp;
    }

    final factor = math.pow(windKmh, 0.16).toDouble();
    return 13.12 + 0.6215 * temp - 11.37 * factor + 0.3965 * temp * factor;
  }

  double scoreThermal(double feltTemp) {
    if (feltTemp < -10) {
      return 0;
    }
    if (feltTemp < 0) {
      return _interpolate(feltTemp, -10, 0, 1, 5);
    }
    if (feltTemp < 10) {
      return _interpolate(feltTemp, 0, 10, 5, 9);
    }
    if (feltTemp <= 22) {
      return 10;
    }
    if (feltTemp <= 30) {
      return _interpolate(feltTemp, 22, 30, 10, 6);
    }
    if (feltTemp <= 38) {
      return _interpolate(feltTemp, 30, 38, 6, 2);
    }
    return 1;
  }

  double scoreWind(double windKmh, String exposure) {
    final effectiveWind = windKmh * (_exposureFactors[exposure] ?? 1.0);

    if (effectiveWind <= 10) {
      return 10;
    }
    if (effectiveWind <= 25) {
      return _interpolate(effectiveWind, 10, 25, 10, 8);
    }
    if (effectiveWind <= 40) {
      return _interpolate(effectiveWind, 25, 40, 8, 5);
    }
    if (effectiveWind <= 60) {
      return _interpolate(effectiveWind, 40, 60, 5, 2);
    }
    if (effectiveWind <= 80) {
      return _interpolate(effectiveWind, 60, 80, 2, 0);
    }
    return 0;
  }

  double scoreSun(double sunHours, double tempAir) {
    final coldScore = math.min(10, sunHours / 6 * 10).toDouble();
    final hotScore = math.max(0, 10 - sunHours * 1.5).toDouble();

    if (tempAir <= 15) {
      return coldScore;
    }
    if (tempAir >= 25) {
      return hotScore;
    }

    final weight = (tempAir - 15) / 10;
    return _clampScore(coldScore * (1 - weight) + hotScore * weight);
  }

  double computeCI(WeatherData w, Site site, double sunHours) {
    final feltTemp = windChill(w.temperature, w.windSpeed);
    final thermal = scoreThermal(feltTemp);
    final wind = scoreWind(w.windSpeed, site.windExposure);
    final sun = scoreSun(sunHours, w.temperature);

    return _clampScore(thermal * 0.40 + wind * 0.35 + sun * 0.25);
  }

  double scoreRain(double precipProbability) {
    return _clampScore(math.max(0, 10 - precipProbability / 10));
  }

  double scoreThermalAmplitude(double tempMax, double tempMin) {
    final amplitude = tempMax - tempMin;

    if (amplitude < 8) {
      return 10;
    }
    if (amplitude < 12) {
      return _interpolate(amplitude, 8, 12, 10, 5);
    }
    if (amplitude < 15) {
      return _interpolate(amplitude, 12, 15, 5, 3);
    }
    if (amplitude < 20) {
      return _interpolate(amplitude, 15, 20, 3, 0);
    }
    return 0;
  }

  double computeSI(WeatherData w) {
    final rain = scoreRain(w.precipitationProbability);
    final amplitude = scoreThermalAmplitude(w.tempMax, w.tempMin);
    return _clampScore(rain * 0.60 + amplitude * 0.40);
  }

  CCSResult compute(WeatherData w, Site site, DateTime date) {
    final sunHours = _solarCalculator.wallSunHours(
      site.primaryAzimuth,
      site.latitude,
      site.longitude,
      date,
    );

    final rdi = computeRDI(w, site);
    final fi = computeFI(w, site, date: date);
    final ci = computeCI(w, site, sunHours);
    final si = computeSI(w);
    final thunderstormAlert = _hasThunderstormRisk(w, date);

    if (thunderstormAlert) {
      return CCSResult(
        ccs: 0,
        rdi: 0,
        fi: 0,
        ci: 0,
        si: 0,
        rating: 'dangerous',
        thunderstormAlert: true,
        limitingFactor: 'orage',
        summaryMessage: '⛔ ORAGE DÉTECTÉ — Ne pas grimper',
        evaluatedAt: date,
      );
    }

    var ccs = rdi * 0.35 + fi * 0.30 + ci * 0.20 + si * 0.15;
    var rating = ratingFromScore(ccs);

    if (w.currentPrecipitation > 0.1) {
      ccs = math.max(0, ccs - 4.0);
      rating = 'wet';
    }

    final normalizedCcs = _clampScore(ccs);
    final daytimeFactor = _daytimeFactor(date);
    final penalizedCcs = _clampScore(normalizedCcs * daytimeFactor);
    final limitingFactor = penalizedCcs < 8
        ? _limitingFactor(rdi: rdi, fi: fi, ci: ci, si: si)
        : '';

    return CCSResult(
      ccs: penalizedCcs,
      rdi: _round1(rdi),
      fi: _round1(fi),
      ci: _round1(ci),
      si: _round1(si),
      rating: rating,
      thunderstormAlert: false,
      limitingFactor: limitingFactor,
      summaryMessage: _summaryMessage(
        rating: rating,
        limitingFactor: limitingFactor,
        currentPrecipitation: w.currentPrecipitation,
      ),
      evaluatedAt: date,
    );
  }

  List<CCSResult> computeHourly(WeatherData w, Site site) {
    return w.hourly.map((hour) {
      final hourlyWeather = WeatherData(
        temperature: hour.temperature,
        humidity: hour.humidity,
        precipitation24h: _sumHistoricalPrecipitation(w.hourly, hour.time, 24),
        precipitation48h:
            _sumHistoricalPrecipitation(w.hourly, hour.time, 48) -
            _sumHistoricalPrecipitation(w.hourly, hour.time, 24),
        currentPrecipitation: hour.precipitation,
        uvIndex: hour.uvIndex,
        windSpeed: hour.windSpeed,
        directRadiation: hour.directRadiation,
        precipitationProbability: hour.precipitationProbability,
        thunderstormProbability: hour.thunderstormProbability,
        tempMax: _dailyExtremesForDate(w.daily, hour.time).tempMax,
        tempMin: _dailyExtremesForDate(w.daily, hour.time).tempMin,
        daily: w.daily,
        hourly: w.hourly,
      );

      return compute(hourlyWeather, site, hour.time);
    }).toList();
  }

  /// Retourne le meilleur score CCS par jour sur [days] jours à partir d'aujourd'hui.
  /// Évalue 4 créneaux représentatifs (10h, 12h, 14h, 16h) par jour.
  List<DailyForecastResult> computeDailyForecast(
    WeatherData w,
    Site site,
    int days,
  ) {
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);
    final results = <DailyForecastResult>[];

    for (var d = 0; d < days; d++) {
      final day = today.add(Duration(days: d));
      final dailyData = _dailyExtremesForDate(w.daily, day);

      double bestCCS = 0;
      String bestRating = 'poor';
      double bestWindSpeed = 0;
      double bestUvIndex = 0;
      bool thunderstormRisk = false;

      for (final targetHour in const [10, 12, 14, 16]) {
        final sampleTime = DateTime(day.year, day.month, day.day, targetHour);

        HourlyWeather? hourlyPoint;
        for (final h in w.hourly) {
          if (_sameDay(h.time, day) && h.time.hour == targetHour) {
            hourlyPoint = h;
            break;
          }
        }

        if (hourlyPoint == null) continue;

        if (hourlyPoint.thunderstormProbability > 30) {
          thunderstormRisk = true;
        }

        final hourWeather = WeatherData(
          temperature: hourlyPoint.temperature,
          humidity: hourlyPoint.humidity,
          precipitation24h: _sumHistoricalPrecipitation(
            w.hourly,
            sampleTime,
            24,
          ),
          precipitation48h:
              _sumHistoricalPrecipitation(w.hourly, sampleTime, 48) -
              _sumHistoricalPrecipitation(w.hourly, sampleTime, 24),
          currentPrecipitation: hourlyPoint.precipitation,
          uvIndex: hourlyPoint.uvIndex,
          windSpeed: hourlyPoint.windSpeed,
          directRadiation: hourlyPoint.directRadiation,
          precipitationProbability: hourlyPoint.precipitationProbability,
          thunderstormProbability: hourlyPoint.thunderstormProbability,
          tempMax: dailyData.tempMax,
          tempMin: dailyData.tempMin,
          daily: w.daily,
          hourly: w.hourly,
        );

        final result = compute(hourWeather, site, sampleTime);
        if (result.ccs > bestCCS) {
          bestCCS = result.ccs;
          bestRating = result.rating;
          bestWindSpeed = hourlyPoint.windSpeed;
          bestUvIndex = hourlyPoint.uvIndex;
        }
      }

      if (thunderstormRisk) {
        bestCCS = 0;
        bestRating = 'dangerous';
      }

      results.add(
        DailyForecastResult(
          date: day,
          ccs: bestCCS,
          rating: bestRating,
          precipProbMax: dailyData.precipitationProbabilityMax,
          tempMax: dailyData.tempMax,
          tempMin: dailyData.tempMin,
          windSpeed: bestWindSpeed,
          uvIndex: bestUvIndex,
          thunderstormRisk: thunderstormRisk,
          isLowConfidence: d >= 7,
        ),
      );
    }

    return results;
  }

  bool _hasThunderstormRisk(WeatherData weather, DateTime date) {
    final start = DateTime(date.year, date.month, date.day, date.hour);
    final end = start.add(const Duration(hours: 6));

    final hourlyRisk = weather.hourly.any(
      (item) =>
          !item.time.isBefore(start) &&
          !item.time.isAfter(end) &&
          item.thunderstormProbability > 30,
    );

    return hourlyRisk || weather.thunderstormProbability > 30;
  }

  String _limitingFactor({
    required double rdi,
    required double fi,
    required double ci,
    required double si,
  }) {
    final factors = <String, double>{'RDI': rdi, 'FI': fi, 'CI': ci, 'SI': si};

    final sorted = factors.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return sorted.first.key;
  }

  String _summaryMessage({
    required String rating,
    required String limitingFactor,
    required double currentPrecipitation,
  }) {
    if (currentPrecipitation > 0.1) {
      return '🌧️ IL PLEUT ACTUELLEMENT : grimpe fortement déconseillée';
    }

    final label = getRatingText(rating);
    if (limitingFactor.isEmpty) {
      return '$label : conditions globalement favorables.';
    }
    return '$label : facteur limitant principal = $limitingFactor.';
  }

  double _sumHistoricalPrecipitation(
    List<HourlyWeather> hourly,
    DateTime reference,
    int hours,
  ) {
    final start = reference.subtract(Duration(hours: hours));
    return hourly
        .where(
          (item) => item.time.isAfter(start) && !item.time.isAfter(reference),
        )
        .fold<double>(0, (sum, item) => sum + item.precipitation);
  }

  double _interpolate(
    double value,
    double fromX,
    double toX,
    double fromY,
    double toY,
  ) {
    if (value <= fromX) {
      return fromY;
    }
    if (value >= toX) {
      return toY;
    }
    final ratio = (value - fromX) / (toX - fromX);
    return fromY + (toY - fromY) * ratio;
  }

  double _clampScore(double value) => value.clamp(0, 10).toDouble();

  // Facteur jour : 1.0 entre 7h et 20h, 0.5 aux heures crépusculaires (6h, 21h), 0.0 la nuit.
  double _daytimeFactor(DateTime date) {
    final h = date.hour;
    if (h >= 7 && h <= 20) return 1.0;
    if (h == 6 || h == 21) return 0.5;
    return 0.0;
  }

  double _degToRad(double degrees) => degrees * math.pi / 180;

  double _angularDifference(double a, double b) {
    final diff = (a - b).abs() % 360;
    return diff > 180 ? 360 - diff : diff;
  }

  double _estimatedCoolingDelta(
    WeatherData weather,
    double effectiveRadiation,
  ) {
    final radiationShield = (effectiveRadiation / 250).clamp(0.0, 1.0);
    final drynessFactor = ((100 - weather.humidity) / 100).clamp(0.0, 1.0);
    final windFactor = (weather.windSpeed / 25).clamp(0.0, 1.0);
    final coolingPotential =
        0.6 +
        drynessFactor * 1.0 +
        windFactor * 0.8 +
        weather.currentPrecipitation * 0.3;

    return (coolingPotential * (1 - radiationShield))
        .clamp(0.0, 3.0)
        .toDouble();
  }

  DailyWeather _dailyExtremesForDate(List<DailyWeather> daily, DateTime date) {
    if (daily.isEmpty) {
      return DailyWeather(date: DateTime(1970), tempMax: 0, tempMin: 0);
    }

    for (final item in daily) {
      if (_sameDay(item.date, date)) {
        return item;
      }
    }

    return daily.first;
  }

  bool _sameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  double _thermalInertiaAdjustedRadiation(
    WeatherData weather,
    Site site,
    DateTime date,
  ) {
    final reference = DateTime(date.year, date.month, date.day, date.hour);
    final samples = weather.hourly.where((item) {
      final sampleTime = DateTime(
        item.time.year,
        item.time.month,
        item.time.day,
        item.time.hour,
      );
      final diffHours = reference.difference(sampleTime).inHours;
      return diffHours >= 0 && diffHours <= _thermalMemoryHours;
    }).toList();

    final hasCurrentHourSample = samples.any((item) {
      final sampleTime = DateTime(
        item.time.year,
        item.time.month,
        item.time.day,
        item.time.hour,
      );
      return sampleTime == reference;
    });

    if (!hasCurrentHourSample) {
      samples.add(
        HourlyWeather(
          time: reference,
          temperature: weather.temperature,
          humidity: weather.humidity,
          precipitation: weather.currentPrecipitation,
          uvIndex: weather.uvIndex,
          precipitationProbability: weather.precipitationProbability,
          thunderstormProbability: weather.thunderstormProbability,
          windSpeed: weather.windSpeed,
          directRadiation: weather.directRadiation,
        ),
      );
    }

    if (samples.isEmpty) {
      return weather.directRadiation * wallSunExposureFactor(site, reference);
    }

    var weightedRadiation = 0.0;
    var totalWeight = 0.0;

    for (final sample in samples) {
      final ageHours = reference.difference(sample.time).inMinutes / 60;
      if (ageHours < 0) {
        continue;
      }

      final weight = math.exp(-math.ln2 * ageHours / _thermalHalfLifeHours);
      final sunFactor = wallSunExposureFactor(site, sample.time);
      weightedRadiation += sample.directRadiation * sunFactor * weight;
      totalWeight += weight;
    }

    if (totalWeight <= 0) {
      return 0;
    }

    return weightedRadiation / totalWeight;
  }

  double _round1(double value) => (value * 10).roundToDouble() / 10;
}
