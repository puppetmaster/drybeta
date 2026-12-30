import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/controllers/site_controller.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/screens/technical_screen.dart';
import 'package:meteogrimpe_app/services/scoring/ci_calculator.dart';
import 'package:meteogrimpe_app/services/site_forecast.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/utils/app_utils.dart';
import 'package:meteogrimpe_app/utils/format.dart';
import 'package:meteogrimpe_app/widgets/weather_strip.dart';
import 'package:meteogrimpe_app/widgets/day_bar.dart';
import 'package:meteogrimpe_app/widgets/hour_slider.dart';
import 'package:meteogrimpe_app/widgets/rock_scene.dart';
import 'package:meteogrimpe_app/widgets/site_row.dart';
import 'package:meteogrimpe_app/widgets/site_sheets.dart';

/// Fiche d'un site : sa paroi, sa note et ce qui l'explique, à l'heure choisie.
class SiteScreen extends StatefulWidget {
  const SiteScreen({
    required this.controller,
    required this.site,
    this.day = 0,
    super.key,
  });

  final SiteController controller;
  final Site site;

  /// 0 : aujourd'hui.
  final int day;

  @override
  State<SiteScreen> createState() => _SiteScreenState();
}

class _SiteScreenState extends State<SiteScreen> {
  /// Heure choisie ; null : le début du meilleur créneau.
  int? _hour;

  SiteController get _controller => widget.controller;

  Site get _site => _controller.current(widget.site);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _controller.loadWeather(_site),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final c = context.dry;
      final forecast = _controller.forecastFor(_site);
      final day = forecast?.days.elementAtOrNull(widget.day);
      final hour = _hour ?? day?.startHour ?? firstClimbingHour;

