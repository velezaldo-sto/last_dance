import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/data/auth_repository.dart';
import 'package:last_dance/data/modelos.dart';
import 'package:last_dance/features/jornada/liga_en_curso_screen.dart';
import 'package:last_dance/features/jornada/resultado_tab.dart';
import 'package:last_dance/features/perfil/perfil_screen.dart';

import '../fakes.dart';

const _yo = UsuarioSesion(
  uid: 'u1',
  correo: 'ana@mail.com',
  verificado: true,
  nombre: 'Ana',
);

Future<void> _asentar(WidgetTester t) async {
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
}

Liga _liga({
  EstadoLiga status = EstadoLiga.enCurso,
  String ownerId = 'u2',
  List<String> ganadores = const [],
}) => Liga(
  id: 'L1',
  nombre: 'Los compas',
  ownerId: ownerId,
  premio: 'Una cena',
  status: status,
  fase: FaseLiga.final_,
  jornadaActual: 7,
  inviteCode: 'ABC123',
  ganadores: ganadores,
);

Miembro _m(String uid, String nombre, {bool vivo = true, int vidas = 1}) =>
    Miembro(
      uid: uid,
      leagueId: 'L1',
      nombre: nombre,
      vivo: vivo,
      vidas: vidas,
      equiposUsados: const [],
    );

void main() {
  group('Abandonar', () {
    testWidgets('desde el Perfil, con confirmación, conserva el historial', (
      t,
    ) async {
      final ligas = FakeLigas()
        ..sembrarLiga(
          id: 'L1',
          nombre: 'Los compas',
          ownerId: 'otro',
          status: EstadoLiga.enCurso,
          jornadaActual: 3,
        )
        ..sembrarMiembro('L1', 'u1', 'Ana');
      final usuarios = FakeUsuarios()..sembrar('u1', 'Ana');
      await t.pumpWidget(
        envolver(
          const PerfilScreen(usuario: _yo),
          auth: FakeAuth(inicial: _yo),
          usuarios: usuarios,
          ligas: ligas,
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Mis ligas activas'), findsOneWidget);
      expect(find.text('Los compas'), findsOneWidget);

      await t.tap(find.text('Abandonar'));
      await t.pumpAndSettle();
      expect(find.textContaining('no podrás volver a unirte'), findsOneWidget);
      expect(find.textContaining('historial se conserva'), findsOneWidget);
      // Cancelar no hace nada.
      await t.tap(find.text('Cancelar'));
      await t.pumpAndSettle();
      expect(ligas.llamadas, isEmpty);

      await t.tap(find.text('Abandonar'));
      await t.pumpAndSettle();
      await t.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Abandonar'),
        ),
      );
      await t.pumpAndSettle();
      expect(ligas.llamadas, ['abandonar:L1:3']);
      expect(
        find.text('No estás jugando en ninguna liga ahora.'),
        findsOneWidget,
      );
    });

    testWidgets('desde el menú de la liga; al admin le explica que sigue '
        'administrando', (t) async {
      final ligas = FakeLigas()
        ..sembrarLiga(
          id: 'L1',
          ownerId: 'u1',
          status: EstadoLiga.enCurso,
          jornadaActual: 2,
        )
        ..sembrarMiembro('L1', 'u1', 'Ana');
      await t.pumpWidget(
        envolver(
          LigaEnCursoScreen(
            liga: ligas.ligas['L1']!,
            miembros: ligas.miembrosPorLiga['L1']!,
            uid: 'u1',
          ),
          auth: FakeAuth(inicial: _yo),
          ligas: ligas,
        ),
      );
      await _asentar(t);
      await t.tap(find.byTooltip('Más opciones'));
      await _asentar(t);
      await t.tap(find.text('Abandonar liga'));
      await _asentar(t);
      expect(find.textContaining('seguirás administrando'), findsOneWidget);
      await t.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Abandonar'),
        ),
      );
      await _asentar(t);
      expect(ligas.llamadas, ['abandonar:L1:2']);
    });

    testWidgets('un eliminado no ve la opción de abandonar', (t) async {
      final liga = _liga();
      await t.pumpWidget(
        envolver(
          LigaEnCursoScreen(
            liga: liga,
            miembros: [_m('u1', 'Ana', vivo: false, vidas: 0)],
            uid: 'u1',
          ),
          auth: FakeAuth(inicial: _yo),
        ),
      );
      await _asentar(t);
      expect(find.byTooltip('Más opciones'), findsNothing);
    });
  });

  group('Liga finalizada', () {
    testWidgets('un ganador: en dorado, con premio y vidas', (t) async {
      final liga = _liga(
        status: EstadoLiga.finalizada,
        ganadores: const ['u2'],
      );
      await t.pumpWidget(
        envolver(
          LigaEnCursoScreen(
            liga: liga,
            miembros: [
              _m('u1', 'Ana', vivo: false, vidas: 0),
              _m('u2', 'Beto'),
            ],
            uid: 'u1',
          ),
          auth: FakeAuth(inicial: _yo),
        ),
      );
      await _asentar(t);
      expect(find.byType(ResultadoTab), findsOneWidget);
      expect(find.text('Resultado'), findsOneWidget);
      expect(find.text('¡Ganó Beto!'), findsOneWidget);
      expect(find.text('Una cena'), findsOneWidget);
      expect(find.byTooltip('Más opciones'), findsNothing);
      await t.tap(find.text('Tabla final'));
      await _asentar(t);
      expect(find.text('Fase final'), findsOneWidget);
    });

    testWidgets('varios ganadores comparten el premio', (t) async {
      final liga = _liga(
        status: EstadoLiga.finalizada,
        ganadores: const ['u1', 'u2'],
      );
      await t.pumpWidget(
        envolver(
          LigaEnCursoScreen(
            liga: liga,
            miembros: [_m('u1', 'Ana'), _m('u2', 'Beto')],
            uid: 'u1',
          ),
          auth: FakeAuth(inicial: _yo),
        ),
      );
      await _asentar(t);
      expect(find.text('¡Compartes el premio!'), findsOneWidget);
      expect(find.text('Ana (tú)'), findsOneWidget);
      expect(find.text('Beto'), findsOneWidget);
    });

    testWidgets('sin ganador (todos abandonaron)', (t) async {
      final liga = _liga(status: EstadoLiga.finalizada);
      await t.pumpWidget(
        envolver(
          LigaEnCursoScreen(
            liga: liga,
            miembros: [_m('u1', 'Ana', vivo: false, vidas: 2)],
            uid: 'u1',
          ),
          auth: FakeAuth(inicial: _yo),
        ),
      );
      await _asentar(t);
      expect(find.text('La liga terminó sin ganador'), findsOneWidget);
    });
  });
}
