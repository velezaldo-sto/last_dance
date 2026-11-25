import 'dart:math' as math;
import 'dart:ui' show Color;

/// Cálculos de contraste según WCAG 2.x.
///
/// Se usan para garantizar texto legible (mínimo AA, 4.5:1) cuando el color
/// sale de datos (colores de los equipos) y no del tema.
abstract final class Contraste {
  /// Relación mínima AA para texto normal.
  static const double minimoAA = 4.5;

  static double _canal(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();

  /// Luminancia relativa (0 = negro, 1 = blanco).
  static double luminancia(Color color) =>
      0.2126 * _canal(color.r) +
      0.7152 * _canal(color.g) +
      0.0722 * _canal(color.b);

  /// Relación de contraste entre dos colores (1.0 a 21.0).
  static double relacion(Color a, Color b) {
    final la = luminancia(a);
    final lb = luminancia(b);
    final claro = math.max(la, lb);
    final oscuro = math.min(la, lb);
    return (claro + 0.05) / (oscuro + 0.05);
  }

  /// Devuelve [color] sin cambios si ya cumple [minimo] contra [fondo].
  /// Si no, lo mezcla lo mínimo necesario hacia blanco o negro (el extremo
  /// que más se aleja del fondo) hasta cumplir.
  static Color ajustar(
    Color color,
    Color fondo, {
    double minimo = minimoAA,
  }) {
    if (relacion(color, fondo) >= minimo) return color;
    const blanco = Color(0xFFFFFFFF);
    const negro = Color(0xFF000000);
    final destino =
        relacion(blanco, fondo) >= relacion(negro, fondo) ? blanco : negro;
    // Búsqueda binaria de la mezcla mínima que cumple.
    var bajo = 0.0;
    var alto = 1.0;
    for (var i = 0; i < 20; i++) {
      final medio = (bajo + alto) / 2;
      if (relacion(Color.lerp(color, destino, medio)!, fondo) >= minimo) {
        alto = medio;
      } else {
        bajo = medio;
      }
    }
    return Color.lerp(color, destino, alto)!;
  }

  /// Devuelve un fondo derivado de [fondo] sobre el cual [texto] cumple
  /// [minimo]. Mueve el fondo en dirección contraria al texto.
  static Color ajustarFondo(
    Color fondo,
    Color texto, {
    double minimo = minimoAA,
  }) {
    if (relacion(texto, fondo) >= minimo) return fondo;
    const blanco = Color(0xFFFFFFFF);
    const negro = Color(0xFF000000);
    final destino = luminancia(texto) > 0.5 ? negro : blanco;
    var bajo = 0.0;
    var alto = 1.0;
    for (var i = 0; i < 20; i++) {
      final medio = (bajo + alto) / 2;
      if (relacion(texto, Color.lerp(fondo, destino, medio)!) >= minimo) {
        alto = medio;
      } else {
        bajo = medio;
      }
    }
    return Color.lerp(fondo, destino, alto)!;
  }
}
