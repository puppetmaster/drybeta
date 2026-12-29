import 'package:flutter/material.dart';
import 'package:meteogrimpe_app/controllers/site_controller.dart';
import 'package:meteogrimpe_app/services/theme_service.dart';
import 'screens/home_screen.dart';
import 'screens/sites_screen.dart';
import 'screens/weather_lookup_screen.dart';

void main() {
  runApp(const DryBetaApp());
}

class DryBetaApp extends StatefulWidget {
  const DryBetaApp({super.key});

  @override
  State<DryBetaApp> createState() => _DryBetaAppState();
}

class _DryBetaAppState extends State<DryBetaApp> {
  late final ThemeService _themeService;

  @override
  void initState() {
    super.initState();
    _themeService = ThemeService();
    _themeService.load();
  }

  @override
  void dispose() {
    _themeService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _themeService,
      builder: (context, _) {
        return MaterialApp(
          title: 'DryBeta',
          debugShowCheckedModeBanner: false,
          theme: _buildLightTheme(),
          darkTheme: _buildDarkTheme(),
          themeMode: _themeService.themeMode,
          home: MainScaffold(themeService: _themeService),
        );
      },
    );
  }

  ThemeData _buildLightTheme() {
    const bgColor = Color(0xFFF7F4ED);
    const surfaceColor = Color(0xFFF1F8F1);
    const surfaceHigh = Color(0xFFFFFFFF);
    const primaryGreen = Color(0xFF74A67F);
    const borderGreen = Color(0xFFC6E3CB);
    const textColor = Color(0xFF243128);
    const mutedText = Color(0xFF6F8675);

    final colorScheme = const ColorScheme.light(
      primary: primaryGreen,
      secondary: Color(0xFFF0A020),
      surface: surfaceColor,
      onSurface: textColor,
      onPrimary: Colors.white,
      outline: borderGreen,
    );

    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: bgColor,
      colorScheme: colorScheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: bgColor,
        foregroundColor: textColor,
        elevation: 0,
        titleTextStyle: TextStyle(
          color: textColor,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surfaceHigh,
        selectedItemColor: primaryGreen,
        unselectedItemColor: mutedText,
        type: BottomNavigationBarType.fixed,
      ),
      cardTheme: CardThemeData(
        color: surfaceHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFFE8F1E8),
        labelStyle: const TextStyle(fontSize: 11, color: mutedText),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: BorderSide.none,
      ),
      dividerColor: borderGreen,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceHigh,
        hintStyle: const TextStyle(color: mutedText),
        prefixIconColor: mutedText,
        suffixIconColor: mutedText,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderGreen),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primaryGreen, width: 1.4),
        ),
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: textColor),
        bodyMedium: TextStyle(color: textColor),
        bodySmall: TextStyle(color: mutedText),
        titleMedium: TextStyle(color: textColor),
        titleLarge: TextStyle(color: textColor),
      ),
    );
  }

  ThemeData _buildDarkTheme() {
    const bgColor = Color(0xFF171A18);
    const surfaceColor = Color(0xFF202522);
    const surfaceHigh = Color(0xFF262C28);
    const primaryGreen = Color(0xFF8DB696);
    const borderGreen = Color(0xFF355543);
    const textColor = Color(0xFFF2F5F1);
    const mutedText = Color(0xFFAAB8AE);

    final colorScheme = const ColorScheme.dark(
      primary: primaryGreen,
      secondary: Color(0xFFF0A020),
      surface: surfaceColor,
      onSurface: textColor,
      onPrimary: Color(0xFF101512),
      outline: borderGreen,
    );

    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgColor,
      colorScheme: colorScheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: bgColor,
        foregroundColor: textColor,
        elevation: 0,
        titleTextStyle: TextStyle(
          color: textColor,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: surfaceHigh,
        selectedItemColor: primaryGreen,
        unselectedItemColor: mutedText,
        type: BottomNavigationBarType.fixed,
      ),
      cardTheme: CardThemeData(
        color: surfaceHigh,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFF2A332D),
        labelStyle: const TextStyle(fontSize: 11, color: mutedText),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        side: BorderSide.none,
      ),
      dividerColor: borderGreen,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceHigh,
        hintStyle: const TextStyle(color: mutedText),
        prefixIconColor: mutedText,
        suffixIconColor: mutedText,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderGreen),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primaryGreen, width: 1.4),
        ),
      ),
      textTheme: const TextTheme(
        bodyLarge: TextStyle(color: textColor),
        bodyMedium: TextStyle(color: textColor),
        bodySmall: TextStyle(color: mutedText),
        titleMedium: TextStyle(color: textColor),
        titleLarge: TextStyle(color: textColor),
      ),
    );
  }
}

class MainScaffold extends StatefulWidget {
  const MainScaffold({required this.themeService, super.key});

  final ThemeService themeService;

  @override
  State<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends State<MainScaffold> {
  late final SiteController _controller;
  int _currentIndex = 1; // Favoris par défaut (comme dans le screenshot)

  @override
  void initState() {
    super.initState();
    _controller = SiteController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      SitesScreen(controller: _controller),
      HomeScreen(controller: _controller, themeService: widget.themeService),
      WeatherLookupScreen(controller: _controller),
    ];

    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: screens),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.terrain), label: 'Sites'),
          BottomNavigationBarItem(icon: Icon(Icons.star), label: 'Favoris'),
          BottomNavigationBarItem(icon: Icon(Icons.public), label: 'Meteo'),
        ],
      ),
    );
  }
}
