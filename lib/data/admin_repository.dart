import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/errores.dart';
import '../core/logger.dart';
import '../logic/partidos.dart';
import '../logic/resolucion.dart';
import 'modelos.dart';

/// Acciones del admin sobre una jornada: cerrar, capturar resultados,
/// resolver y abrir la siguiente. Las reglas son las que protegen; aquí
/// solo se traducen sus rechazos a mensajes claros.
abstract class AdminRepository {
  Future<void> cerrarJornada(String leagueId, int numero);

  Future<void> guardarResultado(
    String leagueId,
    int numero,
    String matchId,
    Resultado resultado,
  );

  /// Resuelve la jornada en una transacción (pseudocódigo de
  /// `resolver-jornada.md`). Devuelve lo que se aplicó.
  Future<Resolucion> resolverJornada(String leagueId, int numero);

  /// Abre la jornada [numero] (la actual + 1) con sus partidos.
  Future<void> abrirJornada({
    required String leagueId,
    required int numero,
    required int jornadaPL,
    required List<PartidoBorrador> partidos,
  });
}

abstract final class MensajesAdmin {
  static const yaResuelta = 'Esta jornada ya se resolvió.';
  static const noCerrada =
      'Primero cierra la jornada para poder resolverla.';
  static const faltanResultados = 'Faltan resultados por capturar.';
  static const cierreServidor = 'Según la hora del servidor todavía no llega '
      'el cierre. Inténtalo de nuevo en un momento.';
  static const resultadoRechazado = 'No se pudo guardar el resultado. Solo '
      'se puede capturar después de la hora del partido (o marcarlo '
      'suspendido) y antes de resolver la jornada.';
  static const abrirRechazado = 'No se pudo abrir la jornada. Revisa que la '
      'anterior esté resuelta y que el primer partido no haya empezado.';
}

class FirestoreAdminRepository implements AdminRepository {
  FirestoreAdminRepository({FirebaseFirestore? firestore})
      : _firestoreFijo = firestore;

  final FirebaseFirestore? _firestoreFijo;
  FirebaseFirestore get _db => _firestoreFijo ?? FirebaseFirestore.instance;

  static const confirmacion = Duration(seconds: 15);

  DocumentReference<Map<String, dynamic>> _liga(String l) =>
      _db.collection('leagues').doc(l);

  DocumentReference<Map<String, dynamic>> _ronda(String l, int n) =>
      _liga(l).collection('rounds').doc('$n');

