import 'package:cloud_firestore/cloud_firestore.dart';

/// Modelos de Firestore. Los datos que llegan del servidor se tratan como no
/// confiables (OWASP M4): se validan tipos y se descartan valores inválidos.

enum EstadoLiga {
  inscripcion,
  enCurso,
  finalizada;

  static EstadoLiga? desde(Object? v) => switch (v) {
        'inscripcion' => inscripcion,
        'en_curso' => enCurso,
        'finalizada' => finalizada,
        _ => null,
      };

  String get valor => switch (this) {
        inscripcion => 'inscripcion',
        enCurso => 'en_curso',
        finalizada => 'finalizada',
      };
}

enum FaseLiga {
  normal,
  final_;

  static FaseLiga desde(Object? v) => v == 'final' ? final_ : normal;
}

class Liga {
  const Liga({
    required this.id,
    required this.nombre,
    required this.ownerId,
    required this.premio,
    required this.status,
    required this.fase,
    required this.jornadaActual,
    required this.inviteCode,
    this.ganadores = const [],
  });

  final String id;
  final String nombre;
  final String ownerId;
  final String premio;
  final EstadoLiga status;
  final FaseLiga fase;
  final int jornadaActual;
  final String inviteCode;
  final List<String> ganadores;

  bool esAdmin(String uid) => ownerId == uid;

  /// `null` si el documento no tiene la forma esperada.
  static Liga? desdeDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    if (d == null) return null;
    final status = EstadoLiga.desde(d['status']);
    final nombre = d['nombre'];
    final ownerId = d['ownerId'];
    if (status == null || nombre is! String || ownerId is! String) {
      return null;
    }
    final ganadores = d['ganadores'];
    return Liga(
      id: doc.id,
      nombre: nombre,
      ownerId: ownerId,
      premio: d['premio'] is String ? d['premio'] as String : '',
      status: status,
      fase: FaseLiga.desde(d['fase']),
      jornadaActual: d['jornadaActual'] is int ? d['jornadaActual'] as int : 0,
      inviteCode: d['inviteCode'] is String ? d['inviteCode'] as String : '',
      ganadores: ganadores is List
          ? ganadores.whereType<String>().toList(growable: false)
          : const [],
    );
  }
}

class Miembro {
  const Miembro({
    required this.uid,
    required this.leagueId,
    required this.nombre,
    required this.vivo,
    required this.vidas,
    required this.equiposUsados,
    this.eliminadoEn,
    this.joinedAt,
    this.revivido = false,
  });

  /// Sus vidas activas vienen de una revivida ("last dance"): se pintan en
  /// dorado. El campo lo escribe la resolución (fase 5); si no existe, false.
  final bool revivido;

  final String uid;
  final String leagueId;
  final String nombre;
  final bool vivo;
  final int vidas;
  final List<String> equiposUsados;
  final int? eliminadoEn;
  final DateTime? joinedAt;

  /// Quien abandona queda eliminado conservando sus vidas; quien cae por
  /// resultados queda con 0.
  bool get abandono => !vivo && vidas > 0;

  static Miembro? desdeDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    final leagueId = doc.reference.parent.parent?.id;
    if (d == null || leagueId == null) return null;
    final uid = d['uid'];
    final nombre = d['nombre'];
    final estado = d['estado'];
    if (uid is! String || nombre is! String) return null;
    if (estado != 'vivo' && estado != 'eliminado') return null;
    final vidas = d['vidas'];
    final usados = d['equiposUsados'];
    final joined = d['joinedAt'];
    return Miembro(
      uid: uid,
      leagueId: leagueId,
      nombre: nombre,
      vivo: estado == 'vivo',
      vidas: vidas is int ? vidas.clamp(0, 2) : 0,
      equiposUsados: usados is List
          ? usados.whereType<String>().toList(growable: false)
          : const [],
      eliminadoEn: d['eliminadoEn'] is int ? d['eliminadoEn'] as int : null,
      joinedAt: joined is Timestamp ? joined.toDate() : null,
      revivido: d['revivido'] == true,
    );
  }
}

