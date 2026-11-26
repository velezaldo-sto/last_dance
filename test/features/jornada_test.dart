import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/core/errores.dart';
import 'package:last_dance/data/jornada_repository.dart';
import 'package:last_dance/data/modelos.dart';
import 'package:last_dance/features/jornada/liga_en_curso_screen.dart';
import 'package:last_dance/features/jornada/picks_revelados_screen.dart';

import '../fakes.dart';

const _liga = Liga(
  id: 'L1',
  nombre: 'Los compas',
  ownerId: 'u2',
  premio: 'Una cena',
  status: EstadoLiga.enCurso,
  fase: FaseLiga.normal,
  jornadaActual: 2,
  inviteCode: 'ABC123',
);

Miembro _m(
  String uid,
  String nombre, {
  bool vivo = true,
  int vidas = 2,
  List<String> usados = const [],
  int? eliminadoEn,
}) => Miembro(
  uid: uid,
  leagueId: 'L1',
  nombre: nombre,
  vivo: vivo,
  vidas: vidas,
  equiposUsados: usados,
  eliminadoEn: eliminadoEn,
);

Partido _partido(String id, String l, String v, {Resultado? r}) => Partido(
  id: id,
  local: l,
  visitante: v,
  kickoff: DateTime.now().add(const Duration(days: 3)),
  resultado: r,
);

Ronda _ronda(
  int n, {
  required DateTime cierre,
  EstadoRonda s = EstadoRonda.abierta,
}) => Ronda(
  numero: n,
  jornadaPL: 10 + n,
  cierre: cierre,
  status: s,
  vivosAlInicio: const ['u1', 'u2', 'u3'],
);

