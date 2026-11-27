import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/errores.dart';
import '../core/logger.dart';
import '../logic/codigo_invitacion.dart';
import '../logic/partidos.dart';
import 'modelos.dart';

/// Ligas, invitaciones, miembros e inicio de liga.
abstract class LigasRepository {
  /// Mínimo de jugadores vivos para iniciar (solo se valida en el cliente:
  /// las reglas no pueden contar documentos).
  static const minimoJugadores = 6;

  /// Mis ligas en tiempo real (por `members.uid`, índice collection group).
  Stream<List<ResumenLiga>> misLigas(String uid);

  /// Ligas que creé, en inscripción. Sirve para detectar si no alcancé a
  /// unirme a mi propia liga.
  Stream<List<Liga>> ligasPropiasEnInscripcion(String uid);

  Stream<Liga?> liga(String leagueId);

  Stream<List<Miembro>> miembros(String leagueId);

  /// Crea la liga y su invitación en un batch. Devuelve la invitación
  /// (id de la liga y código) para que el admin se una enseguida.
  Future<Invitacion> crearLiga({
    required String uid,
    required String nombre,
    required String premio,
  });

  /// Busca una invitación por código. `null` si no existe.
  Future<Invitacion?> buscarInvitacion(String codigo);

  Future<void> unirse({
    required String uid,
    required String nombre,
    required String leagueId,
    required String codigo,
  });

  /// Abandonar la liga (regla 22): quedo eliminado, conservo mis vidas y mi
  /// historial, y no puedo volver a unirme. [jornada] es la jornada actual
  /// de la liga (0 si sigue en inscripción).
  Future<void> abandonar({
    required String leagueId,
    required String uid,
    required int jornada,
  });

  /// Inicia la liga: estado en curso, jornada 1 y sus partidos, en un batch.
  /// [jugadoresEsperados] son los uids que el admin confirmó en pantalla; si
  /// la lista del servidor cambió, se cancela para que vuelva a confirmar.
  Future<void> iniciarLiga({
    required String leagueId,
    required int jornadaPL,
    required List<PartidoBorrador> partidos,
    required Set<String> jugadoresEsperados,
  });
}

class FirestoreLigasRepository implements LigasRepository {
  FirestoreLigasRepository({FirebaseFirestore? firestore})
      : _firestoreFijo = firestore;

  final FirebaseFirestore? _firestoreFijo;
  FirebaseFirestore get _db => _firestoreFijo ?? FirebaseFirestore.instance;

  /// Tiempo máximo para que el servidor confirme una escritura.
  static const confirmacion = Duration(seconds: 15);
  static const _intentosCodigo = 3;

  DocumentReference<Map<String, dynamic>> _liga(String id) =>
      _db.collection('leagues').doc(id);

  CollectionReference<Map<String, dynamic>> _miembros(String leagueId) =>
      _liga(leagueId).collection('members');

  ErrorApp _traducir(Object e, {String? permisoDenegado}) {
    if (e is ErrorApp) return e;
    if (e is FirebaseException) {
      logDebug('Firestore falló: ${e.code}');
      if (e.code == 'permission-denied' && permisoDenegado != null) {
        return ErrorApp(permisoDenegado, codigo: e.code);
      }
      return ErrorApp(MensajesError.deFirestore(e.code), codigo: e.code);
    }
    if (e is TimeoutException) {
      return const ErrorApp(MensajesError.pendienteDeConexion,
          codigo: 'timeout');
    }
    logDebug('Error inesperado', e);
    return const ErrorApp(MensajesError.generico);
  }

  // ---------------------------------------------------------------------
  // Lecturas en tiempo real
  // ---------------------------------------------------------------------

  static int _ordenEstado(EstadoLiga s) => switch (s) {
        EstadoLiga.enCurso => 0,
        EstadoLiga.inscripcion => 1,
        EstadoLiga.finalizada => 2,
      };

