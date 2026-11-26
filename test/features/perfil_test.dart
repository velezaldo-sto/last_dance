import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/app/raiz_sesion.dart';
import 'package:last_dance/core/errores.dart';
import 'package:last_dance/data/auth_repository.dart';
import 'package:last_dance/features/auth/login_screen.dart';
import 'package:last_dance/features/perfil/perfil_screen.dart';

import '../fakes.dart';

const _usuario = UsuarioSesion(
    uid: 'u1', correo: 'ana@mail.com', verificado: true, nombre: 'Ana');

void main() {
  testWidgets('muestra nombre y correo', (t) async {
    final usuarios = FakeUsuarios()..sembrar('u1', 'Ana');
    await t.pumpWidget(envolver(const PerfilScreen(usuario: _usuario),
        auth: FakeAuth(inicial: _usuario), usuarios: usuarios));
    await t.pump();
    expect(find.text('Ana'), findsWidgets);
    expect(find.text('ana@mail.com'), findsOneWidget);
  });

  testWidgets('si falta users/{uid} lo crea con el nombre de Auth', (t) async {
    final usuarios = FakeUsuarios();
    await t.pumpWidget(envolver(const PerfilScreen(usuario: _usuario),
        auth: FakeAuth(inicial: _usuario), usuarios: usuarios));
    await t.pumpAndSettle();
    expect(usuarios.llamadas, ['asegurarPerfil:u1:Ana']);
    expect(find.text('ana@mail.com'), findsOneWidget);
  });

  testWidgets('sin nombre de respaldo pide elegir uno', (t) async {
    const sinNombre =
        UsuarioSesion(uid: 'u1', correo: 'ana@mail.com', verificado: true);
    final usuarios = FakeUsuarios();
    await t.pumpWidget(envolver(const PerfilScreen(usuario: sinNombre),
        auth: FakeAuth(inicial: sinNombre), usuarios: usuarios));
    await t.pumpAndSettle();
    expect(find.text('Falta tu nombre'), findsOneWidget);
    await t.tap(find.text('Elegir nombre'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField), 'Beto');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(usuarios.llamadas, ['asegurarPerfil:u1:Beto']);
    expect(find.text('Beto'), findsWidgets);
  });

  testWidgets('cambiar nombre valida y guarda en tiempo real', (t) async {
    final auth = FakeAuth(inicial: _usuario);
    final usuarios = FakeUsuarios()..sembrar('u1', 'Ana');
    await t.pumpWidget(envolver(const PerfilScreen(usuario: _usuario),
        auth: auth, usuarios: usuarios));
    await t.pump();
    await t.tap(find.text('Cambiar'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField), '');
    await t.tap(find.text('Guardar'));
    await t.pump();
    expect(find.text('Escribe tu nombre.'), findsOneWidget);
    await t.enterText(find.byType(TextFormField), ' Ana María ');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(usuarios.llamadas, ['cambiarNombre:u1:Ana María']);
    expect(auth.llamadas, contains('actualizarNombre:Ana María'));
    expect(find.text('Ana María'), findsWidgets);
    expect(find.text('Nombre actualizado.'), findsOneWidget);
  });

  testWidgets('sin conexión al cambiar nombre lo dice claramente', (t) async {
    final usuarios = FakeUsuarios()
      ..sembrar('u1', 'Ana')
      ..siguienteError = const ErrorApp(MensajesError.pendienteDeConexion);
    await t.pumpWidget(envolver(const PerfilScreen(usuario: _usuario),
        auth: FakeAuth(inicial: _usuario), usuarios: usuarios));
    await t.pump();
    await t.tap(find.text('Cambiar'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField), 'Beto');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(find.text(MensajesError.pendienteDeConexion), findsOneWidget);
  });

  testWidgets('cerrar sesión regresa al Login', (t) async {
    final auth = FakeAuth(inicial: _usuario);
    final usuarios = FakeUsuarios()..sembrar('u1', 'Ana');
    await t.pumpWidget(
        envolver(const RaizSesion(), auth: auth, usuarios: usuarios));
    await t.pump();
    // Mis ligas es la pantalla principal; el perfil se abre desde arriba.
    await t.tap(find.byTooltip('Mi perfil'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cerrar sesión'));
    await t.pumpAndSettle();
    expect(auth.llamadas, contains('cerrarSesion'));
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
