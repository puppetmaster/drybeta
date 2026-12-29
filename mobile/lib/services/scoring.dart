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

export 'package:meteogrimpe_app/services/scoring/score_result.dart';

/// Note des conditions de grimpe (CCS). Méthode : docs/DryBeta_Methode_Calcul.md.
class ScoringService {
  ScoringService({
    this.profile = ClimberProfile.intermediate,
    SolarCalculator solarCalculator = const SolarCalculator(),
  }) : _solar = solarCalculator;

  final ClimberProfile profile;
  final SolarCalculator _solar;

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
  static const double _rainPenalty = 4;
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

    final average = weights.average(rdi: rdi, fi: fi, ci: ci, si: si);
    final ceilings = profile.weights.ceilings(rdi: rdi, fi: fi, ci: ci, si: si);
    final ceilingCriterion = _lowest(ceilings);
    final ceiling = ceilings[ceilingCriterion]!;
    final rainPenalty = isRaining ? _rainPenalty : 0.0;
    final isWet = isRaining || state.isWet;
    double? wetCap;
    if (isWet) {
      final hours = state.hoursToDry;
      final isLong = isRaining || hours == null || hours > _longDryingHours;
      wetCap = isLong ? _soakedCap : _wetCap;
    }

    var ccs = math.min(average, ceiling) - rainPenalty;
    if (wetCap != null) ccs = math.min(ccs, wetCap);
    if (thunderstormAlert) ccs = 0;
    ccs = clampScore(ccs);

    final rating = thunderstormAlert
        ? 'dangerous'
        : isWet
        ? 'wet'
        : ratingFromScore(ccs);
    final dayFactor = daytimeFactor(date);
    ccs *= dayFactor;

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
      calculation: ScoreCalculation(
        average: average,
        ceiling: ceiling,
        ceilingCriterion: ceilingCriterion,
        rainPenalty: rainPenalty,
        wetCap: wetCap,
        dayFactor: dayFactor,
      ),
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
