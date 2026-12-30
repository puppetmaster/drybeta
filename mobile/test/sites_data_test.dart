import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/models/site.dart';
import 'package:meteogrimpe_app/services/scoring/fi_calculator.dart';

/// Une faute dans la fiche d'un site fausse sa note sans bruit : on la refuse.
void main() {
  final json =
      jsonDecode(File('assets/sites_bfc.json').readAsStringSync())
          as Map<String, dynamic>;
  final raw = (json['sites'] as List).cast<Map<String, dynamic>>();

  test('chaque nom est unique', () {
    final names = [for (final s in raw) s['nom']];
    expect(names.toSet(), hasLength(names.length));
  });

  for (final s in raw) {
    test('fiche ${s['nom']}', () {
      final site = Site.fromJson(s);
      expect(site.latitude, inInclusiveRange(46.1, 48.5));
      expect(site.longitude, inInclusiveRange(2.8, 7.2));
      expect(rockFrictionFactor.keys, contains(site.rockType));
      expect(site.wallOrientations, isNotEmpty);
      expect(Site.azimuths.keys, containsAll(site.wallOrientations));
      expect(const [
        'sheltered',
        'moderate',
        'exposed',
      ], contains(site.windExposure));
      for (final c in site.closures) {
        for (final date in [c.from, c.to]) {
          expect(date, matches(r'^(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$'));
        }
        expect(site.accessNote, isNotNull);
      }
      // une remarque de fermeture doit aussi être montrée au grimpeur
      final remarks = '${s['remarks'] ?? ''}'.toLowerCase();
      if (remarks.contains(RegExp('interdit|fermeture|fermée|arrêté'))) {
        expect(site.accessNote, isNotNull);
      }
    });
  }

  test('une fermeture passe le jour de l’an, bornes comprises', () {
    const winter = Closure('12-01', '07-15');
    expect(winter.contains(DateTime(2026, 12)), isTrue);
    expect(winter.contains(DateTime(2027, 1, 1)), isTrue);
    expect(winter.contains(DateTime(2027, 7, 15)), isTrue);
    expect(winter.contains(DateTime(2027, 7, 16)), isFalse);
    expect(winter.contains(DateTime(2027, 11, 30)), isFalse);

    const spring = Closure('02-15', '06-15');
    expect(spring.contains(DateTime(2027, 4)), isTrue);
    expect(spring.contains(DateTime(2027, 1, 1)), isFalse);
  });
}
