import 'package:flutter/foundation.dart';

/// Log de depuración. En release no imprime nada (OWASP M9).
///
/// Nunca pasar aquí correos, contraseñas, tokens ni nombres de usuario.
void logDebug(String mensaje, [Object? error, StackTrace? stack]) {
  if (!kDebugMode) return;
  debugPrint('[LastDance] $mensaje');
  if (error != null) debugPrint('  error: $error');
  if (stack != null) debugPrint('$stack');
}
