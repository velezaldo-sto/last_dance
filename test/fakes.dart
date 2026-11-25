import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:last_dance/app/dependencias.dart';
import 'package:last_dance/core/errores.dart';
import 'package:last_dance/core/theme/app_theme.dart';
import 'package:last_dance/data/auth_repository.dart';
import 'package:last_dance/data/usuarios_repository.dart';

/// Auth falso en memoria para pruebas de widgets.
class FakeAuth implements AuthRepository {
  FakeAuth({UsuarioSesion? inicial}) : _actual = inicial;

  UsuarioSesion? _actual;
  final _ctrl = StreamController<UsuarioSesion?>.broadcast();
  final _ultimoEnvio = ValueNotifier<DateTime?>(null);

  /// Si no es null, la siguiente operación lanza este error.
  ErrorApp? siguienteError;

  /// Lo que devolverá la próxima recarga de verificación.
  bool verificadoAlRecargar = false;

  final llamadas = <String>[];

  void emitir(UsuarioSesion? u) {
    _actual = u;
    _ctrl.add(u);
  }

  void _quizaFallar() {
    final e = siguienteError;
    if (e != null) {
      siguienteError = null;
      throw e;
    }
  }

  @override
  Stream<UsuarioSesion?> get sesion => _ctrl.stream;

  @override
  UsuarioSesion? get actual => _actual;

  @override
  ValueListenable<DateTime?> get ultimoEnvioVerificacion => _ultimoEnvio;

  @override
  Future<void> iniciarSesion(String correo, String contrasena) async {
    llamadas.add('iniciarSesion:$correo');
    _quizaFallar();
    emitir(UsuarioSesion(uid: 'u1', correo: correo, verificado: true));
  }

  @override
  Future<UsuarioSesion> registrar({
    required String nombre,
    required String correo,
    required String contrasena,
  }) async {
    llamadas.add('registrar:$nombre:$correo');
    _quizaFallar();
    final u = UsuarioSesion(
      uid: 'nuevo',
      correo: correo,
      verificado: false,
      nombre: nombre,
    );
    emitir(u);
    return u;
  }

  @override
  Future<void> enviarVerificacion() async {
    llamadas.add('enviarVerificacion');
    _quizaFallar();
    _ultimoEnvio.value = DateTime.now();
  }

  @override
  Future<bool> recargarVerificacion() async {
    llamadas.add('recargarVerificacion');
    _quizaFallar();
    final u = _actual;
    if (u != null && verificadoAlRecargar) {
      emitir(UsuarioSesion(
        uid: u.uid,
        correo: u.correo,
        verificado: true,
        nombre: u.nombre,
      ));
    }
    return verificadoAlRecargar;
  }

  @override
  Future<void> enviarRecuperacion(String correo) async {
    llamadas.add('enviarRecuperacion:$correo');
    _quizaFallar();
  }

  @override
  Future<void> actualizarNombre(String nombre) async {
    llamadas.add('actualizarNombre:$nombre');
  }

  @override
  Future<void> cerrarSesion() async {
    llamadas.add('cerrarSesion');
    _quizaFallar();
    _ultimoEnvio.value = null;
    emitir(null);
  }
}

/// Repositorio de usuarios falso en memoria, con stream en tiempo real.
class FakeUsuarios implements UsuariosRepository {
  final _perfiles = <String, PerfilUsuario>{};
  final _ctrl = StreamController<void>.broadcast();
  final llamadas = <String>[];
  ErrorApp? siguienteError;

  void sembrar(String uid, String nombre) =>
      _perfiles[uid] = PerfilUsuario(nombre: nombre);

  @override
  Stream<PerfilUsuario?> perfil(String uid) async* {
    yield _perfiles[uid];
    await for (final _ in _ctrl.stream) {
      yield _perfiles[uid];
    }
  }

  @override
  Future<void> asegurarPerfil(String uid, String nombre) async {
    llamadas.add('asegurarPerfil:$uid:$nombre');
    final e = siguienteError;
    if (e != null) {
      siguienteError = null;
      throw e;
    }
    _perfiles.putIfAbsent(uid, () => PerfilUsuario(nombre: nombre));
    _ctrl.add(null);
  }

  @override
  Future<void> cambiarNombre(String uid, String nombre) async {
    llamadas.add('cambiarNombre:$uid:$nombre');
    final e = siguienteError;
    if (e != null) {
      siguienteError = null;
      throw e;
    }
    _perfiles[uid] = PerfilUsuario(nombre: nombre);
    _ctrl.add(null);
  }
}

/// Envuelve una pantalla con tema, idioma y repositorios falsos.
Widget envolver(
  Widget hijo, {
  required FakeAuth auth,
  FakeUsuarios? usuarios,
}) =>
    MaterialApp(
      theme: AppTheme.oscuro,
      // Igual que la app real: repositorios arriba del Navigator.
      builder: (context, child) => Dependencias(
        auth: auth,
        usuarios: usuarios ?? FakeUsuarios(),
        child: child!,
      ),
      home: hijo,
    );
