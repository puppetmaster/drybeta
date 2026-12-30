import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/controllers/site_controller.dart';
import 'package:meteogrimpe_app/main.dart';
import 'package:meteogrimpe_app/services/local_weather.dart';
import 'package:meteogrimpe_app/services/location_service.dart';
import 'package:meteogrimpe_app/services/weather.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

String _plain(String text) => text.replaceAll('\u00a0', ' ');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadAppFont);

  var asked = 0;
  String? refusal;

  setUp(() {
    asked = 0;
    refusal = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(LocationService.channel, (_) async {
          asked++;
          if (refusal case final code?) throw PlatformException(code: code);
          return <String, double>{'latitude': 48.85661, 'longitude': 2.35222};
        });
  });

  LocalForecast forecast({
    Map<int, double> rain = const {},
    Set<int> storms = const {},
  }) => LocalForecast(testWeather(rain: rain, storms: storms), testNow);

  group('Prévision', () {
    test('de l’heure en cours aux 16 jours', () {
      final f = forecast();
      expect(f.current.time, DateTime(2026, 4, 18, 10));
      expect(f.next, hasLength(24));
      expect(f.days, hasLength(16));
      expect(f.days.first.date, DateTime(2026, 4, 18));
    });

    test('dit ce qui arrive', () {
      String outlook(Map<int, double> rain, [Set<int> storms = const {}]) =>
          _plain(forecast(rain: rain, storms: storms).outlook);

      expect(outlook({}), 'Pas de pluie dans les 24 h');
      expect(outlook({16: 2}), 'Pluie vers 16 h');
      expect(outlook({26: 2}), 'Pluie demain vers 2 h');
      expect(outlook({10: 1, 11: 1}), 'Pluie, fin vers 12 h');
      expect(
        outlook({for (var h = 0; h < 48; h++) h: 1}),
        'Pluie encore 24 h au moins',
      );
      expect(outlook({12: 2}, {18}), 'Orage vers 18 h');
    });

    test('le temps qui marque la journée', () {
      expect(forecast().days.first.sky, Sky.clear);
      expect(forecast(rain: {12: 0.2}).days.first.sky, Sky.clear);
      expect(forecast(rain: {12: 3}).days.first.sky, Sky.rain);
      expect(forecast(storms: {15}).days.first.sky, Sky.storm);
    });
  });

  Future<FakeWeather> start(
    WidgetTester tester, {
    bool wasAsked = false,
    WeatherData? local,
    Size size = const Size(390, 844),
    double textScale = 1,
    String? theme,
    List<String> favorites = const ['Saffres'],
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({
      'favorite_sites': favorites,
      'theme_mode': ?theme,
      if (wasAsked) 'local_weather': true,
    });
    final fake = FakeWeather(testWeather())..localWeather = local;
    await tester.pumpWidget(
      DryBetaApp(
        controller: SiteController(weatherService: fake, now: () => testNow),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    return fake;
  }

  const ask = 'Voir la météo là où je suis';

  testWidgets('rien n’est lu avant de l’avoir demandé', (tester) async {
    final fake = await start(tester);
    expect(asked, 0);

    await tester.tap(find.text(ask));
    await tester.pumpAndSettle();

    expect(asked, 1);
    // à 1 km près : le service météo ne sait pas où est le téléphone au juste
    expect(fake.localCalls, [(48.86, 2.35)]);
    expect(find.text('Ici : ciel dégagé'), findsOne);
  });

  testWidgets('demandée une fois, elle s’affiche au lancement', (tester) async {
    await start(tester, wasAsked: true);
    expect(asked, 1);
    expect(find.text(ask), findsNothing);
    expect(find.textContaining('Ici : '), findsOne);
  });

  testWidgets('sans falaise choisie, la météo est là aussi', (tester) async {
    await start(tester, wasAsked: true, favorites: const []);
    expect(find.textContaining('Ici : '), findsOne);
    expect(find.text('Choisis tes falaises'), findsOne);
  });

  testWidgets('position refusée : la raison, et pas de relance seule', (
    tester,
  ) async {
    refusal = 'denied';
    await start(tester, wasAsked: true);
    expect(find.textContaining('Autorise la localisation'), findsOne);

    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(asked, 1);

    refusal = null;
    await tester.tap(find.text(ask));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ici : '), findsOne);
  });

  testWidgets('à l’étranger, l’heure est celle du lieu', (tester) async {
    // 10 h 20 à Paris l'été, 9 h 20 à Lisbonne
    await start(
      tester,
      wasAsked: true,
      local: WeatherData(
        hourly: testWeather().hourly,
        utcOffset: const Duration(hours: 1),
      ),
    );
    await tester.tap(find.textContaining('Ici : '));
    await tester.pumpAndSettle();
    expect(find.text('10\u00a0h'), findsWidgets);
    expect(find.text('Là'), findsOne);
    expect(
      tester.widget<Slider>(find.byType(Slider, skipOffstage: false)).value,
      9,
    );
  });

  for (final (name, size, textScale, theme) in [
    ('petit écran', const Size(320, 568), 1.0, null),
    ('texte très gros', const Size(360, 740), 2.0, null),
    ('thème topo', const Size(390, 844), 1.3, 'topo'),
  ]) {
    testWidgets('$name : la page ne déborde pas', (tester) async {
      await start(
        tester,
        wasAsked: true,
        local: testWeather(rain: {12: 3, 13: 12.5}),
        size: size,
        textScale: textScale,
        theme: theme,
      );
      await tester.tap(find.textContaining('Ici : '));
      await tester.pumpAndSettle();
      expect(find.text('Là où tu es'), findsOne);
      await tester.scrollUntilVisible(
        find.textContaining('simple tendance'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
