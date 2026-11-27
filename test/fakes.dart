import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:last_dance/app/app.dart' show localeApp;
import 'package:last_dance/app/dependencias.dart';
import 'package:last_dance/core/errores.dart';
import 'package:last_dance/core/theme/app_theme.dart';
import 'package:last_dance/data/admin_repository.dart';
import 'package:last_dance/data/auth_repository.dart';
import 'package:last_dance/data/jornada_repository.dart';
import 'package:last_dance/data/ligas_repository.dart';
import 'package:last_dance/data/modelos.dart';
import 'package:last_dance/logic/partidos.dart';
import 'package:last_dance/logic/resolucion.dart';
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
  Future<String?> nombreActual(String uid) async => _perfiles[uid]?.nombre;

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
  FakeLigas? ligas,
  FakeJornada? jornada,
  FakeAdmin? admin,
}) =>
    MaterialApp(
      theme: AppTheme.oscuro,
      locale: localeApp,
      supportedLocales: const [localeApp],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Igual que la app real: repositorios arriba del Navigator.
      builder: (context, child) => Dependencias(
        auth: auth,
        usuarios: usuarios ?? FakeUsuarios(),
        ligas: ligas ?? FakeLigas(),
        jornada: jornada ?? FakeJornada(),
        admin: admin ?? FakeAdmin(jornada ?? FakeJornada()),
        child: child!,
      ),
      home: hijo,
    );

/// Repositorio de ligas falso en memoria, con streams en tiempo real.
class FakeLigas implements LigasRepository {
  final ligas = <String, Liga>{};
  final miembrosPorLiga = <String, List<Miembro>>{};
  final invitaciones = <String, Invitacion>{};
  final llamadas = <String>[];
  final _cambios = StreamController<void>.broadcast();
  ErrorApp? siguienteError;
  int _siguienteId = 1;

  /// Último inicio de liga recibido, para revisarlo en las pruebas.
  ({String leagueId, int jornadaPL, List<PartidoBorrador> partidos})?
      ultimoInicio;

  void _quizaFallar() {
    final e = siguienteError;
    if (e != null) {
      siguienteError = null;
      throw e;
    }
  }

  void notificar() => _cambios.add(null);

  Stream<T> _vivo<T>(T Function() leer) async* {
    yield leer();
    await for (final _ in _cambios.stream) {
      yield leer();
    }
  }

  Liga sembrarLiga({
    String id = 'L1',
    String nombre = 'Liga de prueba',
    String ownerId = 'u1',
    EstadoLiga status = EstadoLiga.inscripcion,
    int jornadaActual = 0,
    String codigo = 'ABC123',
  }) {
    final l = Liga(
      id: id,
      nombre: nombre,
      ownerId: ownerId,
      premio: 'Una cena',
      status: status,
      fase: FaseLiga.normal,
      jornadaActual: jornadaActual,
      inviteCode: codigo,
    );
    ligas[id] = l;
    invitaciones[codigo] =
        Invitacion(codigo: codigo, leagueId: id, leagueNombre: nombre);
    miembrosPorLiga.putIfAbsent(id, () => []);
    notificar();
    return l;
  }

  void sembrarMiembro(String leagueId, String uid, String nombre,
      {bool vivo = true, int vidas = 2, int? eliminadoEn}) {
    miembrosPorLiga.putIfAbsent(leagueId, () => []).add(Miembro(
          uid: uid,
          leagueId: leagueId,
          nombre: nombre,
          vivo: vivo,
          vidas: vidas,
          equiposUsados: const [],
          eliminadoEn: eliminadoEn,
          joinedAt: DateTime(2026, 1, miembrosPorLiga[leagueId]!.length + 1),
        ));
    notificar();
  }

  @override
  Stream<List<ResumenLiga>> misLigas(String uid) => _vivo(() => [
        for (final e in miembrosPorLiga.entries)
          for (final m in e.value)
            if (m.uid == uid && ligas[e.key] != null)
              ResumenLiga(liga: ligas[e.key]!, yo: m),
      ]);

  @override
  Stream<List<Liga>> ligasPropiasEnInscripcion(String uid) => _vivo(() => [
        for (final l in ligas.values)
          if (l.ownerId == uid && l.status == EstadoLiga.inscripcion) l,
      ]);

