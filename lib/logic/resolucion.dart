import '../core/errores.dart';
import '../data/equipos.dart';
import '../data/modelos.dart';
import 'jornada.dart';

/// Nuevo estado de un jugador después de resolver la jornada.
class CambioMiembro {
  const CambioMiembro({
    required this.uid,
    required this.vidas,
    required this.equiposUsados,
    required this.revivido,
    this.eliminadoEn,
  });

  final String uid;
  final int vidas;
  final List<String> equiposUsados;
  final bool revivido;

  /// Número de jornada si quedó eliminado en esta resolución.
  final int? eliminadoEn;

  bool get vivo => vidas > 0;
}

/// Resultado completo de resolver una jornada. Se usa tanto para la
/// confirmación ("esto va a pasar") como para escribir la transacción.
class Resolucion {
  const Resolucion({
    required this.cambios,
    required this.desenlaces,
    required this.vidasAntes,
    required this.revivida,
    required this.entraFaseFinal,
    required this.finaliza,
    required this.ganadores,
  });

  final Map<String, CambioMiembro> cambios;
  final Map<String, Desenlace> desenlaces;
  final Map<String, int> vidasAntes;

  /// Todos los vivos perdieron su última vida y reviven con 1 (reglas 16/19).
  final bool revivida;

  /// Quedan 5 o menos: empieza la etapa final (regla 17).
  final bool entraFaseFinal;

  /// La liga termina (último vivo, fin de temporada o todos abandonaron).
  final bool finaliza;

  /// uids ganadores; vacío si la liga termina sin ganador.
  final List<String> ganadores;

  Iterable<String> get eliminados =>
      cambios.values.where((c) => c.eliminadoEn != null).map((c) => c.uid);

  Iterable<String> get pierdenVida => cambios.values
      .where((c) => c.vivo && c.vidas < (vidasAntes[c.uid] ?? 0))
      .map((c) => c.uid);

  int get sobrevivientes => cambios.values.where((c) => c.vivo).length;
}

