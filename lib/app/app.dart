import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/constants/app_colors.dart';
import '../core/providers/app_settings_provider.dart';

/// Global navigator key — lets any service push routes without a BuildContext.
final geoAlarmNavigatorKey = GlobalKey<NavigatorState>();

class GeoAlarmApp extends StatelessWidget {
  final Widget initialPage;

  const GeoAlarmApp({super.key, required this.initialPage});

  @override
  Widget build(BuildContext context) {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
    );

    return ProviderScope(
      child: _AppRoot(initialPage: initialPage),
    );
  }
}

class _AppRoot extends ConsumerWidget {
  final Widget initialPage;

  const _AppRoot({required this.initialPage});

  static const _scaffoldLight = Color(0xFFF2F2F7);
  static const _cardLight     = Colors.white;
  static const _scaffoldDark  = Color(0xFF1C1C1E);
  static const _cardDark      = Color(0xFF2C2C2E);

  static ThemeData _lightTheme() => ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.light,
          surface: _cardLight,
        ),
        scaffoldBackgroundColor: _scaffoldLight,
        cardColor: _cardLight,
        cardTheme: const CardThemeData(color: _cardLight),
        appBarTheme: const AppBarTheme(
          backgroundColor: _scaffoldLight,
          foregroundColor: Colors.black,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        dividerColor: Color(0xFFE5E7EB),
      );

  static ThemeData _darkTheme() => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.dark,
          surface: _cardDark,
        ),
        scaffoldBackgroundColor: _scaffoldDark,
        cardColor: _cardDark,
        cardTheme: const CardThemeData(color: _cardDark),
        appBarTheme: const AppBarTheme(
          backgroundColor: _scaffoldDark,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        dividerColor: Color(0xFF3A3A3C),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);

    return MaterialApp(
      navigatorKey: geoAlarmNavigatorKey,
      title: 'GeoAlarm',
      debugShowCheckedModeBanner: false,
      theme: _lightTheme(),
      darkTheme: _darkTheme(),
      themeMode: settings.themeMode,
      locale: settings.locale,
      supportedLocales: const [Locale('en'), Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: initialPage,
    );
  }
}
