import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/firebase_init.dart';
import '../core/logger.dart';
import '../core/theme/app_theme.dart';
import 'dependencias.dart';
import 'raiz_sesion.dart';
import 'splash_screen.dart';

/// La interfaz es 100 % en español de México.
const localeApp = Locale('es', 'MX');

class LastDanceApp extends StatefulWidget {
  const LastDanceApp({
    super.key,
    this.inicializar = inicializarFirebase,
    this.crearDependencias = dependenciasFirebase,
  });

  /// Inyectables para pruebas de widgets (sin Firebase real).
  final Future<void> Function() inicializar;
  final CrearDependencias crearDependencias;

  @override
  State<LastDanceApp> createState() => _LastDanceAppState();
}

class _LastDanceAppState extends State<LastDanceApp> {
  Repositorios? _deps;
  bool _fallo = false;

  @override
  void initState() {
    super.initState();
    _iniciar();
  }

  Future<void> _iniciar() async {
    setState(() => _fallo = false);
    try {
      await widget.inicializar();
      final deps = widget.crearDependencias();
      if (mounted) setState(() => _deps = deps);
    } catch (e, st) {
      logDebug('Falló la inicialización', e, st);
      if (mounted) setState(() => _fallo = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final deps = _deps;
    return MaterialApp(
      title: 'Last Dance',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.oscuro,
      darkTheme: AppTheme.oscuro,
      themeMode: ThemeMode.dark,
      locale: localeApp,
      supportedLocales: const [localeApp],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Los repositorios van ARRIBA del Navigator para que cualquier pantalla,
      // diálogo u hoja que se abra encima pueda usarlos.
      builder: (context, child) => deps == null
          ? child!
          : Dependencias(
              auth: deps.auth,
              usuarios: deps.usuarios,
              ligas: deps.ligas,
              jornada: deps.jornada,
              admin: deps.admin,
              child: child!,
            ),
      home: deps != null
          ? const RaizSesion()
          : SplashScreen(fallo: _fallo, onReintentar: _iniciar),
    );
  }
}
