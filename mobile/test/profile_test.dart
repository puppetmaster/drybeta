import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/models/climber_profile.dart';
import 'package:meteogrimpe_app/services/feedback_service.dart';
import 'package:meteogrimpe_app/services/profile_service.dart';
import 'package:meteogrimpe_app/services/theme_service.dart';
import 'package:meteogrimpe_app/widgets/settings_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('profil par défaut, gardé après un choix', () async {
    final service = ProfileService();
    await service.load();
    expect(service.profile, ClimberProfile.intermediate);

    await service.setProfile(ClimberProfile.boulderer);
    final next = ProfileService();
    await next.load();
    expect(next.profile, ClimberProfile.boulderer);
  });

  test('valeur enregistrée inconnue : profil par défaut', () async {
    SharedPreferences.setMockInitialValues({'climber_profile': 'inconnu'});
    final service = ProfileService();
    await service.load();
    expect(service.profile, ClimberProfile.intermediate);
  });

  testWidgets('choisir un profil dans les réglages', (tester) async {
    final service = ProfileService();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsSheet(
            profileService: service,
            themeService: ThemeService(),
            feedback: FeedbackService(),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Grande voie'));
    await tester.pump();

    expect(service.profile, ClimberProfile.multipitch);
  });
}