  @override
  Stream<Liga?> liga(String leagueId) => _vivo(() => ligas[leagueId]);

  @override
  Stream<List<Miembro>> miembros(String leagueId) =>
      _vivo(() => List.of(miembrosPorLiga[leagueId] ?? const []));

  @override
  Future<Invitacion> crearLiga({
    required String uid,
    required String nombre,
    required String premio,
  }) async {
    llamadas.add('crearLiga:$nombre:$premio');
    _quizaFallar();
    final id = 'N${_siguienteId++}';
    sembrarLiga(id: id, nombre: nombre, ownerId: uid, codigo: 'NUEVO$_siguienteId');
    return invitaciones.values.firstWhere((i) => i.leagueId == id);
  }

  @override
  Future<Invitacion?> buscarInvitacion(String codigo) async {
    llamadas.add('buscarInvitacion:$codigo');
    _quizaFallar();
    return invitaciones[codigo];
  }

  @override
  Future<void> unirse({
    required String uid,
    required String nombre,
    required String leagueId,
    required String codigo,
  }) async {
    llamadas.add('unirse:$leagueId:$nombre');
    _quizaFallar();
    sembrarMiembro(leagueId, uid, nombre);
  }

  @override
  Future<void> abandonar({
    required String leagueId,
    required String uid,
    required int jornada,
  }) async {
    llamadas.add('abandonar:$leagueId:$jornada');
    _quizaFallar();
    final lista = miembrosPorLiga[leagueId]!;
    final i = lista.indexWhere((m) => m.uid == uid);
    final m = lista[i];
    lista[i] = Miembro(
      uid: m.uid,
      leagueId: m.leagueId,
      nombre: m.nombre,
      vivo: false,
      vidas: m.vidas,
      equiposUsados: m.equiposUsados,
      eliminadoEn: jornada,
      joinedAt: m.joinedAt,
    );
    notificar();
  }

  @override
  Future<void> iniciarLiga({
    required String leagueId,
    required int jornadaPL,
    required List<PartidoBorrador> partidos,
    required Set<String> jugadoresEsperados,
  }) async {
    llamadas.add('iniciarLiga:$leagueId:$jornadaPL:${partidos.length}:'
        '${jugadoresEsperados.length}');
    _quizaFallar();
    ultimoInicio =
        (leagueId: leagueId, jornadaPL: jornadaPL, partidos: partidos);
    final l = ligas[leagueId]!;
    ligas[leagueId] = Liga(
      id: l.id,
      nombre: l.nombre,
      ownerId: l.ownerId,
      premio: l.premio,
      status: EstadoLiga.enCurso,
      fase: l.fase,
      jornadaActual: 1,
      inviteCode: l.inviteCode,
    );
    notificar();
  }
}

/// Repositorio de jornada falso: jornadas, partidos y picks en memoria.
class FakeJornada implements JornadaRepository {
  final rondasPorLiga = <String, Map<int, Ronda>>{};
  final partidosPorRonda = <String, List<Partido>>{};
  final picksPorRonda = <String, Map<String, Pick>>{};
  final llamadas = <String>[];
  final _cambios = StreamController<void>.broadcast();

  /// Si no es null, el siguiente guardado lanza este error.
  ErrorApp? siguienteError;

  /// Simula "sin conexión": el pick queda pendiente y se lanza el timeout.
  bool sinConexion = false;

  static String _k(String l, int n) => '$l/$n';

  void notificar() => _cambios.add(null);

  Stream<T> _vivo<T>(T Function() leer) async* {
    yield leer();
    await for (final _ in _cambios.stream) {
      yield leer();
    }
  }

  void sembrarRonda(String l, Ronda r, List<Partido> partidos) {
    rondasPorLiga.putIfAbsent(l, () => {})[r.numero] = r;
    partidosPorRonda[_k(l, r.numero)] = partidos;
    picksPorRonda.putIfAbsent(_k(l, r.numero), () => {});
    notificar();
  }

  void sembrarPick(String l, int n, Pick p) {
    picksPorRonda.putIfAbsent(_k(l, n), () => {})[p.uid] = p;
    notificar();
  }

  @override
  Stream<Ronda?> ronda(String leagueId, int numero) =>
      _vivo(() => rondasPorLiga[leagueId]?[numero]);

