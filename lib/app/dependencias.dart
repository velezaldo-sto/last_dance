import 'package:flutter/widgets.dart';

import '../data/auth_repository.dart';
import '../data/usuarios_repository.dart';

/// Repositorios de la app, disponibles para cualquier pantalla con
/// `Dependencias.of(context)`. En pruebas se reemplazan por falsos.
class Dependencias extends InheritedWidget {
  const Dependencias({
    super.key,
    required this.auth,
    required this.usuarios,
    required super.child,
  });

  final AuthRepository auth;
  final UsuariosRepository usuarios;

  static Dependencias of(BuildContext context) {
    final d = context.dependOnInheritedWidgetOfExactType<Dependencias>();
    assert(d != null, 'Falta Dependencias arriba en el árbol de widgets');
    return d!;
  }

  @override
  bool updateShouldNotify(Dependencias oldWidget) =>
      auth != oldWidget.auth || usuarios != oldWidget.usuarios;
}

/// Crea los repositorios reales. Se llama después de inicializar Firebase.
typedef Repositorios = ({AuthRepository auth, UsuariosRepository usuarios});

typedef CrearDependencias = Repositorios Function();

Repositorios dependenciasFirebase() =>
    (auth: FirebaseAuthRepository(), usuarios: FirestoreUsuariosRepository());
