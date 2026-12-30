import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/site_forecast.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';

/// La journée de 6 h à 21 h : bleu quand c'est mouillé, jaune au meilleur
/// moment. Toujours accompagnée de sa phrase ([DayForecast.sentence]).
class DayBar extends StatelessWidget {
  const DayBar({required this.day, this.height = 8, super.key});

  final DayForecast day;
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(double.infinity, height),
      painter: _DayBarPainter(day, context.dry),
    ),
  );
}

class _DayBarPainter extends CustomPainter {
  const _DayBarPainter(this.day, this.colors);

  final DayForecast day;
  final DryColors colors;

  /// Comme à l'impression : un cadre noir, l'eau hachurée, le bon créneau rouge.
  void _paintTopo(Canvas canvas, Size size) {
    double x(num hour) =>
        (hour - firstClimbingHour) /
        (lastClimbingHour - firstClimbingHour) *
        size.width;
    final pen = Paint()
      ..color = colors.onGround
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    for (final h in day.climbing) {
      if (!h.isWet && !h.isRaining) continue;
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(x(h.hour), 0, x(h.hour + 1), size.height));
      for (var d = -size.height; d < size.width; d += 3.5) {
        canvas.drawLine(
          Offset(d, size.height),
          Offset(d + size.height, 0),
          pen,
        );
      }
      canvas.restore();
    }
    final window = day.window;
    if (window != null && day.isGood) {
      canvas.drawRect(
        Rect.fromLTRB(x(window.start.hour), 0, x(window.end.hour), size.height),
        Paint()..color = colors.barIdeal,
      );
    }
    canvas
      ..drawRect((Offset.zero & size).deflate(0.5), pen)
      ..restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (colors.isTopo) return _paintTopo(canvas, size);
    canvas.clipRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(size.height / 2),
      ),
    );
    final paint = Paint()..color = colors.rule;
    canvas.drawRect(Offset.zero & size, paint);

    double x(num hour) =>
        (hour - firstClimbingHour) /
        (lastClimbingHour - firstClimbingHour) *
        size.width;

    paint.color = colors.barWet;
    for (final h in day.climbing) {
      if (!h.isWet && !h.isRaining) continue;
      // un léger recouvrement évite un filet entre deux heures
      canvas.drawRect(
        Rect.fromLTRB(x(h.hour), 0, x(h.hour + 1) + 0.5, size.height),
        paint,
      );
    }

    final window = day.window;
    if (window != null && day.isGood) {
      canvas.drawRect(
        Rect.fromLTRB(x(window.start.hour), 0, x(window.end.hour), size.height),
        paint..color = colors.barIdeal,
      );
    }
  }

  @override
  bool shouldRepaint(_DayBarPainter old) =>
      old.day != day || old.colors != colors;
}
