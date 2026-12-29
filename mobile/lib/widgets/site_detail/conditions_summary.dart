import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/scoring/ci_calculator.dart';
import 'package:meteogrimpe_app/services/scoring/scoring_math.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:meteogrimpe_app/utils/app_utils.dart';

class ConditionsSummary extends StatelessWidget {
  const ConditionsSummary({required this.weather, super.key});

  final WeatherData weather;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = theme.colorScheme.onSurface;
    final subColor =
        theme.textTheme.bodySmall?.color ?? const Color(0xFF6F8675);
    final feltTemp =
        weather.apparentTemperature ??
        windChill(weather.temperature, weather.windSpeed);
    final dew = dewPoint(weather.temperature, weather.humidity);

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
          Text(
            'Conditions actuelles',
            style: TextStyle(
              color: subColor,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                getWeatherIconFromWeather(weather),
                size: 34,
                color: textColor,
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${weather.temperature.round()}°',
                        style: TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                          height: 1,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          'Ressenti ${feltTemp.round()}°',
                          style: TextStyle(fontSize: 13, color: subColor),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    getWeatherLabelFromWeather(weather),
                    style: TextStyle(fontSize: 13, color: subColor),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _StatCell(
                icon: '💨',
                value: '${weather.windSpeed.round()} km/h',
                label: 'Vent',
              ),
              const SizedBox(width: 6),
              _StatCell(
                icon: '💧',
                value: '${weather.humidity.round()}%',
                label: 'Humidité',
              ),
              const SizedBox(width: 6),
              _StatCell(
                icon: '☔',
                value: '${weather.precipitation24h.toStringAsFixed(1)} mm',
                label: 'Pluie 24h',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _StatCell(
                icon: '🌦️',
                value: '${weather.precipitationProbability.round()}%',
                label: 'Pluie',
              ),
              const SizedBox(width: 6),
              _StatCell(
                icon: '⛈️',
                value: weather.isThunderstorm ? 'Oui' : 'Non',
                label: 'Orage',
              ),
              const SizedBox(width: 6),
              _StatCell(
                icon: '☀️',
                value: '${weather.directRadiation.round()} W/m²',
                label: 'Soleil',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _StatCell(
                icon: '🕶️',
                value: weather.uvIndex.toStringAsFixed(1),
                label: 'Indice UV',
              ),
              const SizedBox(width: 6),
              _StatCell(
                icon: '🌫️',
                value: '${dew.toStringAsFixed(1)}°',
                label: 'Point de rosée',
              ),
              const SizedBox(width: 6),
              _StatCell(
                icon: '💦',
                value: '${weather.currentPrecipitation.toStringAsFixed(1)} mm',
                label: 'Pluie actuelle',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.icon,
    required this.value,
    required this.label,
  });

  final String icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 3),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(icon, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 2),
            Text(
              value,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurface,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 1),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
