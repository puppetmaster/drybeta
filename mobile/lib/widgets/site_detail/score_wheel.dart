import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/scoring.dart';
import 'package:meteogrimpe_app/services/scoring/season_service.dart';
import 'package:meteogrimpe_app/utils/app_utils.dart';

class ScoreWheel extends StatelessWidget {
  const ScoreWheel({required this.score, super.key});

  final CCSResult score;

  static const Color _colorDryness = Color(0xFF8A5630);
  static const Color _colorFriction = Color(0xFF3A6272);
  static const Color _colorComfort = Color(0xFF4A7848);
  static const Color _colorStability = Color(0xFF5A5068);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratingColor = getRatingColor(score.rating);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Score de grimpe',
                  style: TextStyle(
                    color: theme.textTheme.bodySmall?.color,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              Icon(
                _seasonIcon(score.season),
                size: 14,
                color: theme.textTheme.bodySmall?.color,
                semanticLabel: score.season.label,
              ),
              const SizedBox(width: 4),
              Text(
                '${score.season.label} · ${score.profile.label}',
                style: TextStyle(
                  color: theme.textTheme.bodySmall?.color,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 96,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: score.ccs.toStringAsFixed(1),
                            style: TextStyle(
                              fontSize: 38,
                              fontWeight: FontWeight.w800,
                              color: ratingColor,
                              height: 1,
                            ),
                          ),
                          TextSpan(
                            text: '/10',
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.textTheme.bodySmall?.color,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      getRatingText(score.rating),
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.textTheme.bodySmall?.color,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    Row(
                      children: [
                        _IndexMini(
                          label: 'Sécheresse',
                          value: score.rdi,
                          color: _colorDryness,
                        ),
                        const SizedBox(width: 12),
                        _IndexMini(
                          label: 'Adhérence',
                          value: score.fi,
                          color: _colorFriction,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _IndexMini(
                          label: 'Confort',
                          value: score.ci,
                          color: _colorComfort,
                        ),
                        const SizedBox(width: 12),
                        _IndexMini(
                          label: 'Stabilité',
                          value: score.si,
                          color: _colorStability,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            score.advice,
            style: TextStyle(
              color: theme.colorScheme.onSurface,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  IconData _seasonIcon(Season season) => switch (season) {
    Season.winter => Icons.ac_unit,
    Season.spring => Icons.local_florist,
    Season.summer => Icons.wb_sunny,
    Season.autumn => Icons.park,
  };
}

class _IndexMini extends StatelessWidget {
  const _IndexMini({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: Theme.of(context).textTheme.bodySmall?.color,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
              Text(
                value.clamp(0, 10).toStringAsFixed(1),
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: value.clamp(0, 10) / 10,
              minHeight: 3,
              backgroundColor: Theme.of(
                context,
              ).colorScheme.outline.withValues(alpha: 0.35),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }
}
