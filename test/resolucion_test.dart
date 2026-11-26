import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/core/errores.dart';
import 'package:last_dance/data/modelos.dart';
import 'package:last_dance/logic/resolucion.dart';

/// Casos de la tabla "Ejemplos para probar" de docs/resolver-jornada.md,
/// más los casos borde de la sección 12 de CLAUDE.md.

Miembro _j(
  String uid,
  int vidas, {
  List<String> usados = const [],
  bool vivo = true,
}) => Miembro(
  uid: uid,
  leagueId: 'L',
  nombre: uid,
  vivo: vivo,
  vidas: vidas,
  equiposUsados: usados,
);

Ronda _ronda({int numero = 4, int jornadaPL = 20, List<String>? vivos}) =>
    Ronda(
      numero: numero,
      jornadaPL: jornadaPL,
      cierre: DateTime.utc(2026, 9, 5),
      status: EstadoRonda.cerrada,
      vivosAlInicio: vivos ?? const [],
    );

Liga _liga({FaseLiga fase = FaseLiga.normal}) => Liga(
  id: 'L',
  nombre: 'L',
  ownerId: 'admin',
  premio: '',
  status: EstadoLiga.enCurso,
  fase: fase,
  jornadaActual: 4,
  inviteCode: 'ABC123',
);

// Partidos: en "gana" ganó el local; en "pierde" ganó el visitante.
final _partidos = {
  'gana': Partido(
    id: 'gana',
    local: 'LIV',
    visitante: 'ARS',
    kickoff: DateTime.utc(2026, 9, 5),
    resultado: Resultado.local,
  ),
  'pierde': Partido(
    id: 'pierde',
    local: 'CHE',
    visitante: 'MCI',
    kickoff: DateTime.utc(2026, 9, 5),
    resultado: Resultado.visitante,
  ),
  'empate': Partido(
    id: 'empate',
    local: 'TOT',
    visitante: 'NEW',
    kickoff: DateTime.utc(2026, 9, 5),
    resultado: Resultado.empate,
  ),
  'susp': Partido(
    id: 'susp',
    local: 'EVE',
    visitante: 'FUL',
    kickoff: DateTime.utc(2026, 9, 5),
    resultado: Resultado.suspendido,
  ),
};

Pick _gana(String uid) => Pick(uid: uid, equipo: 'LIV', matchId: 'gana');
Pick _pierde(String uid) => Pick(uid: uid, equipo: 'CHE', matchId: 'pierde');
Pick _empata(String uid) => Pick(uid: uid, equipo: 'TOT', matchId: 'empate');

Resolucion _resolver(
  List<Miembro> miembros,
  List<Pick> picks, {
  int jornadaPL = 20,
  FaseLiga fase = FaseLiga.normal,
}) => ResolucionJornada.resolver(
  ronda: _ronda(jornadaPL: jornadaPL),
  liga: _liga(fase: fase),
  miembrosAlInicio: miembros,
  picks: {for (final p in picks) p.uid: p},
  partidos: _partidos,
);

