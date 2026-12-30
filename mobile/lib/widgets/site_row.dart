import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/site_forecast.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/utils/format.dart';
import 'package:meteogrimpe_app/widgets/day_bar.dart';

/// Un site dans une liste : son nom, sa note du jour et une phrase.
class SiteRow extends StatelessWidget {
  const SiteRow({
    required this.name,
    required this.day,
    required this.fallback,
    required this.onTap,
    this.detail,
    this.trailing,
    this.isTomorrow = false,
    super.key,
  });

  final String name;

  /// Précision après le nom : la distance, le village.
  final String? detail;

  /// Le jour à montrer ; null si la météo manque, et [fallback] le dit.
  final DayForecast? day;
  final String? fallback;

  /// Vrai si [day] est demain et que l'écran ne le dit pas ailleurs.
  final bool isTomorrow;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    final day = this.day;
    final text = day == null
        ? fallback
        : isTomorrow
        ? 'Demain : ${lowerFirst(day.sentence)}'
        : day.sentence;

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.rule)),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  12,
                  trailing == null ? 24 : 4,
                  13,
                ),
                child: MergeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              style: context.type(18, weight: 700, width: 90),
                            ),
                          ),
                          const SizedBox(width: 12),
                          if (day != null)
                            Text(
                              day.isClosed ? 'Fermé' : fr(day.best),
                              semanticsLabel: day.isClosed
                                  ? 'Fermé'
                                  : '${fr(day.best)} sur 10',
                              style: context.type(20, weight: 800),
                            ),
                        ],
                      ),
                      if (detail != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            detail!,
                            style: context.type(14, color: c.soft),
                          ),
                        ),
                      if (text != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(text, style: context.type(15)),
                        ),
                      if (day != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          day.weatherSummary,
                          style: context.type(15, color: c.soft),
                        ),
                        const SizedBox(height: 8),
                        DayBar(day: day),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (trailing != null)
            Padding(padding: const EdgeInsets.only(right: 8), child: trailing),
        ],
      ),
    );
  }
}

/// Étoile pour ajouter ou retirer un favori.
class FavoriteButton extends StatelessWidget {
  const FavoriteButton({
    required this.isFavorite,
    required this.onPressed,
    this.color,
    super.key,
  });

  final bool isFavorite;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    isSelected: isFavorite,
    tooltip: isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
    color: color ?? context.dry.onGround,
    icon: Icon(isFavorite ? Icons.star_rounded : Icons.star_outline_rounded),
    iconSize: 28,
  );
}
