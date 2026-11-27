import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../core/logger.dart';
import '../../core/validadores.dart';
import '../../data/auth_repository.dart';
import '../../data/modelos.dart';
import '../../data/usuarios_repository.dart';
import '../../widgets/estados.dart';
import '../../widgets/estado_liga_etiqueta.dart';
import '../../widgets/formulario.dart';
import '../ligas/abandonar.dart';

/// Perfil: nombre (en tiempo real), correo y cerrar sesión.
///
/// En la fase 3 deja de ser la pantalla principal ("Mis ligas" la reemplaza)
/// y se le agrega "abandonar una liga".
class PerfilScreen extends StatefulWidget {
  const PerfilScreen({super.key, required this.usuario});

  final UsuarioSesion usuario;

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  Stream<PerfilUsuario?>? _perfil;
  bool _cerrando = false;
  bool _reparando = false;
  bool _reparacionIntentada = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _perfil ??= _suscribir();
  }

  Stream<PerfilUsuario?> _suscribir() =>
      Dependencias.of(context).usuarios.perfil(widget.usuario.uid);

  void _reintentar() => setState(() => _perfil = _suscribir());

  /// Si `users/{uid}` no se guardó al registrarse, se crea con el nombre que
  /// quedó en Auth. Solo se intenta una vez por pantalla.
  void _repararSiHaceFalta() {
    final nombre = widget.usuario.nombre;
    if (_reparacionIntentada ||
        nombre == null ||
        Validadores.nombre(nombre) != null) {
      return;
    }
    _reparacionIntentada = true;
    _reparando = true;
    final usuarios = Dependencias.of(context).usuarios;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await usuarios.asegurarPerfil(widget.usuario.uid, nombre.trim());
      } catch (e) {
        logDebug('No se pudo crear users/{uid}', e);
      } finally {
        if (mounted) setState(() => _reparando = false);
      }
    });
  }

  Future<void> _cerrarSesion() async {
    // Primero se suelta el stream de Firestore; luego se limpia el caché.
    setState(() => _cerrando = true);
    try {
      await Dependencias.of(context).auth.cerrarSesion();
    } on ErrorApp catch (e) {
      if (!mounted) return;
      setState(() {
        _cerrando = false;
        _perfil = _suscribir();
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.mensaje)));
    }
  }

  Future<void> _editarNombre({String? actual, required bool existe}) async {
    final guardado = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogoNombre(
        uid: widget.usuario.uid,
        actual: actual,
        existe: existe,
      ),
    );
    if (guardado == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nombre actualizado.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Mi perfil')),
      body: SafeArea(
        child: _cerrando
            ? const EstadoCargando(mensaje: 'Cerrando sesión…')
            : StreamBuilder<PerfilUsuario?>(
                stream: _perfil,
                builder: (context, snap) {
                  if (snap.hasError) {
                    final e = snap.error;
                    return EstadoError(
                      mensaje:
                          e is ErrorApp ? e.mensaje : MensajesError.generico,
                      onReintentar: _reintentar,
                    );
                  }
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const EstadoCargando(mensaje: 'Cargando tu perfil…');
                  }
                  final perfil = snap.data;
                  if (perfil == null) {
                    _repararSiHaceFalta();
                    if (_reparando) {
                      return const EstadoCargando(
                        mensaje: 'Preparando tu perfil…',
                      );
                    }
                    return EstadoVacio(
                      icono: Icons.badge_outlined,
                      titulo: 'Falta tu nombre',
                      mensaje: 'Elige el nombre con el que te verán en tus '
                          'ligas para continuar.',
                      accion: FilledButton(
                        onPressed: () => _editarNombre(existe: false),
                        child: const Text('Elegir nombre'),
                      ),
                    );
                  }
                  return _ContenidoPerfil(
                    uid: widget.usuario.uid,
                    nombre: perfil.nombre,
                    correo: widget.usuario.correo,
                    onEditar: () =>
                        _editarNombre(actual: perfil.nombre, existe: true),
                    onCerrarSesion: _cerrarSesion,
                  );
                },
              ),
      ),
    );
  }
}

class _ContenidoPerfil extends StatelessWidget {
  const _ContenidoPerfil({
    required this.uid,
    required this.nombre,
    required this.correo,
    required this.onEditar,
    required this.onCerrarSesion,
  });

