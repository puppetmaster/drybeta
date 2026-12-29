import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:meteogrimpe_app/controllers/site_controller.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/screens/search_screen.dart';
import 'package:meteogrimpe_app/screens/site_screen.dart';
import 'package:meteogrimpe_app/services/site_forecast.dart';
import 'package:meteogrimpe_app/services/theme_service.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:meteogrimpe_app/utils/format.dart';
import 'package:meteogrimpe_app/widgets/choice_tabs.dart';
import 'package:meteogrimpe_app/widgets/rock_scene.dart';
import 'package:meteogrimpe_app/widgets/settings_sheet.dart';
import 'package:meteogrimpe_app/widgets/site_row.dart';

/// Nombre de jours proposés à l'accueil et dans la météo détaillée.
const int plannedDays = 5;

/// « Auj. », puis « Dim. », « Lun. »…
List<String> dayTabLabels(DateTime now) => [
  'Auj.',
  for (var d = 1; d < plannedDays; d++)
    capitalize(shortWeekday(DateTime(now.year, now.month, now.day + d))),
];

/// Où grimper : le meilleur favori du jour, puis les autres.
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
  /// Jour choisi ; null : aujourd'hui, ou demain une fois la nuit tombée.
  int? _chosenDay;

  SiteController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _controller.initialize(),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final c = context.dry;
      final now = _controller.now;
      final day = _chosenDay ?? _controller.nextDay;

      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: Theme.of(context).brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: c.sky,
          body: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child: ColoredBox(
                    color: c.ground,
                    child: RefreshIndicator(
                      onRefresh: _controller.refresh,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.only(bottom: 16),
                        children: _content(day, now),
                      ),
                    ),
                  ),
                ),
                _BottomBar(
                  onSearch: _openSearch,
                  onLocate: () => _openSearch(around: true),
                  onSettings: _openSettings,
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  List<Widget> _content(int day, DateTime now) {
    if (_controller.isLoading || !_controller.isInitialized) {
      final error = _controller.errorMessage;
      return [
        _Hero(
          title: error == null || _controller.isLoading
              ? 'Je regarde la météo de tes falaises'
              : error,
          state: RockState.dry,
        ),
        if (_controller.isLoading)
          const LinearProgressIndicator(minHeight: 3)
        else if (error != null)
          _Action('Réessayer', _controller.initialize),
      ];
    }

    if (!_controller.hasFavorites) {
      return [
        const _Hero(
          title: 'Choisis tes falaises',
          lines: [
            'Ajoute-les en favori :',
            'je te dirai où et',
            'quand y aller.',
          ],
          state: RockState.dry,
        ),
        _Action('Voir les falaises autour de moi', () {
          _openSearch(around: true);
        }),
      ];
    }

    final ranked = _controller.rankedFavorites(day);
    DayForecast? dayOf(Site site) =>
        _controller.forecastFor(site)?.days.elementAtOrNull(day);
    final top = ranked.first;
    final topDay = dayOf(top);
    final error = _controller.errorMessage;
    final others = topDay == null ? ranked : ranked.sublist(1);

    return [
      _Hero(
        tabs: ChoiceTabs(
          labels: dayTabLabels(now),
          words: [for (var d = 0; d < plannedDays; d++) _wordFor(d, ranked)],
          selected: day,
          onSelected: (d) => setState(() => _chosenDay = d),
          foreground: context.dry.ink,
          background: context.dry.sky,
        ),
        title: topDay == null
            ? _missing(top)
            : topDay.isGood
            ? top.nom
            : 'Rien de bon ${day == 0 ? 'aujourd’hui' : weekday(topDay.date)}',
        subtitle: topDay == null
            ? null
            : topDay.isGood
            ? 'de ${hourText(topDay.window!.start.hour)} à ${hourText(topDay.window!.end.hour)}'
            : topDay.isClosed
            ? top.nom
            : 'Au mieux : ${top.nom}',
        score: topDay == null || topDay.isClosed ? null : topDay.best,
        start: topDay?.at(topDay.startHour),
        lines: topDay == null ? const [] : _reasons(topDay),
        state: topDay == null
            ? RockState.dry
            : RockState.of(top, topDay.at(topDay.startHour)),
        onTap: topDay == null ? null : () => _openSite(top, day),
      ),
      if (error != null) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Text(error, style: archivo(15, weight: 600)),
        ),
        _Action('Réessayer', _controller.refresh),
      ],
      if (others.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 2),
          child: Semantics(
            header: true,
            child: Text('Tes autres sites', style: archivo(18, weight: 800)),
          ),
        ),
      for (final site in others)
        SiteRow(
          name: site.nom,
          day: dayOf(site),
          fallback: _missing(site),
          onTap: () => _openSite(site, day),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
        child: Text(
          _controller.lastSyncLabel(),
          style: archivo(14, color: context.dry.soft),
        ),
      ),
    ];
  }

  String _missing(Site site) => _controller.errorFor(site.nom) == null
      ? 'Chargement de la météo'
      : 'Météo indisponible';

  /// Ce que vaut le jour [day] pour le meilleur des favoris.
  String _wordFor(int day, List<Site> favorites) {
    var best = -1.0;
    for (final site in favorites) {
      final forecast = _controller.forecastFor(site);
      final planned = forecast?.days.elementAtOrNull(day);
      final score = planned == null
          ? -1.0
          : planned.isClosed
          ? 0.0
          : planned.best;
      if (score > best) best = score;
    }
    if (best < 0) return '–';
    if (best >= 8) return 'super';
    if (best >= goodScore) return 'bon';
    return best >= 4 ? 'moyen' : 'non';
  }

  List<String> _reasons(DayForecast day) {
    if (!day.isGood) {
      return [
        for (final part in day.sentence.split(', ')) capitalize(part),
        capitalize(day.weatherSummary),
      ];
    }
    final start = day.at(day.startHour);
    final storm = day.stormRisk;
    final rain = day.rain;
    return [
      'Rocher sec, à ${start.score.rockTemperature.round()}°',
      'Vent ${start.weather.windSpeed.round()}\u00a0km/h',
      if (storm != null) 'Orage possible vers ${hourText(storm.hour)}',
      if (rain != null)
        'Pluie vers ${hourText(rain.hour)}'
      else
        'Pluie : ${day.rainRisk.round()}\u00a0% de risque',
    ];
  }

  void _openSite(Site site, int day) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SiteScreen(controller: _controller, site: site, day: day),
    ),
  );

  void _openSearch({bool around = false}) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          SearchScreen(controller: _controller, startsAround: around),
    ),
  );

  void _openSettings() => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => SettingsSheet(
      profileService: _controller.profileService,
      themeService: widget.themeService,
    ),
  );
}

