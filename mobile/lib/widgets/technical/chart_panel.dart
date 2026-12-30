import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/widgets/hour_slider.dart';

/// Une courbe : une valeur par heure.
class ChartLine {
  const ChartLine(this.values, this.color, {this.isFilled = false});

  final List<double> values;
  final Color color;
  final bool isFilled;
}

/// Un graphique et sa légende, sur l'axe des heures de tout l'écran : l'heure 0
/// à gauche, [count] − 1 à droite. Le toucher déplace le curseur.
class ChartPanel extends StatelessWidget {
  const ChartPanel({
    required this.header,
    required this.semanticLabel,
    required this.height,
    required this.count,
    required this.cursor,
    required this.min,
    required this.max,
    required this.onCursor,
    this.lines = const [],
    this.bars = const [],
    this.barHours = 1,
    this.barColor,
    this.grid = const {},
    this.threshold,
    super.key,
  });

  final Widget header;
  final String semanticLabel;
  final double height;
  final int count;
  final int cursor;
  final double min;
  final double max;
  final ValueChanged<int> onCursor;
  final List<ChartLine> lines;

  /// Barres de [barHours] heures chacune.
  final List<double> bars;
  final int barHours;
  final Color? barColor;

  /// Valeur → texte.
  final Map<double, String> grid;
  final (double, String)? threshold;

