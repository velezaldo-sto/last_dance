import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/core/errores.dart';
import 'package:last_dance/core/validadores.dart';

void main() {
  group('Nombre (1–30, sin saltos de línea)', () {
    test('acepta nombres válidos y recorta espacios', () {
      expect(Validadores.nombre('Ana'), isNull);
      expect(Validadores.nombre('  José María  '), isNull);
      expect(Validadores.nombre('a' * 30), isNull);
      expect(Validadores.limpiarNombre('  Ana '), 'Ana');
    });

    test('rechaza vacío, solo espacios, más de 30 y saltos de línea', () {
      expect(Validadores.nombre(''), isNotNull);
      expect(Validadores.nombre('   '), isNotNull);
      expect(Validadores.nombre(null), isNotNull);
      expect(Validadores.nombre('a' * 31), isNotNull);
      expect(Validadores.nombre('Ana\nBeto'), isNotNull);
      expect(Validadores.nombre('Ana\tBeto'), isNotNull);
    });
  });

  group('Correo', () {
    test('acepta correos con formato válido', () {
      expect(Validadores.correo('ana@ejemplo.com'), isNull);
      expect(Validadores.correo('  ana.b+liga@mail.com.mx '), isNull);
    });

    test('rechaza formatos inválidos', () {
      for (final c in ['', 'ana', 'ana@', '@ejemplo.com', 'ana@ejemplo',
          'ana @ejemplo.com']) {
        expect(Validadores.correo(c), isNotNull, reason: c);
      }
    });
  });

  group('Contraseña', () {
    test('nueva: mínimo 8 caracteres', () {
      expect(Validadores.contrasenaNueva('1234567'), isNotNull);
      expect(Validadores.contrasenaNueva('12345678'), isNull);
      expect(Validadores.contrasenaNueva(''), isNotNull);
      expect(Validadores.contrasenaNueva('a' * 4097), isNotNull);
    });

    test('login: solo exige que no esté vacía', () {
      expect(Validadores.contrasenaLogin(''), isNotNull);
      expect(Validadores.contrasenaLogin('abc'), isNull);
    });

    test('confirmación debe coincidir', () {
      expect(Validadores.confirmarContrasena('abcdefgh', 'abcdefgh'), isNull);
      expect(Validadores.confirmarContrasena('abcdefgx', 'abcdefgh'), isNotNull);
      expect(Validadores.confirmarContrasena('', 'abcdefgh'), isNotNull);
    });
  });

  group('Mensajes de error genéricos (OWASP M3)', () {
    test('usuario inexistente y contraseña incorrecta dan el mismo mensaje', () {
      expect(MensajesError.deAuth('user-not-found'), MensajesError.credenciales);
      expect(MensajesError.deAuth('wrong-password'), MensajesError.credenciales);
      expect(
          MensajesError.deAuth('invalid-credential'), MensajesError.credenciales);
    });

    test('correo ya registrado no lo confirma directamente', () {
      final m = MensajesError.deAuth('email-already-in-use');
      expect(m, MensajesError.correoNoDisponible);
      expect(m.toLowerCase(), isNot(contains('ya existe')));
    });

    test('códigos desconocidos dan un mensaje genérico', () {
      expect(MensajesError.deAuth('algo-raro'), MensajesError.generico);
      expect(MensajesError.deFirestore('algo-raro'), MensajesError.generico);
      expect(MensajesError.deFirestore('unavailable'), MensajesError.sinConexion);
    });
  });
}
