import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/controllers/site_controller.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/screens/site_screen.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/utils/format.dart';
import 'package:meteogrimpe_app/widgets/site_row.dart';

/// Tous les sites : par nom, par village, ou du plus proche au plus loin d'un
/// lieu.
class SearchScreen extends StatefulWidget {
  const SearchScreen({
    required this.controller,
    this.startsAround = false,
    super.key,
  });

  final SiteController controller;

  /// Cherche tout de suite autour du téléphone.
  final bool startsAround;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _text = TextEditingController();

  /// Au-delà, les sites de la région ne sont plus « autour ».
  static const double _farKm = 100;

  SiteController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _controller.clearPlace();
      if (widget.startsAround) _controller.locate();
    });
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_controller, _text]),
    builder: (context, _) {
      final c = context.dry;
      return Scaffold(
        backgroundColor: c.sky,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _searchField(c),
              Expanded(
                child: ColoredBox(
                  color: c.ground,
                  child: _controller.place == null ? _byName() : _byDistance(),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  Widget _searchField(DryColors c) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 8, 16, 10),
    child: Row(
      children: [
        BackButton(color: c.ink),
        Expanded(
          child: TextField(
            controller: _text,
            autofocus: !widget.startsAround,
            textInputAction: TextInputAction.search,
            style: context.type(17, weight: 600, color: c.ink),
            cursorColor: c.ink,
            onChanged: (_) {
              if (_controller.place != null) _controller.clearPlace();
            },
            onSubmitted: (_) {
              if (_matches.isEmpty) _controller.searchPlaces(_text.text);
            },
            decoration: InputDecoration(
              hintText: 'Site, village ou lieu',
              hintStyle: context.type(17, color: c.ink),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              enabledBorder: _border(c),
              focusedBorder: _border(c),
              suffixIcon: _text.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Effacer',
                      color: c.ink,
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _text.clear();
                        _controller.clearPlace();
                      },
                    ),
            ),
          ),
        ),
      ],
    ),
  );

  OutlineInputBorder _border(DryColors c) => OutlineInputBorder(
    borderRadius: context.dry.corner,
    borderSide: BorderSide(color: c.ink, width: 2),
  );

  /// Sites dont le nom ou le village contient le texte, accents ignorés.
  List<Site> get _matches {
    final query = foldAccents(_text.text.trim());
    return [
      for (final site in _controller.sites)
        if (foldAccents('${site.nom} ${site.town}').contains(query)) site,
    ];
  }

  Widget _byName() {
    final query = _text.text.trim();
    final sites = _matches;
    final error = _controller.placeErrorMessage;
    final suggestions = _controller.placeSuggestions;

    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (_controller.isLocating || _controller.isSearchingPlaces)
          const LinearProgressIndicator(minHeight: 3),
        if (error != null) _Note(error),
        if (query.isEmpty)
          _LinkRow(
            icon: Icons.my_location_rounded,
            text: 'Autour de moi',
            onTap: _controller.isLocating ? null : _controller.locate,
          )
        else if (suggestions.isEmpty)
          _LinkRow(
            icon: Icons.place_outlined,
            text: 'Sites autour de « $query »',
            onTap: _controller.isSearchingPlaces
                ? null
                : () => _controller.searchPlaces(query),
          ),
        for (final place in suggestions)
          _LinkRow(
            icon: Icons.place_outlined,
            text: place.name,
            detail: place.subtitle,
            onTap: () {
              FocusScope.of(context).unfocus();
              _controller.selectPlace(place);
            },
          ),
        if (suggestions.isEmpty)
          for (final site in sites)
            _row(site, detail: site.town == site.nom ? null : site.town),
      ],
    );
  }

  Widget _byDistance() {
    final place = _controller.place!;
    final nearby = _controller.nearbySites;
    final nearest = nearby.firstOrNull;

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: nearby.length + 1,
      itemBuilder: (context, i) {
        if (i > 0) {
          final (:site, :distanceKm) = nearby[i - 1];
          return _row(site, detail: 'à ${_distance(distanceKm)}');
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Autour de ${place.name}',
                  style: context.type(20, weight: 800),
                ),
              ),
              if (nearest != null && nearest.distanceKm > _farKm)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'DryBeta ne connaît que la Bourgogne-Franche-Comté : le '
                    'site le plus proche est à '
                    '${_distance(nearest.distanceKm)}.',
                    style: context.type(15),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  String _distance(double km) => km < 10 ? '${fr(km)} km' : '${km.round()} km';

  Widget _row(Site site, {String? detail}) {
    final forecast = _controller.forecastFor(site);
    final day = forecast?.nextDay ?? 0;
    return SiteRow(
      name: site.nom,
      detail: detail,
      day: forecast?.days[day],
      isTomorrow: day == 1,
      fallback: _controller.isLoadingSite(site.nom)
          ? 'Chargement de la météo'
          : _controller.errorFor(site.nom),
      trailing: FavoriteButton(
        isFavorite: _controller.isFavorite(site.nom),
        onPressed: () => _controller.toggleFavorite(site),
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              SiteScreen(controller: _controller, site: site, day: day),
        ),
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.text,
    required this.onTap,
    this.detail = '',
  });

  final IconData icon;
  final String text;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        minTileHeight: 56,
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        shape: Border(bottom: BorderSide(color: c.rule)),
        leading: Icon(icon, color: c.onGround),
        title: Text(
          text,
          style: context.type(17, weight: 700, color: c.onGround),
        ),
        subtitle: detail.isEmpty ? null : Text(detail),
        onTap: onTap,
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
    child: Text(text, style: context.type(15, weight: 600)),
  );
}
