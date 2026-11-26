import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/errores.dart';
import '../core/logger.dart';
import 'modelos.dart';

/// Jornadas, partidos y picks de una liga, en tiempo real.
abstract class JornadaRepository {
  Stream<Ronda?> ronda(String leagueId, int numero);

  /// Todas las jornadas, la más reciente primero.
  Stream<List<Ronda>> rondas(String leagueId);

  /// Partidos de la jornada, ordenados por hora.
  Stream<List<Partido>> partidos(String leagueId, int numero);

  Stream<Partido?> partido(String leagueId, int numero, String matchId);

  /// Mi pick, con su estado de guardado (`pendiente` si el servidor todavía
  /// no lo confirma). Emite `null` si no tengo pick.
  Stream<Pick?> miPick(String leagueId, int numero, String uid);

  /// Picks de todos. Las reglas solo lo permiten después del cierre.
  Stream<List<Pick>> picks(String leagueId, int numero);

  /// Lectura única de un pick ya revelado (por ejemplo, con qué equipo cayó
  /// un jugador en una jornada resuelta, que ya no cambia).
  Future<Pick?> pickRevelado(String leagueId, int numero, String uid);

  /// Guarda o cambia mi pick. Si el servidor no confirma a tiempo, lanza
  /// [ErrorApp] con código `timeout`: el pick NO está guardado todavía.
  Future<void> guardarPick({
    required String leagueId,
    required int numero,
    required String uid,
    required String equipo,
    required String matchId,
  });
}

/// Mensajes propios del pick (sección 12: nunca un pick "fantasma").
abstract final class MensajesPick {
  static const sinConexion =
      'Sin conexión: tu pick todavía NO está guardado. Se enviará solo cuando '
      'vuelva la conexión, siempre que la jornada no haya cerrado.';
  static const rechazado =
      'No se guardó tu pick. Puede que la jornada ya haya cerrado o que ese '
      'equipo ya no esté disponible.';
  static const noRevelados =
      'Los picks se revelan al cierre. Inténtalo de nuevo en un momento.';
}

class FirestoreJornadaRepository implements JornadaRepository {
  FirestoreJornadaRepository({FirebaseFirestore? firestore})
      : _firestoreFijo = firestore;

  final FirebaseFirestore? _firestoreFijo;
  FirebaseFirestore get _db => _firestoreFijo ?? FirebaseFirestore.instance;

  static const confirmacion = Duration(seconds: 15);

  DocumentReference<Map<String, dynamic>> _ronda(String l, int n) =>
      _db.collection('leagues').doc(l).collection('rounds').doc('$n');

  ErrorApp _traducir(Object e, {String? permisoDenegado}) {
    if (e is ErrorApp) return e;
    if (e is FirebaseException) {
      logDebug('Firestore falló: ${e.code}');
      if (e.code == 'permission-denied' && permisoDenegado != null) {
        return ErrorApp(permisoDenegado, codigo: e.code);
      }
      return ErrorApp(MensajesError.deFirestore(e.code), codigo: e.code);
    }
    logDebug('Error inesperado', e);
    return const ErrorApp(MensajesError.generico);
  }

  @override
  Stream<Ronda?> ronda(String leagueId, int numero) => _ronda(leagueId, numero)
      .snapshots()
      .handleError((Object e) => throw _traducir(e))
      .map(Ronda.desdeDoc);

  @override
  Stream<List<Ronda>> rondas(String leagueId) => _db
      .collection('leagues')
      .doc(leagueId)
      .collection('rounds')
      .orderBy('numero', descending: true)
      .snapshots()
      .handleError((Object e) => throw _traducir(e))
      .map((s) => s.docs.map(Ronda.desdeDoc).whereType<Ronda>().toList());

  @override
  Stream<List<Partido>> partidos(String leagueId, int numero) =>
      _ronda(leagueId, numero)
          .collection('matches')
          .orderBy('kickoff')
          .snapshots()
          .handleError((Object e) => throw _traducir(e))
          .map((s) =>
              s.docs.map(Partido.desdeDoc).whereType<Partido>().toList());

  @override
  Stream<Partido?> partido(String leagueId, int numero, String matchId) =>
      _ronda(leagueId, numero)
          .collection('matches')
          .doc(matchId)
          .snapshots()
          .handleError((Object e) => throw _traducir(e))
          .map(Partido.desdeDoc);

  @override
  Stream<Pick?> miPick(String leagueId, int numero, String uid) =>
      _ronda(leagueId, numero)
          .collection('picks')
          .doc(uid)
          // Con los cambios de metadatos se sabe cuándo el servidor confirma.
          .snapshots(includeMetadataChanges: true)
          .handleError((Object e) => throw _traducir(e))
          .map(Pick.desdeDoc);

  @override
  Stream<List<Pick>> picks(String leagueId, int numero) =>
      _ronda(leagueId, numero)
          .collection('picks')
          .snapshots()
          .handleError((Object e) => throw _traducir(e,
              permisoDenegado: MensajesPick.noRevelados))
          .map((s) => s.docs.map(Pick.desdeDoc).whereType<Pick>().toList());

  @override
  Future<Pick?> pickRevelado(String leagueId, int numero, String uid) async {
    try {
      return Pick.desdeDoc(
          await _ronda(leagueId, numero).collection('picks').doc(uid).get());
    } catch (e) {
      throw _traducir(e);
    }
  }

  @override
  Future<void> guardarPick({
    required String leagueId,
    required int numero,
    required String uid,
    required String equipo,
    required String matchId,
  }) async {
    try {
      await _ronda(leagueId, numero).collection('picks').doc(uid).set({
        'uid': uid,
        'equipo': equipo,
        'matchId': matchId,
        'updatedAt': FieldValue.serverTimestamp(),
      }).timeout(confirmacion);
    } on TimeoutException {
      throw const ErrorApp(MensajesPick.sinConexion, codigo: 'timeout');
    } catch (e) {
      throw _traducir(e, permisoDenegado: MensajesPick.rechazado);
    }
  }
}
