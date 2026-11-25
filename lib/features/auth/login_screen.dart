import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../core/validadores.dart';
import '../../widgets/formulario.dart';
import 'recuperar_contrasena_sheet.dart';
import 'registro_screen.dart';

/// Login con correo y contraseña. Al entrar, [RaizSesion] cambia de pantalla
/// sola (a "Verifica tu correo" o a la app).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();
  bool _cargando = false;
  String? _error;

  @override
  void dispose() {
    _correo.dispose();
    _contrasena.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _cargando = true);
    try {
      await Dependencias.of(context).auth.iniciarSesion(
            Validadores.limpiarCorreo(_correo.text),
            _contrasena.text,
          );
      // Éxito: RaizSesion reemplaza esta pantalla.
    } on ErrorApp catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted) setState(() => _error = MensajesError.generico);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  void _irARegistro() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const RegistroScreen()),
    );
  }

  void _recuperar() {
    mostrarRecuperarContrasena(
      context,
      correoInicial: Validadores.limpiarCorreo(_correo.text),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return PantallaAuth(
      children: [
        Text(
          'Inicia sesión',
          textAlign: TextAlign.center,
          style: tema.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 24),
        AutofillGroup(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _correo,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.email],
                  autovalidateMode: AutovalidateMode.onUnfocus,
                  validator: Validadores.correo,
                  decoration: const InputDecoration(
                    labelText: 'Correo',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                ),
                const SizedBox(height: 16),
                CampoContrasena(
                  controller: _contrasena,
                  etiqueta: 'Contraseña',
                  validator: Validadores.contrasenaLogin,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _entrar(),
                ),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: _cargando ? null : _recuperar,
            child: const Text('¿Olvidaste tu contraseña?'),
          ),
        ),
        if (_error != null) ...[
          MensajeError(_error!),
          const SizedBox(height: 16),
        ],
        BotonConCarga(
          texto: 'Entrar',
          cargando: _cargando,
          onPressed: _entrar,
        ),
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '¿No tienes cuenta?',
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            TextButton(
              onPressed: _cargando ? null : _irARegistro,
              child: const Text('Regístrate'),
            ),
          ],
        ),
      ],
    );
  }
}
