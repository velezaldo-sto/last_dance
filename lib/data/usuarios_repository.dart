import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/errores.dart';
import '../core/logger.dart';

/// Perfil privado del usuario (`users/{uid}`).
class PerfilUsuario {
  const PerfilUsuario({required this.nombre});

  final String nombre;
}

abstract class UsuariosRepository {
  /// Stream del perfil; emite `null` si el documento no existe.
  Stream<PerfilUsuario?> perfil(String uid);

  /// Crea `users/{uid}` solo si no existe. Es seguro llamarlo varias veces.
  Future<void> asegurarPerfil(String uid, String nombre);

  Future<void> cambiarNombre(String uid, String nombre);
}

class FirestoreUsuariosRepository implements UsuariosRepository {
  FirestoreUsuariosRepository({FirebaseFirestore? firestore})
      : _firestoreFijo = firestore;

  final FirebaseFirestore? _firestoreFijo;

  // Se toma la instancia en cada uso: al cerrar sesión se hace terminate()
  // y FirebaseFirestore.instance entrega una nueva.
  FirebaseFirestore get _db => _firestoreFijo ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('users').doc(uid);

  ErrorApp _traducir(FirebaseException e) {
    logDebug('Firestore falló: ${e.code}');
    return ErrorApp(MensajesError.deFirestore(e.code), codigo: e.code);
  }

  @override
  Stream<PerfilUsuario?> perfil(String uid) => _doc(uid)
          .snapshots()
          .handleError(
            (Object e) => throw e is FirebaseException ? _traducir(e) : e,
          )
          .map((snap) {
        final nombre = snap.data()?['nombre'];
        // Datos de Firestore: se validan antes de usarse (OWASP M4).
        if (!snap.exists || nombre is! String) return null;
        return PerfilUsuario(nombre: nombre);
      });

  @override
  Future<void> asegurarPerfil(String uid, String nombre) async {
    try {
      // Transacción: si otro proceso lo crea al mismo tiempo, se reintenta,
      // ve que ya existe y no lo pisa (las reglas solo permiten crearlo).
      await _db.runTransaction((tx) async {
        final snap = await tx.get(_doc(uid));
        if (snap.exists) return;
        tx.set(_doc(uid), {
          'nombre': nombre,
          'createdAt': FieldValue.serverTimestamp(),
        });
      });
    } on FirebaseException catch (e) {
      throw _traducir(e);
    }
  }

  /// Tiempo máximo para que el servidor confirme una escritura.
  static const confirmacion = Duration(seconds: 15);

  @override
  Future<void> cambiarNombre(String uid, String nombre) async {
    try {
      // Sin conexión, Firestore guarda el cambio localmente y lo sube después;
      // el future no termina hasta que el servidor confirma. Se avisa con
      // claridad en lugar de dejar al usuario esperando.
      await _doc(uid).update({'nombre': nombre}).timeout(confirmacion);
    } on TimeoutException {
      throw const ErrorApp(MensajesError.pendienteDeConexion,
          codigo: 'timeout');
    } on FirebaseException catch (e) {
      throw _traducir(e);
    }
  }
}
