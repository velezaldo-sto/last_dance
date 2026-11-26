import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/core/errores.dart';
import 'package:last_dance/data/auth_repository.dart';
import 'package:last_dance/data/modelos.dart';
import 'package:last_dance/features/jornada/liga_en_curso_screen.dart';
import 'package:last_dance/features/ligas/iniciar_liga_screen.dart';
import 'package:last_dance/features/ligas/mis_ligas_screen.dart';
import 'package:last_dance/features/ligas/sala_liga_screen.dart';

import '../fakes.dart';

const _yo = UsuarioSesion(
    uid: 'u1', correo: 'ana@mail.com', verificado: true, nombre: 'Ana');

({FakeAuth auth, FakeUsuarios usuarios, FakeLigas ligas}) _repos() => (
      auth: FakeAuth(inicial: _yo),
      usuarios: FakeUsuarios()..sembrar('u1', 'Ana'),
      ligas: FakeLigas(),
    );

Future<void> _montar(WidgetTester t, Widget w,
    ({FakeAuth auth, FakeUsuarios usuarios, FakeLigas ligas}) r) async {
  await t.pumpWidget(
      envolver(w, auth: r.auth, usuarios: r.usuarios, ligas: r.ligas));
  // Los streams en memoria emiten de forma asíncrona.
  await t.pumpAndSettle();
}

