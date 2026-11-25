import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/core/contraste.dart';
import 'package:last_dance/core/theme/colores.dart';
import 'package:last_dance/data/equipos.dart';

/// Lee los códigos de `equiposPL()` directamente de las reglas de Firestore.
List<String> codigosDeLasReglas() {
  final reglas = File('docs/firestore.rules').readAsStringSync();
  final funcion =
      RegExp(r'function equiposPL\(\)\s*\{\s*return\s*\[([^\]]*)\]')
          .firstMatch(reglas);
  expect(funcion, isNotNull, reason: 'No se encontró equiposPL() en las reglas');
  return RegExp(r"'([A-Z]{3})'")
      .allMatches(funcion!.group(1)!)
      .map((m) => m.group(1)!)
      .toList();
}

void main() {
  group('Catálogo de equipos', () {
    test('es idéntico a equiposPL() de firestore.rules', () {
      expect(Equipos.codigos, codigosDeLasReglas());
    });

    test('tiene 20 equipos con códigos y nombres únicos', () {
      expect(Equipos.todos, hasLength(Equipos.total));
      expect(Equipos.codigos.toSet(), hasLength(20));
      expect(Equipos.todos.map((e) => e.nombre).toSet(), hasLength(20));
    });

    test('porCodigo rechaza códigos fuera del catálogo', () {
      expect(Equipos.porCodigo('LIV')?.nombre, 'Liverpool');
      expect(Equipos.porCodigo('WOL'), isNull);
      expect(Equipos.porCodigo('liv'), isNull);
      expect(Equipos.porCodigo(null), isNull);
      expect(Equipos.esValido('TOT'), isTrue);
      expect(Equipos.esValido(''), isFalse);
    });

    test('el texto de cada chip cumple 4.5:1 sobre su fondo', () {
      for (final e in Equipos.todos) {
        expect(
          Contraste.relacion(e.textoSobrePrimario, e.fondoChip),
          greaterThanOrEqualTo(Contraste.minimoAA),
          reason: e.codigo,
        );
      }
    });

    test('solo ARS y SUN necesitan ajustar el fondo del chip', () {
      final ajustados = Equipos.todos
          .where((e) => e.fondoChip != e.primario)
          .map((e) => e.codigo)
          .toList();
      expect(ajustados, ['ARS', 'SUN']);
    });

    test('el nombre como texto suelto cumple 4.5:1 sobre el fondo', () {
      for (final e in Equipos.todos) {
        expect(
          Contraste.relacion(e.colorTextoSobreFondo, AppColores.fondo),
          greaterThanOrEqualTo(Contraste.minimoAA),
          reason: e.codigo,
        );
      }
    });

    test('los primarios que ya cumplen no se modifican', () {
      for (final codigo in ['COV', 'FUL', 'HUL', 'LEE', 'MCI']) {
        final e = Equipos.porCodigo(codigo)!;
        expect(e.colorTextoSobreFondo, e.primario, reason: codigo);
      }
    });
  });
}