/// Los streams en memoria y la cuenta regresiva (timer de 1 s) impiden
/// usar pumpAndSettle: se avanzan unos cuadros a mano.
Future<void> _asentar(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Future<FakeJornada> _montar(
  WidgetTester t, {
  required List<Miembro> miembros,
  Liga liga = _liga,
  Ronda? ronda,
  List<Partido>? partidos,
  void Function(FakeJornada)? preparar,
}) async {
  final jornada = FakeJornada()
    ..sembrarRonda(
      'L1',
      ronda ?? _ronda(2, cierre: DateTime.now().add(const Duration(days: 2))),
      partidos ?? [_partido('m1', 'ARS', 'CHE'), _partido('m2', 'LIV', 'MCI')],
    );
  preparar?.call(jornada);
  await t.pumpWidget(
    envolver(
      LigaEnCursoScreen(liga: liga, miembros: miembros, uid: 'u1'),
      auth: FakeAuth(),
      jornada: jornada,
    ),
  );
  await _asentar(t);
  return jornada;
}

void main() {
  final miembros = [
    _m('u1', 'Ana', usados: ['ARS']),
    _m('u2', 'Beto', vidas: 1),
    _m('u3', 'Caro', vivo: false, vidas: 0, eliminadoEn: 1),
  ];

  group('Jornada actual', () {
    testWidgets('muestra cuenta regresiva, vidas, sin pick y equipos usados', (
      t,
    ) async {
      await _montar(t, miembros: miembros);
      expect(find.textContaining('Cierra en'), findsOneWidget);
      expect(find.textContaining('(tu hora local)'), findsOneWidget);
      expect(find.textContaining('Todavía no eliges'), findsOneWidget);
      expect(find.text('Ya lo usaste'), findsOneWidget);
      expect(find.text('Jornada 2 · J12 de la Premier'), findsOneWidget);
    });

    testWidgets('elegir un equipo lo guarda y se puede cambiar', (t) async {
      final j = await _montar(t, miembros: miembros);
      await t.tap(find.text('Chelsea'));
      await _asentar(t);
      expect(j.llamadas, ['guardarPick:2:CHE']);
      expect(find.text('Guardado'), findsOneWidget);
      expect(find.text('Tu pick'), findsOneWidget);
      expect(find.text('Puedes cambiarlo hasta el cierre.'), findsOneWidget);
      await t.scrollUntilVisible(find.text('Liverpool'), 200,
          scrollable: find.byType(Scrollable).first);
      await t.pump();
      await t.tap(find.text('Liverpool'));
      await _asentar(t);
      expect(j.llamadas.last, 'guardarPick:2:LIV');
    });

    testWidgets('sin conexión avisa que el pick NO está guardado', (t) async {
      final j = await _montar(t, miembros: miembros);
      j.sinConexion = true;
      await t.tap(find.text('Chelsea'));
      await _asentar(t);
      expect(
        find.text('Sin conexión: tu pick todavía NO está guardado.'),
        findsOneWidget,
      );
      expect(find.text(MensajesPick.sinConexion), findsOneWidget);
      expect(find.text('Guardado'), findsNothing);
    });

    testWidgets('si el servidor rechaza, lo explica', (t) async {
      final j = await _montar(t, miembros: miembros);
      j.siguienteError = const ErrorApp(
        MensajesPick.rechazado,
        codigo: 'permission-denied',
      );
      await t.tap(find.text('Chelsea'));
      await _asentar(t);
      expect(find.text(MensajesPick.rechazado), findsOneWidget);
      expect(find.text('Guardado'), findsNothing);
    });

    testWidgets('sin equipos disponibles explica que perderá una vida', (
      t,
    ) async {
      final usados = [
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
        'LIV',
        'MCI',
        'MUN',
        'NEW',
        'NFO',
        'SUN',
      ];
      await _montar(t, miembros: [_m('u1', 'Ana', usados: usados)]);
      expect(
        find.textContaining('Ninguno de tus equipos disponibles juega'),
        findsOneWidget,
      );
    });

    testWidgets('eliminado: lo dice y no puede elegir', (t) async {
      final j = await _montar(
        t,
        miembros: [_m('u1', 'Ana', vivo: false, vidas: 0, eliminadoEn: 1)],
      );
      expect(
        find.textContaining('Estás eliminado desde la jornada 1'),
        findsOneWidget,
      );
      await t.tap(find.text('Chelsea'));
      await _asentar(t);
      expect(j.llamadas, isEmpty);
    });

    testWidgets('después del cierre: picks cerrados y revelados', (t) async {
      final ronda = _ronda(
        2,
        cierre: DateTime.now().subtract(const Duration(hours: 1)),
        s: EstadoRonda.cerrada,
      );
      await _montar(
        t,
        miembros: miembros,
        ronda: ronda,
        partidos: [
          _partido('m1', 'ARS', 'CHE', r: Resultado.visitante),
          _partido('m2', 'LIV', 'MCI', r: Resultado.empate),
        ],
        preparar: (j) => j
          ..sembrarPick(
            'L1',
            2,
            const Pick(uid: 'u1', equipo: 'CHE', matchId: 'm1'),
          )
          ..sembrarPick(
            'L1',
            2,
            const Pick(uid: 'u2', equipo: 'LIV', matchId: 'm2'),
          ),
      );
      expect(find.text('Picks cerrados'), findsOneWidget);
      expect(find.textContaining('capturando los resultados'), findsOneWidget);
      await t.tap(find.text('Ver picks revelados'));
      await _asentar(t);
      expect(find.byType(PicksReveladosScreen), findsOneWidget);
      expect(find.text('1 sobreviven · 2 pierden vida'), findsOneWidget);
      expect(find.text('Ana (tú)'), findsOneWidget);
      expect(find.text('Sobrevive'), findsOneWidget);
      expect(find.text('Pierde una vida'), findsOneWidget);
      expect(find.text('No eligió: pierde una vida'), findsOneWidget);
    });
  });

  group('Tabla', () {
    testWidgets('vivos por vidas y eliminados con su equipo', (t) async {
      await _montar(
        t,
        miembros: [
          ...miembros,
          _m('u4', 'Dani', vivo: false, vidas: 2, eliminadoEn: 1),
        ],
        preparar: (j) => j
          ..sembrarRonda(
            'L1',
            _ronda(
              1,
              cierre: DateTime.now().subtract(const Duration(days: 7)),
              s: EstadoRonda.resuelta,
            ),
            [_partido('x', 'TOT', 'NEW', r: Resultado.local)],
          )
          ..sembrarPick(
            'L1',
            1,
            const Pick(uid: 'u3', equipo: 'NEW', matchId: 'x'),
          ),
      );
      await t.tap(find.text('Tabla'));
      await _asentar(t);
      expect(find.text('Fase normal'), findsOneWidget);
      expect(find.text('2 de 4 siguen vivos'), findsOneWidget);
      expect(find.text('Ana (tú)'), findsOneWidget);
      expect(
        find.text('Eliminado en la jornada 1 con Newcastle United'),
        findsOneWidget,
      );
      expect(find.text('Abandonó en la jornada 1'), findsOneWidget);
    });
  });

  group('Historial', () {
    testWidgets('sin jornadas cerradas muestra el estado vacío', (t) async {
      await _montar(t, miembros: miembros);
      await t.tap(find.text('Historial'));
      await _asentar(t);
      expect(find.text('Todavía no termina ninguna jornada'), findsOneWidget);
    });

    testWidgets('muestra mi pick y su resultado', (t) async {
      await _montar(
        t,
        miembros: miembros,
        preparar: (j) => j
          ..sembrarRonda(
            'L1',
            _ronda(
              1,
              cierre: DateTime.now().subtract(const Duration(days: 7)),
              s: EstadoRonda.resuelta,
            ),
            [_partido('x', 'TOT', 'NEW', r: Resultado.local)],
          )
          ..sembrarPick(
            'L1',
            1,
            const Pick(uid: 'u1', equipo: 'TOT', matchId: 'x'),
          ),
      );
      await t.tap(find.text('Historial'));
      await _asentar(t);
      expect(find.text('Jornada 1 · J11 de la Premier'), findsOneWidget);
      expect(find.text('Ganó · sobreviviste'), findsOneWidget);
    });
  });
}
