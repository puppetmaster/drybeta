import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';

/// Rangée de choix de même largeur : les jours. Un mot peut accompagner chaque
/// choix.
class ChoiceTabs extends StatelessWidget {
  const ChoiceTabs({
    required this.labels,
    required this.selected,
    required this.onSelected,
    required this.foreground,
    required this.background,
    this.words,
    super.key,
  });

  final List<String> labels;
  final List<String>? words;
  final int selected;
  final ValueChanged<int> onSelected;
  final Color foreground;
  final Color background;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < labels.length; i++)
        Expanded(
          child: Semantics(
            button: true,
            selected: i == selected,
            child: Material(
              color: i == selected ? foreground : Colors.transparent,
              borderRadius: context.dry.corner,
              child: InkWell(
                borderRadius: context.dry.corner,
                onTap: () => onSelected(i),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(labels[i], style: _style(context, i, 15, 700)),
                        if (words != null)
                          Text(words![i], style: _style(context, i, 14, 500)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );

  TextStyle _style(BuildContext context, int i, double size, double weight) =>
      context.type(
        size,
        weight: weight,
        height: 1.2,
        color: i == selected ? background : foreground,
      );
}
