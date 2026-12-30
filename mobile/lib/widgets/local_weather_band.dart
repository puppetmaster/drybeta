import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/local_weather.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/utils/format.dart';
import 'package:meteogrimpe_app/widgets/sky_icon.dart';

/// En haut de l'accueil : le temps qu'il fait là où tu es.
class LocalWeatherBand extends StatelessWidget {
  const LocalWeatherBand({
    required this.controller,
    required this.onOpen,
    super.key,
  });

  final LocalWeatherController controller;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final c = context.dry;
      final forecast = controller.forecast;
      return Material(
        color: c.sky,
        child: InkWell(
          onTap: forecast != null
              ? onOpen
              : controller.isLoading
              ? null
              : controller.load,
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.fromLTRB(24, 10, 14, 10),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: c.ink, width: 1.5)),
            ),
            child: MergeSemantics(
              child: forecast == null
                  ? _empty(context)
                  : _now(context, forecast),
            ),
          ),
        ),
      );
    },
  );

  Widget _empty(BuildContext context) {
    final c = context.dry;
    final error = controller.isLoading ? null : controller.error;
    return Row(
      children: [
        Icon(Icons.my_location_rounded, color: c.ink, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                controller.isLoading
                    ? 'Je cherche la météo là où tu es'
                    : 'Voir la météo là où je suis',
                style: context.type(17, weight: 700, color: c.ink),
              ),
              if (error != null)
                Text(error, style: context.type(14, color: c.ink)),
            ],
          ),
        ),
        if (!controller.isLoading)
          Icon(Icons.chevron_right_rounded, color: c.ink),
      ],
    );
  }

  Widget _now(BuildContext context, LocalForecast forecast) {
    final c = context.dry;
    final now = forecast.current;
    final today = forecast.days.first;
    final temperature = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SkyIcon(now, size: 34, color: c.ink),
        const SizedBox(width: 10),
        Text(
          '${now.temperature.round()}°',
          style: context.type(
            44,
            weight: 800,
            width: 75,
            height: 1,
            spacing: -1,
            color: c.ink,
          ),
        ),
      ],
    );
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ici : ${lowerFirst(Sky.of(now).label)}',
          style: context.type(17, weight: 800, color: c.ink),
        ),
        Text(
          controller.error == null || controller.isLoading
              ? forecast.outlook
              : 'Pas à jour : ${lowerFirst(controller.error!)}',
          style: context.type(14, height: 1.3, color: c.ink),
        ),
        Text(
          '${today.low.round()}° à ${today.high.round()}°, '
          'vent ${now.windSpeed.round()}\u00a0km/h',
          style: context.type(14, height: 1.3, color: c.ink),
        ),
      ],
    );
    return Row(
      children: [
        Expanded(
          child: isLargeText(context)
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [temperature, details],
                )
              : Row(
                  children: [
                    temperature,
                    const SizedBox(width: 18),
                    Expanded(child: details),
                  ],
                ),
        ),
        Icon(Icons.chevron_right_rounded, color: c.ink),
      ],
    );
  }
}