enum EstadoRonda {
  abierta,
  cerrada,
  resuelta;

  static EstadoRonda? desde(Object? v) => switch (v) {
        'abierta' => abierta,
        'cerrada' => cerrada,
        'resuelta' => resuelta,
        _ => null,
      };
}

/// Jornada de la liga (`rounds/{n}`).
class Ronda {
  const Ronda({
    required this.numero,
    required this.jornadaPL,
    required this.cierre,
    required this.status,
    required this.vivosAlInicio,
  });

  final int numero;
  final int jornadaPL;

  /// En UTC en Firestore; se muestra en hora local.
  final DateTime cierre;
  final EstadoRonda status;
  final List<String> vivosAlInicio;

  /// Los picks ajenos se ven al cierre (misma condición que las reglas).
  bool revelada(DateTime ahora) =>
      status != EstadoRonda.abierta || !ahora.isBefore(cierre);

  static Ronda? desdeDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    if (d == null) return null;
    final numero = d['numero'];
    final jornadaPL = d['jornadaPL'];
    final cierre = d['cierre'];
    final status = EstadoRonda.desde(d['status']);
    final vivos = d['vivosAlInicio'];
    if (numero is! int || jornadaPL is! int || cierre is! Timestamp ||
        status == null) {
      return null;
    }
    return Ronda(
      numero: numero,
      jornadaPL: jornadaPL,
      cierre: cierre.toDate(),
      status: status,
      vivosAlInicio: vivos is List
          ? vivos.whereType<String>().toList(growable: false)
          : const [],
    );
  }
}

enum Resultado {
  local,
  visitante,
  empate,
  suspendido;

  static Resultado? desde(Object? v) => switch (v) {
        'local' => local,
        'visitante' => visitante,
        'empate' => empate,
        'suspendido' => suspendido,
        _ => null,
      };
}

/// Partido de una jornada (`rounds/{n}/matches/{M}`).
class Partido {
  const Partido({
    required this.id,
    required this.local,
    required this.visitante,
    required this.kickoff,
    this.resultado,
  });

  final String id;
  final String local;
  final String visitante;
  final DateTime kickoff;
  final Resultado? resultado;

  bool juega(String equipo) => local == equipo || visitante == equipo;

  String? rival(String equipo) => equipo == local
      ? visitante
      : equipo == visitante
          ? local
          : null;

  static Partido? desdeDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    if (d == null) return null;
    final local = d['local'];
    final visitante = d['visitante'];
    final kickoff = d['kickoff'];
    if (local is! String || visitante is! String || kickoff is! Timestamp) {
      return null;
    }
    return Partido(
      id: doc.id,
      local: local,
      visitante: visitante,
      kickoff: kickoff.toDate(),
      resultado: Resultado.desde(d['resultado']),
    );
  }
}

/// Pick de un jugador (`rounds/{n}/picks/{uid}`).
class Pick {
  const Pick({
    required this.uid,
    required this.equipo,
    required this.matchId,
    this.pendiente = false,
  });

  final String uid;
  final String equipo;
  final String matchId;

  /// `true` si está solo en el celular y el servidor todavía no lo confirma.
  final bool pendiente;

  static Pick? desdeDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data();
    if (d == null) return null;
    final uid = d['uid'];
    final equipo = d['equipo'];
    final matchId = d['matchId'];
    if (uid is! String || equipo is! String || matchId is! String) {
      return null;
    }
    return Pick(
      uid: uid,
      equipo: equipo,
      matchId: matchId,
      pendiente: doc.metadata.hasPendingWrites,
    );
  }
}

/// Una liga en "Mis ligas": la liga y mi lugar en ella.
class ResumenLiga {
  const ResumenLiga({required this.liga, required this.yo});

  final Liga liga;
  final Miembro yo;
}

/// Invitación encontrada al buscar un código.
class Invitacion {
  const Invitacion({
    required this.codigo,
    required this.leagueId,
    required this.leagueNombre,
  });

  final String codigo;
  final String leagueId;
  final String leagueNombre;
}
