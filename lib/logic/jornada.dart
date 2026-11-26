import '../data/modelos.dart';

/// Qué le pasa a un jugador en una jornada, según su pick y el resultado.
enum Desenlace {
  sobrevive,
  pierdeVida,

  /// Partido suspendido: no pierde vida y el equipo no cuenta como usado.
  salvadoSuspendido,

  /// No eligió: pierde una vida (regla 9).
  sinPick,

  /// El partido todavía no tiene resultado.
  pendiente;

  String get texto => switch (this) {
        sobrevive => 'Sobrevive',
        pierdeVida => 'Pierde una vida',
        salvadoSuspendido => 'Se salva (partido suspendido)',
        sinPick => 'No eligió: pierde una vida',
        pendiente => 'Esperando resultado',
      };
}

/// Lógica de la jornada del jugador, sin Firestore ni widgets, para poder
/// probarla con casos concretos.
abstract final class LogicaJornada {
  /// Desenlace de un pick. Sigue el pseudocódigo de `resolver-jornada.md`.
  static Desenlace desenlace(Pick? pick, Partido? partido) {
    if (pick == null) return Desenlace.sinPick;
    if (partido == null) return Desenlace.pendiente;
    final r = partido.resultado;
    if (r == null) return Desenlace.pendiente;
    if (r == Resultado.suspendido) return Desenlace.salvadoSuspendido;
    final gano = (r == Resultado.local && pick.equipo == partido.local) ||
        (r == Resultado.visitante && pick.equipo == partido.visitante);
    return gano ? Desenlace.sobrevive : Desenlace.pierdeVida;
  }

  /// `true` si el jugador puede elegir o cambiar su pick ahora. Las reglas
  /// lo vuelven a revisar con la hora del servidor.
  static bool puedeElegir({
    required Liga liga,
    required Ronda ronda,
    required Miembro? yo,
    required DateTime ahora,
  }) =>
      liga.status == EstadoLiga.enCurso &&
      ronda.numero == liga.jornadaActual &&
      ronda.status == EstadoRonda.abierta &&
      ahora.isBefore(ronda.cierre) &&
      yo != null &&
      yo.vivo &&
      yo.vidas > 0;

  /// Por qué no se puede elegir [equipo] en [partido], o `null` si se puede.
  static String? motivoNoDisponible(
    String equipo,
    Partido partido,
    Miembro yo,
  ) {
    if (partido.resultado == Resultado.suspendido) return 'Partido suspendido';
    if (partido.resultado != null) return 'El partido ya tiene resultado';
    if (yo.equiposUsados.contains(equipo)) return 'Ya lo usaste';
    return null;
  }

  /// Equipos que el jugador puede elegir en esta jornada.
  static Set<String> disponibles(List<Partido> partidos, Miembro yo) => {
        for (final p in partidos)
          for (final e in [p.local, p.visitante])
            if (motivoNoDisponible(e, p, yo) == null) e,
      };

  /// Texto de la cuenta regresiva hasta el cierre.
  static String cuentaRegresiva(Duration falta) {
    if (falta <= Duration.zero) return 'Picks cerrados';
    final d = falta.inDays;
    final h = falta.inHours % 24;
    final m = falta.inMinutes % 60;
    final s = falta.inSeconds % 60;
    if (d > 0) return '$d d $h h $m min';
    if (falta.inHours > 0) return '$h h $m min';
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  /// Texto accesible de la cuenta regresiva (sin abreviaturas).
  static String cuentaRegresivaLarga(Duration falta) {
    if (falta <= Duration.zero) return 'Los picks ya cerraron';
    final d = falta.inDays;
    final h = falta.inHours % 24;
    final m = falta.inMinutes % 60;
    final partes = [
      if (d > 0) d == 1 ? '1 día' : '$d días',
      if (h > 0) h == 1 ? '1 hora' : '$h horas',
      if (d == 0) m == 1 ? '1 minuto' : '$m minutos',
    ];
    return 'Cierra en ${partes.join(' y ')}';
  }
}
