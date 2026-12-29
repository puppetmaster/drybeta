import 'dart:math' as math;

import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/scoring/advice.dart';
import 'package:meteogrimpe_app/services/scoring/ci_calculator.dart';
import 'package:meteogrimpe_app/services/scoring/fi_calculator.dart';
import 'package:meteogrimpe_app/services/scoring/geometry_score.dart';
import 'package:meteogrimpe_app/services/scoring/hydric_memory.dart';
import 'package:meteogrimpe_app/services/scoring/rdi_calculator.dart';
import 'package:meteogrimpe_app/services/scoring/score_result.dart';
import 'package:meteogrimpe_app/services/scoring/scoring_math.dart';
import 'package:meteogrimpe_app/services/scoring/season_service.dart';
import 'package:meteogrimpe_app/services/scoring/si_calculator.dart';
import 'package:meteogrimpe_app/services/solar_calculator.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:meteogrimpe_app/utils/app_utils.dart';
import 'package:meteogrimpe_app/utils/site_time.dart';

export 'package:meteogrimpe_app/services/scoring/score_result.dart';

/// Note des conditions de grimpe (CCS). Méthode : docs/DryBeta_Methode_Calcul.md.
class ScoringService {
  ScoringService({
    this.profile = ClimberProfile.intermediate,
    SolarCalculator solarCalculator = const SolarCalculator(),
    DateTime Function()? now,
  }) : _solar = solarCalculator,
       _now = now ?? siteNow;

  final ClimberProfile profile;
  final SolarCalculator _solar;
  final DateTime Function() _now;

  /// Note des conditions actuelles.
  CCSResult compute(WeatherData w, Site site, DateTime date) {
    final hour = DateTime(date.year, date.month, date.day, date.hour);
    return _Evaluator(w, site, profile, _solar).evaluate(
      w.currentAt(hour),
      w.hourly.lastIndexWhere((item) => !item.time.isAfter(date)),
      date,
    );
  }

  /// Note de chaque heure de [WeatherData.hourly], dans le même ordre.
  List<CCSResult> computeHourly(WeatherData w, Site site) {
    final evaluator = _Evaluator(w, site, profile, _solar);
    return <CCSResult>[
      for (var i = 0; i < w.hourly.length; i++)
        evaluator.evaluate(w.hourly[i], i, w.hourly[i].time),
    ];
  }

  /// Meilleure note par jour sur [days] jours à partir d'aujourd'hui, parmi
  /// 4 créneaux (10 h, 12 h, 14 h, 16 h).
  List<DailyForecastResult> computeDailyForecast(
    WeatherData w,
    Site site,
    int days,
  ) {
    final now = _now();
    final evaluator = _Evaluator(w, site, profile, _solar);
    final results = <DailyForecastResult>[];

    for (var d = 0; d < days; d++) {
      final day = DateTime(now.year, now.month, now.day + d);
      final daily = _dailyFor(w.daily, day);
      final thunderstormRisk = _hasThunderstormOnDay(w, day, now);

      CCSResult? best;
      HourlyWeather? bestHour;
      for (var i = 0; i < w.hourly.length; i++) {
        final hour = w.hourly[i];
        if (!_sameDay(hour.time, day) ||
            !const [10, 12, 14, 16].contains(hour.time.hour)) {
          continue;
        }
        final result = evaluator.evaluate(hour, i, hour.time);
        if (best == null || result.ccs > best.ccs) {
          best = result;
          bestHour = hour;
        }
      }

      results.add(
        DailyForecastResult(
          date: day,
          ccs: thunderstormRisk ? 0 : best?.ccs ?? 0,
          rating: thunderstormRisk ? 'dangerous' : best?.rating ?? 'poor',
          precipProbMax: daily?.precipitationProbabilityMax ?? 0,
          tempMax: daily?.tempMax ?? 0,
          tempMin: daily?.tempMin ?? 0,
          windSpeed: bestHour?.windSpeed ?? 0,
          uvIndex: bestHour?.uvIndex ?? 0,
          thunderstormRisk: thunderstormRisk,
          isLowConfidence: d >= 7,
        ),
      );
    }

    return results;
  }

