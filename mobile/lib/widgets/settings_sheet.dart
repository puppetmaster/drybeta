import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:meteogrimpe_app/services/feedback_service.dart';
import 'package:meteogrimpe_app/services/profile_service.dart';
import 'package:meteogrimpe_app/services/theme_service.dart';
import 'package:meteogrimpe_app/utils/format.dart';

/// Réglages : profil du grimpeur et thème. Un choix s'applique aussitôt.
class SettingsSheet extends StatelessWidget {
  const SettingsSheet({
    required this.profileService,
    required this.themeService,
    required this.feedback,
    super.key,
  });

  final ProfileService profileService;
  final ThemeService themeService;
  final FeedbackService feedback;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([profileService, themeService, feedback]),
      builder: (context, _) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _title(context, 'Profil'),
              for (final profile in ClimberProfile.values)
                _choice(
                  context,
                  label: profile.label,
                  description: profile.description,
                  selected: profile == profileService.profile,
                  onTap: () => profileService.setProfile(profile),
                ),
              const SizedBox(height: 16),
              _title(context, 'Thème'),
              for (final theme in AppTheme.values)
                _choice(
                  context,
                  label: theme.label,
                  description: theme.description,
                  selected: theme == themeService.theme,
                  onTap: () => themeService.setTheme(theme),
                ),
              const SizedBox(height: 16),
              _title(context, 'Mes avis'),
              Text(_feedbackText),
              if (feedback.count > 0) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => _copyFeedback(context),
                  child: const Text('Copier mes avis'),
                ),
              ],
              const SizedBox(height: 16),
              _title(context, 'À propos'),
              const Text(
                'Météo : Open-Meteo.com. Lieux : GeoNames, par Open-Meteo. '
                'Données sous licence CC BY 4.0.\n'
                'Les notes sont des estimations : juge toujours sur place.',
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: 'DryBeta',
                  applicationLegalese:
                      'Logiciel libre, sous licence GPL 3.0 ou ultérieure.',
                ),
                child: const Text('Voir les licences'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String get _feedbackText {
    final count = feedback.count;
    if (count == 0) {
      return 'Sur la fiche d’un site, « C’était comment ? » compare ton '
          'ressenti à la note.';
    }
    final gap = feedback.meanGap;
    final start = '$count avis gardé${count > 1 ? 's' : ''} sur ce téléphone.';
    if (gap == null) return '$start Il en faut 5 pour mesurer un écart.';
    if (gap.abs() < 0.5) return '$start Les notes collent à ton ressenti.';
    return '$start Les notes sont en moyenne ${fr(gap.abs())} '
        'point${gap.abs() >= 2 ? 's' : ''} trop '
        '${gap > 0 ? 'hautes' : 'basses'}.';
  }

  Future<void> _copyFeedback(BuildContext context) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: feedback.toCsv()));
    navigator.pop();
    messenger.showSnackBar(
      const SnackBar(content: Text('Avis copiés, prêts à coller.')),
    );
  }

  Widget _title(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
    ),
  );

  Widget _choice(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onTap,
    String? description,
  }) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      selected: selected,
      title: Text(label),
      subtitle: description == null ? null : Text(description),
      trailing: Icon(
        selected ? Icons.check_circle : Icons.radio_button_unchecked,
        color: selected
            ? theme.colorScheme.primary
            : theme.textTheme.bodySmall?.color,
      ),
      onTap: onTap,
    );
  }
}
