import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/scoring.dart';
import 'package:meteogrimpe_app/utils/app_utils.dart';
import 'package:meteogrimpe_app/widgets/site_detail/detail_card.dart';

/// Note heure par heure sur 24 h ; le meilleur créneau ressort.
class DayChart extends StatelessWidget {
  const DayChart({required this.hours, required this.window, super.key});

  static const double _height = 88;

  final List<CCSResult> hours;
  final ClimbingWindow? window;

  @override
  Widget build(BuildContext context) {
    if (hours.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.color;

    return DetailCard(
      title: 'Les 24 prochaines heures',
      child: Semantics(
        label: _description(),
        excludeSemantics: true,
        child: Column(
          children: [
            SizedBox(
              height: _height,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final hour in hours)
                    Expanded(
                      child: Container(
                        height: (hour.ccs / 10 * _height).clamp(2.0, _height),
                        margin: const EdgeInsets.symmetric(horizontal: 1),
                        decoration: BoxDecoration(
                          color: hour.ccs == 0
                              ? theme.colorScheme.outline
                              : getRatingColor(
                                  hour.rating,
                                ).withValues(alpha: _isBest(hour) ? 1 : 0.4),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(3),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (var i = 0; i < hours.length; i += 4)
                  Expanded(
                    flex: hours.length - i < 4 ? hours.length - i : 4,
                    child: Text(
                      '${hours[i].evaluatedAt.hour} h',
                      style: TextStyle(fontSize: 10, color: muted),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  bool _isBest(CCSResult hour) {
    final best = window;
    return best != null &&
        !hour.evaluatedAt.isBefore(best.start) &&
        hour.evaluatedAt.isBefore(best.end);
  }

  String _description() {
    final best = window;
    return best == null
        ? 'Notes des 24 prochaines heures : aucun bon créneau.'
        : 'Notes des 24 prochaines heures : meilleur créneau de '
              '${best.start.hour} h à ${best.end.hour} h, '
              '${best.ccs.toStringAsFixed(1)} sur 10.';
  }
}
