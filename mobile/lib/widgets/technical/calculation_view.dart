import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/scoring.dart';
import 'package:meteogrimpe_app/services/scoring/advice.dart';
import 'package:meteogrimpe_app/services/site_forecast.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/utils/format.dart';
import 'package:meteogrimpe_app/widgets/hour_slider.dart';

/// D'où vient la note : critère × poids, plafond, puis pénalités.
class CalculationView extends StatelessWidget {
  const CalculationView({
    required this.day,
    required this.hour,
    required this.onHour,
    super.key,
  });

  final DayForecast day;
  final int hour;
  final ValueChanged<int> onHour;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    final h = day.at(hour);
    final s = h.score;
    final weights = s.weights;
    final criteria = [
      ('Sécheresse', s.rdi, weights.dryness, _dryness(h)),
      (
        'Adhérence',
        s.fi,
        weights.friction,
        s.hasCondensation
            ? 'Condensation sur le rocher'
            : 'Rocher ${fr(s.rockTemperature)}°, '
                  'humidité ${h.weather.humidity.round()} %',
      ),
      (
        'Confort',
        s.ci,
        weights.comfort,
        'Ressenti ${_short(s.comfort.thermal)}, vent ${_short(s.comfort.wind)}, '
            'soleil ${_short(s.comfort.sun)}',
      ),
      (
        'Stabilité',
        s.si,
        weights.stability,
        'Risque de pluie ${h.weather.precipitationProbability.round()} %',
      ),
    ];
    final ceiling = math.min(10.0, s.calculation.ceiling);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MergeSemantics(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Expanded(
                      child: Text(
                        'Note à ${hourText(hour)}',
                        style: context.type(20, weight: 800, width: 88),
                      ),
                    ),
                    Text(
                      fr(s.ccs),
                      style: context.type(
                        44,
                        weight: 800,
                        width: 75,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'Profil ${s.profile.label.toLowerCase()}, '
                'poids de saison : ${s.season.label.toLowerCase()}',
                style: context.type(14, color: c.soft),
              ),
              const SizedBox(height: 10),
              Semantics(
                label:
                    'Moyenne ${fr(s.calculation.average)} sur 10, '
                    'plafond ${_short(ceiling)}',
                child: ExcludeSemantics(
                  child: CustomPaint(
                    size: const Size(double.infinity, 36),
                    painter: _StackPainter(
                      parts: [for (final (_, v, w, _) in criteria) v * w],
                      ceiling: ceiling,
                      colors: c,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 6),
                child: Text(
                  'Trait : plafond ${_short(ceiling)}',
                  textAlign: TextAlign.end,
                  style: context.type(13, color: c.soft),
                ),
              ),
              for (final (i, (name, value, weight, why)) in criteria.indexed)
                _Line(
                  color: c.criteria[i],
                  title: name,
                  detail: why,
                  formula: '${_short(value)} × ${(weight * 100).round()} %',
                  value: fr(value * weight, 2),
                ),
              for (final (title, value) in _steps(s))
                _Line(title: title, value: value),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 6),
          child: Text(
            'Note au fil de la journée',
            style: context.type(14, weight: 700),
          ),
        ),
        ExcludeSemantics(
          child: CustomPaint(
            size: const Size(double.infinity, 60),
            painter: _ScoresPainter(
              scores: [
                for (var h = firstClimbingHour; h <= lastClimbingHour; h++)
                  day.at(h).score.ccs,
              ],
              selected: hour - firstClimbingHour,
              colors: c,
            ),
          ),
        ),
        const SizedBox(height: 4),
        HourSlider(
          min: firstClimbingHour,
          max: lastClimbingHour,
          value: hour,
          label: hourText(hour),
          ticks: const {6: '6 h', 11: '11 h', 16: '16 h', 21: '21 h'},
          onChanged: onHour,
        ),
      ],
    );
  }

  String _dryness(HourForecast h) {
    final hours = h.score.drying.hoursToDry;
    if (h.score.drying.isFrozen) return 'Rocher gelé';
    if (hours == null) return 'Pas sec avant 16 jours';
    if (hours == 0) return 'Rocher sec';
    return 'Sec dans ${hours.round()} h${h.isWet ? '' : ', compté sec'}';
  }

  List<(String, String)> _steps(CCSResult s) {
    final calc = s.calculation;
    final criterion = criterionLabels[calc.ceilingCriterion]!;
    final hours = s.drying.hoursToDry;
    return [
      ('Moyenne pondérée', fr(calc.average)),
      (
        'Plafond donné par le critère $criterion'
            '${calc.ceiling < calc.average ? '' : ', sans effet'}',
        _short(math.min(10, calc.ceiling)),
      ),
      if (calc.rainPenalty > 0) ('Il pleut', '−${_short(calc.rainPenalty)}'),
      if (calc.wetCap case final cap?)
        (
          calc.rainPenalty > 0
              ? 'Rocher sous la pluie'
              : hours == null
              ? 'Mouillé, pas sec avant 16 jours'
              : 'Mouillé, sec dans ${hours.round()} h',
          'max ${_short(cap)}',
        ),
      if (calc.stormCap case final cap? when !s.thunderstormAlert)
        ('Orage possible à quelques heures', 'max ${_short(cap)}'),
      if (s.thunderstormAlert) ('Orage dans les 6 h', '0'),
      if (calc.dayFactor < 1)
        (
          calc.dayFactor == 0 ? 'Il fait nuit' : 'Jour levant ou tombant',
          '× ${_short(calc.dayFactor)}',
        ),
    ];
  }

  /// « 10 », « 7,3 », « 4 ».
  static String _short(double value) =>
      fr(value).replaceFirst(RegExp(r',0$'), '');
}