      return Scaffold(
        backgroundColor: c.sky,
        body: SafeArea(
          bottom: false,
          child: ColoredBox(
            color: c.ground,
            child: ListView(
              padding: EdgeInsets.only(
                bottom: 16 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                _Scene(
                  site: _site,
                  forecast: forecast,
                  selected: day?.at(hour),
                  star: FavoriteButton(
                    isFavorite: _controller.isFavorite(_site.nom),
                    onPressed: () => _controller.toggleFavorite(_site),
                    color: c.ink,
                  ),
                ),
                if (_site.accessNote case final note?) _AccessNote(note),
                if (forecast == null || day == null)
                  _Missing(
                    error: _controller.errorFor(_site.nom),
                    isLoading: _controller.isLoadingSite(_site.nom),
                    onRetry: () => _controller.loadWeather(_site, force: true),
                  )
                else
                  ..._details(forecast, day, hour),
              ],
            ),
          ),
        ),
      );
    },
  );

  List<Widget> _details(SiteForecast forecast, DayForecast day, int hour) {
    final selected = day.at(hour);
    final sentence = widget.day == 0
        ? day.sentence
        : '${capitalize(weekday(day.date))} : ${lowerFirst(day.sentence)}';

    final error = _controller.errorFor(_site.nom);

    return [
      if (error != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
          child: Text(
            '$error ${_controller.weatherAgeOf(_site)}.',
            style: context.type(15, weight: 600),
          ),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
        child: Text(
          widget.day > DayForecast.reliableDays
              ? '$sentence. Dans ${widget.day} jours : à confirmer.'
              : sentence,
          style: context.type(16, weight: 600),
        ),
      ),
      HourSlider(
        min: firstClimbingHour,
        max: lastClimbingHour,
        value: hour,
        label: hourText(hour),
        ticks: const {6: '6 h', 11: '11 h', 16: '16 h', 21: '21 h'},
        track: DayBar(day: day, height: 12),
        onChanged: (h) => setState(() => _hour = h),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WeatherStrip(selected.weather),
            const SizedBox(height: 16),
            // deux lignes réservées : le reste ne saute pas quand l'heure change
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  day.isClosed
                      ? 'Accès interdit ce jour-là : choisis un autre site.'
                      : selected.score.advice,
                  style: context.type(18, weight: 700, height: 1.25),
                ),
              ),
            ),
            const SizedBox(height: 6),
            for (final (name, value, why) in _criteria(selected))
              _Criterion(name: name, value: value, why: why),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TechnicalScreen(
                    controller: _controller,
                    site: _site,
                    day: widget.day,
                    hour: hour,
                  ),
                ),
              ),
              child: const Text('Voir toute la météo'),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => _giveFeedback(forecast, hour),
              child: const Text('C’était comment ?'),
            ),
            TextButton(
              onPressed: _describe,
              child: const Text('Décrire la falaise'),
            ),
          ],
        ),
      ),
    ];
  }

  Future<void> _describe() async {
    final details = await askSiteDetails(context, _site);
    if (details != null) await _controller.describeSite(_site, details);
  }

  /// L'avis porte sur aujourd'hui, à l'heure choisie si elle est passée.
  Future<void> _giveFeedback(SiteForecast forecast, int hour) async {
    final now = forecast.now.hour;
    final past = forecast.days.first.at(
      widget.day == 0 && hour < now ? hour : now,
    );
    final messenger = ScaffoldMessenger.of(context);
    final answer = await askFeedback(context, past);
    if (answer == null) return;
    await _controller.feedback.add(
      forecast,
      past,
      felt: answer.felt,
      rock: answer.rock,
    );
    messenger.showSnackBar(
      const SnackBar(content: Text('Avis enregistré. Merci !')),
    );
  }

  double _felt(HourlyWeather w) =>
      w.apparentTemperature ?? windChill(w.temperature, w.windSpeed);

  List<(String, double, String)> _criteria(HourForecast h) => [
    (
      'Sécheresse',
      h.score.rdi,
      h.score.drying.isFrozen
          ? 'Rocher gelé'
          : h.isWet
          ? 'Rocher mouillé'
          : 'Rocher sec',
    ),
    (
      'Adhérence',
      h.score.fi,
      h.score.hasCondensation
          ? 'Condensation sur le rocher'
          : 'Rocher à ${h.score.rockTemperature.round()}°',
    ),
    ('Confort', h.score.ci, 'Ressenti ${_felt(h.weather).round()}°'),
    (
      'Stabilité',
      h.score.si,
      'Pluie : ${h.weather.precipitationProbability.round()} % de risque',
    ),
  ];
}

/// Haut de la fiche : le site, sa note à l'heure choisie et sa paroi.
class _Scene extends StatelessWidget {
  const _Scene({
    required this.site,
    required this.forecast,
    required this.selected,
    required this.star,
  });

  final Site site;
  final SiteForecast? forecast;
  final HourForecast? selected;
  final Widget star;

  static const double _wallHeight = 250;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    final selected = this.selected;
    final state = selected == null
        ? RockState.dry
        : RockState.of(site, selected);

