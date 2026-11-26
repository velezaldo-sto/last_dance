import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/data/modelos.dart';
import 'package:last_dance/features/admin/abrir_jornada_screen.dart';
import 'package:last_dance/features/admin/panel_admin_screen.dart';
import 'package:last_dance/features/jornada/liga_en_curso_screen.dart';

import '../fakes.dart';

/// Los streams en memoria y los timers del panel impiden pumpAndSettle.
Future<void> _asentar(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Ronda _ronda(EstadoRonda s, {required DateTime cierre}) => Ronda(
  numero: 2,
  jornadaPL: 12,
  cierre: cierre,
  status: s,
  vivosAlInicio: const ['u1', 'u2', 'u3'],
);

Partido _p(String id, String l, String v, DateTime kickoff, {Resultado? r}) =>
    Partido(id: id, local: l, visitante: v, kickoff: kickoff, resultado: r);

({FakeLigas ligas, FakeJornada jornada, FakeAdmin admin}) _datos(
  EstadoRonda estado, {
  bool cierreFuturo = false,
  Resultado? r1,
  Resultado? r2,
}) {
  final ahora = DateTime.now();
  final cierre = cierreFuturo
      ? ahora.add(const Duration(days: 1))
      : ahora.subtract(const Duration(hours: 3));
  final ligas = FakeLigas()
    ..sembrarLiga(
      id: 'L1',
      ownerId: 'u1',
      status: EstadoLiga.enCurso,
      jornadaActual: 2,
    )
    ..sembrarMiembro('L1', 'u1', 'Ana')
    ..sembrarMiembro('L1', 'u2', 'Beto', vidas: 1)
    ..sembrarMiembro('L1', 'u3', 'Caro');
  final jornada = FakeJornada()
    ..sembrarRonda('L1', _ronda(estado, cierre: cierre), [
      _p('m1', 'ARS', 'CHE', cierre, r: r1),
      _p('m2', 'LIV', 'MCI', cierre.add(const Duration(hours: 1)), r: r2),
    ]);
  return (ligas: ligas, jornada: jornada, admin: FakeAdmin(jornada));
}

Future<void> _montarPanel(
  WidgetTester t,
  ({FakeLigas ligas, FakeJornada jornada, FakeAdmin admin}) d,
) async {
  await t.pumpWidget(
    envolver(
      const PanelAdminScreen(leagueId: 'L1'),
      auth: FakeAuth(),
      ligas: d.ligas,
      jornada: d.jornada,
      admin: d.admin,
    ),
  );
  await _asentar(t);
}

void main() {
  testWidgets('abierta antes del cierre: espera y solo permite suspender', (
    t,
  ) async {
    final d = _datos(EstadoRonda.abierta, cierreFuturo: true);
    await _montarPanel(t, d);
    expect(find.textContaining('Los picks cierran en'), findsOneWidget);
    expect(find.text('Cerrar jornada'), findsNothing);
    expect(find.text('Marcar suspendido'), findsNWidgets(2));
    expect(find.text('Gana Arsenal'), findsNothing);
  });

  testWidgets('suspender pide confirmación y avisa que no se deshace', (
    t,
  ) async {
    final d = _datos(EstadoRonda.abierta, cierreFuturo: true);
    await _montarPanel(t, d);
    await t.tap(find.text('Marcar suspendido').first);
    await _asentar(t);
    expect(find.textContaining('no pierde vida'), findsOneWidget);
    expect(find.textContaining('No se puede regresar'), findsOneWidget);
    await t.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Marcar suspendido'),
      ),
    );
    await _asentar(t);
    expect(d.admin.llamadas, ['resultado:m1:suspendido']);
    expect(find.text('Suspendido'), findsOneWidget);
  });

  testWidgets('abierta después del cierre: cerrar con confirmación', (t) async {
    final d = _datos(EstadoRonda.abierta);
    await _montarPanel(t, d);
    await t.tap(find.text('Cerrar jornada'));
    await _asentar(t);
    expect(find.textContaining('Ya nadie podrá elegir'), findsOneWidget);
    await t.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Cerrar jornada'),
      ),
    );
    await _asentar(t);
    expect(d.admin.llamadas, ['cerrar:2']);
    expect(find.text('Faltan 2 resultados por capturar.'), findsOneWidget);
  });

  testWidgets(
    'cerrada: capturar resultados habilita resolver con vista previa',
    (t) async {
      final d = _datos(EstadoRonda.cerrada);
      d.jornada
        ..sembrarPick(
          'L1',
          2,
          const Pick(uid: 'u1', equipo: 'ARS', matchId: 'm1'),
        )
        ..sembrarPick(
          'L1',
          2,
          const Pick(uid: 'u2', equipo: 'LIV', matchId: 'm2'),
        );
      await _montarPanel(t, d);
      expect(find.text('Faltan 2 resultados por capturar.'), findsOneWidget);
      expect(find.text('2 de 3 jugadores eligieron.'), findsOneWidget);
      final resolver = find.ancestor(
        of: find.text('Resolver jornada'),
        matching: find.bySubtype<ButtonStyleButton>(),
      );
      expect(t.widget<ButtonStyleButton>(resolver).onPressed, isNull);

      await t.tap(find.text('Gana Arsenal'));
      await _asentar(t);
      await t.ensureVisible(find.text('Empate').last);
      await t.pump();
      await t.tap(find.text('Empate').last);
      await _asentar(t);
      expect(d.admin.llamadas, ['resultado:m1:local', 'resultado:m2:empate']);
      expect(
        find.text('Todos los resultados están capturados.'),
        findsOneWidget,
      );

      await t.scrollUntilVisible(
        find.text('Resolver jornada'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await t.tap(find.text('Resolver jornada'));
      await _asentar(t);
      // Beto (1 vida) empató y queda eliminado; Caro no eligió y pierde vida.
      expect(find.textContaining('Beto queda eliminado.'), findsOneWidget);
      expect(find.textContaining('Caro pierde una vida.'), findsOneWidget);
      expect(find.textContaining('no se puede deshacer'), findsOneWidget);
      await t.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Resolver'),
        ),
      );
      await _asentar(t);
      expect(d.admin.llamadas.last, 'resolver:2');
      expect(find.text('Abrir jornada 3'), findsOneWidget);
    },
  );

  testWidgets('resuelta: abrir la siguiente no deja retroceder la jornada PL', (
    t,
  ) async {
    final d = _datos(
      EstadoRonda.resuelta,
      r1: Resultado.local,
      r2: Resultado.empate,
    );
    await _montarPanel(t, d);
    await t.tap(find.text('Abrir jornada 3'));
    await t.pumpAndSettle();
    expect(find.byType(AbrirJornadaScreen), findsOneWidget);
    expect(find.text('Jornada 13'), findsOneWidget); // Sugerida: 12 + 1.
    await t.tap(find.byType(DropdownButtonFormField<int>));
    await t.pumpAndSettle();
    expect(find.text('Jornada 12'), findsNothing);
    expect(find.text('Jornada 14'), findsWidgets);
  });

  testWidgets('el botón Admin solo aparece para el dueño', (t) async {
    final d = _datos(EstadoRonda.abierta, cierreFuturo: true);
    final liga = d.ligas.ligas['L1']!;
    final miembros = d.ligas.miembrosPorLiga['L1']!;
    await t.pumpWidget(
      envolver(
        LigaEnCursoScreen(liga: liga, miembros: miembros, uid: 'u1'),
        auth: FakeAuth(),
        ligas: d.ligas,
        jornada: d.jornada,
        admin: d.admin,
      ),
    );
    await _asentar(t);
    expect(find.text('Admin'), findsOneWidget);

    await t.pumpWidget(
      envolver(
        LigaEnCursoScreen(liga: liga, miembros: miembros, uid: 'u2'),
        auth: FakeAuth(),
        ligas: d.ligas,
        jornada: d.jornada,
        admin: d.admin,
      ),
    );
    await _asentar(t);
    expect(find.text('Admin'), findsNothing);
  });

  testWidgets('el jugador cuyo partido se suspendió ve el aviso', (t) async {
    final d = _datos(
      EstadoRonda.abierta,
      cierreFuturo: true,
      r1: Resultado.suspendido,
    );
    d.jornada.sembrarPick(
      'L1',
      2,
      const Pick(uid: 'u2', equipo: 'CHE', matchId: 'm1'),
    );
    await t.pumpWidget(
      envolver(
        LigaEnCursoScreen(
          liga: d.ligas.ligas['L1']!,
          miembros: d.ligas.miembrosPorLiga['L1']!,
          uid: 'u2',
        ),
        auth: FakeAuth(),
        ligas: d.ligas,
        jornada: d.jornada,
        admin: d.admin,
      ),
    );
    await _asentar(t);
    expect(find.textContaining('Tu partido se suspendió'), findsOneWidget);
    expect(find.textContaining('También puedes cambiarlo'), findsOneWidget);
  });
}
