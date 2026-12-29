import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/scoring/geometry_score.dart';
import 'package:meteogrimpe_app/services/site_forecast.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/utils/format.dart';

/// Ce que la paroi dessinée montre d'une heure : bleue si elle est mouillée,
/// claire si le soleil la touche.
class RockState {
  const RockState({
    required this.isWet,
    required this.isSoaked,
    required this.isSunny,
    required this.showsSun,
    required this.hour,
  });

  factory RockState.of(Site site, HourForecast h) {
    final middle = h.time.add(const Duration(minutes: 30));
    final hasSun = h.weather.directRadiation > 50 && !h.isRaining;
    return RockState(
      isWet: h.isWet || h.isRaining,
      isSoaked: (h.score.calculation.wetCap ?? 4) < 4,
      isSunny: hasSun && GeometryScore(site).sunlitShare(middle) > 0,
      showsSun: hasSun,
      hour: h.hour,
    );
  }

  /// Un beau jour sec, pour les écrans sans prévision.
  static const RockState dry = RockState(
    isWet: false,
    isSoaked: false,
    isSunny: true,
    showsSun: true,
    hour: 11,
  );

  final bool isWet;

  /// Entièrement mouillée, et non en train de sécher.
  final bool isSoaked;
  final bool isSunny;
  final bool showsSun;
  final int hour;

  String get description =>
      'Paroi ${isWet ? 'mouillée' : 'sèche'}, '
      '${isSunny ? 'au soleil' : 'à l’ombre'} à ${hourText(hour)}';

  @override
  bool operator ==(Object other) =>
      other is RockState &&
      other.isWet == isWet &&
      other.isSoaked == isSoaked &&
      other.isSunny == isSunny &&
      other.showsSun == showsSun &&
      other.hour == hour;

  @override
  int get hashCode => Object.hash(isWet, isSoaked, isSunny, showsSun, hour);
}

/// Peint la paroi en bas à droite, et le soleil au-dessus.
class RockScenePainter extends CustomPainter {
  const RockScenePainter({
    required this.colors,
    required this.state,
    this.wallHeight = 250,
    this.showsBolts = false,
    this.showsHill = false,
    this.sunMoves = false,
  });

  final DryColors colors;
  final RockState state;
  final double wallHeight;
  final bool showsBolts;
  final bool showsHill;

  /// Le soleil suit l'heure le long du haut de l'écran ; sinon il dépasse de
  /// la crête, loin du texte.
  final bool sunMoves;

  // tracé dans un carré de 258 sur 334, le bas à droite calé sur l'écran
  static const Size _wall = Size(258, 334);
  static const List<List<Offset>> _rows = [
    [
      Offset(44, 118),
      Offset(82, 54),
      Offset(130, 32),
      Offset(174, 50),
      Offset(214, 0),
      Offset(258, 12),
    ],
    [
      Offset(28, 226),
      Offset(76, 172),
      Offset(118, 190),
      Offset(168, 156),
      Offset(206, 182),
      Offset(258, 140),
    ],
    [
      Offset(0, 334),
      Offset(64, 334),
      Offset(112, 334),
      Offset(160, 334),
      Offset(218, 334),
      Offset(258, 334),
    ],
  ];
  static const List<Offset> _route = [
    Offset(130, 328),
    Offset(122, 280),
    Offset(136, 234),
    Offset(126, 188),
    Offset(142, 142),
    Offset(136, 100),
    Offset(150, 70),
  ];

  /// Ce qui s'écrit sur la paroi : sombre dans les deux thèmes.
  static const Color ink = Color(0xFF221B15);

  static double wallWidth(double height) => height * _wall.width / _wall.height;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final fill = Paint()..isAntiAlias = true;

    if (state.showsSun) {
      final progress =
          (state.hour - firstClimbingHour) /
          (lastClimbingHour - firstClimbingHour);
      final center = sunMoves
          ? Offset(
              92 + progress.clamp(0, 1) * (size.width - 170),
              42 - 10 * math.sin(progress.clamp(0, 1) * math.pi),
            )
          : Offset(size.width - 58, size.height - wallHeight + 12);
      canvas.drawCircle(center, 22, fill..color = colors.disc);
    }

    if (showsHill) {
      final hill = Path()
        ..moveTo(0, size.height)
        ..lineTo(0, size.height - 82)
        ..lineTo(46, size.height - 108)
        ..lineTo(92, size.height - 70)
        ..lineTo(134, size.height)
        ..close();
      canvas.drawPath(hill, fill..color = colors.hill);
    }

    final scale = wallHeight / _wall.height;
    canvas
      ..save()
      ..translate(size.width - _wall.width * scale, size.height - wallHeight)
      ..scale(scale);

    final faces = state.isSunny
        ? [
            colors.rockLight,
            colors.rockMid,
            colors.rockLight,
            colors.rockMid,
            colors.rockLight,
          ]
        : [
            colors.rockMid,
            colors.rockDark,
            colors.rockMid,
            colors.rockDark,
            colors.rockMid,
          ];
    final seam = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (var row = 0; row < 2; row++) {
      final top = _rows[row];
      final bottom = _rows[row + 1];
      for (var i = 0; i < 5; i++) {
        final isWet = state.isWet && (state.isSoaked || (i + row).isEven);
        final color = isWet
            ? (i.isOdd ? colors.wet : colors.wetDeep)
            : faces[(i + row) % 5];
        final face = Path()
          ..addPolygon([top[i], top[i + 1], bottom[i + 1], bottom[i]], true);
        canvas
          ..drawPath(face, fill..color = color)
          // cache le filet de fond entre deux pans
          ..drawPath(face, seam..color = color);
      }
    }

    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    final route = Path()..addPolygon(_route, false);
    for (final metric in route.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 13) {
        canvas.drawPath(metric.extractPath(d, d + 7), line);
      }
    }
    if (showsBolts) {
      fill.color = ink;
      for (final bolt in _route.sublist(1, _route.length - 1)) {
        canvas.drawCircle(bolt, 5, fill);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(RockScenePainter old) =>
      old.colors != colors ||
      old.state != state ||
      old.wallHeight != wallHeight;
}
