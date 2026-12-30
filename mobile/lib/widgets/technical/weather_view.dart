import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/scoring.dart';
import 'package:meteogrimpe_app/services/scoring/ci_calculator.dart';
import 'package:meteogrimpe_app/services/scoring/scoring_math.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/utils/format.dart';
import 'package:meteogrimpe_app/widgets/hour_slider.dart';
import 'package:meteogrimpe_app/widgets/technical/chart_panel.dart';

/// La journée heure par heure : tous les graphiques partagent un curseur.
class WeatherView extends StatelessWidget {
  const WeatherView({
    required this.hours,
    required this.hour,
    required this.onHour,
    this.scores,
    super.key,
  });

  /// Les 24 heures de la journée.
  final List<HourlyWeather> hours;

  /// Ce que ces heures donnent sur une falaise ; null loin d'un site.
  final List<CCSResult>? scores;
  final int hour;
  final ValueChanged<int> onHour;

  static const double _fullSun = 800;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    final w = hours[hour];
    final s = scores?[hour];
    List<double> values(double Function(HourlyWeather h) pick) => [
      for (final h in hours) pick(h),
    ];

    final air = values((h) => h.temperature);
    // sans falaise, le ressenti prend la place du rocher
    final second = [
      if (scores case final scores?)
        for (final s in scores) s.rockTemperature
      else
        ...values(_felt),
    ];
    final dew = values((h) => dewPoint(h.temperature, h.humidity));
    final all = [...air, ...second, ...dew];
    final low = (all.reduce(math.min) / 5).floor() * 5.0;
    final high = math.max(low + 5, (all.reduce(math.max) / 5).ceil() * 5.0);
    final rain = values((h) => h.precipitation);
    final rainMax = niceMax(rain.reduce(math.max));
    final wind = values((h) => h.windSpeed);
    final windMax = niceMax(math.max(10, wind.reduce(math.max)));
    final direction = w.windDirection;

    ChartPanel panel({
      required Widget header,
      required String label,
      required double max,
      double min = 0,
      double height = 54,
      List<ChartLine> lines = const [],
      List<double> bars = const [],
      Color? barColor,
      required Map<double, String> grid,
    }) => ChartPanel(
      header: header,
      semanticLabel: label,
      height: height,
      count: 24,
      cursor: hour,
      min: min,
      max: max,
      onCursor: onHour,
      lines: lines,
      bars: bars,
      barColor: barColor,
      grid: grid,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        panel(
          header: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            children: [
              _Key('Air', value: air[hour], color: c.onGround),
              _Key(
                s == null ? 'Ressenti' : 'Rocher',
                value: second[hour],
                color: c.lineRock,
              ),
              _Key('Rosée', value: dew[hour], color: c.lineWater),
            ],
          ),
          label: s == null
              ? 'Température de l’air, ressentie et point de rosée'
              : 'Température de l’air, du rocher et point de rosée',
          min: low,
          max: high,
          height: 136,
          lines: [
            ChartLine(dew, c.lineWater),
            ChartLine(air, c.onGround),
            ChartLine(second, c.lineRock),
          ],
          grid: {
            for (final v in {
              low,
              high,
              if ((high - low) % 10 == 0) (low + high) / 2,
            })
              v: '${v.round()}°',
          },
        ),
        panel(
          header: ChartHeader(
            'Pluie',
            '${fr(w.precipitation)} mm, '
                'risque ${w.precipitationProbability.round()} %',
          ),
          label: 'Pluie par heure',
          max: rainMax,
          bars: rain,
          grid: {rainMax: '${rainMax.round()} mm'},
        ),
        panel(
          header: ChartHeader(
            'Vent moyen',
            '${w.windSpeed.round()} km/h'
                '${direction == null ? '' : ' ${_from(direction)}'}',
          ),
          label: 'Vent moyen',
          max: windMax,
          lines: [ChartLine(wind, c.onGround)],
          grid: {windMax: '${windMax.round()} km/h'},
        ),
        panel(
          header: ChartHeader(
            'Rayonnement direct',
            '${w.directRadiation.round()} W/m²',
          ),
          label: 'Rayonnement direct du soleil',
          max: _fullSun,
          bars: values((h) => h.directRadiation),
          barColor: c.barSun,
          grid: {_fullSun: '${_fullSun.round()} W/m²'},
        ),
        const SizedBox(height: 4),
        HourSlider(
          min: 0,
          max: 23,
          value: hour,
          label: hourText(hour),
          ticks: const {0: '0 h', 6: '6 h', 12: '12 h', 18: '18 h', 23: '23 h'},
          onChanged: onHour,
        ),
        const SizedBox(height: 8),
        MetricGrid(
          columns: 4,
          metrics: [
            if (s != null) ('Ressenti', '${fr(s.feltTemperature)}°'),
            ('Humidité', '${w.humidity.round()} %'),
            ('Nuages', '${w.cloudCover.round()} %'),
            ('Indice UV', fr(w.uvIndex)),
            ('CAPE', '${w.cape.round()} J/kg'),
            if (s != null) ...[
              ('Écart rosée', '${fr(s.rockTemperature - s.dewPoint)}°'),
              ('Condensation', s.hasCondensation ? 'oui' : 'non'),
              ('Note', fr(s.ccs)),
            ],
          ],
        ),
      ],
    );
  }

  static double _felt(HourlyWeather w) =>
      w.apparentTemperature ?? windChill(w.temperature, w.windSpeed);

  /// D'où vient le vent : « de sud-ouest », « d'est ».
  static String _from(double degrees) {
    const names = [
      'de nord',
      'de nord-est',
      'd’est',
      'de sud-est',
      'de sud',
      'de sud-ouest',
      'd’ouest',
      'de nord-ouest',
    ];
    return names[(degrees / 45).round() % 8];
  }
}

/// Une courbe de température : son trait, son nom, sa valeur au curseur.
class _Key extends StatelessWidget {
  const _Key(this.name, {required this.value, required this.color});

  final String name;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(width: 14, height: 3, color: color),
      const SizedBox(width: 6),
      Flexible(
        child: Text.rich(
          TextSpan(
            text: '$name ',
            style: context.type(14),
            children: [
              TextSpan(
                text: '${fr(value)}°',
                style: context.type(14, weight: 700),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