/// Une ligne du calcul.
class _Line extends StatelessWidget {
  const _Line({
    required this.title,
    required this.value,
    this.detail,
    this.formula,
    this.color,
  });

  final String title;
  final String? detail;
  final String? formula;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    final isLarge = isLargeText(context);
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.rule)),
        ),
        child: Row(
          children: [
            if (color != null) ...[
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: context.type(15, weight: color == null ? 500 : 700),
                  ),
                  if (detail != null)
                    Text(
                      detail!,
                      style: context.type(13, width: 95, color: c.soft),
                    ),
                  if (formula != null && isLarge)
                    Text(formula!, style: context.type(15, width: 90)),
                ],
              ),
            ),
            if (formula != null && !isLarge) ...[
              const SizedBox(width: 8),
              Text(formula!, style: context.type(15, width: 90)),
            ],
            const SizedBox(width: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 40),
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: context.type(16, weight: 700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Les points des quatre critères bout à bout, sur 10, et le plafond.
class _StackPainter extends CustomPainter {
  const _StackPainter({
    required this.parts,
    required this.ceiling,
    required this.colors,
  });

  final List<double> parts;
  final double ceiling;
  final DryColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    const radius = Radius.circular(4);
    void segment(double from, double to, Color color) => canvas.drawRRect(
      RRect.fromLTRBR(from, 4, to, 32, radius),
      Paint()..color = color,
    );
    segment(0, size.width, colors.rule);
    var x = 0.0;
    for (final (i, part) in parts.indexed) {
      final width = part / 10 * size.width;
      if (width > 3) segment(x, x + width - 2, colors.criteria[i]);
      x += width;
    }
    final at = (ceiling / 10 * size.width).clamp(1.0, size.width - 1);
    canvas.drawRect(
      Rect.fromLTWH(at - 1, 0, 2, size.height),
      Paint()..color = colors.onGround,
    );
  }

  @override
  bool shouldRepaint(_StackPainter old) => true;
}

/// Une barre par heure, celle du curseur en plein.
class _ScoresPainter extends CustomPainter {
  const _ScoresPainter({
    required this.scores,
    required this.selected,
    required this.colors,
  });

  final List<double> scores;
  final int selected;
  final DryColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final step = (size.width - 2 * pageMargin) / (scores.length - 1);
    final base = size.height - 1;
    for (final (i, score) in scores.indexed) {
      final center = pageMargin + i * step;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(
            center - step * 0.36,
            base - score / 10 * base,
            center + step * 0.36,
            base,
          ),
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        ),
        Paint()
          ..color = colors.onGround.withValues(alpha: i == selected ? 1 : 0.35),
      );
    }
    canvas.drawRect(
      Rect.fromLTRB(pageMargin, base, size.width - pageMargin, size.height),
      Paint()..color = colors.rule,
    );
  }

  @override
  bool shouldRepaint(_ScoresPainter old) => true;
}
