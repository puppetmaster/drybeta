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
    this.dryAt,
    this.hoursToDry = 0,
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

  /// Heure estimée où le rocher sera sec ; null s'il ne l'est pas avant la fin
  /// des prévisions.
  final DateTime? dryAt;

  /// Heures d'attente avant un rocher sec (0 : déjà sec) ; null si inconnu.
  final double? hoursToDry;
}

/// État de séchage du rocher à une heure donnée.
class DryingState {
  const DryingState({required this.waterMm, this.dryAt, this.hoursToDry});

  /// Rien dans les données : rocher supposé sec.
  static const DryingState dry = DryingState(waterMm: 0, hoursToDry: 0);

  final double waterMm;
  final DateTime? dryAt;
  final double? hoursToDry;

  /// Une heure de tolérance : la prévision n'est pas plus précise.
  bool get isWet => hoursToDry == null || hoursToDry! > 1;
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

  // Premier réglage, à confronter à ce qu'on constate en falaise.
  static const double _rainThresholdMm = 0.1;
  static const double _soakedMm = 20; // au-delà, l'eau ruisselle
  static const double _dryMm = 0.1; // eau restante : rocher sec
  static const double _shadeDryingShare = 0.4; // séchage sans soleil
  static const double _fullSunRadiation = 200; // W/m² : séchage entier
  static const double _dryingTimeConstantHours = 8;
  static const double _worstCriterionMargin = 2;
  static const double _wetCap = 4;
  static const double _soakedCap = 2;
  static const double _longDryingHours = 4;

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

  /// Suit l'eau restée sur le rocher, heure par heure : la pluie s'ajoute,
  /// l'évaporation (roche, inclinaison, orientation, air, vent, soleil) retire.
  List<DryingState> dryingTimeline(List<HourlyWeather> hourly, Site site) {
    final siteFactor =
        kOrientation(site.primaryAzimuth) *
        kInclination(site.wallAngle) /
        (_rockFactors[site.rockType] ?? 1.0);

    var remaining = 0.0;
    final water = <double>[
      for (final hour in hourly)
        remaining = math.max(
          0,
          math.min(_soakedMm, remaining + hour.precipitation) -
              _hourlyEvaporation(hour) * siteFactor,
        ),
    ];

    DateTime? dryAt;
    final states = List<DryingState>.filled(hourly.length, DryingState.dry);
    for (var i = hourly.length - 1; i >= 0; i--) {
      if (water[i] <= _dryMm) {
        dryAt = hourly[i].time;
      }
      states[i] = DryingState(
        waterMm: water[i],
        dryAt: dryAt,
        hoursToDry: dryAt == null
            ? null
            : dryAt.difference(hourly[i].time).inMinutes / 60,
      );
    }
    return states;
  }

  DryingState dryingAt(WeatherData w, Site site, DateTime date) {
    return _stateAt(w.hourly, dryingTimeline(w.hourly, site), date);
  }

  DryingState _stateAt(
    List<HourlyWeather> hourly,
    List<DryingState> timeline,
    DateTime date,
  ) {
    final index = hourly.lastIndexWhere((item) => !item.time.isAfter(date));
    return index < 0 ? DryingState.dry : timeline[index];
  }

  double _hourlyEvaporation(HourlyWeather hour) {
    final sun = (hour.directRadiation / _fullSunRadiation).clamp(0.0, 1.0);
    return evaporationRate(
          hour.temperature,
          dewPoint(hour.temperature, hour.humidity),
          hour.windSpeed,
        ) *
        (_shadeDryingShare + (1 - _shadeDryingShare) * sun);
  }

  double computeRDI(WeatherData w, Site site, {DateTime? date}) {
    return _scoreDryness(w, dryingAt(w, site, date ?? _now()));
  }

  double _scoreDryness(WeatherData w, DryingState drying) {
    final hours = drying.hoursToDry;
    if (_isRaining(w) || hours == null) {
      return 0;
    }
    return _clampScore(10 * math.exp(-hours / _dryingTimeConstantHours));
  }

