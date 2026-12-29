import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meteogrimpe_app/main.dart';

void main() {
  testWidgets('App démarre et affiche la navigation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const DryBetaApp());
    expect(find.byType(BottomNavigationBar), findsOneWidget);
    expect(find.text('Favoris'), findsOneWidget);
    expect(find.text('Sites'), findsOneWidget);
  });
}
