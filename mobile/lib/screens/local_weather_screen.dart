import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/screens/home_screen.dart';
import 'package:meteogrimpe_app/services/local_weather.dart';
import 'package:meteogrimpe_app/services/scoring/ci_calculator.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/utils/format.dart';
import 'package:meteogrimpe_app/widgets/choice_tabs.dart';
import 'package:meteogrimpe_app/widgets/sky_icon.dart';
import 'package:meteogrimpe_app/widgets/technical/weather_view.dart';

/// Toute la météo là où tu es : maintenant, les 24 h, les graphiques, 16 jours.
class LocalWeatherScreen extends StatefulWidget {
  const LocalWeatherScreen({required this.controller, super.key});

  final LocalWeatherController controller;

  @override
  State<LocalWeatherScreen> createState() => _LocalWeatherScreenState();
}

class _LocalWeatherScreenState extends State<LocalWeatherScreen> {
  int _day = 0;

  /// Heure des graphiques ; null : l'heure qu'il est.
  int? _hour;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final c = context.dry;
      final forecast = widget.controller.forecast;
      return Scaffold(
        backgroundColor: c.sky,
        body: SafeArea(
          bottom: false,
          child: ColoredBox(
            color: c.ground,
            child: RefreshIndicator(
              onRefresh: widget.controller.load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.only(
                  bottom: 16 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  _top(context, forecast),
                  if (forecast != null) ..._content(context, forecast),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _top(BuildContext context, LocalForecast? forecast) {
    final c = context.dry;
    final now = forecast?.current;
    final error = widget.controller.error;
    TextStyle ink(double size, {double weight = 500}) =>
        context.type(size, weight: weight, height: 1.35, color: c.ink);

    return ColoredBox(
      color: c.sky,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
            child: Row(
              children: [
                BackButton(color: c.ink),
                Expanded(
                  child: Text(
                    'Là où tu es',
                    style: context.type(
                      24,
                      weight: 800,
                      width: 80,
                      color: c.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (forecast == null || now == null)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                error ?? 'Météo indisponible',
                style: ink(17, weight: 600),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 14),
              child: MergeSemantics(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: FittedBox(
                            child: Text(
                              '${now.temperature.round()}°',
                              style: context.type(
                                84,
                                weight: 800,
                                width: 75,
                                height: 1,
                                spacing: -2.5,
                                color: c.ink,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 18),
                        SkyIcon(now, size: 60, color: c.ink),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(Sky.of(now).label, style: ink(21, weight: 800)),
                    Text(forecast.outlook, style: ink(17, weight: 600)),
                    Text(
                      'Ressenti ${_felt(now).round()}°, '
                      'vent ${now.windSpeed.round()}\u00a0km/h, '
                      'humidité ${now.humidity.round()}\u00a0%',
                      style: ink(15),
                    ),
                    if (error != null)
                      Text(
                        'Pas à jour : ${lowerFirst(error)}',
                        style: ink(15, weight: 700),
                      ),
                  ],
                ),
              ),
            ),
            _NextHours(forecast),
          ],
        ],
      ),
    );
  }

  List<Widget> _content(BuildContext context, LocalForecast forecast) {
    final c = context.dry;
    final day = forecast.days[_day.clamp(0, forecast.days.length - 1)];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: ChoiceTabs(
          labels: dayTabLabels(forecast.now),
          selected: _day,
          onSelected: (day) => setState(() => _day = day),
          foreground: c.onGround,
          background: c.ground,
        ),
      ),
      WeatherView(
        // une valeur par heure pleine, même les jours de changement d'heure
        hours: [for (var h = 0; h < 24; h++) day.at(h)],
        hour: _hour ?? forecast.now.hour,
        onHour: (hour) => setState(() => _hour = hour),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 6),
        child: Semantics(
          header: true,
          child: Text(
            '${forecast.days.length} jours',
            style: context.type(18, weight: 800),
          ),
        ),
      ),
      for (final (i, day) in forecast.days.indexed)
        _DayRow(day, isToday: i == 0),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
        child: Text(
          'Au-delà de 7 jours, simple tendance.',
          style: context.type(14, color: c.soft),
        ),
      ),
    ];
  }

  static double _felt(HourlyWeather w) =>
      w.apparentTemperature ?? windChill(w.temperature, w.windSpeed);
}

/// Les 24 prochaines heures, à faire défiler du doigt.
class _NextHours extends StatelessWidget {
  const _NextHours(this.forecast);

  final LocalForecast forecast;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    TextStyle ink(double size, {double weight = 600}) =>
        context.type(size, weight: weight, width: 90, color: c.ink);
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.ink, width: 1.5)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            for (final (i, h) in forecast.next.indexed)
              Semantics(
                container: true,
                label:
                    '${hourText(h.time.hour)} : ${Sky.of(h).label}, '
                    '${h.temperature.round()}°, '
                    'pluie ${h.precipitationProbability.round()} %',
                child: ExcludeSemantics(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 58),
                    child: Column(
                      children: [
                        Text(
                          i == 0 ? 'Là' : hourText(h.time.hour),
                          style: ink(14),
                        ),
                        const SizedBox(height: 6),
                        SkyIcon(h, size: 24, color: c.ink),
                        const SizedBox(height: 4),
                        Text(
                          '${h.temperature.round()}°',
                          style: ink(20, weight: 800),
                        ),
                        Text(
                          Sky.isWet(h)
                              ? '${fr(h.precipitation)} mm'
                              : '${h.precipitationProbability.round()} %',
                          style: ink(13, weight: 500),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow(this.day, {required this.isToday});

  final LocalDay day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    final name = Text(
      isToday ? 'Aujourd’hui' : capitalize(shortDate(day.date)),
      style: context.type(16, weight: 700),
    );
    final temperatures = Text(
      '${day.low.round()}° à ${day.high.round()}°',
      textAlign: TextAlign.end,
      style: context.type(16, weight: 800),
    );
    return MergeSemantics(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.rule)),
        ),
        child: Row(
          children: [
            Icon(day.sky.icon, color: c.onGround, size: 26),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  name,
                  Text(
                    [
                      day.sky.label,
                      if (day.rainMm >= 0.1) '${fr(day.rainMm)}\u00a0mm',
                      'vent ${day.windMax.round()}\u00a0km/h',
                    ].join(', '),
                    style: context.type(14, width: 95, color: c.soft),
                  ),
                  if (isLargeText(context)) temperatures,
                ],
              ),
            ),
            if (!isLargeText(context)) ...[
              const SizedBox(width: 10),
              temperatures,
            ],
          ],
        ),
      ),
    );
  }
}
