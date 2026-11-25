import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/firebase_init.dart';
import '../core/theme/app_theme.dart';
import 'splash_screen.dart';

/// La interfaz es 100 % en español de México.
const localeApp = Locale('es', 'MX');

class LastDanceApp extends StatelessWidget {
  const LastDanceApp({super.key, this.inicializar = inicializarFirebase});

  /// Inyectable para pruebas de widgets (sin Firebase real).
  final Future<void> Function() inicializar;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Last Dance',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.oscuro,
      darkTheme: AppTheme.oscuro,
      themeMode: ThemeMode.dark,
      locale: localeApp,
      supportedLocales: const [localeApp],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: SplashScreen(inicializar: inicializar),
    );
  }
}
