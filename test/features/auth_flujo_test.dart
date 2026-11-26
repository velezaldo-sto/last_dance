import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/app/raiz_sesion.dart';
import 'package:last_dance/core/errores.dart';
import 'package:last_dance/data/auth_repository.dart';
import 'package:last_dance/features/auth/login_screen.dart';
import 'package:last_dance/features/auth/registro_screen.dart';
import 'package:last_dance/features/auth/verificar_correo_screen.dart';
import 'package:last_dance/features/ligas/mis_ligas_screen.dart';

import '../fakes.dart';

const _sinVerificar =
    UsuarioSesion(uid: 'u1', correo: 'ana@mail.com', verificado: false);
const _verificado = UsuarioSesion(
    uid: 'u1', correo: 'ana@mail.com', verificado: true, nombre: 'Ana');

Future<void> _escribir(WidgetTester t, String etiqueta, String texto) =>
    t.enterText(find.widgetWithText(TextFormField, etiqueta), texto);

void main() {
  group('Raíz de sesión', () {
    testWidgets('sin sesión muestra Login', (t) async {
      await t.pumpWidget(envolver(const RaizSesion(), auth: FakeAuth()));
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('sin verificar muestra Verifica tu correo', (t) async {
      await t.pumpWidget(envolver(const RaizSesion(),
          auth: FakeAuth(inicial: _sinVerificar)));
      expect(find.byType(VerificarCorreoScreen), findsOneWidget);
      expect(find.text('ana@mail.com', findRichText: true), findsNothing);
      expect(find.textContaining('ana@mail.com', findRichText: true),
          findsOneWidget);
    });

    testWidgets('verificado entra a la app', (t) async {
      final usuarios = FakeUsuarios()..sembrar('u1', 'Ana');
      await t.pumpWidget(envolver(const RaizSesion(),
          auth: FakeAuth(inicial: _verificado), usuarios: usuarios));
      await t.pump();
      expect(find.byType(MisLigasScreen), findsOneWidget);
    });
  });

  group('Login', () {
    testWidgets('valida campos vacíos sin llamar a Auth', (t) async {
      final auth = FakeAuth();
      await t.pumpWidget(envolver(const LoginScreen(), auth: auth));
      await t.tap(find.text('Entrar'));
      await t.pump();
      expect(find.text('Escribe tu correo.'), findsOneWidget);
      expect(find.text('Escribe tu contraseña.'), findsOneWidget);
      expect(auth.llamadas, isEmpty);
    });

    testWidgets('muestra mensaje genérico si las credenciales fallan',
        (t) async {
      final auth = FakeAuth()
        ..siguienteError = ErrorApp(MensajesError.deAuth('invalid-credential'));
      await t.pumpWidget(envolver(const LoginScreen(), auth: auth));
      await _escribir(t, 'Correo', ' ana@mail.com ');
      await _escribir(t, 'Contraseña', 'secreta123');
      await t.tap(find.text('Entrar'));
      await t.pump();
      expect(auth.llamadas, ['iniciarSesion:ana@mail.com']);
      expect(find.text(MensajesError.credenciales), findsOneWidget);
    });

    testWidgets('login correcto lleva a la app', (t) async {
      final auth = FakeAuth();
      final usuarios = FakeUsuarios()..sembrar('u1', 'Ana');
      await t.pumpWidget(
          envolver(const RaizSesion(), auth: auth, usuarios: usuarios));
      await _escribir(t, 'Correo', 'ana@mail.com');
      await _escribir(t, 'Contraseña', 'secreta123');
      await t.tap(find.text('Entrar'));
      await t.pumpAndSettle();
      expect(find.byType(MisLigasScreen), findsOneWidget);
    });

    testWidgets('recuperar contraseña responde igual exista o no la cuenta',
        (t) async {
      final auth = FakeAuth();
      await t.pumpWidget(envolver(const LoginScreen(), auth: auth));
      await _escribir(t, 'Correo', 'nadie@mail.com');
      await t.tap(find.text('¿Olvidaste tu contraseña?'));
      await t.pumpAndSettle();
      await t.tap(find.text('Enviar enlace'));
      await t.pumpAndSettle();
      expect(auth.llamadas, ['enviarRecuperacion:nadie@mail.com']);
      expect(find.textContaining('Si hay una cuenta con ese correo'),
          findsOneWidget);
    });
  });

  group('Registro', () {
    Future<void> abrirRegistro(WidgetTester t, FakeAuth auth,
        FakeUsuarios usuarios) async {
      await t.pumpWidget(
          envolver(const RaizSesion(), auth: auth, usuarios: usuarios));
      await t.tap(find.text('Regístrate'));
      await t.pumpAndSettle();
      expect(find.byType(RegistroScreen), findsOneWidget);
    }

    testWidgets('valida contraseña corta y confirmación distinta', (t) async {
      final auth = FakeAuth();
      await abrirRegistro(t, auth, FakeUsuarios());
      await _escribir(t, 'Nombre', 'Ana');
      await _escribir(t, 'Correo', 'ana@mail.com');
      await _escribir(t, 'Contraseña', '1234567');
      await _escribir(t, 'Confirmar contraseña', '7654321');
      await t.ensureVisible(find.text('Crear cuenta'));
      await t.tap(find.text('Crear cuenta'));
      await t.pump();
      expect(find.text('Debe tener al menos 8 caracteres.'), findsOneWidget);
      expect(find.text('Las contraseñas no coinciden.'), findsOneWidget);
      expect(auth.llamadas, isEmpty);
    });

    testWidgets(
        'crea cuenta, perfil y envía verificación; luego pide verificar',
        (t) async {
      final auth = FakeAuth();
      final usuarios = FakeUsuarios();
      await abrirRegistro(t, auth, usuarios);
      await _escribir(t, 'Nombre', '  Ana  ');
      await _escribir(t, 'Correo', 'ana@mail.com');
      await _escribir(t, 'Contraseña', 'secreta123');
      await _escribir(t, 'Confirmar contraseña', 'secreta123');
      await t.ensureVisible(find.text('Crear cuenta'));
      await t.tap(find.text('Crear cuenta'));
      await t.pumpAndSettle();
      expect(auth.llamadas,
          ['registrar:Ana:ana@mail.com', 'enviarVerificacion']);
      expect(usuarios.llamadas, ['asegurarPerfil:nuevo:Ana']);
      expect(find.byType(RegistroScreen), findsNothing);
      expect(find.byType(VerificarCorreoScreen), findsOneWidget);
      // Recién enviado: "Reenviar" está en espera.
      expect(find.textContaining('Reenviar en'), findsOneWidget);
    });

    testWidgets('correo ya usado muestra el mensaje acordado', (t) async {
      final auth = FakeAuth()
        ..siguienteError =
            ErrorApp(MensajesError.deAuth('email-already-in-use'));
      await abrirRegistro(t, auth, FakeUsuarios());
      await _escribir(t, 'Nombre', 'Ana');
      await _escribir(t, 'Correo', 'ana@mail.com');
      await _escribir(t, 'Contraseña', 'secreta123');
      await _escribir(t, 'Confirmar contraseña', 'secreta123');
      await t.ensureVisible(find.text('Crear cuenta'));
      await t.tap(find.text('Crear cuenta'));
      await t.pumpAndSettle();
      expect(find.text(MensajesError.correoNoDisponible), findsOneWidget);
      expect(find.byType(RegistroScreen), findsOneWidget);
    });
  });

  group('Verifica tu correo', () {
    testWidgets('si aún no verifica, lo explica y se queda', (t) async {
      final auth = FakeAuth(inicial: _sinVerificar);
      await t.pumpWidget(envolver(const RaizSesion(), auth: auth));
      await t.tap(find.text('Ya verifiqué'));
      await t.pump();
      expect(find.textContaining('Aún no vemos tu correo verificado'),
          findsOneWidget);
      expect(find.byType(VerificarCorreoScreen), findsOneWidget);
    });

    testWidgets('al verificar entra a la app', (t) async {
      final auth = FakeAuth(inicial: _sinVerificar)..verificadoAlRecargar = true;
      final usuarios = FakeUsuarios()..sembrar('u1', 'Ana');
      await t.pumpWidget(
          envolver(const RaizSesion(), auth: auth, usuarios: usuarios));
      await t.tap(find.text('Ya verifiqué'));
      await t.pumpAndSettle();
      expect(find.byType(MisLigasScreen), findsOneWidget);
    });

    testWidgets('reenviar inicia una espera de 60 s', (t) async {
      final auth = FakeAuth(inicial: _sinVerificar);
      await t.pumpWidget(envolver(const RaizSesion(), auth: auth));
      await t.tap(find.text('Reenviar correo'));
      await t.pump();
      expect(auth.llamadas, contains('enviarVerificacion'));
      expect(find.textContaining('Reenviar en 1:00'), findsOneWidget);
      expect(find.text('Te enviamos otro correo de verificación.'),
          findsOneWidget);
    });

    testWidgets('demasiados reenvíos muestra el aviso de Firebase', (t) async {
      final auth = FakeAuth(inicial: _sinVerificar)
        ..siguienteError = ErrorApp(MensajesError.deAuth('too-many-requests'));
      await t.pumpWidget(envolver(const RaizSesion(), auth: auth));
      await t.tap(find.text('Reenviar correo'));
      await t.pump();
      expect(find.text(MensajesError.demasiadosIntentos), findsOneWidget);
    });

    testWidgets('cerrar sesión regresa al Login', (t) async {
      final auth = FakeAuth(inicial: _sinVerificar);
      await t.pumpWidget(envolver(const RaizSesion(), auth: auth));
      await t.tap(find.text('Cerrar sesión'));
      await t.pumpAndSettle();
      expect(auth.llamadas, contains('cerrarSesion'));
      expect(find.byType(LoginScreen), findsOneWidget);
    });
  });
}
