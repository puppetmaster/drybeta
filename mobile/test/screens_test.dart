import 'dart:ui' show Brightness, SemanticsAction;

import 'package:flutter/material.dart' hide Brightness;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/controllers/site_controller.dart';
import 'package:meteogrimpe_app/main.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(loadAppFont);

  /// Lance l'appli avec Saffres et Cormot-le-Grand en favoris.
  Future<FakeWeather> start(
    WidgetTester tester, {
    WeatherData? weather,
    bool hasNetwork = true,
    List<String> favorites = const ['Cormot-le-Grand', 'Saffres'],
    Size size = const Size(390, 844),
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher
      ..textScaleFactorTestValue = textScale
      ..platformBrightnessTestValue = brightness;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({'favorite_sites': favorites});

    final fake = FakeWeather(hasNetwork ? weather ?? testWeather() : null);
    await tester.pumpWidget(
      DryBetaApp(
        controller: SiteController(weatherService: fake, now: () => testNow),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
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

  testWidgets('un orage demain : l’accueil le dit', (tester) async {
    await start(tester, weather: testWeather(storms: {24 + 16}));
    await tester.tap(find.text('Dim.'));
    await tester.pumpAndSettle();

    expect(find.text('Rien de bon dimanche'), findsOne);
    expect(find.textContaining('Orage vers 16'), findsWidgets);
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
    expect(find.text('Pluie'), findsOne);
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

  for (final (name, size, textScale, brightness) in [
    ('petit écran', const Size(320, 568), 1.0, Brightness.light),
    ('texte doublé', const Size(360, 740), 2.0, Brightness.dark),
    ('tablette', const Size(1000, 700), 1.0, Brightness.light),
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
