import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:meteogrimpe_app/services/profile_service.dart';
import 'package:meteogrimpe_app/services/theme_service.dart';

/// Réglages : profil du grimpeur et thème. Un choix s'applique aussitôt.
class SettingsSheet extends StatelessWidget {
  const SettingsSheet({
    required this.profileService,
    required this.themeService,
    super.key,
  });

  final ProfileService profileService;
  final ThemeService themeService;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([profileService, themeService]),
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
