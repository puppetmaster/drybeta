import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/services/site_forecast.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/utils/format.dart';

/// Les 16 jours de prévision, en deux tableaux : fiables, puis tendance.
class DaysView extends StatelessWidget {
  const DaysView({required this.forecast, super.key});

  final SiteForecast forecast;

  /// À partir de J+7, le modèle météo ne donne plus qu'une tendance.
  static const int _reliableDays = 7;

  @override
  Widget build(BuildContext context) {
    final days = forecast.days;
    final trend = days.skip(_reliableDays).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _table(context, days.take(_reliableDays).toList()),
          if (trend.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 8),
              child: Semantics(
                header: true,
                child: Text(
                  'À partir du ${shortDate(trend.first.date)}, simple tendance',
                  style: context.type(16, weight: 800),
                ),
              ),
            ),
            _table(context, trend),
          ],
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              'Note : la meilleure de la journée, 0 si un orage est prévu. Au sec : heures de rocher '
              'sec entre 7 h et 20 h.',
              style: context.type(14, color: context.dry.soft),
            ),
          ),
        ],
      ),
    );
  }

  Widget _table(BuildContext context, List<DayForecast> days) {
    final c = context.dry;
    Widget cell(String text, {bool isEnd = true, double weight = 500}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            text,
            textAlign: isEnd ? TextAlign.end : TextAlign.start,
            style: context.type(14, weight: weight, width: 90),
          ),
        );
    Widget head(String text, {bool isEnd = true}) => Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(
        text,
        textAlign: isEnd ? TextAlign.end : TextAlign.start,
        style: context.type(13, width: 90, color: c.soft),
      ),
    );

    return Table(
      columnWidths: const {
        0: FlexColumnWidth(19),
        1: FlexColumnWidth(25),
        2: FlexColumnWidth(18),
        3: FlexColumnWidth(21),
        4: FlexColumnWidth(17),
      },
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          children: [
            head('Jour', isEnd: false),
            head('Note', isEnd: false),
            head('Min/max'),
            head('Pluie'),
            head('Au sec'),
          ],
        ),
        for (final day in days)
          TableRow(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.rule)),
            ),
            children: [
              cell(
                isSameDay(day.date, forecast.now)
                    ? 'Auj.'
                    : shortDate(day.date),
                isEnd: false,
                weight: 700,
              ),
              Row(
                children: [
                  Flexible(
                    // en gros caractères, le chiffre prend la place de la barre
                    flex: isLargeText(context) ? 1 : 0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 28),
                      child: cell(
                        day.isClosed ? 'Fermé' : fr(day.best),
                        isEnd: false,
                        weight: 700,
                      ),
                    ),
                  ),
                  if (!isLargeText(context)) ...[
                    const SizedBox(width: 6),
                    Expanded(
                      child: ExcludeSemantics(
                        child: LinearProgressIndicator(
                          value: day.isClosed ? 0 : day.best / 10,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(4),
                          backgroundColor: c.rule,
                          color: day.dryHours > 0 ? c.barSun : c.barWet,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              cell('${day.tempMin.round()}°/${day.tempMax.round()}°'),
              cell(day.storm != null ? 'orage' : '${fr(day.rainMm)} mm'),
              cell('${day.dryHours} h'),
            ],
          ),
      ],
    );
  }
}
