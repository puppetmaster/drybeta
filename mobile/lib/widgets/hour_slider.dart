import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';

/// Marge de part et d'autre des écrans ; les graphiques et le curseur la
/// partagent pour rester alignés.
const double pageMargin = 24;

/// Curseur d'heure : l'heure choisie dans une étiquette, les repères dessous,
/// et une piste ([track]) facultative entre les deux.
class HourSlider extends StatelessWidget {
  const HourSlider({
    required this.min,
    required this.max,
    required this.value,
    required this.label,
    required this.ticks,
    required this.onChanged,
    this.track,
    super.key,
  });

  final int min;
  final int max;
  final int value;
  final String label;

  /// Position → texte.
  final Map<int, String> ticks;
  final ValueChanged<int> onChanged;
  final Widget? track;

  static const double _trackHeight = 28;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    final position = (value - min) / (max - min);

    return Stack(
      children: [
        ExcludeSemantics(
          child: Column(
            children: [
              _At(
                position,
                // l'étiquette longue (« sam. 18, 8 h ») reste sur une ligne
                halfWidth: label.length > 5 ? 60 : pageMargin,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: c.onGround,
                    borderRadius: context.dry.corner,
                  ),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: context.type(15, weight: 800, color: c.ground),
                  ),
                ),
              ),
              if (track != null)
                SizedBox(
                  height: _trackHeight + 8,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: pageMargin,
                        ),
                        child: track,
                      ),
                      _At(
                        position,
                        child: Container(
                          width: _trackHeight,
                          height: _trackHeight,
                          decoration: BoxDecoration(
                            color: c.ground,
                            shape: BoxShape.circle,
                            border: Border.all(color: c.onGround, width: 5),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                const SizedBox(height: 4),
              Stack(
                children: [
                  for (final MapEntry(key: at, value: text) in ticks.entries)
                    _At(
                      (at - min) / (max - min),
                      halfWidth: text.length > 5 ? 32 : pageMargin,
                      child: Text(
                        text,
                        softWrap: false,
                        style: context.type(14, color: c.onGround),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        Positioned.fill(
          child: SliderTheme(
            data: SliderThemeData(
              trackShape: const _AlignedTrack(),
              thumbShape: SliderComponentShape.noThumb,
              overlayShape: SliderComponentShape.noOverlay,
              tickMarkShape: SliderTickMarkShape.noTickMark,
              showValueIndicator: ShowValueIndicator.never,
            ),
            child: Slider(
              min: min.toDouble(),
              max: max.toDouble(),
              divisions: max - min,
              value: value.toDouble(),
              semanticFormatterCallback: (_) => label,
              onChanged: (v) {
                if (v.round() != value) onChanged(v.round());
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Centre [child] sur une position de 0 à 1, à [halfWidth] au moins des bords
/// de l'écran.
class _At extends StatelessWidget {
  const _At(this.position, {required this.child, this.halfWidth = pageMargin});

  final double position;
  final double halfWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final edge = math.min(
        MediaQuery.textScalerOf(context).scale(halfWidth),
        width / 2,
      );
      final center = (pageMargin + position * (width - 2 * pageMargin)).clamp(
        edge,
        width - edge,
      );
      final half = math.min(center, width - center);
      return Padding(
        padding: EdgeInsets.only(
          left: center - half,
          right: width - center - half,
        ),
        child: Center(heightFactor: 1, child: child),
      );
    },
  );
}

/// Piste invisible, alignée sur [pageMargin] : le dessin est fait dessous.
class _AlignedTrack extends SliderTrackShape {
  const _AlignedTrack();

  @override
  Rect getPreferredRect({
    required RenderBox parentBox,
    Offset offset = Offset.zero,
    required SliderThemeData sliderTheme,
    bool isEnabled = false,
    bool isDiscrete = false,
  }) => Rect.fromLTWH(
    offset.dx + pageMargin,
    offset.dy,
    parentBox.size.width - 2 * pageMargin,
    parentBox.size.height,
  );

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isEnabled = false,
    bool isDiscrete = false,
    required TextDirection textDirection,
  }) {}
}
