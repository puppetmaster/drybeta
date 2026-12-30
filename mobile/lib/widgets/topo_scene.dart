import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/widgets/rock_scene.dart';

/// La scène de [RockScenePainter] comme dans un topo de 1955 : la falaise à la
/// plume, hachurée à l'ombre, striée d'eau quand elle est mouillée ; la voie et
/// le soleil en surimpression rouge.
void paintTopoScene(Canvas canvas, Size size, RockScenePainter scene) {
  _TopoScene(canvas, size, scene).paint();
}

class _TopoScene {
  _TopoScene(this.canvas, this.size, this.scene)
    : scale = scene.wallHeight / RockScenePainter.wall.height,
      ink = scene.colors.ink,
      red = scene.colors.barIdeal,
      paper = scene.colors.sky;

  final Canvas canvas;
  final Size size;
  final RockScenePainter scene;
  final double scale;
  final Color ink;
  final Color red;
  final Color paper;

  /// Toujours la même main : le dessin ne tremble pas d'une image à l'autre.
  final math.Random _hand = math.Random(1955);

  double _shake(double amount) => (_hand.nextDouble() * 2 - 1) * amount;

  /// D'un point du dessin de la paroi à l'écran.
  Offset _at(Offset p) => Offset(
    size.width - (RockScenePainter.wall.width - p.dx) * scale,
    size.height - (RockScenePainter.wall.height - p.dy) * scale,
  );

  Paint _pen(double width, [Color? color]) => Paint()
    ..color = color ?? ink
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = width;

  void paint() {
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    if (scene.state.showsSun) _sun(scene.sunCenter(size));
    if (scene.showsHill) _hill();
    _wall();
    _ground();
    _route();
    canvas.restore();
  }

  void _sun(Offset center) {
    canvas.drawCircle(center, 11, _pen(1.6, red));
    for (var i = 0; i < 16; i++) {
      final ray = Offset.fromDirection(i * math.pi / 8);
      canvas.drawLine(
        center + ray * 15,
        center + ray * (i.isEven ? 23 : 19),
        _pen(1.4, red),
      );
    }
  }

  /// Un relief lointain : sa crête, et quelques hachures dans la pente.
  void _hill() {
    final bottom = size.height;
    final crest = [
      Offset(0, bottom - 70),
      Offset(26, bottom - 84),
      Offset(48, bottom - 80),
      Offset(78, bottom - 58),
      Offset(108, bottom - 46),
      Offset(150, bottom - 12),
    ];
    canvas.drawPath(_rough(crest, 0.9), _pen(1.1));
    for (var x = 30.0; x < 140; x += 5.5) {
      final i = crest.lastIndexWhere((p) => p.dx <= x);
      final (a, b) = (crest[i], crest[i + 1]);
      final y = a.dy + (b.dy - a.dy) * (x - a.dx) / (b.dx - a.dx);
      final length = 9 + _hand.nextDouble() * 12;
      canvas.drawLine(
        Offset(x, y + 4),
        Offset(x + length * 0.5, math.min(y + 4 + length, bottom - 8)),
        _pen(0.7),
      );
    }
  }

  void _wall() {
    const rows = RockScenePainter.rows;
    final state = scene.state;
    for (var row = 0; row < 2; row++) {
      final top = rows[row];
      final bottom = rows[row + 1];
      for (var i = 0; i < 5; i++) {
        final face = Path()
          ..addPolygon([
            _at(top[i]),
            _at(top[i + 1]),
            _at(bottom[i + 1]),
            _at(bottom[i]),
          ], true);
        canvas
          ..drawPath(face, Paint()..color = paper)
          ..save()
          ..clipPath(face);
        final isShaded = (i + row).isOdd;
        if (state.isWet && (state.isSoaked || !isShaded)) {
          // l'eau ruisselle : traits verticaux serrés
          _hatch(face.getBounds(), math.pi / 2, 2.7, 1.15);
        } else {
          final slope = (row.isEven ? 1.05 : 1.25) + i * 0.06;
          if (isShaded) _hatch(face.getBounds(), slope, 4.4, 0.8);
          if (!state.isSunny) {
            _hatch(face.getBounds(), math.pi - slope, isShaded ? 5 : 6.5, 0.7);
          }
        }
        canvas.restore();
      }
    }

    // arêtes entre les pans, puis le bord de la falaise d'un trait appuyé
    for (var i = 1; i < 5; i++) {
      canvas.drawPath(
        _rough([for (final row in rows) _at(row[i])], 1),
        _pen(1.1),
      );
    }
    canvas
      ..drawPath(_rough([for (final p in rows[1]) _at(p)], 1.1), _pen(1))
      ..drawPath(
        _rough([
          _at(rows[2].first),
          _at(rows[1].first),
          for (final p in rows[0]) _at(p),
        ], 1.3),
        _pen(2.4),
      );
  }