  /// Meilleur créneau de jour dans les 24 h après [from], à une demi-note près ;
  /// null si aucune heure n'atteint « Acceptable ».
  ClimbingWindow? bestWindow(List<CCSResult> hourly, DateTime from) {
    final start = DateTime(from.year, from.month, from.day, from.hour);
    final end = start.add(const Duration(hours: 24));
    final hours = <CCSResult>[
      for (final r in hourly)
        if (!r.evaluatedAt.isBefore(start) &&
            r.evaluatedAt.isBefore(end) &&
            daytimeFactor(r.evaluatedAt) == 1)
          r,
    ];
    if (hours.isEmpty) return null;

    var top = 0;
    for (var i = 1; i < hours.length; i++) {
      if (hours[i].ccs > hours[top].ccs) top = i;
    }
    final best = hours[top].ccs;
    if (best < 4) return null;

    bool near(int i, int neighbour) =>
        hours[i].ccs >= best - 0.5 &&
        hours[i].evaluatedAt
                .difference(hours[neighbour].evaluatedAt)
                .inHours
                .abs() ==
            1;
    var first = top;
    var last = top;
    while (first > 0 && near(first - 1, first)) {
      first--;
    }
    while (last < hours.length - 1 && near(last + 1, last)) {
      last++;
    }
    return ClimbingWindow(
      start: hours[first].evaluatedAt,
      end: hours[last].evaluatedAt.add(const Duration(hours: 1)),
      ccs: best,
    );
  }

  /// Orage aux heures de grimpe (7 h – 20 h) de [day], heures passées exclues.
  bool _hasThunderstormOnDay(WeatherData weather, DateTime day, DateTime now) {
    final currentHour = DateTime(now.year, now.month, now.day, now.hour);
    return weather.hourly.any(
      (item) =>
          item.isThunderstorm &&
          _sameDay(item.time, day) &&
          daytimeFactor(item.time) == 1.0 &&
          !item.time.isBefore(currentHour),
    );
  }

  DailyWeather? _dailyFor(List<DailyWeather> daily, DateTime date) {
    for (final item in daily) {
      if (_sameDay(item.date, date)) return item;
    }
    return null;
  }
}

