import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../core/errores.dart';
import '../core/logger.dart';

/// Lo que la app necesita saber de la sesión actual.
class UsuarioSesion {
  const UsuarioSesion({
    required this.uid,
    required this.correo,
    required this.verificado,
    this.nombre,
  });

  final String uid;
  final String correo;
  final bool verificado;

  /// Nombre guardado en el perfil de Auth. Sirve de respaldo para crear
  /// `users/{uid}` si ese documento no se alcanzó a guardar al registrarse.
  final String? nombre;

  @override
  bool operator ==(Object other) =>
      other is UsuarioSesion &&
      other.uid == uid &&
      other.correo == correo &&
      other.verificado == verificado &&
      other.nombre == nombre;

  @override
  int get hashCode => Object.hash(uid, correo, verificado, nombre);
}

/// Autenticación con correo y contraseña.
abstract class AuthRepository {
  /// Sesión actual; emite al entrar, salir, verificar el correo o cambiar
  /// el nombre.
  Stream<UsuarioSesion?> get sesion;

  UsuarioSesion? get actual;

  Future<void> iniciarSesion(String correo, String contrasena);

  /// Crea la cuenta y guarda el nombre en el perfil de Auth.
  Future<UsuarioSesion> registrar({
    required String nombre,
    required String correo,
    required String contrasena,
  });

  Future<void> enviarVerificacion();

  /// Cuándo se envió el último correo de verificación en esta ejecución de
  /// la app (solo en memoria). Sirve para la espera de 60 s de "Reenviar".
  ValueListenable<DateTime?> get ultimoEnvioVerificacion;

  /// Recarga el usuario y refresca el token para que las reglas vean
  /// `email_verified`. Devuelve si el correo ya está verificado.
  Future<bool> recargarVerificacion();

  Future<void> enviarRecuperacion(String correo);

  Future<void> actualizarNombre(String nombre);

  /// Cierra la sesión y borra el caché local de Firestore (OWASP M9).
  Future<void> cerrarSesion();
}

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({FirebaseAuth? auth, this._firestore})
      : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore? _firestore;
  final _ultimoEnvio = ValueNotifier<DateTime?>(null);

  @override
  ValueListenable<DateTime?> get ultimoEnvioVerificacion => _ultimoEnvio;

  StreamSubscription<User?>? _sub;
  late final StreamController<UsuarioSesion?> _ctrl =
      StreamController<UsuarioSesion?>.broadcast(
    onListen: () {
      _sub = _auth.userChanges().listen(
            (u) => _ctrl.add(_mapear(u)),
            onError: _ctrl.addError,
          );
    },
    onCancel: () {
      _sub?.cancel();
      _sub = null;
    },
  );

  static UsuarioSesion? _mapear(User? u) => u == null
      ? null
      : UsuarioSesion(
          uid: u.uid,
          correo: u.email ?? '',
          verificado: u.emailVerified,
          nombre: u.displayName,
        );

  @override
  Stream<UsuarioSesion?> get sesion => _ctrl.stream;

  @override
  UsuarioSesion? get actual => _mapear(_auth.currentUser);

  /// Ejecuta una operación de Auth y convierte sus errores en [ErrorApp].
  Future<T> _ejecutar<T>(Future<T> Function() op) async {
    try {
      return await op();
    } on FirebaseAuthException catch (e) {
      logDebug('Auth falló: ${e.code}');
      throw ErrorApp(MensajesError.deAuth(e.code), codigo: e.code);
    } on FirebaseException catch (e) {
      logDebug('Firebase falló: ${e.code}');
      throw ErrorApp(MensajesError.deFirestore(e.code), codigo: e.code);
    }
  }

  @override
  Future<void> iniciarSesion(String correo, String contrasena) =>
      _ejecutar(() async {
        await _auth.signInWithEmailAndPassword(
          email: correo,
          password: contrasena,
        );
      });

  @override
  Future<UsuarioSesion> registrar({
    required String nombre,
    required String correo,
    required String contrasena,
  }) =>
      _ejecutar(() async {
        final cred = await _auth.createUserWithEmailAndPassword(
          email: correo,
          password: contrasena,
        );
        final user = cred.user!;
        try {
          await user.updateDisplayName(nombre);
        } on FirebaseAuthException catch (e) {
          // La cuenta ya existe; el nombre se pide de nuevo en el perfil.
          logDebug('No se guardó el nombre en Auth: ${e.code}');
        }
        return UsuarioSesion(
          uid: user.uid,
          correo: user.email ?? correo,
          verificado: user.emailVerified,
          nombre: nombre,
        );
      });

  @override
  Future<void> enviarVerificacion() => _ejecutar(() async {
        final user = _auth.currentUser;
        if (user == null) {
          throw const ErrorApp(MensajesError.sesionVencida);
        }
        await user.sendEmailVerification();
        _ultimoEnvio.value = DateTime.now();
      });

  @override
  Future<bool> recargarVerificacion() => _ejecutar(() async {
        final user = _auth.currentUser;
        if (user == null) return false;
        await user.reload();
        final recargado = _auth.currentUser;
        final verificado = recargado?.emailVerified ?? false;
        if (verificado) {
          // Token nuevo con email_verified = true para las reglas.
          await recargado!.getIdToken(true);
        }
        _ctrl.add(_mapear(recargado));
        return verificado;
      });

  @override
  Future<void> enviarRecuperacion(String correo) => _ejecutar(() async {
        try {
          await _auth.sendPasswordResetEmail(email: correo);
        } on FirebaseAuthException catch (e) {
          // No se revela si el correo existe (OWASP M3).
          if (e.code == 'user-not-found') return;
          rethrow;
        }
      });

  @override
  Future<void> actualizarNombre(String nombre) => _ejecutar(() async {
        await _auth.currentUser?.updateDisplayName(nombre);
      });

  @override
  Future<void> cerrarSesion() async {
    final firestore = _firestore ?? FirebaseFirestore.instance;
    try {
      // Primero se apaga Firestore para poder borrar su caché local.
      await firestore.terminate();
      await firestore.clearPersistence();
    } on FirebaseException catch (e) {
      // No impide cerrar la sesión; se registra solo en depuración.
      logDebug('No se pudo limpiar el caché de Firestore: ${e.code}');
    }
    await _ejecutar(() => _auth.signOut());
    _ultimoEnvio.value = null;
  }
}
