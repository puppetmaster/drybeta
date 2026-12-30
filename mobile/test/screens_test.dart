import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Brightness, SemanticsAction;

import 'package:flutter/material.dart' hide Brightness;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/controllers/site_controller.dart';
import 'package:meteogrimpe_app/main.dart';
import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/screens/home_screen.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(loadAppFont);

  /// Lance l'appli avec Saffres et Cormot-le-Grand en favoris.
  Future<FakeWeather> start(
    WidgetTester tester, {
    WeatherData? weather,
    Map<double, WeatherData> byLatitude = const {},
    bool hasNetwork = true,
    DateTime? at,
    List<String> favorites = const ['Cormot-le-Grand', 'Saffres'],
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    String? theme,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher
      ..textScaleFactorTestValue = textScale
      ..platformBrightnessTestValue = brightness;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({
      'favorite_sites': favorites,
      'theme_mode': ?theme,
    });

    final fake = FakeWeather(
      hasNetwork ? weather ?? testWeather() : null,
      byLatitude: byLatitude,
    );
    await tester.pumpWidget(
      DryBetaApp(
        controller: SiteController(
          weatherService: fake,
          now: () => at ?? testNow,
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    // les favoris se chargent l'un après l'autre
    for (var i = 0; i <= favorites.length; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pumpAndSettle();
    return fake;
  }

  /// Fait défiler jusqu'à [finder], même sous le pli.
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      150,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
  }

  Future<void> open(WidgetTester tester, Finder finder) async {
    await reveal(tester, finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('l’accueil donne le meilleur site, puis les autres', (
    tester,
  ) async {
    await start(tester);

    expect(find.textContaining(RegExp(r'^de \d+\u00a0h à \d+')), findsOne);
    expect(find.text('Tes autres sites'), findsOne);
    expect(find.text('Cormot-le-Grand'), findsOne);
    expect(find.text('Saffres'), findsOne);
  });

  testWidgets('température et vent se lisent sans ouvrir les graphiques', (
    tester,
  ) async {
    await start(tester);
    expect(find.textContaining('température à '), findsOne);
    expect(
      find.textContaining(RegExp(r'°, vent \d+\u00a0km/h$')),
      findsWidgets,
    );

    await open(tester, find.text('Saffres'));
    for (final label in ['Air', 'Vent', 'Humidité', 'Pluie']) {
      expect(find.text(label), findsOne);
    }
  });

  testWidgets('un orage demain : l’accueil le dit', (tester) async {
    await start(tester, weather: testWeather(storms: {24 + 13}));
    await tester.tap(find.text('Dim.'));
    await tester.pumpAndSettle();

    expect(find.text('Rien de bon dimanche'), findsOne);
    expect(find.textContaining('Orage vers 13'), findsWidgets);
  });

  testWidgets('sans favori : l’accueil propose d’en choisir', (tester) async {
    await start(tester, favorites: const []);

    expect(find.text('Choisis tes falaises'), findsOne);

    await tester.tap(find.text('Chercher un site'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'chatelet');
    await tester.pumpAndSettle();
    // les accents ne comptent pas
    expect(find.text('Bouilland - Le Châtelet'), findsOne);

    await tester.tap(find.byTooltip('Ajouter aux favoris'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Bouilland - Le Châtelet'), findsOne);
  });

  testWidgets('un site s’ouvre même s’il n’est pas en favori', (tester) async {
    final fake = await start(tester, favorites: const []);
    await tester.tap(find.text('Chercher un site'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ahuy');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ahuy'));
    await tester.pumpAndSettle();

    expect(fake.calls, hasLength(1));
    expect(find.text('Voir toute la météo'), findsOne);
  });

  testWidgets('sans réseau : la raison, puis un nouvel essai', (tester) async {
    final fake = await start(tester, hasNetwork: false);
    expect(find.text('Pas de réseau.'), findsOne);

    fake.weather = testWeather();
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.text('Pas de réseau.'), findsNothing);
    expect(find.text('Tes autres sites'), findsOne);
  });

  testWidgets('le curseur change l’heure de la fiche', (tester) async {
    // averse de 5 h à 8 h : mouillé le matin
    await start(tester, weather: testWeather(rain: {5: 4, 6: 4, 7: 4}));
    await open(tester, find.text('Saffres'));

    final slider = find.byType(Slider);
    final rect = tester.getRect(slider);
    // 7 h : un quinzième de la piste, qui commence à 24 px du bord
    final start7 = Offset(24 + (rect.width - 48) / 15, rect.center.dy);
    await tester.tapAt(start7);
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(slider).value, 7);
    expect(find.text('7\u00a0h'), findsOne);
    expect(find.text('Il pleut'), findsOne);
    expect(find.text('Attends que le rocher sèche.'), findsOne);

    // glisser au doigt jusqu'à 15 h
    await tester.dragFrom(start7, Offset((rect.width - 48) / 15 * 8, 0));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(slider).value, 15);
    expect(find.text('Rocher sec'), findsOne);
  });

  testWidgets('le curseur se règle au lecteur d’écran', (tester) async {
    final semantics = tester.ensureSemantics();
    await start(tester);
    await open(tester, find.text('Saffres'));

    final slider = find.byType(Slider);
    final before = tester.widget<Slider>(slider).value;
    final node = tester.getSemantics(slider);
    expect(node.value, '${before.round()}\u00a0h');
    node.owner!.performAction(node.id, SemanticsAction.increase);
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(slider).value, before + 1);
    semantics.dispose();
  });

  testWidgets('le meilleur favori passe en tête', (tester) async {
    final json =
        jsonDecode(File('assets/sites_bfc.json').readAsStringSync())
            as Map<String, dynamic>;
    final cormot = (json['sites'] as List)
        .map((s) => Site.fromJson(s as Map<String, dynamic>))
        .firstWhere((s) => s.nom == 'Cormot-le-Grand');
    await start(
      tester,
      byLatitude: {
        cormot.latitude: testWeather(rain: {for (var h = 0; h < 24; h++) h: 2}),
      },
    );

    final saffres = tester.getTopLeft(find.text('Saffres')).dy;
    expect(
      tester.getTopLeft(find.text('Cormot-le-Grand')).dy > saffres,
      isTrue,
    );
    expect(find.text('Mouillé toute la journée'), findsOne);
    expect(find.text('super'), findsWidgets);
  });

  testWidgets('orage pressenti : l’accueil prévient', (tester) async {
    await start(tester, weather: testWeather(cape: 2500, rainRisk: 60));

    expect(find.textContaining('rage possible vers'), findsWidgets);
  });

  testWidgets('site interdit : jamais conseillé, et la fiche dit pourquoi', (
    tester,
  ) async {
    const closed = 'Bouilland - La Combe à la Vieille';
    await start(tester, favorites: const [closed]);
    expect(find.textContaining(RegExp(r'^de \d+\u00a0h à')), findsNothing);
    expect(find.text('Accès interdit'), findsOne);

    await tester.tap(find.text(closed));
    await tester.pumpAndSettle();
    expect(find.textContaining('Interdit du 1er décembre'), findsOne);
    expect(find.textContaining('choisis un autre site'), findsOne);
    expect(find.text('Excellent'), findsNothing);
  });

  testWidgets('un favori disparu des données ne casse pas l’accueil', (
    tester,
  ) async {
    await start(tester, favorites: const ['Ancien nom']);

    expect(tester.takeException(), isNull);
    expect(find.text('Choisis tes falaises'), findsOne);
  });

  testWidgets('actualisation sans réseau : la météo chargée reste', (
    tester,
  ) async {
    final fake = await start(tester);
    fake
      ..weather = null
      ..error = const HandshakeException('portail Wi-Fi');
    await tester.fling(
      find.text('Tes autres sites'),
      const Offset(0, 500),
      900,
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(find.textContaining('Impossible de contacter'), findsOne);
    expect(find.textContaining(RegExp(r'^de \d+\u00a0h à')), findsOne);

    await open(tester, find.text('Saffres').first);
    expect(find.textContaining('Impossible de contacter'), findsOne);
    expect(find.text('Voir toute la météo'), findsOne);
  });

  testWidgets('rocher mouillé : la paroi le montre', (tester) async {
    final semantics = tester.ensureSemantics();
    await start(
      tester,
      weather: testWeather(rain: {for (var h = 0; h < 24; h++) h: 2}),
    );
    await open(tester, find.text('Saffres').first);

    expect(find.bySemanticsLabel(RegExp('Paroi mouillée')), findsOne);
    semantics.dispose();
  });

  testWidgets('orage dans les 6 h : la fiche alerte', (tester) async {
    await start(tester, weather: testWeather(storms: {15}));
    await open(tester, find.text('Saffres').first);

    expect(find.text('Orage proche'), findsOne);
  });

  testWidgets('changer de profil change la note', (tester) async {
    await start(tester, weather: testWeather(rainRisk: 60));
    final home = tester.element(find.byType(HomeScreen)).widget as HomeScreen;
    final site = home.controller.sites.firstWhere((s) => s.nom == 'Saffres');
    double best() => home.controller.forecastFor(site)!.days[1].best;
    final before = best();
    await home.controller.profileService.setProfile(ClimberProfile.boulderer);

    expect(best(), greaterThan(before));
  });

  testWidgets('décrire la falaise change son calcul et se garde', (
    tester,
  ) async {
    await start(tester);
    await open(tester, find.text('Saffres'));
    await open(tester, find.text('Décrire la falaise'));
    await tester.tap(find.text('Dévers'));
    await tester.tap(find.text('Abritée'));
    await tester.pumpAndSettle();
    await open(tester, find.text('Enregistrer'));

    final home =
        tester.element(find.byType(HomeScreen, skipOffstage: false)).widget
            as HomeScreen;
    final site = home.controller.sites.firstWhere((s) => s.nom == 'Saffres');
    expect((site.wallAngle, site.windExposure), (115, 'sheltered'));
    expect(home.controller.forecastFor(site)!.site.wallAngle, 115);

    final next = SiteController(weatherService: FakeWeather(null));
    addTearDown(next.dispose);
    rootBundle.clear();
    await tester.runAsync(next.loadSites);
    expect(next.sites.firstWhere((s) => s.nom == 'Saffres').wallAngle, 115);
  });

  testWidgets('donner son avis : gardé, puis copié depuis les réglages', (
    tester,
  ) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await start(tester);
    await open(tester, find.text('Saffres'));
    await open(tester, find.text('C’était comment ?'));
    // l'avis porte sur une heure déjà vécue, pas sur le créneau à venir
    expect(find.textContaining('à 10\u00a0h ?'), findsOne);
    await tester.tap(find.text('Bon').last);
    await tester.tap(find.text('Sec'));
    await tester.pumpAndSettle();
    await open(tester, find.text('Enregistrer mon avis'));
    expect(find.text('Avis enregistré. Merci !'), findsOne);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    // le message disparaît de lui-même
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Réglages'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Réglages'));
    await tester.pumpAndSettle();
    expect(find.textContaining('1 avis gardé'), findsOne);
    await open(tester, find.text('Copier mes avis'));
    final lines = copied!.split('\n');
    expect(lines, hasLength(2));
    expect(lines[1], startsWith('Saffres;2026-04-18T10:00;good;dry;'));
    expect(lines[1].split(';'), hasLength(lines[0].split(';').length));
  });

  testWidgets('la nuit tombée, l’appli montre demain', (tester) async {
    await start(tester, at: DateTime(2026, 4, 18, 21, 30));
    expect(find.text('Journée terminée'), findsNothing);
    expect(find.textContaining(RegExp(r'^de \d+\u00a0h à')), findsOne);

    await tester.tap(find.text('Chercher un site'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'saffres');
    await tester.pumpAndSettle();
    expect(find.textContaining('Demain : '), findsOne);
  });

  testWidgets('les réglages citent les sources', (tester) async {
    await start(tester);
    await tester.tap(find.byTooltip('Réglages'));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Voir les licences'));
    expect(find.textContaining('Open-Meteo.com'), findsOne);
  });

  testWidgets('le thème Topo 1955 se choisit et reste choisi', (tester) async {
    await start(tester);
    await tester.tap(find.byTooltip('Réglages'));
    await tester.pumpAndSettle();
    await open(tester, find.text('Topo 1955'));

    final context = tester.element(find.text('Topo 1955'));
    expect(context.dry.isTopo, isTrue);
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getString('theme_mode'), 'topo');
  });

  for (final (name, size, textScale, brightness, theme) in [
    ('petit écran', const Size(320, 568), 1.0, Brightness.light, null),
    ('texte doublé', const Size(360, 740), 2.0, Brightness.dark, null),
    ('tablette', const Size(1000, 700), 1.0, Brightness.light, null),
    ('topo, petit écran', const Size(320, 568), 1.0, Brightness.light, 'topo'),
    ('topo, texte doublé', const Size(360, 740), 2.0, Brightness.dark, 'topo'),
  ]) {
    testWidgets('$name : tous les écrans s’affichent sans déborder', (
      tester,
    ) async {
      await start(
        tester,
        weather: testWeather(rain: {5: 4, 6: 4, 40: 3}),
        size: size,
        textScale: textScale,
        brightness: brightness,
        theme: theme,
      );
      await open(tester, find.text('Saffres'));
      await open(tester, find.text('Voir toute la météo'));
      expect(find.text('Rayonnement direct'), findsOne);

      await tester.tap(find.text('Séchage'));
      await tester.pumpAndSettle();
      expect(find.text('Eau dans le massif'), findsOne);

      await tester.tap(find.text('Calcul'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Note à'), findsOne);

      await tester.tap(find.text('16 jours'));
      await tester.pumpAndSettle();
      expect(find.text('Auj.'), findsOne);
      await reveal(tester, find.textContaining('simple tendance'));
    });
  }
}
