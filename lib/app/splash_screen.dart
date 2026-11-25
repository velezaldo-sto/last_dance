import 'package:flutter/material.dart';

import '../core/logger.dart';
import '../widgets/estados.dart';

/// Splash: muestra el logo mientras se inicializan Firebase y App Check.
///
/// En la fase 2 decide a dónde mandar al usuario según su sesión y si su
/// correo está verificado.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.inicializar});

  final Future<void> Function() inicializar;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

enum _Estado { cargando, listo, error }

class _SplashScreenState extends State<SplashScreen> {
  _Estado _estado = _Estado.cargando;

  @override
  void initState() {
    super.initState();
    _ejecutar();
  }

  Future<void> _ejecutar() async {
    setState(() => _estado = _Estado.cargando);
    try {
      await widget.inicializar();
      if (mounted) setState(() => _estado = _Estado.listo);
    } catch (e, st) {
      logDebug('Falló la inicialización', e, st);
      if (mounted) setState(() => _estado = _Estado.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: _estado == _Estado.error
            ? EstadoError(
                mensaje: 'No pudimos conectar con el servidor. '
                    'Revisa tu conexión e inténtalo de nuevo.',
                onReintentar: _ejecutar,
              )
            : Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      label: 'Last Dance',
                      image: true,
                      child: Image.asset(
                        'assets/icon/logo_last_dance.png',
                        width: 220,
                        excludeFromSemantics: true,
                      ),
                    ),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: _estado == _Estado.cargando
                          ? const CircularProgressIndicator(strokeWidth: 3)
                          : null,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
