/// Validaciones de formularios (OWASP M4). Devuelven el mensaje de error en
/// español o `null` si el valor es válido, como espera `TextFormField`.
///
/// Las reglas de Firestore repiten las validaciones de nombre y premio: la UI
/// orienta al usuario, las reglas protegen.
abstract final class Validadores {
  static const int nombreMax = 30;
  static const int contrasenaMin = 8;

  /// Límite de Firebase Auth para contraseñas.
  static const int contrasenaMax = 4096;

  static final RegExp _correo = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  /// Caracteres de control (saltos de línea, tabuladores, etc.).
  static final RegExp _control = RegExp(r'[\u0000-\u001F\u007F]');

  /// Nombre limpio, tal como se guarda en Firestore.
  static String limpiarNombre(String valor) => valor.trim();

  /// Correo limpio, tal como se envía a Firebase Auth.
  static String limpiarCorreo(String valor) => valor.trim();

  static String? nombre(String? valor) {
    final v = limpiarNombre(valor ?? '');
    if (v.isEmpty) return 'Escribe tu nombre.';
    if (v.length > nombreMax) return 'Máximo $nombreMax caracteres.';
    if (_control.hasMatch(v)) return 'El nombre no puede tener saltos de línea.';
    return null;
  }

  static const int premioMax = 120;

  /// Nombre de la liga: mismas reglas que el nombre del jugador (1–30).
  static String? nombreLiga(String? valor) {
    final v = limpiarNombre(valor ?? '');
    if (v.isEmpty) return 'Escribe el nombre de la liga.';
    if (v.length > nombreMax) return 'Máximo $nombreMax caracteres.';
    if (_control.hasMatch(v)) return 'El nombre no puede tener saltos de línea.';
    return null;
  }

  /// Premio: obligatorio, 1–120 caracteres.
  static String? premio(String? valor) {
    final v = (valor ?? '').trim();
    if (v.isEmpty) return 'Escribe el premio (por ejemplo, "Una cena").';
    if (v.length > premioMax) return 'Máximo $premioMax caracteres.';
    if (_control.hasMatch(v)) return 'El premio no puede tener saltos de línea.';
    return null;
  }

  static String? correo(String? valor) {
    final v = limpiarCorreo(valor ?? '');
    if (v.isEmpty) return 'Escribe tu correo.';
    if (!_correo.hasMatch(v)) return 'Revisa el formato del correo.';
    return null;
  }

  /// Contraseña para registrarse (aplica la política: mínimo 8).
  static String? contrasenaNueva(String? valor) {
    final v = valor ?? '';
    if (v.isEmpty) return 'Escribe una contraseña.';
    if (v.length < contrasenaMin) {
      return 'Debe tener al menos $contrasenaMin caracteres.';
    }
    if (v.length > contrasenaMax) return 'La contraseña es demasiado larga.';
    return null;
  }

  /// Contraseña para iniciar sesión: solo se exige que no esté vacía, para
  /// no revelar la política al atacante ni bloquear cuentas antiguas.
  static String? contrasenaLogin(String? valor) {
    if ((valor ?? '').isEmpty) return 'Escribe tu contraseña.';
    return null;
  }

  static String? confirmarContrasena(String? valor, String original) {
    if ((valor ?? '').isEmpty) return 'Vuelve a escribir la contraseña.';
    if (valor != original) return 'Las contraseñas no coinciden.';
    return null;
  }
}
