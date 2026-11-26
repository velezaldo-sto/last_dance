import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../core/theme/colores.dart';
import '../../data/ligas_repository.dart';
import '../../data/modelos.dart';
import '../../widgets/estado_liga_etiqueta.dart';
import '../../widgets/estados.dart';
import '../../widgets/vidas_indicator.dart';
import 'iniciar_liga_screen.dart';

/// Sala de la liga. En inscripción: código, contador e inscritos en tiempo
/// real, e "Iniciar liga" para el admin. Ya iniciada: estado y jugadores con
/// sus vidas (en la fase 4 se convierte en la Tabla).
class SalaLigaScreen extends StatefulWidget {
  const SalaLigaScreen({super.key, required this.leagueId, required this.uid});

  final String leagueId;
  final String uid;

  @override
  State<SalaLigaScreen> createState() => _SalaLigaScreenState();
}

class _SalaLigaScreenState extends State<SalaLigaScreen> {
  Stream<Liga?>? _liga;
  Stream<List<Miembro>>? _miembros;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_liga == null) _suscribir();
  }

  void _suscribir() {
    final ligas = Dependencias.of(context).ligas;
    _liga = ligas.liga(widget.leagueId);
    _miembros = ligas.miembros(widget.leagueId);
  }

  void _reintentar() => setState(_suscribir);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Liga?>(
      stream: _liga,
      builder: (context, sLiga) {
        return StreamBuilder<List<Miembro>>(
          stream: _miembros,
          builder: (context, sMiembros) {
            final error = sLiga.error ?? sMiembros.error;
            Widget cuerpo;
            Widget? abajo;
            String titulo = 'Liga';
            if (error != null) {
              cuerpo = EstadoError(
                mensaje:
                    error is ErrorApp ? error.mensaje : MensajesError.generico,
                onReintentar: _reintentar,
              );
            } else if (sLiga.connectionState == ConnectionState.waiting ||
                !sMiembros.hasData) {
              cuerpo = const EstadoCargando(mensaje: 'Cargando la liga…');
            } else if (sLiga.data == null) {
              cuerpo = const EstadoVacio(
                icono: Icons.search_off,
                titulo: 'No encontramos esta liga',
                mensaje: 'Puede que ya no tengas acceso. Regresa a Mis ligas.',
              );
            } else {
              final liga = sLiga.data!;
              final miembros = sMiembros.data!;
              titulo = liga.nombre;
              if (liga.status == EstadoLiga.inscripcion) {
                cuerpo = _Inscripcion(
                    liga: liga, miembros: miembros, uid: widget.uid);
                abajo = _AccionesInscripcion(
                    liga: liga, miembros: miembros, uid: widget.uid);
              } else {
                cuerpo = _LigaIniciada(
                    liga: liga, miembros: miembros, uid: widget.uid);
              }
            }
            return Scaffold(
              appBar: AppBar(title: Text(titulo)),
              body: SafeArea(child: cuerpo),
              bottomNavigationBar: abajo,
            );
          },
        );
      },
    );
  }
}

/// Encabezado con premio, común a todos los estados.
class _Encabezado extends StatelessWidget {
  const _Encabezado({required this.liga});

  final Liga liga;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EstadoLigaEtiqueta(liga: liga),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.emoji_events_outlined,
                color: AppColores.dorado, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                // Texto plano: lo escribió otro usuario (OWASP M4).
                liga.premio.isEmpty ? 'Sin premio' : 'Premio: ${liga.premio}',
                style: tema.textTheme.bodyLarge,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Inscripcion extends StatelessWidget {
  const _Inscripcion({
    required this.liga,
    required this.miembros,
    required this.uid,
  });

  final Liga liga;
  final List<Miembro> miembros;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final vivos = miembros.where((m) => m.vivo).toList();
    final salieron = miembros.where((m) => !m.vivo).toList();
    const minimo = LigasRepository.minimoJugadores;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _Encabezado(liga: liga),
        const SizedBox(height: 16),
        _TarjetaCodigo(codigo: liga.inviteCode),
        const SizedBox(height: 24),
        Semantics(
          label: '${vivos.length} de $minimo jugadores mínimos',
          excludeSemantics: true,
          child: Text.rich(
            TextSpan(children: [
              TextSpan(
                text: '${vivos.length}',
                style: tema.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: vivos.length >= minimo
                      ? AppColores.primario
                      : AppColores.texto,
                ),
              ),
              TextSpan(
                text: '  de $minimo jugadores mínimos',
                style: tema.textTheme.titleMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Text('Inscritos',
            style: tema.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (vivos.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Todavía no hay jugadores inscritos. Comparte el código.',
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          ),
        for (final m in vivos) _FilaInscrito(miembro: m, liga: liga, uid: uid),
        if (salieron.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Salieron de la liga',
              style: tema.textTheme.titleSmall
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant)),
          for (final m in salieron)
            _FilaInscrito(miembro: m, liga: liga, uid: uid),
        ],
      ],
    );
  }
}

class _TarjetaCodigo extends StatelessWidget {
  const _TarjetaCodigo({required this.codigo});

