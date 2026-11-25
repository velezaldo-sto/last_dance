import 'package:flutter/painting.dart' show Color;

import '../core/contraste.dart';
import '../core/theme/colores.dart';

/// Un equipo de la Premier League 2026-27.
///
/// Solo nombre, código y colores: no se usan escudos ni logos oficiales.
class Equipo {
  const Equipo({
    required this.codigo,
    required this.nombre,
    required this.primario,
    required this.secundario,
    required this.textoSobrePrimario,
  });

  final String codigo;
  final String nombre;
  final Color primario;
  final Color secundario;
  final Color textoSobrePrimario;

  /// Fondo del chip. Es el primario, oscurecido/aclarado lo mínimo para que
  /// [textoSobrePrimario] cumpla 4.5:1 (solo cambia en ARS y SUN).
  Color get fondoChip => Contraste.ajustarFondo(primario, textoSobrePrimario);

  /// Color para escribir el nombre como texto suelto sobre el fondo de la app.
  /// Usa el primario si cumple 4.5:1; si no, lo aclara hasta cumplir.
  Color get colorTextoSobreFondo =>
      Contraste.ajustar(primario, AppColores.fondo);

  @override
  String toString() => 'Equipo($codigo)';
}

/// Catálogo cerrado de los 20 equipos de la temporada 2026-27.
///
/// IMPORTANTE: los códigos deben ser idénticos a `equiposPL()` en
/// `docs/firestore.rules` (hay una prueba que lo verifica).
abstract final class Equipos {
  static const List<Equipo> todos = [
    Equipo(codigo: 'ARS', nombre: 'Arsenal', primario: Color(0xFFEF0107), secundario: Color(0xFFFFFFFF), textoSobrePrimario: Color(0xFFFFFFFF)),
    Equipo(codigo: 'AVL', nombre: 'Aston Villa', primario: Color(0xFF670E36), secundario: Color(0xFF95BFE5), textoSobrePrimario: Color(0xFFFFFFFF)),
    Equipo(codigo: 'BOU', nombre: 'Bournemouth', primario: Color(0xFFDA291C), secundario: Color(0xFF000000), textoSobrePrimario: Color(0xFFFFFFFF)),
    Equipo(codigo: 'BRE', nombre: 'Brentford', primario: Color(0xFFE30613), secundario: Color(0xFFFFFFFF), textoSobrePrimario: Color(0xFFFFFFFF)),
    Equipo(codigo: 'BHA', nombre: 'Brighton & Hove Albion', primario: Color(0xFF0057B8), secundario: Color(0xFFFFFFFF), textoSobrePrimario: Color(0xFFFFFFFF)),
    Equipo(codigo: 'CHE', nombre: 'Chelsea', primario: Color(0xFF034694), secundario: Color(0xFFFFFFFF), textoSobrePrimario: Color(0xFFFFFFFF)),
    Equipo(codigo: 'COV', nombre: 'Coventry City', primario: Color(0xFF59CBE8), secundario: Color(0xFFFFFFFF), textoSobrePrimario: Color(0xFF0B1F3A)),
    Equipo(codigo: 'CRY', nombre: 'Crystal Palace', primario: Color(0xFF1B458F), secundario: Color(0xFFC4122E), textoSobrePrimario: Color(0xFFFFFFFF)),
    Equipo(codigo: 'EVE', nombre: 'Everton', primario: Color(0xFF003399), secundario: Color(0xFFFFFFFF), textoSobrePrimario: Color(0xFFFFFFFF)),
    Equipo(codigo: 'FUL', nombre: 'Fulham', primario: Color(0xFFFFFFFF), secundario: Color(0xFF000000), textoSobrePrimario: Color(0xFF000000)),
    Equipo(codigo: 'HUL', nombre: 'Hull City', primario: Color(0xFFF18A01), secundario: Color(0xFF000000), textoSobrePrimario: Color(0xFF000000)),
    Equipo(codigo: 'IPS', nombre: 'Ipswich Town', primario: Color(0xFF3A64A3), secundario: Color(0xFFFFFFFF), textoSobrePrimario: Color(0xFFFFFFFF)),
    Equipo(codigo: 'LEE', nombre: 'Leeds United', primario: Color(0xFFFFFFFF), secundario: Color(0xFF1D428A), textoSobrePrimario: Color(0xFF1D428A)),
    Equipo(codigo: 'LIV', nombre: 'Liverpool', primario: Color(0xFFC8102E), secundario: Color(0xFFF6EB61), textoSobrePrimario: Color(0xFFFFFFFF)),
    Equipo(codigo: 'MCI', nombre: 'Manchester City', primario: Color(0xFF6CABDD), secundario: Color(0xFF1C2C5B), textoSobrePrimario: Color(0xFF1C2C5B)),
    Equipo(codigo: 'MUN', nombre: 'Manchester United', primario: Color(0xFFDA291C), secundario: Color(0xFFFBE122), textoSobrePrimario: Color(0xFFFFFFFF)),
    Equipo(codigo: 'NEW', nombre: 'Newcastle United', primario: Color(0xFF241F20), secundario: Color(0xFFFFFFFF), textoSobrePrimario: Color(0xFFFFFFFF)),
    Equipo(codigo: 'NFO', nombre: 'Nottingham Forest', primario: Color(0xFFDD0000), secundario: Color(0xFFFFFFFF), textoSobrePrimario: Color(0xFFFFFFFF)),
    Equipo(codigo: 'SUN', nombre: 'Sunderland', primario: Color(0xFFEB172B), secundario: Color(0xFFFFFFFF), textoSobrePrimario: Color(0xFFFFFFFF)),
    Equipo(codigo: 'TOT', nombre: 'Tottenham Hotspur', primario: Color(0xFF132257), secundario: Color(0xFFFFFFFF), textoSobrePrimario: Color(0xFFFFFFFF)),
  ];

  static final Map<String, Equipo> _porCodigo = {
    for (final e in todos) e.codigo: e,
  };

  /// Todos los códigos válidos, en el orden del catálogo.
  static final List<String> codigos = List.unmodifiable(
    todos.map((e) => e.codigo),
  );

  /// Total de equipos (20). Al usarlos todos, la lista de usados se reinicia.
  static const int total = 20;

  /// Devuelve el equipo o `null` si el código no está en el catálogo.
  /// Los datos de Firestore se tratan como no confiables (OWASP M4).
  static Equipo? porCodigo(String? codigo) =>
      codigo == null ? null : _porCodigo[codigo];

  static bool esValido(String? codigo) => porCodigo(codigo) != null;
}
