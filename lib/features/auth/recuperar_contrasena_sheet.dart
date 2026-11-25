import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../core/validadores.dart';
import '../../widgets/formulario.dart';

/// Hoja inferior para recuperar la contraseña.
///
/// Siempre responde lo mismo, exista o no la cuenta (OWASP M3).
Future<void> mostrarRecuperarContrasena(
  BuildContext context, {
  String correoInicial = '',
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
    builder: (_) => _RecuperarContrasena(correoInicial: correoInicial),
  );
}

class _RecuperarContrasena extends StatefulWidget {
  const _RecuperarContrasena({required this.correoInicial});

  final String correoInicial;

  @override
  State<_RecuperarContrasena> createState() => _RecuperarContrasenaState();
}

class _RecuperarContrasenaState extends State<_RecuperarContrasena> {
  final _form = GlobalKey<FormState>();
  late final _correo = TextEditingController(text: widget.correoInicial);
  bool _cargando = false;
  bool _enviado = false;
  String? _error;

  static const confirmacion =
      'Si hay una cuenta con ese correo, te enviamos un enlace para cambiar '
      'la contraseña. Revisa también la carpeta de spam.';

  @override
  void dispose() {
    _correo.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _cargando = true);
    try {
      await Dependencias.of(context)
          .auth
          .enviarRecuperacion(Validadores.limpiarCorreo(_correo.text));
      if (mounted) setState(() => _enviado = true);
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
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Recupera tu contraseña',
            style: tema.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          if (_enviado) ...[
            Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.mark_email_read_outlined,
                      color: tema.colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(confirmacion, style: tema.textTheme.bodyLarge),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Entendido'),
            ),
          ] else ...[
            Text(
              'Escribe tu correo y te enviaremos un enlace.',
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            Form(
              key: _form,
              child: TextFormField(
                controller: _correo,
                autofocus: widget.correoInicial.isEmpty,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.send,
                autocorrect: false,
                autofillHints: const [AutofillHints.email],
                validator: Validadores.correo,
                onFieldSubmitted: (_) => _enviar(),
                decoration: const InputDecoration(
                  labelText: 'Correo',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_error != null) ...[
              MensajeError(_error!),
              const SizedBox(height: 16),
            ],
            BotonConCarga(
              texto: 'Enviar enlace',
              cargando: _cargando,
              onPressed: _enviar,
            ),
          ],
        ],
      ),
    );
  }
}
