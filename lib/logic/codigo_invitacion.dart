import 'dart:math';

/// Códigos de invitación de 6 caracteres `A-Z0-9`.
///
/// Usa `Random.secure()` (OWASP M10): el código es lo único que protege la
/// entrada a una liga, así que no debe ser predecible.
abstract final class CodigoInvitacion {
  static const longitud = 6;
  static const _alfabeto = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  static final RegExp formato = RegExp(r'^[A-Z0-9]{6}$');

  static String generar([Random? random]) {
    final r = random ?? Random.secure();
    return List.generate(
      longitud,
      (_) => _alfabeto[r.nextInt(_alfabeto.length)],
    ).join();
  }

  /// Normaliza lo que escribe el usuario: mayúsculas y sin espacios.
  static String normalizar(String valor) =>
      valor.replaceAll(RegExp(r'\s'), '').toUpperCase();

  static bool esValido(String valor) => formato.hasMatch(valor);
}