/// Le haut de l'accueil : la réponse, et la paroi peinte selon son état.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.title,
    required this.state,
    this.tabs,
    this.subtitle,
    this.score,
    this.start,
    this.lines = const [],
    this.onTap,
  });

  final Widget? tabs;
  final String title;
  final String? subtitle;
  final double? score;

  /// L'heure dont la température s'affiche sur la paroi.
  final HourForecast? start;
  final List<String> lines;
  final RockState state;
  final VoidCallback? onTap;

  static const double _wallHeight = 226;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    TextStyle ink(TextStyle style) => style.copyWith(color: c.ink);

    return ColoredBox(
      color: c.sky,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (tabs != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: tabs,
            ),
          CustomPaint(
            painter: RockScenePainter(
              colors: c,
              state: state,
              wallHeight: _wallHeight,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 300),
                  child: MergeSemantics(
                    child: Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 24),
                                child: Text(
                                  title,
                                  style: ink(
                                    archivo(
                                      31,
                                      weight: 800,
                                      width: 80,
                                      height: 1.02,
                                    ),
                                  ),
                                ),
                              ),
                              Padding(
                                // la paroi occupe la droite
                                padding: EdgeInsets.only(
                                  right:
                                      RockScenePainter.wallWidth(_wallHeight) -
                                      24,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (subtitle != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: Text(
                                          subtitle!,
                                          style: ink(
                                            archivo(21, weight: 700, width: 88),
                                          ),
                                        ),
                                      ),
                                    if (score != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 14),
                                        child: Text.rich(
                                          TextSpan(
                                            text: fr(score!),
                                            style: ink(
                                              archivo(
                                                60,
                                                weight: 800,
                                                width: 75,
                                                height: 1,
                                                spacing: -1.8,
                                              ),
                                            ),
                                            children: [
                                              TextSpan(
                                                text: ' sur\u00a010',
                                                style: ink(
                                                  archivo(
                                                    17,
                                                    weight: 600,
                                                    spacing: 0,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 10),
                                    for (final line in lines)
                                      Text(
                                        line,
                                        style: ink(archivo(15, height: 1.35)),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (start case final start?)
                          Positioned(
                            right: 16,
                            bottom: 84,
                            width: RockScenePainter.wallWidth(_wallHeight) - 44,
                            child: _WallTemperature(start),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// La température de l'air, en grand sur la paroi. Un liseré clair la garde
/// lisible sur le rocher sec comme sur les pans mouillés.
class _WallTemperature extends StatelessWidget {
  const _WallTemperature(this.hour);

  final HourForecast hour;

  @override
  Widget build(BuildContext context) {
    final degrees = '${hour.weather.temperature.round()}°'.replaceFirst(
      '-',
      '−',
    );
    final time = 'air à ${hourText(hour.hour)}';
    return Semantics(
      label: '$degrees, $time',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          children: [
            _outlined(
              context,
              degrees,
              archivo(68, weight: 800, width: 75, height: 1, spacing: -1.8),
              9,
            ),
            _outlined(context, time, archivo(15, weight: 700), 6),
          ],
        ),
      ),
    );
  }

  Widget _outlined(
    BuildContext context,
    String text,
    TextStyle style,
    double outline,
  ) => Stack(
    children: [
      Text(
        text,
        style: style.copyWith(
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = outline
            ..color = context.dry.rockLight,
        ),
      ),
      Text(text, style: style.copyWith(color: RockScenePainter.ink)),
    ],
  );
}

class _Action extends StatelessWidget {
  const _Action(this.label, this.onPressed);

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
    child: SizedBox(
      width: double.infinity,
      child: OutlinedButton(onPressed: onPressed, child: Text(label)),
    ),
  );
}

/// Chercher, autour de moi, réglages : toujours sous le pouce.
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.onSearch,
    required this.onLocate,
    required this.onSettings,
  });

  final VoidCallback onSearch;
  final VoidCallback onLocate;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final c = context.dry;
    return Material(
      color: c.ground,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.rule)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onSearch,
                    style: OutlinedButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      textStyle: archivo(16),
                    ),
                    child: const Text('Chercher un site'),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  onPressed: onLocate,
                  tooltip: 'Autour de moi',
                  color: c.onGround,
                  iconSize: 26,
                  icon: const Icon(Icons.my_location_rounded),
                ),
                IconButton(
                  onPressed: onSettings,
                  tooltip: 'Réglages',
                  color: c.onGround,
                  iconSize: 26,
                  icon: const Icon(Icons.tune_rounded),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
