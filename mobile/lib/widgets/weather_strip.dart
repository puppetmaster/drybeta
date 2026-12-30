import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/utils/format.dart';

/// Le temps qu'il fait à une heure : température, vent, humidité et pluie.
class WeatherStrip extends StatelessWidget {
  const WeatherStrip(this.weather, {super.key});

  final HourlyWeather weather;

  @override
  Widget build(BuildContext context) {
    final cells = [
      _Cell('${weather.temperature.round()}°', 'Air'),
      _Cell('${weather.windSpeed.round()}', 'Vent', unit: 'km/h'),
      _Cell('${weather.humidity.round()}', 'Humidité', unit: '%'),
      _Cell(fr(weather.precipitation), 'Pluie', unit: 'mm'),
    ];
    Widget row(List<Widget> cells) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [for (final cell in cells) Expanded(child: cell)],
    );

    return isLargeText(context)
        ? Column(
            children: [
              row(cells.sublist(0, 2)),
              const SizedBox(height: 8),
              row(cells.sublist(2)),
            ],
          )
        : row(cells);
  }
}

class _Cell extends StatelessWidget {
  const _Cell(this.value, this.label, {this.unit});

  final String value;
  final String label;
  final String? unit;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.type(14, color: context.dry.soft)),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(
              text: value,
              style: context.type(24, weight: 800, width: 88),
              children: [
                if (unit != null)
                  TextSpan(
                    text: '\u00a0$unit',
                    style: context.type(14, weight: 600),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
