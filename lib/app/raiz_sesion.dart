import 'package:flutter/material.dart';

import '../data/auth_repository.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/verificar_correo_screen.dart';
import '../features/ligas/mis_ligas_screen.dart';
import 'dependencias.dart';

/// Decide la pantalla según la sesión:
/// sin sesión → Login; sin verificar → Verifica tu correo; verificada → app.
///
/// Escucha la sesión en tiempo real: al registrarse, verificar el correo o
/// cerrar sesión, cambia sola de pantalla.
class RaizSesion extends StatefulWidget {
  const RaizSesion({super.key});

  @override
  State<RaizSesion> createState() => _RaizSesionState();
}

enum _Destino { login, verificar, app }

class _RaizSesionState extends State<RaizSesion> {
  _Destino? _anterior;

  _Destino _destino(UsuarioSesion? u) => u == null
      ? _Destino.login
      : (u.verificado ? _Destino.app : _Destino.verificar);

  /// Al cambiar de destino se quitan las pantallas apiladas encima
  /// (por ejemplo, Registro), para que no queden huérfanas.
  void _limpiarPilaSiCambio(_Destino nuevo) {
    if (_anterior != null && _anterior != nuevo) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).popUntil((r) => r.isFirst);
      });
    }
    _anterior = nuevo;
  }

  @override
  Widget build(BuildContext context) {
    final auth = Dependencias.of(context).auth;
    return StreamBuilder<UsuarioSesion?>(
      stream: auth.sesion,
      initialData: auth.actual,
      builder: (context, snapshot) {
        final usuario = snapshot.data;
        final destino = _destino(usuario);
        _limpiarPilaSiCambio(destino);
        return switch (destino) {
          _Destino.login => const LoginScreen(),
          _Destino.verificar => VerificarCorreoScreen(usuario: usuario!),
          _Destino.app => MisLigasScreen(usuario: usuario!),
        };
      },
    );
  }
}