  final String codigo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text('Código para invitar',
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            Semantics(
              label: 'Código ${codigo.split('').join(' ')}',
              excludeSemantics: true,
              child: SelectableText(
                codigo,
                style: tema.textTheme.displaySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 8,
                  color: AppColores.primario,
                ),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: codigo));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Código copiado. Pégalo en tu chat.')),
                  );
                }
              },
              icon: const Icon(Icons.copy),
              label: const Text('Copiar código'),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilaInscrito extends StatelessWidget {
  const _FilaInscrito({
    required this.miembro,
    required this.liga,
    required this.uid,
  });

  final Miembro miembro;
  final Liga liga;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final etiquetas = [
      if (miembro.uid == liga.ownerId) 'Admin',
      if (miembro.uid == uid) 'Tú',
    ];
    final nombre = miembro.nombre;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: ExcludeSemantics(
        child: CircleAvatar(
          backgroundColor: tema.colorScheme.surfaceContainerHigh,
          foregroundColor: tema.colorScheme.onSurface,
          child: Text(nombre.characters.isEmpty
              ? '?'
              : nombre.characters.first.toUpperCase()),
        ),
      ),
      title: Text(nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: miembro.vivo ? null : const Text('Abandonó'),
      trailing: etiquetas.isEmpty
          ? null
          : Wrap(
              spacing: 6,
              children: [for (final e in etiquetas) _Etiqueta(e)],
            ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: tema.colorScheme.outline),
      ),
      child: Text(texto, style: tema.textTheme.labelSmall),
    );
  }
}

class _AccionesInscripcion extends StatelessWidget {
  const _AccionesInscripcion({
    required this.liga,
    required this.miembros,
    required this.uid,
  });

  final Liga liga;
  final List<Miembro> miembros;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final vivos = miembros.where((m) => m.vivo).toList();
    const minimo = LigasRepository.minimoJugadores;
    final faltan = minimo - vivos.length;
    final Widget contenido;
    if (!liga.esAdmin(uid)) {
      contenido = Text(
        'Esperando a que el admin inicie la liga.',
        textAlign: TextAlign.center,
        style: tema.textTheme.bodyMedium
            ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
      );
    } else {
      contenido = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (faltan > 0) ...[
            Text(
              faltan == 1
                  ? 'Falta 1 jugador para poder iniciar.'
                  : 'Faltan $faltan jugadores para poder iniciar.',
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
          ],
          FilledButton.icon(
            onPressed: faltan > 0
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) =>
                          IniciarLigaScreen(liga: liga, jugadores: vivos),
                    )),
            icon: const Icon(Icons.play_arrow),
            label: const Text('Iniciar liga'),
          ),
        ],
      );
    }
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: contenido,
    );
  }
}

/// Liga en curso o finalizada: jugadores con su estado. Se convierte en la
/// Tabla de la fase 4.
class _LigaIniciada extends StatelessWidget {
  const _LigaIniciada({
    required this.liga,
    required this.miembros,
    required this.uid,
  });

  final Liga liga;
  final List<Miembro> miembros;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final ordenados = [...miembros]..sort((a, b) {
        if (a.vivo != b.vivo) return a.vivo ? -1 : 1;
        if (a.vivo) return b.vidas.compareTo(a.vidas);
        return (b.eliminadoEn ?? 0).compareTo(a.eliminadoEn ?? 0);
      });
    final vivos = miembros.where((m) => m.vivo).length;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _Encabezado(liga: liga),
        const SizedBox(height: 16),
        Text(
          '$vivos de ${miembros.length} jugadores siguen vivos',
          style: tema.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        for (final m in ordenados)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              m.uid == uid ? '${m.nombre} (tú)' : m.nombre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: m.vivo
                ? null
                : Text(m.abandono
                    ? (m.eliminadoEn != null && m.eliminadoEn! > 0
                        ? 'Abandonó en la jornada ${m.eliminadoEn}'
                        : 'Abandonó')
                    : 'Eliminado en la jornada ${m.eliminadoEn ?? '-'}'),
            trailing: m.vivo
                ? VidasIndicator(vidas: m.vidas, tamano: 18)
                : liga.ganadores.contains(m.uid)
                    ? null
                    : Text('Eliminado',
                        style: tema.textTheme.labelLarge?.copyWith(
                            color: tema.colorScheme.onSurfaceVariant)),
          ),
      ],
    );
  }
}
