import 'package:flutter/material.dart';

/// Tokens de color de Last Dance. Es el ÚNICO lugar con colores de la app
/// (los de los equipos viven en `data/equipos.dart`).
abstract final class AppColores {
  // --- Marca (LastDance_Logos/README.md) ---
  static const fondo = Color(0xFF080A16);
  static const primario = Color(0xFF50F91B);
  static const dorado = Color(0xFFFAD30A);
  static const texto = Color(0xFFFFFFFF);

  // --- Neutros derivados del fondo (contraste verificado en pruebas) ---
  /// Tarjetas, hojas y diálogos: un escalón más claro que el fondo.
  static const superficie = Color(0xFF12152A);

  /// Superficie elevada (campos de texto, chips neutros).
  static const superficieAlta = Color(0xFF1C2040);

  /// Bordes y divisores.
  static const borde = Color(0xFF2E3358);

  /// Texto secundario (≥ 4.5:1 sobre fondo y superficie).
  static const textoSecundario = Color(0xFFB4B9CC);

  /// Vida perdida / elementos deshabilitados (≥ 3:1 sobre fondo, uso no textual).
  static const gris = Color(0xFF6E7591);

  /// Errores (≥ 4.5:1 sobre fondo y superficie).
  static const error = Color(0xFFFF6B6B);

  /// Texto sobre botones verdes o dorados.
  static const textoSobrePrimario = fondo;
}
