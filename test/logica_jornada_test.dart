import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/data/modelos.dart';
import 'package:last_dance/logic/jornada.dart';

Partido _p(String local, String visitante, [Resultado? r]) => Partido(
      id: '$local-$visitante',
      local: local,
      visitante: visitante,
      kickoff: DateTime(2026, 9, 5, 9),
      resultado: r,
    );

Pick _pick(String equipo, Partido p) =>
    Pick(uid: 'u', equipo: equipo, matchId: p.id);

Miembro _yo({List<String> usados = const [], bool vivo = true, int vidas = 2}) =>
    Miembro(
      uid: 'u',
      leagueId: 'L',
      nombre: 'Ana',
      vivo: vivo,
      vidas: vidas,
      equiposUsados: usados,
    );

void main() {
  group('Desenlace (casos de resolver-jornada.md)', () {
    test('gana su equipo de local o de visitante: sobrevive', () {
      final p = _p('LIV', 'ARS', Resultado.local);
      expect(LogicaJornada.desenlace(_pick('LIV', p), p), Desenlace.sobrevive);
      final q = _p('LIV', 'ARS', Resultado.visitante);
      expect(LogicaJornada.desenlace(_pick('ARS', q), q), Desenlace.sobrevive);
    });

    test('pierde o empata: pierde una vida', () {
      final p = _p('LIV', 'ARS', Resultado.visitante);
      expect(LogicaJornada.desenlace(_pick('LIV', p), p), Desenlace.pierdeVida);
      final e = _p('LIV', 'ARS', Resultado.empate);
      expect(LogicaJornada.desenlace(_pick('ARS', e), e), Desenlace.pierdeVida);
    });

    test('sin pick: pierde una vida', () {
      expect(LogicaJornada.desenlace(null, null), Desenlace.sinPick);
    });

    test('partido suspendido: se salva', () {
      final p = _p('LIV', 'ARS', Resultado.suspendido);
      expect(LogicaJornada.desenlace(_pick('LIV', p), p),
          Desenlace.salvadoSuspendido);
    });

    test('sin resultado todavía: pendiente', () {
      final p = _p('LIV', 'ARS');
      expect(LogicaJornada.desenlace(_pick('LIV', p), p), Desenlace.pendiente);
    });
  });

  group('Disponibilidad de equipos', () {
    test('equipos usados y partidos suspendidos no se pueden elegir', () {
      final partidos = [
        _p('ARS', 'CHE'),
        _p('LIV', 'MCI', Resultado.suspendido),
      ];
      final yo = _yo(usados: ['ARS']);
      expect(LogicaJornada.motivoNoDisponible('ARS', partidos[0], yo),
          'Ya lo usaste');
      expect(LogicaJornada.motivoNoDisponible('LIV', partidos[1], yo),
          'Partido suspendido');
      expect(LogicaJornada.disponibles(partidos, yo), {'CHE'});
    });

    test('sección 12: si su único equipo libre no juega, no hay disponibles',
        () {
      final todosMenosTot = [
        'ARS', 'AVL', 'BOU', 'BRE', 'BHA', 'CHE', 'COV', 'CRY', 'EVE', 'FUL',
        'HUL', 'IPS', 'LEE', 'LIV', 'MCI', 'MUN', 'NEW', 'NFO', 'SUN',
      ];
      final yo = _yo(usados: todosMenosTot);
      expect(LogicaJornada.disponibles([_p('ARS', 'CHE')], yo), isEmpty);
      expect(LogicaJornada.disponibles([_p('TOT', 'CHE')], yo), {'TOT'});
    });
  });

  group('¿Puede elegir?', () {
    final cierre = DateTime(2026, 9, 5, 9);
    final antes = DateTime(2026, 9, 4);
    Liga liga({EstadoLiga s = EstadoLiga.enCurso, int jornada = 3}) => Liga(
          id: 'L',
          nombre: 'L',
          ownerId: 'o',
          premio: '',
          status: s,
          fase: FaseLiga.normal,
          jornadaActual: jornada,
          inviteCode: 'ABC123',
        );
    Ronda ronda({EstadoRonda s = EstadoRonda.abierta, int n = 3}) => Ronda(
          numero: n,
          jornadaPL: 10,
          cierre: cierre,
          status: s,
          vivosAlInicio: const ['u'],
        );

    test('sí: liga en curso, jornada actual abierta, antes del cierre, vivo',
        () {
      expect(
          LogicaJornada.puedeElegir(
              liga: liga(), ronda: ronda(), yo: _yo(), ahora: antes),
          isTrue);
    });

    test('no: después del cierre, jornada cerrada, otra jornada o eliminado',
        () {
      expect(
          LogicaJornada.puedeElegir(
              liga: liga(), ronda: ronda(), yo: _yo(), ahora: cierre),
          isFalse);
      expect(
          LogicaJornada.puedeElegir(
              liga: liga(),
              ronda: ronda(s: EstadoRonda.cerrada),
              yo: _yo(),
              ahora: antes),
          isFalse);
      expect(
          LogicaJornada.puedeElegir(
              liga: liga(), ronda: ronda(n: 2), yo: _yo(), ahora: antes),
          isFalse);
      expect(
          LogicaJornada.puedeElegir(
              liga: liga(),
              ronda: ronda(),
              yo: _yo(vivo: false, vidas: 0),
              ahora: antes),
          isFalse);
    });
  });

  group('Cuenta regresiva', () {
    test('formatos', () {
      expect(LogicaJornada.cuentaRegresiva(const Duration(days: 2, hours: 4,
          minutes: 13)), '2 d 4 h 13 min');
      expect(LogicaJornada.cuentaRegresiva(const Duration(hours: 3,
          minutes: 5)), '3 h 5 min');
      expect(LogicaJornada.cuentaRegresiva(const Duration(minutes: 42,
          seconds: 10)), '42:10');
      expect(LogicaJornada.cuentaRegresiva(Duration.zero), 'Picks cerrados');
    });

    test('texto accesible sin abreviaturas', () {
      expect(LogicaJornada.cuentaRegresivaLarga(const Duration(days: 1,
          hours: 2)), 'Cierra en 1 día y 2 horas');
      expect(LogicaJornada.cuentaRegresivaLarga(const Duration(minutes: 1)),
          'Cierra en 1 minuto');
    });
  });
}
