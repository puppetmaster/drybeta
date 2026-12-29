import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/scoring.dart';
import 'package:meteogrimpe_app/services/scoring/advice.dart';
import 'package:meteogrimpe_app/services/weather.dart';

/// Détail du calcul, replié par défaut.
class ScoreBreakdownCard extends StatelessWidget {
  const ScoreBreakdownCard({
    required this.weather,
    required this.score,
    super.key,
  });

  final WeatherData weather;
  final CCSResult score;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final weights = score.weights;
    final comfort = score.comfort;
    final drying = score.drying;

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        iconColor: theme.textTheme.bodySmall?.color,
        collapsedIconColor: theme.textTheme.bodySmall?.color,
        title: Text(
          'Détail du calcul',
          style: TextStyle(
            color: theme.colorScheme.onSurface,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          'Poids du profil ${score.profile.label}, '
          'saison ${score.season.label.toLowerCase()}',
          style: TextStyle(
            color: theme.textTheme.bodySmall?.color,
            fontSize: 12,
          ),
        ),
        children: [
          _ContributionRow(
            label: 'Sécheresse',
            value: score.rdi,
            weight: weights.dryness,
            note: dryingLabel(drying, score.evaluatedAt),
          ),
          _ContributionRow(
            label: 'Adhérence',
            value: score.fi,
            weight: weights.friction,
            note: score.hasCondensation
                ? 'Condensation'
                : 'Rocher ${score.rockTemperature.toStringAsFixed(1)}°',
          ),
          _ContributionRow(
            label: 'Confort',
            value: score.ci,
            weight: weights.comfort,
            note: 'Ressenti ${score.feltTemperature.toStringAsFixed(1)}°',
          ),
          _ContributionRow(
            label: 'Stabilité',
            value: score.si,
            weight: weights.stability,
            note: 'Pluie ${weather.precipitationProbability.round()} %',
          ),
          const SizedBox(height: 12),
          const _SectionTitle(text: 'Rocher'),
          const SizedBox(height: 10),
          _MetricLine(
            label: 'Eau à la surface',
            value: '${drying.waterMm.toStringAsFixed(1)} mm',
          ),
          _MetricLine(
            label: 'Eau dans le massif',
            value:
                '${drying.saturationMm.toStringAsFixed(1)} mm'
                '${drying.isSeeping ? ' · suintements probables' : ''}',
          ),
          _MetricLine(
            label: 'Point de rosée',
            value: '${score.dewPoint.toStringAsFixed(1)}°',
          ),
          const SizedBox(height: 12),
          const _SectionTitle(text: 'Confort'),
          const SizedBox(height: 10),
          _MetricLine(
            label: 'Thermique · vent · soleil',
            value:
                '${comfort.thermal.toStringAsFixed(1)} · '
                '${comfort.wind.toStringAsFixed(1)} · '
                '${comfort.sun.toStringAsFixed(1)} '
                '(${score.sunHours.toStringAsFixed(1)} h de soleil)',
          ),
          const SizedBox(height: 4),
          const _WarningLine(
            text:
                'Le critère le plus mauvais plafonne la note ; la pluie, un '
                'rocher mouillé ou un orage la baissent encore.',
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 12,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _ContributionRow extends StatelessWidget {
  const _ContributionRow({
    required this.label,
    required this.value,
    required this.weight,
    required this.note,
  });

  final String label;
  final double value;
  final double weight;
  final String note;

  @override
  Widget build(BuildContext context) {
    final contribution = value * weight;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '$label ${value.toStringAsFixed(1)}/10 x ${(weight * 100).round()}%',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '+${contribution.toStringAsFixed(1)}',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            note,
            style: TextStyle(
              color: Theme.of(context).textTheme.bodySmall?.color,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricLine extends StatelessWidget {
  const _MetricLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            TextSpan(
              text: value,
              style: TextStyle(
                color: Theme.of(context).textTheme.bodySmall?.color,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WarningLine extends StatelessWidget {
  const _WarningLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFC86018).withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFC86018).withValues(alpha: 0.35),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurface,
          fontSize: 12,
          height: 1.4,
        ),
      ),
    );
  }
}