  @override
  Widget build(BuildContext context) {
    void moveTo(Offset position) {
      final width = context.size!.width - 2 * pageMargin;
      final at = (position.dx - pageMargin) / width * (count - 1);
      final next = at.round().clamp(0, count - 1);
      if (next != cursor) onCursor(next);
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: pageMargin),
            child: header,
          ),
          Semantics(
            label: semanticLabel,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTapDown: (d) => moveTo(d.localPosition),
              onHorizontalDragUpdate: (d) => moveTo(d.localPosition),
              child: CustomPaint(
                size: Size(double.infinity, height),
                painter: _ChartPainter(
                  panel: this,
                  colors: context.dry,
                  textScaler: MediaQuery.textScalerOf(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Titre à gauche, valeur au curseur à droite.
class ChartHeader extends StatelessWidget {
  const ChartHeader(this.title, this.value, {super.key});

  final String title;
  final String value;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: 12,
    children: [
      Text(title, style: context.type(14, weight: 700)),
      Text(value, style: context.type(14, weight: 700)),
    ],
  );
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter({
    required this.panel,
    required this.colors,
    required this.textScaler,
  });

  final ChartPanel panel;
  final DryColors colors;
  final TextScaler textScaler;

  @override
  void paint(Canvas canvas, Size size) {
    final base = size.height - 1;
    // laisse la place de l'étiquette au-dessus de la valeur la plus haute
    final top = textScaler.scale(12) * 1.2 + 4;
    final width = size.width - 2 * pageMargin;
    double x(num i) => pageMargin + i * width / (panel.count - 1);
    double y(double v) =>
        base -
        ((v - panel.min) / (panel.max - panel.min)).clamp(0, 1) * (base - top);

    final rule = Paint()
      ..color = colors.rule
      ..strokeWidth = 1;
    void horizontal(double at) => canvas.drawLine(
      Offset(pageMargin, at),
      Offset(size.width - pageMargin, at),
      rule,
    );
    horizontal(base);
    for (final MapEntry(key: value, value: text) in panel.grid.entries) {
      horizontal(y(value));
      final label = _text(text, colors.soft);
      label.paint(
        canvas,
        Offset(
          size.width - pageMargin - label.width,
          y(value) - label.height - 1,
        ),
      );
    }

    if (panel.bars.isNotEmpty) {
      final step = width / (panel.count - 1) * panel.barHours;
      final barWidth = math.max(1.0, step - 2);
      final fill = Paint()..color = panel.barColor ?? colors.lineWater;
      // une barre d'une heure est centrée sur son heure ; une barre de
      // plusieurs heures commence à la première
      final shift = panel.barHours == 1 ? -barWidth / 2 : 1.0;
      for (var i = 0; i < panel.bars.length; i++) {
        final barTop = y(panel.bars[i]);
        if (base - barTop < 0.3) continue;
        final radius = Radius.circular(
          math.min(3, math.min(barWidth / 2, base - barTop)),
        );
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(
              x(i * panel.barHours) + shift,
              barTop,
              math.min(
                x(i * panel.barHours) + shift + barWidth,
                size.width - pageMargin / 2,
              ),
              base,
            ),
            topLeft: radius,
            topRight: radius,
          ),
          fill,
        );
      }
    }

    for (final line in panel.lines) {
      if (line.values.isEmpty) continue;
      final path = Path()..moveTo(x(0), y(line.values.first));
      for (var i = 1; i < line.values.length; i++) {
        path.lineTo(x(i), y(line.values[i]));
      }
      if (line.isFilled) {
        final area = Path.from(path)
          ..lineTo(x(line.values.length - 1), base)
          ..lineTo(x(0), base)
          ..close();
        canvas.drawPath(
          area,
          Paint()..color = line.color.withValues(alpha: 0.14),
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = line.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }

    if (panel.threshold case (final value, final text)) {
      final at = y(value);
      final dash = Paint()
        ..color = colors.soft
        ..strokeWidth = 1.5;
      for (var d = pageMargin; d < size.width - pageMargin; d += 10) {
        canvas.drawLine(
          Offset(d, at),
          Offset(math.min(d + 6, size.width - pageMargin), at),
          dash,
        );
      }
      final label = _text(text, colors.onGround);
      label.paint(canvas, Offset(pageMargin, at - label.height - 2));
    }

    final cursorX = x(panel.cursor);
    canvas.drawLine(
      Offset(cursorX, 0),
      Offset(cursorX, size.height),
      Paint()
        ..color = colors.onGround
        ..strokeWidth = 2,
    );
    for (final line in panel.lines) {
      if (panel.cursor >= line.values.length) continue;
      final center = Offset(cursorX, y(line.values[panel.cursor]));
      canvas
        ..drawCircle(center, 6, Paint()..color = colors.ground)
        ..drawCircle(center, 4, Paint()..color = line.color);
    }
  }

  TextPainter _text(String text, Color color) => TextPainter(
    text: TextSpan(
      text: text,
      style: colors.textStyle(12, color: color),
    ),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
  )..layout();

  @override
  bool shouldRepaint(_ChartPainter old) => true;
}

/// Plus petite graduation ronde au-dessus de [value].
double niceMax(double value) {
  const steps = <double>[2, 5, 10, 15, 20, 30, 40, 50, 75, 100, 150, 200];
  return steps.firstWhere((s) => s >= value, orElse: () => value);
}

/// Petites mesures en grille : nom dessus, valeur dessous.
class MetricGrid extends StatelessWidget {
  const MetricGrid({required this.metrics, required this.columns, super.key});

  final List<(String, String)> metrics;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    // moins de colonnes quand le texte est agrandi
    final perRow = math.max(
      2,
      (columns / MediaQuery.textScalerOf(context).scale(1)).round(),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: pageMargin),
      child: Column(
        children: [
          for (var row = 0; row < metrics.length; row += perRow)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = row; i < row + perRow; i++) ...[
                  if (i > row) const SizedBox(width: 8),
                  Expanded(
                    child: i >= metrics.length
                        ? const SizedBox.shrink()
                        : Container(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            decoration: BoxDecoration(
                              border: Border(top: BorderSide(color: c.rule)),
                            ),
                            child: MergeSemantics(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    metrics[i].$1,
                                    style: context.type(
                                      13,
                                      width: 80,
                                      color: c.soft,
                                    ),
                                  ),
                                  Text(
                                    metrics[i].$2,
                                    style: context.type(
                                      17,
                                      weight: 700,
                                      width: 95,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}
