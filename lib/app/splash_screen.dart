import 'package:flutter/material.dart';

import '../widgets/estados.dart';

/// Splash: logo mientras se inicializan Firebase y App Check. Si falla,
/// muestra el error con "Reintentar". Después, [RaizSesion] decide a dónde ir.
class SplashScreen extends StatelessWidget {
  const SplashScreen({
    super.key,
    required this.fallo,
    required this.onReintentar,
  });

  final bool fallo;
  final VoidCallback onReintentar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: fallo
            ? EstadoError(
                mensaje: 'No pudimos conectar con el servidor. '
                    'Revisa tu conexión e inténtalo de nuevo.',
                onReintentar: onReintentar,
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
                    const SizedBox(
                      width: 28,
                      height: 28,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