void main() {
  group('Mis ligas', () {
    testWidgets('sin ligas muestra el estado vacío y las dos acciones',
        (t) async {
      final r = _repos();
      await _montar(t, const MisLigasScreen(usuario: _yo), r);
      expect(find.text('Todavía no estás en ninguna liga'), findsOneWidget);
      expect(find.text('Crear liga'), findsOneWidget);
      expect(find.text('Unirme con código'), findsOneWidget);
    });

    testWidgets('muestra estado de la liga, mis vidas y "Eliminado"',
        (t) async {
      final semantica = t.ensureSemantics();
      final r = _repos();
      r.ligas
        ..sembrarLiga(id: 'A', nombre: 'Liga A', status: EstadoLiga.enCurso,
            jornadaActual: 3, ownerId: 'otro', codigo: 'AAAAAA')
        ..sembrarMiembro('A', 'u1', 'Ana', vidas: 1)
        ..sembrarLiga(id: 'B', nombre: 'Liga B', status: EstadoLiga.enCurso,
            jornadaActual: 2, ownerId: 'otro', codigo: 'BBBBBB')
        ..sembrarMiembro('B', 'u1', 'Ana', vivo: false, vidas: 0,
            eliminadoEn: 2);
      await _montar(t, const MisLigasScreen(usuario: _yo), r);
      expect(find.text('Liga A'), findsOneWidget);
      expect(find.text('En curso · Jornada 3'), findsOneWidget);
      // La tarjeta es un solo botón: el lector lee todo junto, vidas incluidas.
      expect(find.bySemanticsLabel(RegExp('1 vida')), findsOneWidget);
      expect(find.text('Eliminado'), findsOneWidget);
      semantica.dispose();
    });

    testWidgets('liga propia sin inscribirme ofrece "Unirme a mi liga"',
        (t) async {
      final r = _repos();
      r.ligas.sembrarLiga(id: 'P', nombre: 'Mi liga', ownerId: 'u1');
      await _montar(t, const MisLigasScreen(usuario: _yo), r);
      expect(find.textContaining('no quedaste inscrito'), findsOneWidget);
      await t.tap(find.text('Unirme a mi liga'));
      await t.pumpAndSettle();
      expect(r.ligas.llamadas, ['unirse:P:Ana']);
      expect(find.byType(SalaLigaScreen), findsOneWidget);
    });
  });

  group('Crear liga', () {
    testWidgets('valida nombre y premio obligatorios', (t) async {
      final r = _repos();
      await _montar(t, const MisLigasScreen(usuario: _yo), r);
      await t.tap(find.text('Crear liga'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Crear liga'));
      await t.pump();
      expect(find.text('Escribe el nombre de la liga.'), findsOneWidget);
      expect(find.textContaining('Escribe el premio'), findsOneWidget);
      expect(r.ligas.llamadas, isEmpty);
    });

    testWidgets('crea la liga, inscribe al admin y abre la sala', (t) async {
      final r = _repos();
      await _montar(t, const MisLigasScreen(usuario: _yo), r);
      await t.tap(find.text('Crear liga'));
      await t.pumpAndSettle();
      await t.enterText(
          find.widgetWithText(TextFormField, 'Nombre de la liga'), ' Compas ');
      await t.enterText(
          find.widgetWithText(TextFormField, 'Premio'), 'Una cena');
      await t.tap(find.widgetWithText(FilledButton, 'Crear liga'));
      await t.pumpAndSettle();
      expect(r.ligas.llamadas, ['crearLiga:Compas:Una cena', 'unirse:N1:Ana']);
      expect(find.byType(SalaLigaScreen), findsOneWidget);
      expect(find.text('Faltan 5 jugadores para poder iniciar.'),
          findsOneWidget);
    });
  });

  group('Unirme con código', () {
    Future<void> abrir(WidgetTester t, FakeLigas ligas, FakeUsuarios u) async {
      await t.pumpWidget(envolver(const MisLigasScreen(usuario: _yo),
          auth: FakeAuth(inicial: _yo), usuarios: u, ligas: ligas));
      await t.pump();
      await t.tap(find.text('Unirme con código'));
      await t.pumpAndSettle();
    }

    testWidgets('código inexistente', (t) async {
      final r = _repos();
      await abrir(t, r.ligas, r.usuarios);
      await t.enterText(find.byType(TextFormField), 'zzz999');
      await t.tap(find.text('Buscar liga'));
      await t.pumpAndSettle();
      expect(r.ligas.llamadas, ['buscarInvitacion:ZZZ999']);
      expect(find.text('No encontramos una liga con ese código.'),
          findsOneWidget);
    });

    testWidgets('confirma con el nombre de la liga y se une', (t) async {
      final r = _repos();
      r.ligas.sembrarLiga(id: 'X', nombre: 'Liga X', ownerId: 'otro',
          codigo: 'XYZ123');
      await abrir(t, r.ligas, r.usuarios);
      await t.enterText(find.byType(TextFormField), 'xyz123');
      await t.tap(find.text('Buscar liga'));
      await t.pumpAndSettle();
      expect(find.textContaining('Liga X', findRichText: true),
          findsOneWidget);
      await t.tap(find.text('Unirme'));
      await t.pumpAndSettle();
      expect(r.ligas.llamadas.last, 'unirse:X:Ana');
      expect(find.byType(SalaLigaScreen), findsOneWidget);
      expect(find.text('Esperando a que el admin inicie la liga.'),
          findsOneWidget);
    });

    testWidgets('avisa si ya estoy o si abandoné', (t) async {
      final r = _repos();
      r.ligas
        ..sembrarLiga(id: 'Y', nombre: 'Y', ownerId: 'otro', codigo: 'YYY111')
        ..sembrarMiembro('Y', 'u1', 'Ana', vivo: false, vidas: 2);
      await abrir(t, r.ligas, r.usuarios);
      await t.enterText(find.byType(TextFormField), 'YYY111');
      await t.tap(find.text('Buscar liga'));
      await t.pumpAndSettle();
      expect(find.text('Abandonaste esta liga y ya no puedes volver.'),
          findsOneWidget);
    });

    testWidgets('liga ya iniciada muestra el motivo', (t) async {
      final r = _repos();
      r.ligas.sembrarLiga(id: 'Z', nombre: 'Z', ownerId: 'otro',
          codigo: 'ZZZ111');
      await abrir(t, r.ligas, r.usuarios);
      await t.enterText(find.byType(TextFormField), 'ZZZ111');
      await t.tap(find.text('Buscar liga'));
      await t.pumpAndSettle();
      r.ligas.siguienteError = const ErrorApp(
          'Esta liga ya empezó y no acepta jugadores nuevos.');
      await t.tap(find.text('Unirme'));
      await t.pumpAndSettle();
      expect(find.text('Esta liga ya empezó y no acepta jugadores nuevos.'),
          findsOneWidget);
    });
  });

  group('Sala e iniciar liga', () {
    FakeLigas conJugadores(int n) {
      final l = FakeLigas()..sembrarLiga(id: 'L1', ownerId: 'u1');
      l.sembrarMiembro('L1', 'u1', 'Ana');
      for (var i = 2; i <= n; i++) {
        l.sembrarMiembro('L1', 'u$i', 'Jugador $i');
      }
      return l;
    }

    testWidgets('con menos de 6, "Iniciar liga" está deshabilitado y explica',
        (t) async {
      final r = _repos();
      final ligas = conJugadores(5);
      await t.pumpWidget(envolver(
          const SalaLigaScreen(leagueId: 'L1', uid: 'u1'),
          auth: r.auth, usuarios: r.usuarios, ligas: ligas));
      await t.pump();
      expect(find.text('ABC123'), findsOneWidget);
      expect(find.text('Falta 1 jugador para poder iniciar.'), findsOneWidget);
      final boton = t.widget<ButtonStyleButton>(
          find.ancestor(of: find.text('Iniciar liga'),
              matching: find.bySubtype<ButtonStyleButton>()));
      expect(boton.onPressed, isNull);
      expect(find.text('Admin'), findsOneWidget);
      expect(find.text('Tú'), findsOneWidget);
    });

    testWidgets('el admin captura partidos y la liga inicia', (t) async {
      final r = _repos();
      final ligas = conJugadores(6);
      await t.pumpWidget(envolver(
          const SalaLigaScreen(leagueId: 'L1', uid: 'u1'),
          auth: r.auth, usuarios: r.usuarios, ligas: ligas));
      await t.pump();
      await t.tap(find.text('Iniciar liga'));
      await t.pumpAndSettle();
      expect(find.byType(IniciarLigaScreen), findsOneWidget);

      // Sin datos: muestra errores y no llama al repositorio.
      await t.tap(find.widgetWithText(FilledButton, 'Iniciar liga'));
      await t.pumpAndSettle();
      expect(find.text('Elige la jornada de la Premier.'), findsOneWidget);
      expect(find.text('Elige local, visitante, fecha y hora.'),
          findsOneWidget);

      // Jornada.
      await t.tap(find.byType(DropdownButtonFormField<int>));
      await t.pumpAndSettle();
      await t.tap(find.text('Jornada 5').last);
      await t.pumpAndSettle();

      // Local: Arsenal. En el visitante, Arsenal aparece deshabilitado.
      await t.tap(find.text('Elegir local'));
      await t.pumpAndSettle();
      await t.tap(find.text('Arsenal'));
      await t.pumpAndSettle();
      await t.tap(find.text('Elegir visitante'));
      await t.pumpAndSettle();
      expect(find.text('Es el otro equipo de este partido'), findsOneWidget);
      await t.tap(find.text('Chelsea'));
      await t.pumpAndSettle();

      // Fecha y hora: valores sugeridos (mañana 9:00).
      await t.ensureVisible(find.text('Elegir fecha y hora'));
      await t.tap(find.text('Elegir fecha y hora'));
      await t.pumpAndSettle();
      await t.tap(find.text('ACEPTAR'));
      await t.pumpAndSettle();
      await t.tap(find.text('ACEPTAR'));
      await t.pumpAndSettle();
      expect(find.textContaining('Cierre de picks:'), findsOneWidget);

      await t.tap(find.widgetWithText(FilledButton, 'Iniciar liga'));
      await t.pumpAndSettle();
      expect(find.textContaining('Se inicia con 6 jugadores'), findsOneWidget);
      await t.tap(find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(FilledButton, 'Iniciar liga')));
      await t.pumpAndSettle();

      expect(ligas.llamadas.last, 'iniciarLiga:L1:5:1:6');
      final p = ligas.ultimoInicio!.partidos.single;
      expect((p.local, p.visitante), ('ARS', 'CHE'));
      expect(p.kickoff!.isAfter(DateTime.now()), isTrue);
      // La sala cambia sola a la liga en curso (Jornada, Tabla, Historial).
      expect(find.byType(LigaEnCursoScreen), findsOneWidget);
    });
  });
}