  ErrorApp _traducir(Object e, {String? permisoDenegado}) {
    if (e is ErrorApp) return e;
    if (e is TimeoutException) {
      return const ErrorApp(MensajesError.pendienteDeConexion,
          codigo: 'timeout');
    }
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
  Future<void> cerrarJornada(String leagueId, int numero) async {
    try {
      await _ronda(leagueId, numero)
          .update({'status': 'cerrada'}).timeout(confirmacion);
    } catch (e) {
      // Las reglas usan la hora del servidor: si el reloj del celular va
      // adelantado, el servidor todavía no permite cerrar.
      throw _traducir(e, permisoDenegado: MensajesAdmin.cierreServidor);
    }
  }

  @override
  Future<void> guardarResultado(
    String leagueId,
    int numero,
    String matchId,
    Resultado resultado,
  ) async {
    try {
      await _ronda(leagueId, numero)
          .collection('matches')
          .doc(matchId)
          .update({'resultado': resultado.name}).timeout(confirmacion);
    } catch (e) {
      throw _traducir(e, permisoDenegado: MensajesAdmin.resultadoRechazado);
    }
  }

  @override
  Future<Resolucion> resolverJornada(String leagueId, int numero) async {
    try {
      final rondaRef = _ronda(leagueId, numero);
      // 1. Precondiciones, fuera de la transacción (en Android las
      //    transacciones solo leen documentos por ID, no consultas).
      const servidor = GetOptions(source: Source.server);
      final partidosSnap =
          await rondaRef.collection('matches').get(servidor);
      final partidos = {
        for (final p in partidosSnap.docs.map(Partido.desdeDoc).nonNulls)
          p.id: p,
      };
      if (partidos.values.any((p) => p.resultado == null)) {
        throw const ErrorApp(MensajesAdmin.faltanResultados);
      }
      final picksSnap = await rondaRef.collection('picks').get(servidor);
      final picks = {
        for (final p in picksSnap.docs.map(Pick.desdeDoc).nonNulls) p.uid: p,
      };

      return await _db.runTransaction<Resolucion>((tx) async {
        // --- TODAS las lecturas primero ---
        final ronda = Ronda.desdeDoc(await tx.get(rondaRef));
        if (ronda == null) throw const ErrorApp(MensajesError.generico);
        if (ronda.status == EstadoRonda.resuelta) {
          throw const ErrorApp(MensajesAdmin.yaResuelta);
        }
        if (ronda.status != EstadoRonda.cerrada) {
          throw const ErrorApp(MensajesAdmin.noCerrada);
        }
        final liga = Liga.desdeDoc(await tx.get(_liga(leagueId)));
        if (liga == null) throw const ErrorApp(MensajesError.generico);
        final miembros = <Miembro>[];
        for (final uid in ronda.vivosAlInicio) {
          final m = Miembro.desdeDoc(await tx.get(
              _liga(leagueId).collection('members').doc(uid)));
          if (m != null) miembros.add(m);
        }

        final r = ResolucionJornada.resolver(
          ronda: ronda,
          liga: liga,
          miembrosAlInicio: miembros,
          picks: picks,
          partidos: partidos,
        );

        // --- Escrituras ---
        for (final c in r.cambios.values) {
          tx.update(_liga(leagueId).collection('members').doc(c.uid), {
            'estado': c.vivo ? 'vivo' : 'eliminado',
            'vidas': c.vidas,
            'equiposUsados': c.equiposUsados,
            'eliminadoEn': ?c.eliminadoEn,
            if (c.revivido) 'revivido': true,
          });
        }
        tx.update(rondaRef, {'status': 'resuelta'});
        final cambiosLiga = <String, Object>{
          if (r.entraFaseFinal) 'fase': 'final',
          if (r.finaliza) 'status': EstadoLiga.finalizada.valor,
          if (r.finaliza && r.ganadores.isNotEmpty) 'ganadores': r.ganadores,
        };
        if (cambiosLiga.isNotEmpty) {
          tx.update(_liga(leagueId), cambiosLiga);
        }
        return r;
        // Sin timeout: una transacción no se guarda sin conexión; si falla
        // la red, Firestore la reintenta y al final lanza un error claro.
      });
    } catch (e) {
      throw _traducir(e,
          permisoDenegado: 'No se pudo resolver la jornada. Revisa que '
              'estés conectado e inténtalo de nuevo.');
    }
  }

  @override
  Future<void> abrirJornada({
    required String leagueId,
    required int numero,
    required int jornadaPL,
    required List<PartidoBorrador> partidos,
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
      // vivosAlInicio con la lista fresca del servidor.
      final snap = await _liga(leagueId)
          .collection('members')
          .get(const GetOptions(source: Source.server));
      final vivos = snap.docs
          .map(Miembro.desdeDoc)
          .whereType<Miembro>()
          .where((m) => m.vivo)
          .map((m) => m.uid)
          .toList();

      final cierre = ValidacionPartidos.cierre(partidos)!;
      final ronda = _ronda(leagueId, numero);
      final batch = _db.batch()
        ..update(_liga(leagueId), {'jornadaActual': numero})
        ..set(ronda, {
          'numero': numero,
          'jornadaPL': jornadaPL,
          'cierre': Timestamp.fromDate(cierre.toUtc()),
          'status': 'abierta',
          'vivosAlInicio': vivos,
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
      throw _traducir(e, permisoDenegado: MensajesAdmin.abrirRechazado);
    }
  }
}
