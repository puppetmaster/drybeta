import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/controllers/site_controller.dart';
import 'package:meteogrimpe_app/screens/site_detail.dart';
import 'package:meteogrimpe_app/services/theme_service.dart';
import 'package:meteogrimpe_app/utils/app_utils.dart';
import 'package:meteogrimpe_app/widgets/site_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    required this.controller,
    required this.themeService,
    super.key,
  });

  final SiteController controller;
  final ThemeService themeService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeHome();
    });
  }

  Future<void> _initializeHome() async {
    await widget.controller.initialize();
    if (!mounted) {
      return;
    }
    if (widget.controller.selectedPlaceWeather == null &&
        !widget.controller.isLoadingPlaceWeather) {
      await widget.controller.loadCurrentLocationWeather();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final favorites = controller.filteredSites;
        final theme = Theme.of(context);

        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              onPressed: () => _showThemeSheet(context),
              icon: const Icon(Icons.menu_rounded),
            ),
            title: const Text('Mes Favoris'),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(24),
              child: Padding(
                padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
                child: Row(
                  children: [
                    Icon(
                      controller.errorMessage == null
                          ? Icons.check_circle_outline
                          : Icons.error_outline,
                      size: 14,
                      color: controller.errorMessage == null
                          ? theme.colorScheme.primary
                          : theme.colorScheme.secondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      controller.errorMessage ?? controller.lastSyncLabel(),
                      style: TextStyle(
                        fontSize: 12,
                        color: controller.errorMessage == null
                            ? theme.colorScheme.primary
                            : theme.colorScheme.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          body: controller.isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: controller.refresh,
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(top: 8, bottom: 24),
                    itemCount: favorites.isEmpty ? 2 : favorites.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return _CurrentLocationSummaryCard(
                          controller: controller,
                        );
                      }

                      if (favorites.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.only(top: 96),
                          child: _EmptyFavoritesState(),
                        );
                      }

                      final site = favorites[index - 1];
                      return SiteCard(
                        site: site,
                        isFavorite: controller.isFavorite(site.nom),
                        isLoading: controller.isLoadingSite(site.nom),
                        score: controller.scoreFor(site.nom),
                        weather: controller.weatherFor(site.nom),
                        onFavoriteToggle: () => controller.toggleFavorite(site),
                        onTap: () {
                          final score = controller.scoreFor(site.nom);
                          final weather = controller.weatherFor(site.nom);
                          if (score == null || weather == null) {
                            return;
                          }
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => SiteDetailScreen(
                                site: site,
                                score: score,
                                weather: weather,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
        );
      },
    );
  }

  Future<void> _showThemeSheet(BuildContext context) async {
    final themeService = widget.themeService;
    final selectedMode = themeService.themeMode;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final theme = Theme.of(context);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Theme',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                for (final mode in ThemeMode.values)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(themeService.labelFor(mode)),
                    trailing: mode == selectedMode
                        ? Icon(
                            Icons.check_circle,
                            color: theme.colorScheme.primary,
                          )
                        : Icon(
                            Icons.radio_button_unchecked,
                            color: theme.textTheme.bodySmall?.color,
                          ),
                    onTap: () async {
                      await themeService.setThemeMode(mode);
                      if (context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CurrentLocationSummaryCard extends StatelessWidget {
  const _CurrentLocationSummaryCard({required this.controller});

  final SiteController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final place = controller.selectedPlace;
    final weather = controller.selectedPlaceWeather;
    final score = controller.selectedPlaceScore;
    final nearestSite = controller.selectedPlaceNearestSite;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: controller.isLoadingPlaceWeather
          ? const SizedBox(
              height: 76,
              child: Center(child: CircularProgressIndicator()),
            )
          : weather == null || place == null
          ? _LocationFallback(
              message:
                  controller.placeErrorMessage ??
                  'Active la position pour afficher la meteo locale.',
              onPressed: controller.loadCurrentLocationWeather,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            'Autour de moi',
                            style: TextStyle(
                              color: theme.textTheme.bodySmall?.color,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                          if (place.subtitle.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                place.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.textTheme.bodySmall?.color,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: controller.loadCurrentLocationWeather,
                      icon: const Icon(Icons.refresh_rounded),
                      color: theme.textTheme.bodySmall?.color,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: 28,
                        height: 28,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      getWeatherIconFromWeather(weather),
                      size: 24,
                      color: theme.colorScheme.onSurface,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${weather.temperature.round()}°',
                      style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        getWeatherLabelFromWeather(weather),
                        style: TextStyle(
                          color: theme.textTheme.bodySmall?.color,
                          fontSize: 12,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (score != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: getRatingColor(
                            score.rating,
                          ).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${score.ccs.toStringAsFixed(1)}/10',
                          style: TextStyle(
                            color: getRatingColor(score.rating),
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _SummaryChip(
                      label: 'Vent',
                      value: '${weather.windSpeed.round()} km/h',
                    ),
                    _SummaryChip(
                      label: 'Humidite',
                      value: '${weather.humidity.round()}%',
                    ),
                    _SummaryChip(
                      label: 'Pluie',
                      value: '${weather.precipitationProbability.round()}%',
                    ),
                    if (nearestSite != null)
                      _SummaryChip(
                        label: 'Site proche',
                        value: nearestSite.nom,
                      ),
                  ],
                ),
              ],
            ),
    );
  }
}

class _LocationFallback extends StatelessWidget {
  const _LocationFallback({required this.message, required this.onPressed});

  final String message;
  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Autour de moi',
          style: TextStyle(
            color: Theme.of(context).textTheme.bodySmall?.color,
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          message,
          style: TextStyle(
            color: Theme.of(context).textTheme.bodyMedium?.color,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => onPressed(),
          icon: const Icon(Icons.my_location_rounded),
          label: const Text('Utiliser ma position'),
        ),
      ],
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(12),
      ),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: '$label ',
              style: TextStyle(
                color: Theme.of(context).textTheme.bodySmall?.color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextSpan(
              text: value,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyFavoritesState extends StatelessWidget {
  const _EmptyFavoritesState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          Icon(
            Icons.star_outline_rounded,
            size: 48,
            color: Theme.of(context).dividerColor,
          ),
          const SizedBox(height: 16),
          Text(
            'Aucun favori pour le moment',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Ajoute des sites depuis l’onglet Sites pour lancer le calcul météo et voir les meilleurs créneaux.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