void main() {
  test('Normal: Ana 2 pierde, Beto 1 gana → Ana 1, Beto 1', () {
    // Con más de 5 vivos, para que no se active la fase final.
    final r = _resolver(
      [_j('ana', 2), _j('beto', 1), for (var i = 1; i <= 5; i++) _j('x$i', 2)],
      [
        _pierde('ana'),
        _gana('beto'),
        for (var i = 1; i <= 5; i++) _gana('x$i'),
      ],
    );
    expect(r.cambios['ana']!.vidas, 1);
    expect(r.cambios['beto']!.vidas, 1);
    expect(r.cambios['ana']!.equiposUsados, ['CHE']);
    expect(r.cambios['beto']!.equiposUsados, ['LIV']);
    expect(r.entraFaseFinal, isFalse);
    expect(r.finaliza, isFalse);
  });

  test('Sin pick: Caro 2 no eligió → Caro 1', () {
    final r = _resolver([_j('caro', 2), _j('ana', 2)], [_gana('ana')]);
    expect(r.cambios['caro']!.vidas, 1);
    expect(r.cambios['caro']!.equiposUsados, isEmpty);
  });

  test(
    'Suspendido: Dani 1 eligió partido suspendido → 1, no se marca usado',
    () {
      final r = _resolver(
        [_j('dani', 1), _j('ana', 2)],
        [const Pick(uid: 'dani', equipo: 'EVE', matchId: 'susp'), _gana('ana')],
      );
      expect(r.cambios['dani']!.vidas, 1);
      expect(r.cambios['dani']!.equiposUsados, isEmpty);
    },
  );

  test('Revivida: Ana 1 y Beto 1 pierden → reviven con 1', () {
    final r = _resolver(
      [_j('ana', 1), _j('beto', 1)],
      [_pierde('ana'), _empata('beto')],
    );
    expect(r.revivida, isTrue);
    expect(r.cambios['ana']!.vidas, 1);
    expect(r.cambios['beto']!.vidas, 1);
    expect(r.cambios['ana']!.revivido, isTrue);
    expect(r.eliminados, isEmpty);
    expect(r.finaliza, isFalse);
  });

  test(
    'Revivida parcial: Ana 1, Beto 2 pierden → Ana eliminada, gana Beto',
    () {
      final r = _resolver(
        [_j('ana', 1), _j('beto', 2)],
        [_pierde('ana'), _pierde('beto')],
      );
      expect(r.revivida, isFalse);
      expect(r.cambios['ana']!.vidas, 0);
      expect(r.cambios['ana']!.eliminadoEn, 4);
      expect(r.cambios['beto']!.vidas, 1);
      expect(r.finaliza, isTrue);
      expect(r.ganadores, ['beto']);
    },
  );

  test('Campeón: Ana 2 empata, Beto 1 y Caro 1 pierden → gana Ana', () {
    final r = _resolver(
      [_j('ana', 2), _j('beto', 1), _j('caro', 1)],
      [_empata('ana'), _pierde('beto'), _pierde('caro')],
    );
    expect(r.cambios['ana']!.vidas, 1);
    expect(r.eliminados.toSet(), {'beto', 'caro'});
    expect(r.finaliza, isTrue);
    expect(r.ganadores, ['ana']);
  });

  test('Entrar a final: 7 vivos, 2 caen → 5 vivos, fase final y reinicio', () {
    final miembros = [
      for (var i = 1; i <= 5; i++) _j('v$i', 2, usados: ['ARS', 'BOU']),
      _j('c1', 1),
      _j('c2', 1),
    ];
    final r = _resolver(miembros, [
      for (var i = 1; i <= 5; i++) _gana('v$i'),
      _pierde('c1'),
      _pierde('c2'),
    ]);
    expect(r.sobrevivientes, 5);
    expect(r.entraFaseFinal, isTrue);
    for (var i = 1; i <= 5; i++) {
      expect(r.cambios['v$i']!.equiposUsados, isEmpty);
      expect(r.cambios['v$i']!.vidas, 2); // Las vidas se conservan.
    }
    expect(r.finaliza, isFalse);
  });

  test('Ya en fase final, con 5 o menos no se vuelve a reiniciar', () {
    final r = _resolver(
      [
        _j('a', 2, usados: ['ARS']),
        _j('b', 2),
        _j('c', 2),
      ],
      [_gana('a'), _gana('b'), _gana('c')],
      fase: FaseLiga.final_,
    );
    expect(r.entraFaseFinal, isFalse);
    expect(r.cambios['a']!.equiposUsados, ['ARS', 'LIV']);
  });

  test('Fin de temporada (jornadaPL 38): Ana 2, Beto 1 ganan → gana Ana', () {
    final r = _resolver(
      [_j('ana', 2), _j('beto', 1)],
      [_gana('ana'), _gana('beto')],
      jornadaPL: 38,
    );
    expect(r.finaliza, isTrue);
    expect(r.ganadores, ['ana']);
  });

  test('Fin de temporada empatado: Ana 1, Beto 1 ganan → comparten', () {
    final r = _resolver(
      [_j('ana', 1), _j('beto', 1)],
      [_gana('ana'), _gana('beto')],
      jornadaPL: 38,
    );
    expect(r.finaliza, isTrue);
    expect(r.ganadores.toSet(), {'ana', 'beto'});
  });

  test(
    'Liga a media temporada: decide jornadaPL 38, no el número de jornada',
    () {
      final r = ResolucionJornada.resolver(
        ronda: _ronda(numero: 5, jornadaPL: 38),
        liga: _liga(),
        miembrosAlInicio: [_j('a', 2), _j('b', 2), _j('c', 1)],
        picks: {'a': _gana('a'), 'b': _gana('b'), 'c': _gana('c')},
        partidos: _partidos,
      );
      expect(r.finaliza, isTrue);
      expect(r.ganadores.toSet(), {'a', 'b'});
    },
  );

  test('Todos abandonan: 0 vivos → jornada resuelta, liga sin ganador', () {
    final r = _resolver([
      _j('a', 2, vivo: false),
      _j('b', 1, vivo: false),
    ], const []);
    expect(r.cambios, isEmpty);
    expect(r.finaliza, isTrue);
    expect(r.ganadores, isEmpty);
  });

  test(
    'Reinicio por 20 equipos: Eli ya usó 19 y usa el 20.º → lista vacía',
    () {
      final diecinueve = [
        'ARS',
        'AVL',
        'BOU',
        'BRE',
        'BHA',
        'CHE',
        'COV',
        'CRY',
        'EVE',
        'FUL',
        'HUL',
        'IPS',
        'LEE',
        'MCI',
        'MUN',
        'NEW',
        'NFO',
        'SUN',
        'TOT',
      ];
      final r = _resolver(
        [
          _j('eli', 2, usados: diecinueve),
          _j('ana', 2),
          _j('beto', 2),
          _j('caro', 2),
          _j('dani', 2),
          _j('fer', 2),
        ],
        [
          _gana('eli'),
          _gana('ana'),
          _gana('beto'),
          _gana('caro'),
          _gana('dani'),
          _gana('fer'),
        ],
      );
      expect(r.cambios['eli']!.equiposUsados, isEmpty);
      expect(r.cambios['eli']!.vidas, 2);
    },
  );

  test('Abandona en plena jornada: no cuenta en la resolución', () {
    final r = _resolver(
      [_j('ana', 2), _j('beto', 2, vivo: false), _j('caro', 2)],
      [_gana('ana'), _pierde('beto'), _gana('caro')],
    );
    expect(r.cambios.containsKey('beto'), isFalse);
    expect(r.sobrevivientes, 2);
  });

  test('Falta un resultado: no se puede resolver', () {
    final sinResultado = Map.of(_partidos)
      ..['gana'] = Partido(
        id: 'gana',
        local: 'LIV',
        visitante: 'ARS',
        kickoff: DateTime.utc(2026, 9, 5),
      );
    expect(
      () => ResolucionJornada.resolver(
        ronda: _ronda(),
        liga: _liga(),
        miembrosAlInicio: [_j('ana', 2), _j('beto', 2)],
        picks: {'ana': _gana('ana')},
        partidos: sinResultado,
      ),
      throwsA(isA<ErrorApp>()),
    );
  });

  test('Resumen para la confirmación', () {
    final r = _resolver(
      [_j('ana', 2), _j('beto', 1), _j('caro', 2)],
      [_pierde('ana'), _pierde('beto'), _gana('caro')],
    );
    final texto = ResolucionJornada.resumen(r, {
      'ana': 'Ana',
      'beto': 'Beto',
      'caro': 'Caro',
    }).join(' ');
    expect(texto, contains('Ana pierde una vida.'));
    expect(texto, contains('Beto queda eliminado.'));
    expect(texto, contains('Quedan 2 vivos.'));
    expect(texto, contains('Empieza la fase final'));
  });
}
