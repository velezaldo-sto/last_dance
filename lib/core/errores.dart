/// Error que la interfaz puede mostrar tal cual: mensaje en español,
/// sin detalles técnicos ni datos personales.
class ErrorApp implements Exception {
  const ErrorApp(this.mensaje, {this.codigo});

  final String mensaje;

  /// Código original (de Firebase), solo para lógica y logs de depuración.
  final String? codigo;

  @override
  String toString() => 'ErrorApp($codigo)';
}

/// Mensajes genéricos (OWASP M3): nunca confirman si un correo existe.
abstract final class MensajesError {
  static const generico = 'Algo salió mal. Inténtalo de nuevo.';
  static const sinConexion =
      'Sin conexión. Revisa tu internet e inténtalo de nuevo.';
  static const credenciales = 'Correo o contraseña incorrectos.';
  static const demasiadosIntentos =
      'Demasiados intentos. Espera unos minutos e inténtalo de nuevo.';
  static const cuentaDeshabilitada =
      'Esta cuenta está deshabilitada. Escríbele al administrador de la app.';
  static const correoNoDisponible =
      'No pudimos crear la cuenta con ese correo. Si ya tienes cuenta, '
      'inicia sesión o recupera tu contraseña.';
  static const contrasenaDebil =
      'La contraseña no cumple los requisitos: mínimo 8 caracteres.';
  static const correoInvalido = 'Revisa el formato del correo.';
  static const sesionVencida =
      'Tu sesión expiró. Cierra sesión y vuelve a entrar.';
  static const sinPermiso = 'No tienes permiso para hacer esto.';
  static const pendienteDeConexion =
      'Sin conexión: el cambio todavía no se guarda en el servidor. '
      'Se guardará solo cuando vuelvas a tener internet.';

  /// Traduce un código de Firebase Auth a un mensaje para el usuario.
  static String deAuth(String codigo) => switch (codigo) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' ||
        'invalid-login-credentials' =>
          credenciales,
        'invalid-email' => correoInvalido,
        'user-disabled' => cuentaDeshabilitada,
        'too-many-requests' => demasiadosIntentos,
        'network-request-failed' => sinConexion,
        'email-already-in-use' => correoNoDisponible,
        'weak-password' || 'password-does-not-meet-requirements' =>
          contrasenaDebil,
        'requires-recent-login' || 'user-token-expired' => sesionVencida,
        _ => generico,
      };

  /// Traduce un código de Cloud Firestore a un mensaje para el usuario.
  static String deFirestore(String codigo) => switch (codigo) {
        'unavailable' || 'deadline-exceeded' => sinConexion,
        'permission-denied' => sinPermiso,
        'unauthenticated' => sesionVencida,
        _ => generico,
      };
}
