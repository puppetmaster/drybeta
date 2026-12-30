import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/scoring/geometry_score.dart';
import 'package:meteogrimpe_app/services/scoring/hydric_memory.dart';
import 'package:meteogrimpe_app/services/site_forecast.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/utils/format.dart';
import 'package:meteogrimpe_app/widgets/hour_slider.dart';
import 'package:meteogrimpe_app/widgets/technical/chart_panel.dart';

/// L'eau du rocher, des 7 jours passés aux 5 prochains. Le calcul, lui, part de
/// plus loin.
class DryingView extends StatefulWidget {
  const DryingView({required this.forecast, required this.start, super.key});

  final SiteForecast forecast;

  /// Heure montrée en premier.
  final DateTime start;

  @override
  State<DryingView> createState() => _DryingViewState();
}

class _DryingViewState extends State<DryingView> {
  static const int _daysBefore = 7;
  static const int _daysAhead = 5;
  static const int _barHours = 6;

  late DateTime _time = widget.start;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    final forecast = widget.forecast;
    final now = forecast.now;
    final end = DateTime(now.year, now.month, now.day + _daysAhead);
    final begin = DateTime(now.year, now.month, now.day - _daysBefore);
    final hours = [
      for (final h in forecast.hours)
        if (!h.time.isBefore(begin) && h.time.isBefore(end)) h,
    ];
    if (hours.length < 2) return const SizedBox.shrink();

    final found = hours.indexWhere((h) => !h.time.isBefore(_time));
    final cursor = found < 0 ? hours.length - 1 : found;
    final selected = hours[cursor];
    void onCursor(int i) => setState(() => _time = hours[i].time);

    final rain = <double>[
      for (var i = 0; i < hours.length; i += _barHours)
        hours
            .skip(i)
            .take(_barHours)
            .fold(0, (sum, h) => sum + h.weather.precipitation),
    ];
    final rainMax = niceMax(rain.reduce(math.max));
    final surface = [for (final h in hours) h.score.drying.waterMm];
    final massif = [for (final h in hours) h.score.drying.saturationMm];
    final massifMax = math.max(35, massif.reduce(math.max)) * 1.05;
    final last72 = hours
        .sublist(math.max(0, cursor - 71), cursor + 1)
        .fold<double>(0, (sum, h) => sum + h.weather.precipitation);

    final site = forecast.site;
    final geometry = GeometryScore(site);
    final rock = RockWater.of(site.rockType);

    ChartPanel panel({
      required String title,
      required String value,
      required double height,
      required double max,
      List<ChartLine> lines = const [],
      List<double> bars = const [],
      Map<double, String> grid = const {},
      (double, String)? threshold,
    }) => ChartPanel(
      header: ChartHeader(title, value),
      semanticLabel: title,
      height: height,
      count: hours.length,
      cursor: cursor,
      min: 0,
      max: max,
      onCursor: onCursor,
      lines: lines,
      bars: bars,
      barHours: _barHours,
      grid: grid,
      threshold: threshold,
    );

    final today = hours.indexWhere((h) => isSameDay(h.time, now));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Text(
              _title(selected),
              style: context.type(20, weight: 800, width: 88, height: 1.2),
            ),
          ),
        ),
        panel(
          title: 'Pluie, cumul sur $_barHours h',
          value: '${fr(rain[cursor ~/ _barHours])} mm',
          height: 82,
          max: rainMax,
          bars: rain,
          grid: {rainMax: '${rainMax.round()} mm'},
        ),
        panel(
          title: 'Eau à la surface',
          value: '${fr(surface[cursor], 2)} mm',
          height: 122,
          max: rock.surfaceMm,
          lines: [ChartLine(surface, c.lineWater, isFilled: true)],
          grid: {
            rock.surfaceMm / 2: '${fr(rock.surfaceMm / 2)} mm',
            rock.surfaceMm: '${fr(rock.surfaceMm)} mm',
          },
        ),
        panel(
          title: 'Eau dans le massif',
          value: '${fr(massif[cursor])} mm',
          height: 122,
          max: massifMax,
          lines: [ChartLine(massif, c.lineRock, isFilled: true)],
          threshold: (
            rock.seepageMm,
            'Suinte au-delà de ${rock.seepageMm.round()} mm',
          ),
        ),
        const SizedBox(height: 4),
        HourSlider(
          min: 0,
          max: hours.length - 1,
          value: cursor,
          label: '${shortDate(selected.time)}, ${hourText(selected.time.hour)}',
          ticks: {
            0: shortDate(hours.first.time),
            if (today > 0) today: 'auj.',
            if (today + 72 < hours.length)
              today + 72: shortDate(hours[today + 72].time),
          },
          onChanged: onCursor,
        ),
        const SizedBox(height: 8),
        MetricGrid(
          columns: 3,
          metrics: [
            (
              'Séchage possible',
              '${fr(HydricMemory.hourlyDrying(selected.weather, geometry), 2)} mm/h',
            ),
            ('Pluie sur 72 h', '${fr(last72)} mm'),
            (
              'Perte du massif',
              '−${((1 - rock.dailyRetention) * 100).round()} %/jour',
            ),
            (
              'Soleil sur la paroi',
              '${geometry.wallRadiation(selected.weather).round()} W/m²',
            ),
            ('Pluie reçue', '${(geometry.rainCatch * 100).round()} %'),
            ('Neige en haut', '${fr(selected.score.drying.snowMm)} mm'),
          ],
        ),
      ],
    );
  }

  String _title(HourForecast h) {
    final drying = h.score.drying;
    final isDryOutside = drying.waterMm <= HydricMemory.dryMm;
    if (isDryOutside && !drying.isOozing) {
      return 'Rocher sec : ni eau en surface, ni suintement';
    }

    final where = drying.isFrozen
        ? 'Rocher gelé'
        : isDryOutside
        ? 'Surface sèche, mais le massif suinte'
        : 'Mouillé en surface';
    final dryAt = drying.dryAt;
    if (dryAt == null) return '$where, pas sec avant 16 jours';

    String at(DateTime time, DateTime from) => isSameDay(time, from)
        ? hourText(time.hour)
        : '${shortDate(time)} à ${hourText(time.hour)}';
    // l'appli compte le rocher sec une heure avant (DryingState.isWet)
    final countedDry = h.isWet ? widget.forecast.dryAfter(h.time) : null;
    return '$where, sec vers ${at(dryAt, h.time)}'
        '${countedDry != null && countedDry.isBefore(dryAt) ? ', compté sec dès ${at(countedDry, dryAt)}' : ''}';
  }
}
