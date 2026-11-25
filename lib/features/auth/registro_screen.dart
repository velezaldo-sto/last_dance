import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../core/logger.dart';
import '../../core/validadores.dart';
import '../../widgets/formulario.dart';

/// Registro: nombre, correo, contraseña y confirmación.
///
/// Crea la cuenta, guarda el nombre (en Auth y en `users/{uid}`) y envía el
/// correo de verificación. Después [RaizSesion] muestra "Verifica tu correo".
class RegistroScreen extends StatefulWidget {
  const RegistroScreen({super.key});

  @override
  State<RegistroScreen> createState() => _RegistroScreenState();
}

class _RegistroScreenState extends State<RegistroScreen> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();
  final _confirmacion = TextEditingController();
  bool _cargando = false;
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    _correo.dispose();
    _contrasena.dispose();
    _confirmacion.dispose();
    super.dispose();
  }

  Future<void> _crear() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _cargando = true);
    final deps = Dependencias.of(context);
    final nombre = Validadores.limpiarNombre(_nombre.text);
    try {
      final usuario = await deps.auth.registrar(
        nombre: nombre,
        correo: Validadores.limpiarCorreo(_correo.text),
        contrasena: _contrasena.text,
      );
      // La cuenta ya existe. Si estos pasos fallan, no se bloquea al
      // usuario: el perfil se crea al entrar y el correo se puede reenviar.
      try {
        await deps.usuarios.asegurarPerfil(usuario.uid, nombre);
      } catch (e) {
        logDebug('No se creó users/{uid} al registrarse', e);
      }
      try {
        await deps.auth.enviarVerificacion();
      } catch (e) {
        logDebug('No se envió el correo de verificación', e);
      }
      // RaizSesion cambia a "Verifica tu correo" y quita esta pantalla.
    } on ErrorApp catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted) setState(() => _error = MensajesError.generico);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return PantallaAuth(
      anchoLogo: 110,
      appBar: AppBar(),
      children: [
        Text(
          'Crea tu cuenta',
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
                  controller: _nombre,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  maxLength: Validadores.nombreMax,
                  autofillHints: const [AutofillHints.name],
                  autovalidateMode: AutovalidateMode.onUnfocus,
                  validator: Validadores.nombre,
                  decoration: const InputDecoration(
                    labelText: 'Nombre',
                    helperText: 'Así te verán en tus ligas.',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 8),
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
                  ayuda: 'Mínimo ${Validadores.contrasenaMin} caracteres.',
                  nueva: true,
                  validator: Validadores.contrasenaNueva,
                ),
                const SizedBox(height: 16),
                CampoContrasena(
                  controller: _confirmacion,
                  etiqueta: 'Confirmar contraseña',
                  nueva: true,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _crear(),
                  validator: (v) =>
                      Validadores.confirmarContrasena(v, _contrasena.text),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        if (_error != null) ...[
          MensajeError(_error!),
          const SizedBox(height: 16),
        ],
        BotonConCarga(
          texto: 'Crear cuenta',
          cargando: _cargando,
          onPressed: _crear,
        ),
        const SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              '¿Ya tienes cuenta?',
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            TextButton(
              onPressed: _cargando ? null : () => Navigator.of(context).pop(),
              child: const Text('Inicia sesión'),
            ),
          ],
        ),
      ],
    );
  }
}
