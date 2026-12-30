import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/feedback_service.dart';
import 'package:meteogrimpe_app/services/site_details_service.dart';
import 'package:meteogrimpe_app/services/site_forecast.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/utils/format.dart';

/// Demande l'inclinaison et l'abri du vent ; null si on referme sans valider.
Future<SiteDetails?> askSiteDetails(BuildContext context, Site site) => _open(
  context,
  _TwoChoices(
    title: 'Décrire la falaise',
    help:
        'Pour l’ensemble des voies. Un dévers prend moins de pluie et de '
        'soleil d’été ; une falaise abritée craint moins le vent.',
    first: ('Inclinaison', [for (final v in WallShape.values) v.label]),
    second: ('Au vent', [for (final v in WindShelter.values) v.label]),
    initial: (
      WallShape.of(site.wallAngle).index,
      WindShelter.of(site.windExposure).index,
    ),
    action: 'Enregistrer',
    result: (a, b) => (shape: WallShape.values[a], wind: WindShelter.values[b]),
  ),
);

/// Demande comment c'était à l'heure [hour].
Future<({Felt felt, SeenRock rock})?> askFeedback(
  BuildContext context,
  HourForecast hour,
) => _open(
  context,
  _TwoChoices(
    title: 'C’était comment à ${hourText(hour.hour)} ?',
    help:
        'Ton avis reste sur ce téléphone, à côté de la note calculée '
        '(${fr(hour.score.ccs)}).',
    first: ('Conditions', [for (final v in Felt.values) v.label]),
    second: ('Rocher', [for (final v in SeenRock.values) v.label]),
    action: 'Enregistrer mon avis',
    result: (a, b) => (felt: Felt.values[a], rock: SeenRock.values[b]),
  ),
);

Future<T?> _open<T>(BuildContext context, Widget sheet) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => sheet,
    );

/// Deux questions à choix unique, puis un bouton.
class _TwoChoices<T> extends StatefulWidget {
  const _TwoChoices({
    required this.title,
    required this.help,
    required this.first,
    required this.second,
    required this.action,
    required this.result,
    this.initial,
  });

  final String title;
  final String help;
  final (String, List<String>) first;
  final (String, List<String>) second;
  final (int, int)? initial;
  final String action;
  final T Function(int first, int second) result;

  @override
  State<_TwoChoices<T>> createState() => _TwoChoicesState<T>();
}

class _TwoChoicesState<T> extends State<_TwoChoices<T>> {
  late int? _first = widget.initial?.$1;
  late int? _second = widget.initial?.$2;

  @override
  Widget build(BuildContext context) {
    final first = _first;
    final second = _second;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                widget.title,
                style: context.type(22, weight: 800, width: 88),
              ),
            ),
            const SizedBox(height: 6),
            Text(widget.help, style: context.type(15, height: 1.35)),
            _question(widget.first, first, (i) => _first = i),
            _question(widget.second, second, (i) => _second = i),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: first == null || second == null
                  ? null
                  : () =>
                        Navigator.of(context).pop(widget.result(first, second)),
              child: Text(widget.action),
            ),
          ],
        ),
      ),
    );
  }

  Widget _question(
    (String, List<String>) question,
    int? selected,
    ValueChanged<int> onSelected,
  ) {
    final c = context.dry;
    final (title, labels) = question;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: context.type(16, weight: 700)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, label) in labels.indexed)
                Semantics(
                  button: true,
                  selected: i == selected,
                  child: Material(
                    color: i == selected ? c.onGround : Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: c.corner,
                      side: BorderSide(color: c.onGround, width: 1.5),
                    ),
                    child: InkWell(
                      borderRadius: c.corner,
                      onTap: () => setState(() => onSelected(i)),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Text(
                          label,
                          style: context.type(
                            16,
                            weight: 700,
                            color: i == selected ? c.ground : c.onGround,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
