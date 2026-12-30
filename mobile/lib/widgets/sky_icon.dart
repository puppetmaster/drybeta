import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/local_weather.dart';
import 'package:meteogrimpe_app/services/weather.dart';

/// L'image du temps d'une heure ; la lune remplace le soleil la nuit.
class SkyIcon extends StatelessWidget {
  const SkyIcon(
    this.weather, {
    required this.size,
    required this.color,
    super.key,
  });

  final HourlyWeather weather;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final sky = Sky.of(weather);
    return Icon(
      sky == Sky.clear && LocalForecast.isNight(weather)
          ? Icons.nightlight_round
          : sky.icon,
      size: size,
      color: color,
    );
  }
}
