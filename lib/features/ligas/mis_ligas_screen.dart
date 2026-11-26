import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../core/theme/colores.dart';
import '../../data/auth_repository.dart';
import '../../data/modelos.dart';
import '../../widgets/estado_liga_etiqueta.dart';
import '../../widgets/estados.dart';
import '../../widgets/vidas_indicator.dart';
import '../perfil/perfil_screen.dart';
import 'crear_liga_screen.dart';
import 'sala_liga_screen.dart';
import 'union.dart';
import 'unirme_screen.dart';

/// Pantalla principal: mis ligas en tiempo real.
class MisLigasScreen extends StatefulWidget {
  const MisLigasScreen({super.key, required this.usuario});

  final UsuarioSesion usuario;

  @override
  State<MisLigasScreen> createState() => _MisLigasScreenState();
}

class _MisLigasScreenState extends State<MisLigasScreen> {
  Stream<List<ResumenLiga>>? _misLigas;
  Stream<List<Liga>>? _propias;

  /// Última lista recibida: sirve para avisar "ya estás en esta liga" al
  /// unirse con código.
  List<ResumenLiga> _ultimas = const [];

  String get _uid => widget.usuario.uid;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _misLigas ??= Dependencias.of(context).ligas.misLigas(_uid);
    _propias ??= Dependencias.of(context).ligas.ligasPropiasEnInscripcion(_uid);
  }

  void _reintentar() {
    final ligas = Dependencias.of(context).ligas;
    setState(() {
      _misLigas = ligas.misLigas(_uid);
      _propias = ligas.ligasPropiasEnInscripcion(_uid);
    });
  }

  void _abrirLiga(String leagueId) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => SalaLigaScreen(leagueId: leagueId, uid: _uid),
    ));
  }

  void _crear() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CrearLigaScreen(uid: _uid),
    ));
  }

  void _unirme() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => UnirmeScreen(
        uid: _uid,
        misMembresias: {for (final r in _ultimas) r.liga.id: r.yo},
      ),
    ));
  }

  void _perfil() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PerfilScreen(usuario: widget.usuario),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis ligas'),
        actions: [
          IconButton(
            tooltip: 'Mi perfil',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: _perfil,
          ),
        ],
      ),
      body: StreamBuilder<List<ResumenLiga>>(
        stream: _misLigas,
        builder: (context, snap) {
          if (snap.hasError) {
            final e = snap.error;
            return EstadoError(
              mensaje: e is ErrorApp ? e.mensaje : MensajesError.generico,
              onReintentar: _reintentar,
            );
          }
          if (!snap.hasData) {
            return const EstadoCargando(mensaje: 'Cargando tus ligas…');
          }
          final ligas = snap.data!;
          _ultimas = ligas;
          final mias = ligas.map((r) => r.liga.id).toSet();
          return CustomScrollView(
            slivers: [
              // Ligas que creé pero en las que no alcancé a inscribirme.
              StreamBuilder<List<Liga>>(
                stream: _propias,
                builder: (context, s) {
                  final pendientes = (s.data ?? const <Liga>[])
                      .where((l) => !mias.contains(l.id))
                      .toList();
                  return SliverList.list(children: [
                    for (final l in pendientes)
                      _LigaSinUnirme(
                        liga: l,
                        uid: _uid,
                        onUnido: () => _abrirLiga(l.id),
                      ),
                  ]);
                },
              ),
              if (ligas.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: EstadoVacio(
                    icono: Icons.groups_outlined,
                    titulo: 'Todavía no estás en ninguna liga',
                    mensaje: 'Crea una o únete con el código que te pasó un '
                        'amigo.',
                  ),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  sliver: SliverList.separated(
                    itemCount: ligas.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, i) => _TarjetaLiga(
                      resumen: ligas[i],
                      uid: _uid,
                      onTap: () => _abrirLiga(ligas[i].liga.id),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _unirme,
                icon: const Icon(Icons.vpn_key_outlined),
                label: const Text('Unirme con código'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: _crear,
                icon: const Icon(Icons.add),
                label: const Text('Crear liga'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TarjetaLiga extends StatelessWidget {
  const _TarjetaLiga({
    required this.resumen,
    required this.uid,
    required this.onTap,
  });

  final ResumenLiga resumen;
  final String uid;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final liga = resumen.liga;
    final yo = resumen.yo;
    final gane = liga.status == EstadoLiga.finalizada &&
        liga.ganadores.contains(uid);

    final Widget estadoJugador;
    if (gane) {
      estadoJugador = _Texto('Ganaste', color: AppColores.dorado);
    } else if (!yo.vivo) {
      estadoJugador = _Texto(yo.abandono ? 'Abandonaste' : 'Eliminado',
          color: AppColores.textoSecundario);
    } else {
      estadoJugador = VidasIndicator(vidas: yo.vidas, tamano: 18);
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      liga.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 6),
                    EstadoLigaEtiqueta(liga: liga),
                    if (liga.esAdmin(uid)) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Eres el admin',
                        style: tema.textTheme.bodySmall?.copyWith(
                            color: tema.colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              estadoJugador,
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, color: tema.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _Texto extends StatelessWidget {
  const _Texto(this.texto, {required this.color});

  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
        texto,
        style: Theme.of(context)
            .textTheme
            .labelLarge
            ?.copyWith(color: color, fontWeight: FontWeight.w800),
      );
}

/// Aviso para una liga que creé pero en la que no quedé inscrito (se cortó
/// la red entre crear la liga y unirme).
class _LigaSinUnirme extends StatefulWidget {
  const _LigaSinUnirme({
    required this.liga,
    required this.uid,
    required this.onUnido,
  });

  final Liga liga;
  final String uid;
  final VoidCallback onUnido;

  @override
  State<_LigaSinUnirme> createState() => _LigaSinUnirmeState();
}

class _LigaSinUnirmeState extends State<_LigaSinUnirme> {
  bool _cargando = false;

  Future<void> _unirme() async {
    setState(() => _cargando = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await unirseALiga(
        Dependencias.of(context),
        uid: widget.uid,
        leagueId: widget.liga.id,
        codigo: widget.liga.inviteCode,
      );
      if (mounted) widget.onUnido();
    } on ErrorApp catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.mensaje)));
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: tema.colorScheme.secondary),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Creaste "${widget.liga.nombre}" pero no quedaste inscrito.',
                style: tema.textTheme.bodyLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _cargando ? null : _unirme,
                child: _cargando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text('Unirme a mi liga'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
