import '../data/equipos.dart';

/// Partido que el admin está capturando (todavía no se guarda).
class PartidoBorrador {
  const PartidoBorrador({this.local, this.visitante, this.kickoff});

  final String? local;
  final String? visitante;

  /// Hora local elegida en el celular. Se guarda en UTC.
  final DateTime? kickoff;

  bool get completo => local != null && visitante != null && kickoff != null;

  PartidoBorrador copyWith({
    String? local,
    String? visitante,
    DateTime? kickoff,
    bool quitarLocal = false,
    bool quitarVisitante = false,
  }) =>
      PartidoBorrador(
        local: quitarLocal ? null : (local ?? this.local),
        visitante: quitarVisitante ? null : (visitante ?? this.visitante),
        kickoff: kickoff ?? this.kickoff,
      );
}

/// Reglas de captura de una jornada (sección 7 de CLAUDE.md):
/// local ≠ visitante, un equipo no se repite, máximo 10 partidos, ningún
/// kickoff en el pasado y equipos solo del catálogo.
abstract final class ValidacionPartidos {
  static const maxPartidos = 10;

  /// Equipos ya usados en la jornada, sin contar el partido [excepto].
  static Set<String> equiposOcupados(
    List<PartidoBorrador> partidos, {
    int? excepto,
  }) {
    final usados = <String>{};
    for (var i = 0; i < partidos.length; i++) {
      if (i == excepto) continue;
      final p = partidos[i];
      if (p.local != null) usados.add(p.local!);
      if (p.visitante != null) usados.add(p.visitante!);
    }
    return usados;
  }

  /// Errores por partido (índice → mensaje). Vacío si todo es válido.
  static Map<int, String> errores(
    List<PartidoBorrador> partidos, {
    required DateTime ahora,
  }) {
    final errores = <int, String>{};
    final vistos = <String>{};
    for (var i = 0; i < partidos.length; i++) {
      final p = partidos[i];
      String? error;
      if (!p.completo) {
        error = 'Elige local, visitante, fecha y hora.';
      } else if (!Equipos.esValido(p.local) || !Equipos.esValido(p.visitante)) {
        error = 'Equipo fuera del catálogo.';
      } else if (p.local == p.visitante) {
        error = 'El local y el visitante deben ser distintos.';
      } else if (vistos.contains(p.local) || vistos.contains(p.visitante)) {
        error = 'Un equipo no puede jugar dos veces en la jornada.';
      } else if (!p.kickoff!.isAfter(ahora)) {
        error = 'La hora del partido ya pasó.';
      }
      if (p.local != null) vistos.add(p.local!);
      if (p.visitante != null) vistos.add(p.visitante!);
      if (error != null) errores[i] = error;
    }
    return errores;
  }

  /// Error general de la jornada, o `null`.
  static String? errorGeneral(List<PartidoBorrador> partidos) {
    if (partidos.isEmpty) return 'Agrega al menos un partido.';
    if (partidos.length > maxPartidos) {
      return 'Máximo $maxPartidos partidos por jornada.';
    }
    return null;
  }

  /// Cierre de picks = el kickoff más temprano. `null` si falta alguno.
  static DateTime? cierre(List<PartidoBorrador> partidos) {
    DateTime? min;
    for (final p in partidos) {
      final k = p.kickoff;
      if (k == null) continue;
      if (min == null || k.isBefore(min)) min = k;
    }
    return min;
  }
}
