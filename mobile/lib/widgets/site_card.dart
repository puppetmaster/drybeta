import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/scoring.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:meteogrimpe_app/utils/app_utils.dart';

class SiteCard extends StatelessWidget {
  const SiteCard({
    required this.site,
    required this.isFavorite,
    required this.isLoading,
    required this.onFavoriteToggle,
    this.score,
    this.weather,
    this.onTap,
    super.key,
  });

  final Site site;
  final CCSResult? score;
  final WeatherData? weather;
  final bool isFavorite;
  final bool isLoading;
  final VoidCallback onFavoriteToggle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ratingColor = score != null
        ? getRatingColor(score!.rating)
        : Colors.grey;

    return GestureDetector(
      onTap: score != null ? onTap : null,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            ratingColor.withValues(alpha: 0.14),
            theme.colorScheme.surface,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: ratingColor.withValues(alpha: 0.28),
            width: 1.5,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: isLoading
              ? _buildLoading(context, theme, ratingColor)
              : (score == null || weather == null)
              ? _buildIdle(context, theme)
              : _buildLoaded(context, theme, ratingColor),
        ),
      ),
    );
  }

  Widget _buildLoading(
    BuildContext context,
    ThemeData theme,
    Color ratingColor,
  ) {
    return SizedBox(
      height: 66,
      child: Row(
        children: [
          SizedBox(
            width: 68,
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: ratingColor.withValues(alpha: 0.4),
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    site.nom,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const SizedBox(height: 2),
                  Text(
                    site.town,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoaded(
    BuildContext context,
    ThemeData theme,
    Color ratingColor,
  ) {
    final weatherData = weather!;
    final textColor = theme.colorScheme.onSurface;
    final subColor = theme.colorScheme.onSurface.withValues(alpha: 0.55);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 60,
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(
                  color: ratingColor.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  getWeatherIconFromWeather(weatherData),
                  size: 20,
                  color: textColor,
                ),
                const SizedBox(height: 2),
                Text(
                  '${weatherData.temperature.round()}°',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                    height: 1,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    site.nom,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                      letterSpacing: -0.2,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    children: [
                      Text(
                        '💨 ${weatherData.windSpeed.round()} km/h',
                        style: TextStyle(fontSize: 11, color: subColor),
                      ),
                      Text(
                        '💧 ${weatherData.humidity.round()}%',
                        style: TextStyle(fontSize: 11, color: subColor),
                      ),
                      Text(
                        '🌦️ ${weatherData.precipitationProbability.round()}%',
                        style: TextStyle(fontSize: 11, color: subColor),
                      ),
                      if (weatherData.precipitation24h > 0)
                        Text(
                          '☔ ${weatherData.precipitation24h.toStringAsFixed(1)} mm',
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFF2468B0),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _ScorePill(ccs: score!.ccs, ratingColor: ratingColor),
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: onFavoriteToggle,
                  child: Icon(
                    isFavorite ? Icons.star : Icons.star_border,
                    size: 18,
                    color: isFavorite ? const Color(0xFFF0A020) : subColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIdle(BuildContext context, ThemeData theme) {
    final textColor = theme.colorScheme.onSurface;
    final subColor = theme.colorScheme.onSurface.withValues(alpha: 0.55);

    return SizedBox(
      height: 66,
      child: Row(
        children: [
          SizedBox(
            width: 60,
            child: Icon(Icons.terrain_outlined, size: 24, color: subColor),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    site.nom,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isFavorite
                        ? 'Calcul en attente'
                        : 'Ajoutez en favori pour calculer la meteo',
                    style: TextStyle(fontSize: 12, color: subColor),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: GestureDetector(
              onTap: onFavoriteToggle,
              child: Icon(
                isFavorite ? Icons.star : Icons.star_border,
                size: 18,
                color: isFavorite ? const Color(0xFFF0A020) : subColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScorePill extends StatelessWidget {
  const _ScorePill({required this.ccs, required this.ratingColor});

  final double ccs;
  final Color ratingColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: ratingColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: ratingColor.withValues(alpha: 0.45),
          width: 1.5,
        ),
      ),
      child: Text(
        ccs.toStringAsFixed(1),
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: ratingColor,
        ),
      ),
    );
  }
}