  @override
  Stream<List<ResumenLiga>> misLigas(String uid) {
    // Combina el stream de mis membresías con un stream por cada liga.
    late final StreamController<List<ResumenLiga>> ctrl;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? subMiembros;
    final subsLigas =
        <String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>{};
    final ligas = <String, Liga?>{};
    var miembros = <Miembro>[];
    var miembrosListos = false;

    void emitir() {
      if (!miembrosListos) return;
      // Espera a tener todas las ligas para no "parpadear" la lista.
      if (miembros.any((m) => !ligas.containsKey(m.leagueId))) return;
      final lista = <ResumenLiga>[
        for (final m in miembros)
          if (ligas[m.leagueId] case final liga?) ResumenLiga(liga: liga, yo: m),
      ]..sort((a, b) {
          final e = _ordenEstado(a.liga.status) - _ordenEstado(b.liga.status);
          if (e != 0) return e;
          final fa = a.yo.joinedAt ?? DateTime(0);
          final fb = b.yo.joinedAt ?? DateTime(0);
          return fb.compareTo(fa);
        });
      ctrl.add(lista);
    }

    Future<void> cancelarTodo() async {
      await subMiembros?.cancel();
      for (final s in subsLigas.values) {
        await s.cancel();
      }
      subsLigas.clear();
    }

    ctrl = StreamController<List<ResumenLiga>>(
      onListen: () {
        subMiembros = _db
            .collectionGroup('members')
            .where('uid', isEqualTo: uid)
            .snapshots()
            .listen(
          (snap) {
            miembros = snap.docs
                .map(Miembro.desdeDoc)
                .whereType<Miembro>()
                .toList();
            miembrosListos = true;
            final ids = miembros.map((m) => m.leagueId).toSet();
            for (final id in subsLigas.keys.toList()) {
              if (!ids.contains(id)) {
                subsLigas.remove(id)!.cancel();
                ligas.remove(id);
              }
            }
            for (final id in ids) {
              subsLigas.putIfAbsent(
                id,
                () => _liga(id).snapshots().listen(
                  (doc) {
                    ligas[id] = Liga.desdeDoc(doc);
                    emitir();
                  },
                  onError: (Object e) => ctrl.addError(_traducir(e)),
                ),
              );
            }
            emitir();
          },
          onError: (Object e) => ctrl.addError(_traducir(e)),
        );
      },
      onCancel: cancelarTodo,
    );
    return ctrl.stream;
  }

  @override
  Stream<List<Liga>> ligasPropiasEnInscripcion(String uid) => _db
      .collection('leagues')
      .where('ownerId', isEqualTo: uid)
      .where('status', isEqualTo: EstadoLiga.inscripcion.valor)
      .snapshots()
      .handleError((Object e) => throw _traducir(e))
      .map((s) => s.docs.map(Liga.desdeDoc).whereType<Liga>().toList());

  @override
  Stream<Liga?> liga(String leagueId) => _liga(leagueId)
      .snapshots()
      .handleError((Object e) => throw _traducir(e))
      .map(Liga.desdeDoc);

  @override
  Stream<List<Miembro>> miembros(String leagueId) => _miembros(leagueId)
      .snapshots()
      .handleError((Object e) => throw _traducir(e))
      .map((s) {
        final lista =
            s.docs.map(Miembro.desdeDoc).whereType<Miembro>().toList();
        lista.sort((a, b) => (a.joinedAt ?? DateTime(0))
            .compareTo(b.joinedAt ?? DateTime(0)));
        return lista;
      });

  // ---------------------------------------------------------------------
  // Escrituras
  // ---------------------------------------------------------------------

  @override
  Future<Invitacion> crearLiga({
    required String uid,
    required String nombre,
    required String premio,
  }) async {
    try {
      for (var intento = 1; intento <= _intentosCodigo; intento++) {
        final codigo = CodigoInvitacion.generar();
        final invite = _db.collection('invites').doc(codigo);
        // Lectura del SERVIDOR: confirma que hay conexión y que el código
        // está libre antes de escribir (sin conexión, la escritura quedaría
        // en cola y no sabríamos si el código chocó).
        final existente =
            await invite.get(const GetOptions(source: Source.server));
        if (existente.exists) continue;

        final liga = _db.collection('leagues').doc();
        final batch = _db.batch()
          ..set(liga, {
            'nombre': nombre,
            'ownerId': uid,
            'premio': premio,
            'status': EstadoLiga.inscripcion.valor,
            'fase': 'normal',
            'jornadaActual': 0,
            'inviteCode': codigo,
            'createdAt': FieldValue.serverTimestamp(),
          })
          ..set(invite, {
            'leagueId': liga.id,
            'leagueNombre': nombre,
            'createdBy': uid,
          });
        try {
          await batch.commit().timeout(confirmacion);
          return Invitacion(
              codigo: codigo, leagueId: liga.id, leagueNombre: nombre);
        } on FirebaseException catch (e) {
          // Si otro creó el mismo código entre la lectura y el batch, las
          // reglas lo rechazan (las invitaciones no se pueden sobrescribir).
          if (e.code == 'permission-denied' && intento < _intentosCodigo) {
            continue;
          }
          rethrow;
        }
      }
      throw const ErrorApp(
          'No pudimos generar un código para tu liga. Inténtalo de nuevo.');
    } catch (e) {
      throw _traducir(e);
    }
  }