  /// Des traits parallèles, levés et reposés comme à la plume.
  void _hatch(Rect area, double angle, double gap, double width) {
    final along = Offset.fromDirection(angle);
    final across = Offset(-along.dy, along.dx);
    final reach = area.size.longestSide;
    final pen = _pen(width);
    for (var d = -reach; d < reach; d += gap) {
      final base = area.center + across * (d + _shake(gap * 0.15));
      var from = -reach;
      while (from < reach) {
        final to = from + 16 + _hand.nextDouble() * 34;
        canvas.drawLine(base + along * from, base + along * to, pen);
        from = to + 2 + _hand.nextDouble() * 3;
      }
    }
  }

  /// Une ligne brisée tracée à main levée.
  Path _rough(List<Offset> points, double amount) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final (a, b) = (points[i - 1], points[i]);
      final steps = math.max(1, ((b - a).distance / 7).round());
      for (var s = 1; s < steps; s++) {
        final p = Offset.lerp(a, b, s / steps)!;
        path.lineTo(p.dx + _shake(amount), p.dy + _shake(amount));
      }
      path.lineTo(b.dx, b.dy);
    }
    return path;
  }

  /// Le pied de la falaise : un filet double, de l'herbe et deux sapins.
  void _ground() {
    final y = size.height;
    canvas
      ..drawRect(Rect.fromLTWH(0, y - 3, size.width, 3), Paint()..color = ink)
      ..drawLine(Offset(0, y - 6), Offset(size.width, y - 6), _pen(0.8));

    final left = _at(RockScenePainter.rows[2].first).dx;
    for (var x = left - 4; x < size.width; x += 6 + _hand.nextDouble() * 9) {
      for (final lean in const [-2.5, 0.0, 2.5]) {
        canvas.drawLine(
          Offset(x, y - 6),
          Offset(x + lean, y - 11 - _hand.nextDouble() * 3),
          _pen(0.9),
        );
      }
    }
    _fir(Offset(left + 16 * scale + 6, y - 6), 58 * scale + 8);
    _fir(Offset(left + 48 * scale + 8, y - 6), 40 * scale + 8);
  }

  void _fir(Offset foot, double height) {
    final half = height * 0.24;
    canvas
      ..drawPath(
        Path()..addPolygon([
          foot + Offset(-half, -height * 0.1),
          foot + Offset(0, -height),
          foot + Offset(half, -height * 0.1),
        ], true),
        Paint()..color = paper,
      )
      ..drawLine(foot, foot + Offset(0, -height), _pen(1.1));
    for (var up = height * 0.94; up > height * 0.12; up -= 3) {
      final reach = half * (1 - up / height) + 1.5;
      canvas
        ..drawLine(
          foot + Offset(0, -up),
          foot + Offset(-reach + _shake(1), -up + reach * 0.55),
          _pen(1),
        )
        ..drawLine(
          foot + Offset(0, -up),
          foot + Offset(reach + _shake(1), -up + reach * 0.55),
          _pen(1),
        );
    }
  }

  /// La voie en rouge, ses longueurs numérotées sur la fiche.
  void _route() {
    final points = [for (final p in RockScenePainter.route) _at(p)];
    final path = Path()..addPolygon(points, false);
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 9) {
        final dash = metric.extractPath(d, d + 5.5);
        canvas
          ..drawPath(dash, _pen(5, paper))
          ..drawPath(dash, _pen(2.4, red));
      }
    }
    if (!scene.showsBolts) return;

    for (final (i, p) in [points[1], points[3], points[5]].indexed) {
      canvas
        ..drawCircle(p, 9.5, Paint()..color = paper)
        ..drawCircle(p, 8.5, _pen(1.6, red));
      final text = TextPainter(
        text: TextSpan(
          text: '${i + 1}',
          style: scene.colors.textStyle(12, weight: 800, height: 1, color: red),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, p - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }
  }
}
