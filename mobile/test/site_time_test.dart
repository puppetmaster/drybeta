import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/services/solar_calculator.dart';
import 'package:meteogrimpe_app/utils/site_time.dart';

// Ces attentes valent dans tout fuseau : la CI les rejoue dans plusieurs.
void main() {
  group('siteTimeAt', () {
    for (final (utc, wall) in <(DateTime, DateTime)>[
      (DateTime.utc(2026, 1, 15, 12), DateTime(2026, 1, 15, 13)),
      (DateTime.utc(2026, 7, 15, 12), DateTime(2026, 7, 15, 14)),
      // d'un jour et d'une année à l'autre
      (DateTime.utc(2026, 7, 15, 22, 30), DateTime(2026, 7, 16, 0, 30)),
      (DateTime.utc(2026, 12, 31, 23, 5), DateTime(2027, 1, 1, 0, 5)),
      // changements d'heure : 29 mars et 25 octobre 2026
      (DateTime.utc(2026, 3, 29, 0, 59), DateTime(2026, 3, 29, 1, 59)),
      (DateTime.utc(2026, 3, 29, 1), DateTime(2026, 3, 29, 3)),
      (DateTime.utc(2026, 10, 25, 0, 59), DateTime(2026, 10, 25, 2, 59)),
      (DateTime.utc(2026, 10, 25, 2), DateTime(2026, 10, 25, 3)),
      // le 31 est un dimanche
      (DateTime.utc(2024, 3, 31, 1), DateTime(2024, 3, 31, 3)),
    ]) {
      test('$utc', () {
        expect(siteTimeAt(utc), wall);
        expect(siteTimeAt(utc.toLocal()), wall);
      });
    }
  });

  test('siteUtcOffset suit l’heure d’été européenne', () {
    int hours(int month, int day, int hour) =>
        siteUtcOffset(DateTime(2026, month, day, hour)).inHours;

    expect(hours(1, 15, 12), 1);
    expect(hours(7, 15, 12), 2);
    // les États-Unis changent d'heure le 8 mars et le 1er novembre
    expect(hours(3, 15, 12), 1);
    expect(hours(10, 28, 12), 1);
    expect(hours(3, 29, 1), 1);
    expect(hours(3, 29, 4), 2);
    expect(hours(10, 25, 1), 2);
    expect(hours(10, 25, 4), 1);
  });

  group('Soleil à Besançon', () {
    const solar = SolarCalculator();
    const lat = 47.2378;
    const lon = 6.0241;

    test('au plus haut et plein sud vers 13 h 38 au solstice d’été', () {
      final noon = solar.solarPosition(lat, lon, DateTime(2026, 6, 21, 13, 38));
      expect(noon.azimuth, closeTo(180, 1.5));
      expect(noon.elevation, closeTo(66.2, 0.3));
    });

    test('plein sud vers 12 h 34 au solstice d’hiver', () {
      final noon = solar.solarPosition(
        lat,
        lon,
        DateTime(2026, 12, 21, 12, 34),
      );
      expect(noon.azimuth, closeTo(180, 1.5));
      expect(noon.elevation, closeTo(19.3, 0.3));
    });

    test('lever une heure plus tard après le passage à l’heure d’été', () {
      int sunrise(int day) {
        final time = solar
            .sunriseSunset(lat, lon, DateTime(2026, 3, day))
            .sunrise;
        return time.hour * 60 + time.minute;
      }

      expect(sunrise(29) - sunrise(28), inInclusiveRange(56, 60));
    });
  });
}
