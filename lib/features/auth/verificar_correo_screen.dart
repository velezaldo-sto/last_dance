import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../core/logger.dart';
import '../../data/auth_repository.dart';
import '../../widgets/formulario.dart';

/// "Verifica tu correo". Las reglas exigen `email_verified` para crear ligas,
/// unirse y hacer picks, así que no se entra a la app sin verificar.
class VerificarCorreoScreen extends StatefulWidget {
  const VerificarCorreoScreen({super.key, required this.usuario});

  final UsuarioSesion usuario;

  /// Espera mínima entre reenvíos.
  static const espera = Duration(seconds: 60);

  @override
  State<VerificarCorreoScreen> createState() => _VerificarCorreoScreenState();
}

class _VerificarCorreoScreenState extends State<VerificarCorreoScreen>
    with WidgetsBindingObserver {
  late AuthRepository _auth;
  Timer? _reloj;
  Duration _restante = Duration.zero;
  bool _verificando = false;
  bool _reenviando = false;
  bool _cerrando = false;

  /// Mensaje informativo (no es un error): "aún no está verificado",
  /// "te enviamos otro correo".
  String? _aviso;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _auth = Dependencias.of(context).auth;
    _auth.ultimoEnvioVerificacion.removeListener(_actualizarEspera);
    _auth.ultimoEnvioVerificacion.addListener(_actualizarEspera);
    _actualizarEspera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _auth.ultimoEnvioVerificacion.removeListener(_actualizarEspera);
    _reloj?.cancel();
    super.dispose();
  }

  /// Al volver a la app (después de abrir el enlace en el navegador o en el
  /// correo) se revisa en silencio si ya se verificó.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _revisarEnSilencio();
  }

  Future<void> _revisarEnSilencio() async {
    try {
      await _auth.recargarVerificacion();
    } catch (e) {
      logDebug('Revisión silenciosa de verificación falló', e);
    }
  }

  void _actualizarEspera() {
    final ultimo = _auth.ultimoEnvioVerificacion.value;
    _reloj?.cancel();
    if (ultimo == null) {
      if (mounted) setState(() => _restante = Duration.zero);
      return;
    }
    void tick() {
      final r = VerificarCorreoScreen.espera - DateTime.now().difference(ultimo);
      if (!mounted) return;
      setState(() => _restante = r.isNegative ? Duration.zero : r);
      if (_restante == Duration.zero) _reloj?.cancel();
    }

    tick();
    if (_restante > Duration.zero) {
      _reloj = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    }
  }

  Future<void> _yaVerifique() async {
    setState(() {
      _verificando = true;
      _aviso = null;
      _error = null;
    });
    try {
      final ok = await _auth.recargarVerificacion();
      // Si ya está verificado, RaizSesion cambia de pantalla sola.
      if (!ok && mounted) {
        setState(() => _aviso = 'Aún no vemos tu correo verificado. Abre el '
            'enlace que te enviamos y revisa también la carpeta de spam.');
      }
    } on ErrorApp catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted) setState(() => _error = MensajesError.generico);
    } finally {
      if (mounted) setState(() => _verificando = false);
    }
  }

  Future<void> _reenviar() async {
    setState(() {
      _reenviando = true;
      _aviso = null;
      _error = null;
    });
    try {
      await _auth.enviarVerificacion();
      if (mounted) {
        setState(() => _aviso = 'Te enviamos otro correo de verificación.');
      }
    } on ErrorApp catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted) setState(() => _error = MensajesError.generico);
    } finally {
      if (mounted) setState(() => _reenviando = false);
    }
  }

  Future<void> _cerrarSesion() async {
    setState(() => _cerrando = true);
    try {
      await _auth.cerrarSesion();
    } on ErrorApp catch (e) {
      if (mounted) {
        setState(() {
          _cerrando = false;
          _error = e.mensaje;
        });
      }
    }
  }

  String get _textoReenviar {
    if (_restante == Duration.zero) return 'Reenviar correo';
    // Redondeo hacia arriba: recién enviado muestra 1:00, no 0:59.
    final s = (_restante.inMilliseconds + 999) ~/ 1000;
    return 'Reenviar en ${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final ocupado = _verificando || _reenviando || _cerrando;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ExcludeSemantics(
                    child: Icon(
                      Icons.mark_email_unread_outlined,
                      size: 72,
                      color: tema.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Verifica tu correo',
                    textAlign: TextAlign.center,
                    style: tema.textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  Text.rich(
                    TextSpan(
                      style: tema.textTheme.bodyLarge?.copyWith(
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                      children: [
                        const TextSpan(text: 'Te enviamos un enlace a '),
                        TextSpan(
                          text: widget.usuario.correo,
                          style: TextStyle(
                            color: tema.colorScheme.onSurface,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const TextSpan(
                          text: '. Ábrelo y luego vuelve aquí para entrar.',
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  if (_aviso != null) ...[
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _aviso!,
                        textAlign: TextAlign.center,
                        style: tema.textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_error != null) ...[
                    MensajeError(_error!),
                    const SizedBox(height: 16),
                  ],
                  BotonConCarga(
                    texto: 'Ya verifiqué',
                    cargando: _verificando,
                    onPressed: ocupado ? null : _yaVerifique,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: ocupado || _restante > Duration.zero
                        ? null
                        : _reenviar,
                    child: _reenviando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : Text(_textoReenviar),
                  ),
                  const SizedBox(height: 24),
                  TextButton(
                    onPressed: ocupado ? null : _cerrarSesion,
                    child: _cerrando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : const Text('Cerrar sesión'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