/// 1 entre 7 h et 20 h, 0,5 à 6 h et 21 h, 0 la nuit.
double daytimeFactor(DateTime date) {
  final h = date.hour;
  if (h >= 7 && h <= 20) return 1.0;
  if (h == 6 || h == 21) return 0.5;
  return 0.0;
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Calcul pour un site et une prévision : le séchage et le soleil, communs à
/// toutes les heures, ne sont calculés qu'une fois.
class _Evaluator {
  _Evaluator(this.weather, this.site, this.profile, SolarCalculator solar)
    : geometry = GeometryScore(site, solar: solar) {
    drying = HydricMemory.timeline(
      weather.hourly,
      rockType: site.rockType,
      dryingEfficiency: geometry.dryingEfficiency,
    );
  }

  static const double _rainThresholdMm = 0.1;
  static const int _thermalMemoryHours = 4;
  static const int _thunderstormHorizonHours = 6;
  static const double _wetCap = 4;
  static const double _soakedCap = 2;
  static const double _longDryingHours = 4;

  final WeatherData weather;
  final Site site;
  final ClimberProfile profile;
  final GeometryScore geometry;
  late final List<DryingState> drying;
  final Map<DateTime, double> _sunHoursByDay = <DateTime, double>{};

  /// [index] : place de l'heure dans la prévision, ou -1 si elle n'y est pas.
  CCSResult evaluate(HourlyWeather hour, int index, DateTime date) {
    final season = const SeasonService().adjustmentFor(date);
    final weights = profile.weights.forSeason(season);
    final state = index < 0 ? DryingState.dry : drying[index];
    final isRaining = hour.precipitation > _rainThresholdMm;

    final rockTemperature = rockSurfaceTemperature(
      laggedAirTemperature: _lagged(hour, index, (h) => h.temperature),
      laggedWallRadiation: _lagged(
        hour,
        index,
        (h) => h.directRadiation * geometry.sunExposure(h.time),
      ),
      humidity: hour.humidity,
      windSpeed: hour.windSpeed,
      precipitation: hour.precipitation,
    );
    final dew = dewPoint(hour.temperature, hour.humidity);
    final hasCondensation = rockTemperature <= dew;

    final sunHours = _sunHours(date);
    final felt =
        hour.apparentTemperature ?? windChill(hour.temperature, hour.windSpeed);
    final comfort = ComfortScore(
      thermal: thermalScore(felt, profile, season),
      wind: windScore(
        hour.windSpeed,
        site.windExposure,
        geometry.windEffect(hour.windDirection),
      ),
      sun: sunScore(
        sunHours: sunHours,
        tempAir: hour.temperature,
        uvIndex: hour.uvIndex,
        sunlitShare: geometry.sunlitShare(hour.time),
        season: season,
      ),
    );
    final next = <HourlyWeather>[
      hour,
      if (index >= 0) ...weather.hourly.skip(index + 1).take(23),
    ];
    final stability = computeSI(next);

    final rdi = computeRDI(state, isRaining: isRaining);
    final fi = computeFI(
      rockTemperature: rockTemperature,
      humidity: hour.humidity,
      hasCondensation: hasCondensation,
      isRaining: isRaining,
      rockType: site.rockType,
      season: season,
    );
    final ci = comfort.total;
    final si = stability.total;

    final horizon = hour.time.add(
      const Duration(hours: _thunderstormHorizonHours),
    );
    final thunderstormAlert = next.any(
      (h) => h.isThunderstorm && !h.time.isAfter(horizon),
    );

    var ccs = math.min(
      weights.average(rdi: rdi, fi: fi, ci: ci, si: si),
      profile.weights.ceiling(rdi: rdi, fi: fi, ci: ci, si: si),
    );
    final isWet = isRaining || state.isWet;
    if (isRaining) ccs -= 4;
    if (isWet) {
      final hours = state.hoursToDry;
      final isLong = isRaining || hours == null || hours > _longDryingHours;
      ccs = math.min(ccs, isLong ? _soakedCap : _wetCap);
    }
    if (thunderstormAlert) ccs = 0;
    ccs = clampScore(ccs);

    final rating = thunderstormAlert
        ? 'dangerous'
        : isWet
        ? 'wet'
        : ratingFromScore(ccs);
    ccs *= daytimeFactor(date);

    final limitingFactor = thunderstormAlert
        ? 'orage'
        : ccs < 8
        ? _lowest(<String, double>{'RDI': rdi, 'FI': fi, 'CI': ci, 'SI': si})
        : '';

    return CCSResult(
      ccs: ccs,
      rdi: _round1(rdi),
      fi: _round1(fi),
      ci: _round1(ci),
      si: _round1(si),
      rating: rating,
      thunderstormAlert: thunderstormAlert,
      limitingFactor: limitingFactor,
      summaryMessage: _summary(
        rating: rating,
        limitingFactor: limitingFactor,
        thunderstormAlert: thunderstormAlert,
        isRaining: isRaining,
        drying: state,
        date: date,
      ),
      advice: adviceFor(
        profile: profile,
        season: season,
        date: date,
        drying: state,
        stormAt: stability.stormAt,
        thunderstormAlert: thunderstormAlert,
        isRaining: isRaining,
        hasCondensation: hasCondensation,
        limitingFactor: limitingFactor,
        rockTemperature: rockTemperature,
        temperature: hour.temperature,
        rockType: site.rockType,
      ),
      evaluatedAt: date,
      profile: profile,
      season: season.season,
      weights: weights,
      drying: state,
      rockTemperature: rockTemperature,
      dewPoint: dew,
      hasCondensation: hasCondensation,
      feltTemperature: felt,
      sunHours: sunHours,
      comfort: comfort,
      stability: stability,
    );
  }

  /// Inertie du rocher : moyenne sur l'heure évaluée et les 4 précédentes, les
  /// plus récentes pesant davantage.
  double _lagged(
    HourlyWeather hour,
    int index,
    double Function(HourlyWeather hour) value,
  ) {
    final halfLife = rockThermalHalfLife[site.rockType] ?? 2.0;
    var sum = value(hour);
    var total = 1.0;
    for (var i = index; i >= 0; i--) {
      final past = weather.hourly[i];
      final age = hour.time.difference(past.time).inHours;
      if (age <= 0) continue;
      if (age > _thermalMemoryHours) break;
      final weight = math.pow(0.5, age / halfLife);
      sum += value(past) * weight;
      total += weight;
    }
    return sum / total;
  }

  double _sunHours(DateTime date) {
    final day = DateTime(date.year, date.month, date.day);
    return _sunHoursByDay.putIfAbsent(day, () {
      var hours = 0.0;
      for (final h in weather.hourly) {
        if (!_sameDay(h.time, day)) continue;
        hours +=
            geometry.sunlitShare(h.time.add(const Duration(minutes: 30))) *
            (1 - h.cloudCover / 100);
      }
      return hours;
    });
  }

  String _summary({
    required String rating,
    required String limitingFactor,
    required bool thunderstormAlert,
    required bool isRaining,
    required DryingState drying,
    required DateTime date,
  }) {
    if (thunderstormAlert) return '⛔ ORAGE DÉTECTÉ — Ne pas grimper';
    if (isRaining) {
      return '🌧️ IL PLEUT ACTUELLEMENT : grimpe fortement déconseillée';
    }
    if (drying.isWet) return '💧 Rocher mouillé : ${dryingLabel(drying, date)}';

    final label = getRatingText(rating);
    return limitingFactor.isEmpty
        ? '$label : conditions globalement favorables.'
        : '$label : ce qui limite la note, ${criterionLabels[limitingFactor]}.';
  }

  String _lowest(Map<String, double> scores) =>
      scores.entries.reduce((a, b) => b.value < a.value ? b : a).key;

  double _round1(double value) => (value * 10).roundToDouble() / 10;
}