  @override
  Stream<List<Ronda>> rondas(String leagueId) => _vivo(() {
        final l = (rondasPorLiga[leagueId]?.values.toList() ?? <Ronda>[])
          ..sort((a, b) => b.numero.compareTo(a.numero));
        return l;
      });

  @override
  Stream<List<Partido>> partidos(String leagueId, int numero) =>
      _vivo(() => List.of(partidosPorRonda[_k(leagueId, numero)] ?? const []));

  @override
  Stream<Partido?> partido(String leagueId, int numero, String matchId) =>
      _vivo(() {
        for (final p in partidosPorRonda[_k(leagueId, numero)] ?? const []) {
          if (p.id == matchId) return p;
        }
        return null;
      });

  @override
  Stream<Pick?> miPick(String leagueId, int numero, String uid) =>
      _vivo(() => picksPorRonda[_k(leagueId, numero)]?[uid]);

  @override
  Stream<List<Pick>> picks(String leagueId, int numero) => _vivo(
      () => picksPorRonda[_k(leagueId, numero)]?.values.toList() ?? const []);

  @override
  Future<Pick?> pickRevelado(String leagueId, int numero, String uid) async =>
      picksPorRonda[_k(leagueId, numero)]?[uid];

  @override
  Future<void> guardarPick({
    required String leagueId,
    required int numero,
    required String uid,
    required String equipo,
    required String matchId,
  }) async {
    llamadas.add('guardarPick:$numero:$equipo');
    final e = siguienteError;
    if (e != null) {
      siguienteError = null;
      throw e;
    }
    sembrarPick(
      leagueId,
      numero,
      Pick(uid: uid, equipo: equipo, matchId: matchId, pendiente: sinConexion),
    );
    if (sinConexion) {
      throw const ErrorApp(MensajesPick.sinConexion, codigo: 'timeout');
    }
  }
}

/// Admin falso: aplica los cambios sobre la [FakeJornada] para que las
/// pantallas los vean en tiempo real.
class FakeAdmin implements AdminRepository {
  FakeAdmin(this.jornada);

  final FakeJornada jornada;
  final llamadas = <String>[];
  ErrorApp? siguienteError;

  void _quizaFallar() {
    final e = siguienteError;
    if (e != null) {
      siguienteError = null;
      throw e;
    }
  }

  void _cambiarRonda(String l, int n, EstadoRonda s) {
    final r = jornada.rondasPorLiga[l]![n]!;
    jornada.rondasPorLiga[l]![n] = Ronda(
      numero: r.numero,
      jornadaPL: r.jornadaPL,
      cierre: r.cierre,
      status: s,
      vivosAlInicio: r.vivosAlInicio,
    );
    jornada.notificar();
  }

  @override
  Future<void> cerrarJornada(String leagueId, int numero) async {
    llamadas.add('cerrar:$numero');
    _quizaFallar();
    _cambiarRonda(leagueId, numero, EstadoRonda.cerrada);
  }

  @override
  Future<void> guardarResultado(
      String leagueId, int numero, String matchId, Resultado resultado) async {
    llamadas.add('resultado:$matchId:${resultado.name}');
    _quizaFallar();
    final lista = jornada.partidosPorRonda['$leagueId/$numero']!;
    final i = lista.indexWhere((p) => p.id == matchId);
    final p = lista[i];
    lista[i] = Partido(
      id: p.id,
      local: p.local,
      visitante: p.visitante,
      kickoff: p.kickoff,
      resultado: resultado,
    );
    jornada.notificar();
  }

  @override
  Future<Resolucion> resolverJornada(String leagueId, int numero) async {
    llamadas.add('resolver:$numero');
    _quizaFallar();
    _cambiarRonda(leagueId, numero, EstadoRonda.resuelta);
    return const Resolucion(
      cambios: {},
      desenlaces: {},
      vidasAntes: {},
      revivida: false,
      entraFaseFinal: false,
      finaliza: false,
      ganadores: [],
    );
  }

  @override
  Future<void> abrirJornada({
    required String leagueId,
    required int numero,
    required int jornadaPL,
    required List<PartidoBorrador> partidos,
  }) async {
    llamadas.add('abrir:$numero:$jornadaPL:${partidos.length}');
    _quizaFallar();
  }
}
