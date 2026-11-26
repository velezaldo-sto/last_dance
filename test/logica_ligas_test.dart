import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/core/validadores.dart';
import 'package:last_dance/logic/codigo_invitacion.dart';
import 'package:last_dance/logic/partidos.dart';

void main() {
  group('Código de invitación', () {
    test('siempre tiene 6 caracteres A-Z0-9', () {
      for (var i = 0; i < 500; i++) {
        expect(CodigoInvitacion.esValido(CodigoInvitacion.generar()), isTrue);
      }
    });

    test('usa todo el alfabeto (no está sesgado a letras o números)', () {
      final vistos = <String>{};
      final r = Random(7);
      for (var i = 0; i < 2000; i++) {
        vistos.addAll(CodigoInvitacion.generar(r).split(''));
      }
      expect(vistos.length, 36);
    });

    test('normaliza lo que escribe el usuario', () {
      expect(CodigoInvitacion.normalizar(' ab c12 3 '), 'ABC123');
      expect(CodigoInvitacion.esValido('ABC12'), isFalse);
      expect(CodigoInvitacion.esValido('ABC12-'), isFalse);
      expect(CodigoInvitacion.esValido('abc123'), isFalse);
    });
  });

  group('Validación de partidos', () {
    final ahora = DateTime(2026, 9, 1, 12);
    final despues = DateTime(2026, 9, 5, 9);

    PartidoBorrador p(String? l, String? v, [DateTime? k]) =>
        PartidoBorrador(local: l, visitante: v, kickoff: k ?? despues);

    test('un partido completo y futuro es válido', () {
      expect(ValidacionPartidos.errores([p('ARS', 'CHE')], ahora: ahora),
          isEmpty);
      expect(ValidacionPartidos.errorGeneral([p('ARS', 'CHE')]), isNull);
    });

    test('local y visitante deben ser distintos', () {
      expect(ValidacionPartidos.errores([p('ARS', 'ARS')], ahora: ahora)[0],
          contains('distintos'));
    });

    test('un equipo no se repite en la jornada', () {
      final e = ValidacionPartidos.errores(
          [p('ARS', 'CHE'), p('LIV', 'ARS')],
          ahora: ahora);
      expect(e.keys, [1]);
      expect(e[1], contains('dos veces'));
    });

    test('ningún kickoff en el pasado', () {
      final e = ValidacionPartidos.errores(
          [p('ARS', 'CHE', DateTime(2026, 8, 30))],
          ahora: ahora);
      expect(e[0], contains('ya pasó'));
    });

    test('partido incompleto y equipo fuera del catálogo', () {
      final e = ValidacionPartidos.errores(
          [p('ARS', null), p('WOL', 'LIV')],
          ahora: ahora);
      expect(e[0], contains('Elige'));
      expect(e[1], contains('catálogo'));
    });

    test('mínimo 1 y máximo 10 partidos', () {
      expect(ValidacionPartidos.errorGeneral([]), isNotNull);
      final once = List.generate(11, (_) => p('ARS', 'CHE'));
      expect(ValidacionPartidos.errorGeneral(once), contains('10'));
    });

    test('el cierre es el kickoff más temprano', () {
      final temprano = DateTime(2026, 9, 5, 6, 30);
      expect(
        ValidacionPartidos.cierre([
          p('ARS', 'CHE', DateTime(2026, 9, 6, 8)),
          p('LIV', 'MCI', temprano),
          p('TOT', 'NEW', DateTime(2026, 9, 5, 11)),
        ]),
        temprano,
      );
      expect(ValidacionPartidos.cierre([const PartidoBorrador()]), isNull);
    });

    test('equipos ocupados excluye el partido que se edita', () {
      final ps = [p('ARS', 'CHE'), p('LIV', null)];
      expect(ValidacionPartidos.equiposOcupados(ps, excepto: 1),
          {'ARS', 'CHE'});
      expect(ValidacionPartidos.equiposOcupados(ps), {'ARS', 'CHE', 'LIV'});
    });
  });

  group('Liga: nombre y premio', () {
    test('nombre de la liga 1–30', () {
      expect(Validadores.nombreLiga('Los compas'), isNull);
      expect(Validadores.nombreLiga('  '), isNotNull);
      expect(Validadores.nombreLiga('x' * 31), isNotNull);
    });

    test('premio obligatorio, máximo 120', () {
      expect(Validadores.premio('Una cena'), isNull);
      expect(Validadores.premio(''), isNotNull);
      expect(Validadores.premio('x' * 121), isNotNull);
      expect(Validadores.premio('x' * 120), isNull);
    });
  });
}
