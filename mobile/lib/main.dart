import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:meteogrimpe_app/controllers/site_controller.dart';
import 'package:meteogrimpe_app/screens/home_screen.dart';
import 'package:meteogrimpe_app/services/theme_service.dart';
import 'package:meteogrimpe_app/theme/dry_theme.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    for (final font in const ['Archivo', 'Besley']) {
      yield LicenseEntryWithLineBreaks([
        font,
      ], await rootBundle.loadString('assets/fonts/$font-OFL.txt'));
    }
  });
  runApp(const DryBetaApp());
}

class DryBetaApp extends StatefulWidget {
  const DryBetaApp({this.controller, super.key});

  /// Contrôleur de remplacement, pour les tests.
  final SiteController? controller;

  @override
  State<DryBetaApp> createState() => _DryBetaAppState();
}

class _DryBetaAppState extends State<DryBetaApp> {
  final ThemeService _themeService = ThemeService();
  late final SiteController _controller = widget.controller ?? SiteController();

  @override
  void initState() {
    super.initState();
    _themeService.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _themeService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _themeService,
    builder: (context, _) => MaterialApp(
      title: 'DryBeta',
      debugShowCheckedModeBanner: false,
      theme: dryTheme(
        _themeService.theme == AppTheme.topo ? DryColors.topo : DryColors.day,
      ),
      darkTheme: dryTheme(DryColors.night),
      themeMode: switch (_themeService.theme) {
        AppTheme.system => ThemeMode.system,
        AppTheme.dark => ThemeMode.dark,
        AppTheme.light || AppTheme.topo => ThemeMode.light,
      },
      home: HomeScreen(controller: _controller, themeService: _themeService),
    ),
  );
}