    return ColoredBox(
      color: c.sky,
      child: CustomPaint(
        painter: RockScenePainter(
          colors: c,
          state: state,
          wallHeight: _wallHeight,
          showsBolts: true,
          // au trait, elle gênerait la lecture d'un texte agrandi
          showsHill: !c.isTopo || !isLargeText(context),
          sunMoves: true,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  BackButton(color: c.ink),
                  star,
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      site.nom,
                      style: context.type(
                        30,
                        weight: 800,
                        width: 80,
                        height: 1.02,
                        color: c.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _description,
                    style: context.type(15, height: 1.35, color: c.ink),
                  ),
                ],
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _wallHeight - 8),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  20,
                  RockScenePainter.wallWidth(_wallHeight) - 24,
                  16,
                ),
                child: selected == null
                    ? null
                    : Semantics(
                        container: true,
                        label: state.description,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FittedBox(
                              child: Text(
                                fr(selected.score.ccs),
                                semanticsLabel:
                                    '${fr(selected.score.ccs)} sur 10',
                                style: context.type(
                                  84,
                                  weight: 800,
                                  width: 75,
                                  height: 0.95,
                                  spacing: -2.5,
                                  color: c.figure,
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _word(selected),
                              style: context.type(
                                17,
                                weight: 700,
                                color: c.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String get _description {
    final faces = site.wallOrientations;
    final routes = site.numberOfRoutes;
    final height = site.maxHeight;
    return [
      '${capitalize(rockTypeLabel(site.rockType))}, '
          'face ${_enumerate(faces)}.',
      if (routes != null)
        '$routes voies'
            '${site.minGrade != null && site.maxGrade != null ? ' du ${site.minGrade} au ${site.maxGrade}' : ''}'
            '${height != null ? ', $height m au plus haut' : ''}.',
    ].join(' ');
  }

  String _enumerate(List<String> items) => items.length < 2
      ? items.join()
      : '${items.sublist(0, items.length - 1).join(', ')} et ${items.last}';

  /// Un mot pour l'heure : l'interdiction, le danger, puis l'eau, puis la note.
  String _word(HourForecast h) {
    if (site.isClosedOn(h.time)) return 'Accès interdit';
    if (h.score.thunderstormAlert) return 'Orage proche';
    if (h.isRaining) return 'Il pleut';
    if (h.score.drying.isFrozen) return 'Rocher gelé';
    if (h.isWet) {
      final dryAt = forecast!.dryAfter(h.time);
      if (dryAt == null) return 'Mouillé, pas sec avant 16 jours';
      return isSameDay(dryAt, h.time)
          ? 'Mouillé, sec à ${hourText(dryAt.hour)}'
          : 'Mouillé, sec ${shortDate(dryAt)} à ${hourText(dryAt.hour)}';
    }
    if (h.score.ccs >= 8) return 'Excellent';
    if (h.score.ccs >= goodScore) return 'Bon';
    return h.score.ccs >= 4 ? 'Acceptable' : 'Médiocre';
  }
}

/// Restriction d'accès, avant toute note.
class _AccessNote extends StatelessWidget {
  const _AccessNote(this.note);

  final String note;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: c.onGround, width: 2),
        borderRadius: context.dry.corner,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded, color: c.onGround, size: 24),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$note Vérifie sur place : les dates peuvent changer.',
              style: context.type(15, weight: 600, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }
}

class _Criterion extends StatelessWidget {
  const _Criterion({
    required this.name,
    required this.value,
    required this.why,
  });

  final String name;
  final double value;
  final String why;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    final title = Text(name, style: context.type(15, weight: 700, width: 95));
    final isLarge = isLargeText(context);

    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.rule)),
        ),
        child: Row(
          children: [
            if (!isLarge) ...[
              Expanded(flex: 3, child: title),
              const SizedBox(width: 10),
            ],
            Expanded(
              flex: 6,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isLarge) title,
                  Text(why, style: context.type(15, width: 95)),
                  const SizedBox(height: 4),
                  ExcludeSemantics(
                    child: LinearProgressIndicator(
                      value: value / 10,
                      minHeight: 5,
                      backgroundColor: c.rule,
                      color: value < 5 ? c.barWet : c.onGround,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 36),
              child: Text(
                fr(value),
                textAlign: TextAlign.end,
                style: context.type(17, weight: 800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Météo en chargement, ou en échec.
class _Missing extends StatelessWidget {
  const _Missing({
    required this.error,
    required this.isLoading,
    required this.onRetry,
  });

  final String? error;
  final bool isLoading;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (isLoading) const LinearProgressIndicator(minHeight: 3),
      Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isLoading
                  ? 'Chargement de la météo'
                  : error ?? 'Météo indisponible',
              style: context.type(17, weight: 600),
            ),
            if (!isLoading) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: onRetry,
                child: const Text('Réessayer'),
              ),
            ],
          ],
        ),
      ),
    ],
  );
}
