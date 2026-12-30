import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/controllers/site_controller.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/screens/home_screen.dart';
import 'package:meteogrimpe_app/services/site_forecast.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/widgets/choice_tabs.dart';
import 'package:meteogrimpe_app/widgets/technical/calculation_view.dart';
import 'package:meteogrimpe_app/widgets/technical/days_view.dart';
import 'package:meteogrimpe_app/widgets/technical/drying_view.dart';
import 'package:meteogrimpe_app/widgets/technical/weather_view.dart';

enum _View {
  weather('Météo'),
  drying('Séchage'),
  calculation('Calcul'),
  days('16 jours');

  const _View(this.label);

  final String label;
}

/// Toute la météo d'un site, pour qui veut les chiffres.
class TechnicalScreen extends StatefulWidget {
  const TechnicalScreen({
    required this.controller,
    required this.site,
    this.day = 0,
    this.hour = 12,
    super.key,
  });

  final SiteController controller;
  final Site site;
  final int day;
  final int hour;

  @override
  State<TechnicalScreen> createState() => _TechnicalScreenState();
}

class _TechnicalScreenState extends State<TechnicalScreen> {
  _View _view = _View.weather;
  late Site _site = widget.site;
  late int _day = widget.day;
  late int _hour = widget.hour;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final c = context.dry;
      final forecast = widget.controller.forecastFor(_site);

      return Scaffold(
        backgroundColor: c.sky,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _title(c),
              _tabs(c),
              Expanded(
                child: ColoredBox(
                  color: c.ground,
                  child: forecast == null
                      ? Center(
                          child: Text(
                            'Météo indisponible',
                            style: context.type(17, weight: 600),
                          ),
                        )
                      : ListView(
                          key: ValueKey(_view),
                          padding: EdgeInsets.only(
                            bottom: 16 + MediaQuery.paddingOf(context).bottom,
                          ),
                          children: _content(forecast),
                        ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  List<Widget> _content(SiteForecast forecast) {
    final day = forecast.days[_day.clamp(0, forecast.days.length - 1)];
    void onHour(int hour) => setState(() => _hour = hour);

    return switch (_view) {
      _View.weather => [_dayTabs(forecast), _weatherView(day, onHour)],
      _View.drying => [
        DryingView(
          key: ValueKey(_site.nom),
          forecast: forecast,
          start: day.at(_hour).time,
        ),
      ],
      _View.calculation => [
        _dayTabs(forecast),
        CalculationView(
          day: day,
          hour: _hour.clamp(firstClimbingHour, lastClimbingHour),
          onHour: onHour,
        ),
      ],
      _View.days => [DaysView(forecast: forecast)],
    };
  }

  Widget _weatherView(DayForecast day, ValueChanged<int> onHour) {
    // une valeur par heure pleine, même les jours de changement d'heure
    final hours = [for (var h = 0; h < 24; h++) day.at(h)];
    return WeatherView(
      hours: [for (final h in hours) h.weather],
      scores: [for (final h in hours) h.score],
      hour: _hour,
      onHour: onHour,
    );
  }

  Widget _title(DryColors c) {
    // les sites dont la météo est déjà là
    final sites = [
      for (final site in widget.controller.sites)
        if (site.nom == _site.nom || widget.controller.isFavorite(site.nom))
          if (widget.controller.forecastFor(site) != null) site,
    ];
    final style = context.type(24, weight: 800, width: 80, color: c.ink);

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          BackButton(color: c.ink),
          Expanded(
            child: sites.length < 2
                ? Text(_site.nom, style: style)
                : PopupMenuButton<Site>(
                    tooltip: 'Changer de site',
                    color: c.ground,
                    onSelected: (site) => setState(() => _site = site),
                    itemBuilder: (_) => [
                      for (final site in sites)
                        CheckedPopupMenuItem(
                          value: site,
                          checked: site.nom == _site.nom,
                          child: Text(site.nom),
                        ),
                    ],
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        children: [
                          Flexible(child: Text(_site.nom, style: style)),
                          Icon(Icons.expand_more_rounded, color: c.ink),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _tabs(DryColors c) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(
      children: [
        for (final view in _View.values)
          Expanded(
            child: Semantics(
              button: true,
              selected: view == _view,
              child: InkWell(
                onTap: () => setState(() => _view = view),
                child: Container(
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: view == _view ? c.ink : Colors.transparent,
                        width: 4,
                      ),
                    ),
                  ),
                  child: FittedBox(
                    child: Text(
                      view.label,
                      style: context.type(15, weight: 700, color: c.ink),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _dayTabs(SiteForecast forecast) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    child: ChoiceTabs(
      labels: dayTabLabels(forecast.now),
      selected: _day,
      onSelected: (day) => setState(() => _day = day),
      foreground: context.dry.onGround,
      background: context.dry.ground,
    ),
  );
}