  @override
  Future<Invitacion?> buscarInvitacion(String codigo) async {
    if (!CodigoInvitacion.esValido(codigo)) return null;
    try {
      final doc = await _db
          .collection('invites')
          .doc(codigo)
          .get(const GetOptions(source: Source.server));
      final d = doc.data();
      if (d == null) return null;
      final leagueId = d['leagueId'];
      final nombre = d['leagueNombre'];
      if (leagueId is! String || nombre is! String) return null;
      return Invitacion(
          codigo: codigo, leagueId: leagueId, leagueNombre: nombre);
    } catch (e) {
      throw _traducir(e);
    }
  }

  @override
  Future<void> unirse({
    required String uid,
    required String nombre,
    required String leagueId,
    required String codigo,
  }) async {
    try {
      await _miembros(leagueId).doc(uid).set({
        'uid': uid,
        'nombre': nombre,
        'estado': 'vivo',
        'vidas': 2,
        'equiposUsados': <String>[],
        'inviteCode': codigo,
        'joinedAt': FieldValue.serverTimestamp(),
      }).timeout(confirmacion);
    } catch (e) {
      // Con el correo verificado, la causa práctica de un rechazo es que la
      // liga ya no está en inscripción.
      throw _traducir(e,
          permisoDenegado: 'Esta liga ya empezó y no acepta jugadores nuevos.');
    }
  }

  @override
  Future<void> abandonar({
    required String leagueId,
    required String uid,
    required int jornada,
  }) async {
    try {
      // Las reglas solo permiten pasar de vivo a eliminado y tocar estos dos
      // campos; las vidas no cambian.
      await _miembros(leagueId).doc(uid).update({
        'estado': 'eliminado',
        'eliminadoEn': jornada,
      }).timeout(confirmacion);
    } catch (e) {
      throw _traducir(e,
          permisoDenegado: 'No se pudo abandonar la liga. Puede que ya no '
              'estés vivo en ella.');
    }
  }

  @override
  Future<void> iniciarLiga({
    required String leagueId,
    required int jornadaPL,
    required List<PartidoBorrador> partidos,
    required Set<String> jugadoresEsperados,
  }) async {
    if (jornadaPL < 1 || jornadaPL > 38) {
      throw const ErrorApp('Elige la jornada de la Premier (1 a 38).');
    }
    final general = ValidacionPartidos.errorGeneral(partidos);
    if (general != null) throw ErrorApp(general);
    final errores =
        ValidacionPartidos.errores(partidos, ahora: DateTime.now());
    if (errores.isNotEmpty) throw ErrorApp(errores.values.first);

    try {
      // Lista fresca del servidor para vivosAlInicio.
      final snap = await _miembros(leagueId)
          .get(const GetOptions(source: Source.server));
      final vivos = snap.docs
          .map(Miembro.desdeDoc)
          .whereType<Miembro>()
          .where((m) => m.vivo)
          .map((m) => m.uid)
          .toSet();
      if (vivos.length < LigasRepository.minimoJugadores) {
        throw const ErrorApp(
            'Se necesitan al menos ${LigasRepository.minimoJugadores} '
            'jugadores para iniciar.');
      }
      if (vivos.length != jugadoresEsperados.length ||
          !vivos.containsAll(jugadoresEsperados)) {
        throw const ErrorApp('La lista de jugadores cambió. Revísala y '
            'confirma de nuevo.');
      }

      final cierre = ValidacionPartidos.cierre(partidos)!;
      final ronda = _liga(leagueId).collection('rounds').doc('1');
      final batch = _db.batch()
        ..update(_liga(leagueId), {
          'status': EstadoLiga.enCurso.valor,
          'jornadaActual': 1,
        })
        ..set(ronda, {
          'numero': 1,
          'jornadaPL': jornadaPL,
          'cierre': Timestamp.fromDate(cierre.toUtc()),
          'status': 'abierta',
          'vivosAlInicio': vivos.toList(),
        });
      for (final p in partidos) {
        batch.set(ronda.collection('matches').doc(), {
          'local': p.local,
          'visitante': p.visitante,
          'kickoff': Timestamp.fromDate(p.kickoff!.toUtc()),
          'resultado': null,
        });
      }
      await batch.commit().timeout(confirmacion);
    } catch (e) {
      throw _traducir(e,
          permisoDenegado: 'No se pudo iniciar la liga. Revisa que la hora '
              'del primer partido no haya pasado e inténtalo de nuevo.');
    }
  }
}
