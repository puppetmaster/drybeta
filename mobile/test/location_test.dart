import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/controllers/site_controller.dart';
import 'package:meteogrimpe_app/services/location_service.dart';
import 'package:meteogrimpe_app/services/place_search_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  void android(Future<Object?> Function(MethodCall call)? handler) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(LocationService.channel, handler);

  tearDown(() => android(null));

  test('rend la position donnée par Android', () async {
    android((call) async {
      expect(call.method, 'getCurrentPosition');
      return <String, double>{'latitude': 47.1, 'longitude': 4.8};
    });

    final position = await LocationService().currentPosition();

    expect(position.latitude, 47.1);
    expect(position.longitude, 4.8);
  });

  test('deux demandes simultanées n’en font qu’une', () async {
    var calls = 0;
    android((_) async {
      calls++;
      return <String, double>{'latitude': 47.1, 'longitude': 4.8};
    });
    final service = LocationService();

    await Future.wait(<Future<void>>[
      service.currentPosition(),
      service.currentPosition(),
    ]);
    expect(calls, 1);

    await service.currentPosition();
    expect(calls, 2);
  });

  for (final (code, text) in <(String, String)>[
    ('disabled', 'désactivée'),
    ('denied', 'Autorise'),
    ('blocked', 'réglages'),
    ('unavailable', 'Impossible'),
  ]) {
    test('explique l’échec « $code »', () async {
      android((_) async => throw PlatformException(code: code));

      await expectLater(
        LocationService().currentPosition(),
        throwsA(
          isA<LocationException>().having(
            (e) => e.message,
            'message',
            contains(text),
          ),
        ),
      );
    });
  }

  test('échoue proprement là où le code Android manque', () async {
    await expectLater(
      LocationService().currentPosition(),
      throwsA(isA<LocationException>()),
    );
  });

  group('Autour de moi', () {
    late FakeWeather weather;
    late SiteController controller;

    setUp(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      weather = FakeWeather(testWeather());
      controller = SiteController(weatherService: weather, now: () => testNow);
      await controller.loadSites();
    });

    tearDown(() => controller.dispose());

    test('range les sites par distance, chacun avec sa météo', () async {
      // à 0,01° au nord d'Arcenant (47.1333, 4.85), soit environ 1,1 km
      android(
        (_) async => <String, double>{'latitude': 47.1433, 'longitude': 4.85},
      );

      await controller.locate();

      expect(controller.placeErrorMessage, isNull);
      expect(controller.place?.name, 'moi');
      final nearby = controller.nearbySites;
      expect(nearby, hasLength(controller.sites.length));
      expect(nearby.first.site.nom, 'Arcenant');
      expect(nearby.first.distanceKm, closeTo(1.11, 0.01));
      expect(nearby[1].distanceKm, greaterThan(nearby.first.distanceKm));

      // la météo demandée est celle des sites, pas celle du téléphone
      expect(weather.calls, hasLength(5));
      expect(weather.calls.first, (47.1333, 4.85));
      expect(controller.forecastFor(nearby.first.site), isNotNull);
      expect(controller.forecastFor(nearby[5].site), isNull);
    });

    test('un lieu cherché ne passe pas pour la position', () async {
      await controller.selectPlace(
        const PlaceSearchResult(name: 'Nice', latitude: 43.7, longitude: 7.27),
      );

      expect(controller.place?.name, 'Nice');
      // l'écran prévient au-delà de 100 km
      expect(controller.nearbySites.first.distanceKm, greaterThan(100));

      controller.clearPlace();
      expect(controller.place, isNull);
    });

    test('affiche la raison d’un refus', () async {
      android((_) async => throw PlatformException(code: 'blocked'));

      await controller.locate();

      expect(controller.placeErrorMessage, contains('réglages'));
      expect(controller.place, isNull);
      expect(controller.isLocating, isFalse);
    });
  });
}