  final String uid;
  final String nombre;
  final String correo;
  final VoidCallback onEditar;
  final VoidCallback onCerrarSesion;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final inicial = nombre.characters.isEmpty
        ? '?'
        : nombre.characters.first.toUpperCase();
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: ExcludeSemantics(
            child: CircleAvatar(
              radius: 40,
              backgroundColor: tema.colorScheme.primary,
              foregroundColor: tema.colorScheme.onPrimary,
              child: Text(
                inicial,
                style: tema.textTheme.headlineMedium?.copyWith(
                  color: tema.colorScheme.onPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        // Datos de usuarios se muestran como texto plano (OWASP M4).
        Text(
          nombre,
          textAlign: TextAlign.center,
          style: tema.textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          correo,
          textAlign: TextAlign.center,
          style: tema.textTheme.bodyMedium
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 32),
        Card(
          child: ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('Nombre'),
            subtitle: Text(nombre),
            trailing: TextButton(
              onPressed: onEditar,
              child: const Text('Cambiar'),
            ),
          ),
        ),
        const SizedBox(height: 24),
        _LigasActivas(uid: uid),
        const SizedBox(height: 32),
        OutlinedButton.icon(
          onPressed: onCerrarSesion,
          icon: const Icon(Icons.logout),
          label: const Text('Cerrar sesión'),
        ),
      ],
    );
  }
}

class _DialogoNombre extends StatefulWidget {
  const _DialogoNombre({
    required this.uid,
    required this.actual,
    required this.existe,
  });

  final String uid;
  final String? actual;

  /// `false`: el documento no existe y se crea en lugar de actualizarse.
  final bool existe;

  @override
  State<_DialogoNombre> createState() => _DialogoNombreState();
}

class _DialogoNombreState extends State<_DialogoNombre> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.actual ?? '');
  bool _guardando = false;
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    final nombre = Validadores.limpiarNombre(_nombre.text);
    if (nombre == widget.actual) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() => _guardando = true);
    final deps = Dependencias.of(context);
    try {
      if (widget.existe) {
        await deps.usuarios.cambiarNombre(widget.uid, nombre);
      } else {
        await deps.usuarios.asegurarPerfil(widget.uid, nombre);
      }
      // Respaldo en Auth; si falla no afecta lo que ve el usuario.
      try {
        await deps.auth.actualizarNombre(nombre);
      } catch (e) {
        logDebug('No se actualizó el nombre en Auth', e);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ErrorApp catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted) setState(() => _error = MensajesError.generico);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existe ? 'Cambiar nombre' : 'Elige tu nombre'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nombre,
              autofocus: true,
              maxLength: Validadores.nombreMax,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              validator: Validadores.nombre,
              onFieldSubmitted: (_) => _guardar(),
              decoration: const InputDecoration(labelText: 'Nombre'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              MensajeError(_error!),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: _guardando
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Text('Guardar'),
        ),
      ],
    );
  }
}

/// Ligas en las que sigo vivo o inscrito, con "Abandonar" (regla 22).
class _LigasActivas extends StatefulWidget {
  const _LigasActivas({required this.uid});

  final String uid;

  @override
  State<_LigasActivas> createState() => _LigasActivasState();
}

class _LigasActivasState extends State<_LigasActivas> {
  Stream<List<ResumenLiga>>? _ligas;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ligas ??= Dependencias.of(context).ligas.misLigas(widget.uid);
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Mis ligas activas',
            style: tema.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        StreamBuilder<List<ResumenLiga>>(
          stream: _ligas,
          builder: (context, s) {
            if (s.hasError) {
              final e = s.error;
              return Row(
                children: [
                  Expanded(
                    child: Text(
                        e is ErrorApp ? e.mensaje : MensajesError.generico),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _ligas =
                        Dependencias.of(context).ligas.misLigas(widget.uid)),
                    child: const Text('Reintentar'),
                  ),
                ],
              );
            }
            if (!s.hasData) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final activas = s.data!
                .where((r) =>
                    r.yo.vivo && r.liga.status != EstadoLiga.finalizada)
                .toList();
            if (activas.isEmpty) {
              return Text(
                'No estás jugando en ninguna liga ahora.',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              );
            }
            return Column(
              children: [
                for (final r in activas)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(r.liga.nombre,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: EstadoLigaEtiqueta(liga: r.liga),
                      trailing: TextButton(
                        style: TextButton.styleFrom(
                            foregroundColor: tema.colorScheme.error),
                        onPressed: () => confirmarYAbandonar(context,
                            liga: r.liga, uid: widget.uid),
                        child: const Text('Abandonar'),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
