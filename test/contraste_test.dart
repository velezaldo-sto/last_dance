import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/core/contraste.dart';
import 'package:last_dance/core/theme/colores.dart';

void main() {
  const blanco = Color(0xFFFFFFFF);
  const negro = Color(0xFF000000);

  group('Contraste WCAG', () {
    test('valores de referencia', () {
      expect(Contraste.relacion(blanco, negro), closeTo(21, 0.01));
      expect(Contraste.relacion(blanco, blanco), closeTo(1, 0.001));
      expect(
        Contraste.relacion(AppColores.primario, AppColores.fondo),
        Contraste.relacion(AppColores.fondo, AppColores.primario),
      );
    });

    test('coincide con los valores calculados de marca y equipos', () {
      expect(Contraste.relacion(AppColores.primario, AppColores.fondo),
          closeTo(13.99, 0.01));
      expect(Contraste.relacion(AppColores.dorado, AppColores.fondo),
          closeTo(13.50, 0.01));
      expect(Contraste.relacion(blanco, const Color(0xFFEF0107)),
          closeTo(4.49, 0.01));
      expect(Contraste.relacion(const Color(0xFF132257), AppColores.fondo),
          closeTo(1.31, 0.01));
    });

    test('ajustar no cambia un color que ya cumple', () {
      expect(Contraste.ajustar(AppColores.primario, AppColores.fondo),
          AppColores.primario);
    });

    test('ajustar aclara lo mínimo para llegar a 4.5:1', () {
      const tot = Color(0xFF132257);
      final r = Contraste.relacion(
          Contraste.ajustar(tot, AppColores.fondo), AppColores.fondo);
      expect(r, greaterThanOrEqualTo(4.5));
      expect(r, lessThan(4.6));
    });

    test('ajustarFondo oscurece lo mínimo bajo texto blanco', () {
      const ars = Color(0xFFEF0107);
      final r = Contraste.relacion(blanco, Contraste.ajustarFondo(ars, blanco));
      expect(r, greaterThanOrEqualTo(4.5));
      expect(r, lessThan(4.6));
    });
  });

  group('Tokens del tema', () {
    test('los textos cumplen 4.5:1 sobre fondo y superficies', () {
      const fondos = [
        AppColores.fondo,
        AppColores.superficie,
        AppColores.superficieAlta,
      ];
      const textos = [
        AppColores.texto,
        AppColores.textoSecundario,
        AppColores.error,
        AppColores.primario,
        AppColores.dorado,
      ];
      for (final f in fondos) {
        for (final t in textos) {
          expect(Contraste.relacion(t, f), greaterThanOrEqualTo(4.5),
              reason: '$t sobre $f');
        }
      }
    });

    test('el texto sobre botones verde y dorado cumple 4.5:1', () {
      expect(
          Contraste.relacion(AppColores.textoSobrePrimario, AppColores.primario),
          greaterThanOrEqualTo(4.5));
      expect(Contraste.relacion(AppColores.textoSobrePrimario, AppColores.dorado),
          greaterThanOrEqualTo(4.5));
    });

    test('el gris de vida perdida cumple 3:1 (elemento no textual)', () {
      expect(Contraste.relacion(AppColores.gris, AppColores.fondo),
          greaterThanOrEqualTo(3));
    });
  });
}
