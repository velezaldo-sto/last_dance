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
  });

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