/// Algoritmo de `resolver-jornada.md`, sin Firestore, para poder probarlo con
/// la tabla de casos. La transacción del admin llama a esta misma función con
/// los datos leídos dentro de la transacción.
abstract final class ResolucionJornada {
  static Resolucion resolver({
    required Ronda ronda,
    required Liga liga,

    /// Miembros de `ronda.vivosAlInicio`, ya leídos. Quien abandonó (estado
    /// eliminado) se descarta aquí: no cuenta en la resolución.
    required List<Miembro> miembrosAlInicio,
    required Map<String, Pick> picks,
    required Map<String, Partido> partidos,
  }) {
    final vivos = miembrosAlInicio.where((m) => m.vivo).toList();

    // Caso borde: todos abandonaron. La jornada se resuelve y la liga
    // termina sin ganador (decisión acordada).
    if (vivos.isEmpty) {
      return const Resolucion(
        cambios: {},
        desenlaces: {},
        vidasAntes: {},
        revivida: false,
        entraFaseFinal: false,
        finaliza: true,
        ganadores: [],
      );
    }

    final vidas = <String, int>{};
    final usados = <String, List<String>>{};
    final desenlaces = <String, Desenlace>{};

    // 2. Evaluar a cada jugador.
    for (final j in vivos) {
      var v = j.vidas;
      final u = List<String>.of(j.equiposUsados);
      final pick = picks[j.uid];
      if (pick == null) {
        v -= 1; // No eligió = pierde vida.
        desenlaces[j.uid] = Desenlace.sinPick;
      } else {
        final p = partidos[pick.matchId];
        if (p == null ||
            !p.juega(pick.equipo) ||
            !Equipos.esValido(pick.equipo)) {
          throw ErrorApp(
            'El pick de ${j.nombre} no corresponde a ningún '
            'partido de la jornada.',
          );
        }
        if (p.resultado == null) {
          throw const ErrorApp('Faltan resultados por capturar.');
        }
        final d = LogicaJornada.desenlace(pick, p);
        desenlaces[j.uid] = d;
        if (p.resultado != Resultado.suspendido) {
          // Cualquier pick cuenta como usado (regla 12), salvo suspendido.
          if (!u.contains(pick.equipo)) u.add(pick.equipo);
          if (d != Desenlace.sobrevive) v -= 1; // Empate o derrota.
        }
      }
      if (u.length >= Equipos.total) u.clear(); // Regla 13.
      vidas[j.uid] = v < 0 ? 0 : v;
      usados[j.uid] = u;
    }

    // 3. Revivida / last dance: todos perdieron su última vida.
    final revivida = vivos.every((j) => vidas[j.uid] == 0);
    if (revivida) {
      for (final j in vivos) {
        vidas[j.uid] = 1;
      }
    }

    // 4. Estados.
    final sobrevivientes = vivos.where((j) => vidas[j.uid]! > 0).toList();

    // 5. ¿Terminó el juego o empieza la etapa final?
    var finaliza = false;
    var ganadores = <String>[];
    var faseFinal = false;
    if (sobrevivientes.length == 1) {
      finaliza = true;
      ganadores = [sobrevivientes.single.uid];
    } else if (ronda.jornadaPL == 38) {
      // Fin de temporada REAL de la Premier (no el número de jornada de la liga).
      final maxVidas = sobrevivientes
          .map((s) => vidas[s.uid]!)
          .fold<int>(0, (a, b) => a > b ? a : b);
      finaliza = true;
      ganadores = [
        for (final s in sobrevivientes)
          if (vidas[s.uid] == maxVidas) s.uid,
      ];
    } else if (sobrevivientes.length <= 5 && liga.fase == FaseLiga.normal) {
      faseFinal = true;
      for (final s in sobrevivientes) {
        usados[s.uid] = []; // Regla 14: vidas se conservan.
      }
    }

    return Resolucion(
      cambios: {
        for (final j in vivos)
          j.uid: CambioMiembro(
            uid: j.uid,
            vidas: vidas[j.uid]!,
            equiposUsados: usados[j.uid]!,
            revivido: j.revivido || revivida,
            eliminadoEn: vidas[j.uid] == 0 ? ronda.numero : null,
          ),
      },
      desenlaces: desenlaces,
      vidasAntes: {for (final j in vivos) j.uid: j.vidas},
      revivida: revivida,
      entraFaseFinal: faseFinal,
      finaliza: finaliza,
      ganadores: ganadores,
    );
  }

  /// Texto de la confirmación: qué va a pasar si el admin resuelve.
  static List<String> resumen(Resolucion r, Map<String, String> nombres) {
    String n(String uid) => nombres[uid] ?? 'Jugador';
    String lista(Iterable<String> uids) {
      final l = uids.map(n).toList()..sort();
      if (l.length <= 1) return l.join();
      return '${l.sublist(0, l.length - 1).join(', ')} y ${l.last}';
    }

    if (r.cambios.isEmpty) {
      return ['No queda ningún jugador vivo: la liga termina sin ganador.'];
    }
    final lineas = <String>[];
    final pierden = r.pierdenVida.toList();
    final eliminados = r.eliminados.toList();
    if (r.revivida) {
      lineas.add(
        'Todos los vivos perdieron su última vida: '
        '${lista(r.cambios.keys)} reviven con 1 vida (last dance).',
      );
    } else {
      if (pierden.isNotEmpty) {
        lineas.add(
          pierden.length == 1
              ? '${lista(pierden)} pierde una vida.'
              : '${lista(pierden)} pierden una vida.',
        );
      }
      if (eliminados.isNotEmpty) {
        lineas.add(
          eliminados.length == 1
              ? '${lista(eliminados)} queda eliminado.'
              : '${lista(eliminados)} quedan eliminados.',
        );
      }
      if (pierden.isEmpty && eliminados.isEmpty) {
        lineas.add('Nadie pierde vidas en esta jornada.');
      }
    }
    if (r.finaliza) {
      lineas.add(
        r.ganadores.length == 1
            ? 'La liga termina. Gana ${lista(r.ganadores)}.'
            : 'La liga termina. Comparten el premio: ${lista(r.ganadores)}.',
      );
    } else {
      lineas.add('Quedan ${r.sobrevivientes} vivos.');
      if (r.entraFaseFinal) {
        lineas.add('Empieza la fase final: se reinician los equipos usados.');
      }
    }
    return lineas;
  }
}