  bool _isRaining(WeatherData w) => w.currentPrecipitation > _rainThresholdMm;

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

    // Le rocher suit l'air avec quelques heures de retard.
    return _thermalInertiaAdjusted(
          weather,
          date,
          (sample) => sample.temperature,
        ) +
        heatingDelta -
        coolingDelta;
  }

  /// La vapeur d'eau se dépose quand le rocher est plus froid que le point de
  /// rosée ; un air humide seul ne suffit pas.
  bool hasCondensation(WeatherData w, Site site, DateTime date) {
    return estimateRockTemperature(w, site, date) <=
        dewPoint(w.temperature, w.humidity);
  }

  double effectiveWallRadiation(WeatherData weather, Site site, DateTime date) {
    return _thermalInertiaAdjusted(
      weather,
      date,
      (sample) =>
          sample.directRadiation * wallSunExposureFactor(site, sample.time),
    );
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
    if (_isRaining(w)) {
      return 0.5;
    }

    final evaluationDate = date ?? _now();
    var tempScore = scoreFrictionTemp(
      estimateRockTemperature(w, site, evaluationDate),
    );
    var humidityScore = scoreFrictionHumidity(w.humidity);

    if (hasCondensation(w, site, evaluationDate)) {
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
    return _compute(w, site, date, dryingAt(w, site, date));
  }

  CCSResult _compute(
    WeatherData w,
    Site site,
    DateTime date,
    DryingState drying,
  ) {
    final sunHours = _solarCalculator.wallSunHours(
      site.primaryAzimuth,
      site.latitude,
      site.longitude,
      date,
    );

    final rdi = _scoreDryness(w, drying);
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
        dryAt: drying.dryAt,
        hoursToDry: drying.hoursToDry,
      );
    }

    var ccs = rdi * 0.35 + fi * 0.30 + ci * 0.20 + si * 0.15;
    // Une moyenne rattraperait un critère rédhibitoire : il plafonne la note.
    ccs = math.min(
      ccs,
      <double>[rdi, fi, ci, si].reduce(math.min) + _worstCriterionMargin,
    );

    final isRaining = _isRaining(w);
    final isWet = isRaining || drying.isWet;
    if (isRaining) {
      ccs = math.max(0, ccs - 4.0);
    }
    if (isWet) {
      final hours = drying.hoursToDry;
      final isLong = isRaining || hours == null || hours > _longDryingHours;
      ccs = math.min(ccs, isLong ? _soakedCap : _wetCap);
    }
    final rating = isWet ? 'wet' : ratingFromScore(ccs);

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
        isRaining: isRaining,
        drying: drying,
        date: date,
      ),
      evaluatedAt: date,
      dryAt: drying.dryAt,
      hoursToDry: drying.hoursToDry,
    );
  }

  List<CCSResult> computeHourly(WeatherData w, Site site) {
    final drying = dryingTimeline(w.hourly, site);
    return List<CCSResult>.generate(w.hourly.length, (index) {
      final hour = w.hourly[index];
      final hourlyWeather = WeatherData(
        temperature: hour.temperature,
        humidity: hour.humidity,
        precipitation24h: _sumHistoricalPrecipitation(w.hourly, hour.time, 24),
        currentPrecipitation: hour.precipitation,
        uvIndex: hour.uvIndex,
        windSpeed: hour.windSpeed,
        directRadiation: hour.directRadiation,
        precipitationProbability: hour.precipitationProbability,
        weatherCode: hour.weatherCode,
        tempMax: _dailyExtremesForDate(w.daily, hour.time).tempMax,
        tempMin: _dailyExtremesForDate(w.daily, hour.time).tempMin,
        daily: w.daily,
        hourly: w.hourly,
      );

      return _compute(hourlyWeather, site, hour.time, drying[index]);
    });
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
    final drying = dryingTimeline(w.hourly, site);

    for (var d = 0; d < days; d++) {
      final day = today.add(Duration(days: d));
      final dailyData = _dailyExtremesForDate(w.daily, day);

      CCSResult? best;
      double bestWindSpeed = 0;
      double bestUvIndex = 0;
      final thunderstormRisk = _hasThunderstormOnDay(w, day, now);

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

        final hourWeather = WeatherData(
          temperature: hourlyPoint.temperature,
          humidity: hourlyPoint.humidity,
          precipitation24h: _sumHistoricalPrecipitation(
            w.hourly,
            sampleTime,
            24,
          ),
          currentPrecipitation: hourlyPoint.precipitation,
          uvIndex: hourlyPoint.uvIndex,
          windSpeed: hourlyPoint.windSpeed,
          directRadiation: hourlyPoint.directRadiation,
          precipitationProbability: hourlyPoint.precipitationProbability,
          weatherCode: hourlyPoint.weatherCode,
          tempMax: dailyData.tempMax,
          tempMin: dailyData.tempMin,
          daily: w.daily,
          hourly: w.hourly,
        );

        final result = _compute(
          hourWeather,
          site,
          sampleTime,
          _stateAt(w.hourly, drying, sampleTime),
        );
        if (best == null || result.ccs > best.ccs) {
          best = result;
          bestWindSpeed = hourlyPoint.windSpeed;
          bestUvIndex = hourlyPoint.uvIndex;
        }
      }

      results.add(
        DailyForecastResult(
          date: day,
          ccs: thunderstormRisk ? 0 : best?.ccs ?? 0,
          rating: thunderstormRisk ? 'dangerous' : best?.rating ?? 'poor',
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
          item.isThunderstorm,
    );

    return hourlyRisk || weather.isThunderstorm;
  }

  /// Orage aux heures de grimpe (7 h – 20 h) de [day], heures passées exclues.
  bool _hasThunderstormOnDay(WeatherData weather, DateTime day, DateTime now) {
    final currentHour = DateTime(now.year, now.month, now.day, now.hour);
    return weather.hourly.any(
      (item) =>
          item.isThunderstorm &&
          _sameDay(item.time, day) &&
          _daytimeFactor(item.time) == 1.0 &&
          !item.time.isBefore(currentHour),
    );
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
    required bool isRaining,
    required DryingState drying,
    required DateTime date,
  }) {
    if (isRaining) {
      return '🌧️ IL PLEUT ACTUELLEMENT : grimpe fortement déconseillée';
    }
    if (drying.isWet) {
      return '💧 Rocher mouillé : ${dryingLabel(drying.dryAt, date)}';
    }

    final label = getRatingText(rating);
    if (limitingFactor.isEmpty) {
      return '$label : conditions globalement favorables.';
    }
    return '$label : facteur limitant principal = $limitingFactor.';
  }

  /// « sec vers 16 h », « sec vers mer. 9, 11 h » ou « pas sec avant … ».
  String dryingLabel(DateTime? dryAt, DateTime from) {
    if (dryAt == null) {
      return 'pas sec avant la fin des prévisions';
    }
    if (_sameDay(dryAt, from)) {
      return 'sec vers ${dryAt.hour} h';
    }
    const days = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];
    return 'sec vers ${days[dryAt.weekday - 1]} ${dryAt.day}, ${dryAt.hour} h';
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

  /// Moyenne de [value] sur les dernières heures, les plus récentes pesant
  /// davantage : c'est l'inertie thermique du rocher.
  double _thermalInertiaAdjusted(
    WeatherData weather,
    DateTime date,
    double Function(HourlyWeather sample) value,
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
          weatherCode: weather.weatherCode,
          windSpeed: weather.windSpeed,
          directRadiation: weather.directRadiation,
        ),
      );
    }

    var weightedSum = 0.0;
    var totalWeight = 0.0;

    for (final sample in samples) {
      final ageHours = reference.difference(sample.time).inMinutes / 60;
      if (ageHours < 0) {
        continue;
      }

      final weight = math.exp(-math.ln2 * ageHours / _thermalHalfLifeHours);
      weightedSum += value(sample) * weight;
      totalWeight += weight;
    }

    return weightedSum / totalWeight;
  }

  double _round1(double value) => (value * 10).roundToDouble() / 10;
}
