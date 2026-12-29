import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/controllers/site_controller.dart';
import 'package:meteogrimpe_app/services/place_search_service.dart';
import 'package:meteogrimpe_app/screens/site_detail.dart';

class WeatherLookupScreen extends StatefulWidget {
  const WeatherLookupScreen({required this.controller, super.key});

  final SiteController controller;

  @override
  State<WeatherLookupScreen> createState() => _WeatherLookupScreenState();
}

class _WeatherLookupScreenState extends State<WeatherLookupScreen> {
  late final TextEditingController _searchController;
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        final theme = Theme.of(context);
        final selectedPlace = controller.selectedPlace;
        final weather = controller.selectedPlaceWeather;
        final nearestSite = controller.selectedPlaceNearestSite;
        final score = controller.selectedPlaceScore;
        final distanceKm = controller.selectedPlaceDistanceKm;

        return Scaffold(
          appBar: AppBar(title: const Text('Météo')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _SearchCard(
                controller: _searchController,
                focusNode: _searchFocusNode,
                isSearching: controller.isSearchingPlaces,
                isLoadingPosition: controller.isLoadingPlaceWeather,
                onSearch: _submitSearch,
                onUseCurrentLocation: controller.loadCurrentLocationWeather,
              ),
              if (controller.placeErrorMessage != null) ...[
                const SizedBox(height: 12),
                _ErrorBanner(message: controller.placeErrorMessage!),
              ],
              if (controller.placeSuggestions.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Choisir un lieu',
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                ...controller.placeSuggestions.map(
                  (place) => _PlaceResultTile(
                    place: place,
                    onTap: () => controller.loadSelectedPlaceWeather(place),
                  ),
                ),
              ],
              if (controller.isLoadingPlaceWeather) ...[
                const SizedBox(height: 24),
                const Center(child: CircularProgressIndicator()),
              ],
              if (!controller.isLoadingPlaceWeather &&
                  selectedPlace != null &&
                  weather != null &&
                  nearestSite != null &&
                  score != null) ...[
                const SizedBox(height: 16),
                SiteDetailBody(
                  title: selectedPlace.name,
                  subtitle: selectedPlace.subtitle,
                  site: nearestSite,
                  score: score,
                  weather: weather,
                  showTitle: true,
                  scrollable: false,
                  scoreContext: distanceKm == null
                      ? 'Score calculé sur le site de grimpe le plus proche: ${nearestSite.nom}.'
                      : 'Score calculé sur le site de grimpe le plus proche: ${nearestSite.nom} à ${distanceKm.toStringAsFixed(1)} km.',
                ),
              ],
              if (!controller.isLoadingPlaceWeather &&
                  ((selectedPlace == null &&
                          weather == null &&
                          controller.placeSuggestions.isEmpty) ||
                      (selectedPlace != null &&
                          weather != null &&
                          (nearestSite == null || score == null)))) ...[
                const SizedBox(height: 80),
                const _EmptyLookupState(),
              ],
            ],
          ),
        );
      },
    );
  }

  Future<void> _submitSearch() async {
    final text = _searchController.text;
    FocusScope.of(context).unfocus();
    await widget.controller.searchPlaces(text);
  }
}

class _SearchCard extends StatelessWidget {
  const _SearchCard({
    required this.controller,
    required this.focusNode,
    required this.isSearching,
    required this.isLoadingPosition,
    required this.onSearch,
    required this.onUseCurrentLocation,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isSearching;
  final bool isLoadingPosition;
  final Future<void> Function() onSearch;
  final Future<void> Function() onUseCurrentLocation;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: controller,
            focusNode: focusNode,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => onSearch(),
            decoration: InputDecoration(
              hintText: 'Ville, village, lieu',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                onPressed: () => onSearch(),
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: isLoadingPosition
                  ? null
                  : () => onUseCurrentLocation(),
              icon: const Icon(Icons.my_location_rounded),
              label: const Text('Utiliser ma position'),
            ),
          ),
          if (isSearching) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(minHeight: 2),
          ],
        ],
      ),
    );
  }
}

class _PlaceResultTile extends StatelessWidget {
  const _PlaceResultTile({required this.place, required this.onTap});

  final PlaceSearchResult place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  Icons.place_outlined,
                  color: Theme.of(context).textTheme.bodySmall?.color,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        place.name,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (place.subtitle.isNotEmpty)
                        Text(
                          place.subtitle,
                          style: TextStyle(
                            color: Theme.of(context).textTheme.bodySmall?.color,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: Theme.of(context).dividerColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFA01414).withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFA01414).withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFA01414)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyLookupState extends StatelessWidget {
  const _EmptyLookupState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          Icon(
            Icons.public_rounded,
            size: 48,
            color: Theme.of(context).dividerColor,
          ),
          const SizedBox(height: 16),
          Text(
            'Météo à la demande',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Utilise ta position GPS ou recherche un lieu pour afficher sa météo détaillée.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
