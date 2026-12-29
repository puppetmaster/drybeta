import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/scoring.dart';
import 'package:meteogrimpe_app/services/scoring/advice.dart';
import 'package:meteogrimpe_app/services/scoring/si_calculator.dart';
import 'package:meteogrimpe_app/widgets/site_detail/detail_card.dart';

/// État du rocher et suite de la journée.
class RockCard extends StatelessWidget {
  const RockCard({required this.score, required this.window, super.key});

  final CCSResult score;
  final ClimbingWindow? window;

  @override
  Widget build(BuildContext context) {
    final drying = score.drying;
    final hours = drying.hoursToDry;
    final label = dryingLabel(drying, score.evaluatedAt);
    final stability = score.stability;
    final trend = stability.trend == WeatherTrend.stable
        ? stability.trend.label
        : '${stability.trend.label} '
              '${stability.confidence >= 0.6 ? 'probable' : 'possible'}';

    return DetailCard(
      title: 'Rocher et créneau',
      child: Column(
        children: [
          _Fact(
            icon: Icons.schedule,
            label: 'Meilleur créneau',
            value: window == null
                ? 'Aucun dans les 24 h'
                : '${hourLabel(window!.start, score.evaluatedAt)} – '
                      '${window!.end.hour} h '
                      '(${window!.ccs.toStringAsFixed(1)})',
          ),
          _Fact(
            icon: Icons.water_drop_outlined,
            label: 'Séchage',
            value: drying.isWet && hours != null
                ? '$label (${hours.round()} h)'
                : '${label[0].toUpperCase()}${label.substring(1)}',
          ),
          _Fact(
            icon: Icons.thermostat,
            label: 'Surface du rocher',
            value: '${score.rockTemperature.round()} °C',
          ),
          _Fact(
            icon: Icons.blur_on,
            label: 'Condensation',
            value: score.hasCondensation ? 'Oui' : 'Non',
          ),
          _Fact(icon: Icons.trending_flat, label: 'Tendance', value: trend),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.color;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 16, color: muted),
          const SizedBox(width: 8),
          Text(label, style: TextStyle(fontSize: 13, color: muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
