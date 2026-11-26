import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/theme/colores.dart';
import '../../data/equipos.dart';
import '../../data/modelos.dart';
import '../../widgets/vidas_indicator.dart';

/// Tabla de la liga: fase, vivos con sus vidas y eliminados con la jornada
/// y el equipo con que cayeron. Los miembros llegan en tiempo real.
class TablaTab extends StatelessWidget {
  const TablaTab({
    super.key,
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
    final vivos = miembros.where((m) => m.vivo).toList()
      ..sort((a, b) {
        final v = b.vidas.compareTo(a.vidas);
        return v != 0 ? v : a.nombre.compareTo(b.nombre);
      });
    final fuera = miembros.where((m) => !m.vivo).toList()
      ..sort((a, b) => (b.eliminadoEn ?? 0).compareTo(a.eliminadoEn ?? 0));
    final faseFinal = liga.fase == FaseLiga.final_;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Icon(
              faseFinal ? Icons.local_fire_department : Icons.flag_outlined,
              color: faseFinal ? AppColores.dorado : AppColores.textoSecundario,
            ),
            const SizedBox(width: 8),
            Text(
              faseFinal ? 'Fase final' : 'Fase normal',
              style: tema.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: faseFinal ? AppColores.dorado : null,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text('${vivos.length} de ${miembros.length} siguen vivos',
            style: tema.textTheme.bodyMedium
                ?.copyWith(color: tema.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 16),
        _Titulo('Vivos'),
        if (vivos.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('No queda nadie vivo.'),
          ),
        for (var i = 0; i < vivos.length; i++)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: SizedBox(
              width: 28,
              child: Text('${i + 1}',
                  textAlign: TextAlign.center,
                  style: tema.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
            ),
            title: Text(
              vivos[i].uid == uid ? '${vivos[i].nombre} (tú)' : vivos[i].nombre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: liga.ganadores.contains(vivos[i].uid)
                ? const Text('Ganador',
                    style: TextStyle(color: AppColores.dorado))
                : null,
            trailing: VidasIndicator(
              vidas: vivos[i].vidas,
              revivido: vivos[i].revivido,
              tamano: 18,
            ),
          ),
        if (fuera.isNotEmpty) ...[
          const SizedBox(height: 16),
          _Titulo('Eliminados'),
          for (final m in fuera)
            _FilaEliminado(liga: liga, miembro: m, esYo: m.uid == uid),
        ],
      ],
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(texto,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w700)),
      );
}

/// Eliminado: en qué jornada y con qué equipo cayó. El pick de una jornada
/// resuelta ya no cambia, así que se lee una sola vez.
class _FilaEliminado extends StatefulWidget {
  const _FilaEliminado({
    required this.liga,
    required this.miembro,
    required this.esYo,
  });

  final Liga liga;
  final Miembro miembro;
  final bool esYo;

  @override
  State<_FilaEliminado> createState() => _FilaEliminadoState();
}

class _FilaEliminadoState extends State<_FilaEliminado> {
  Future<Pick?>? _pick;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final m = widget.miembro;
    final n = m.eliminadoEn;
    if (_pick == null && !m.abandono && n != null && n > 0) {
      _pick = Dependencias.of(context)
          .jornada
          .pickRevelado(widget.liga.id, n, m.uid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final m = widget.miembro;
    final n = m.eliminadoEn;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const SizedBox(
        width: 28,
        child: Icon(Icons.close, color: AppColores.textoSecundario),
      ),
      title: Text(widget.esYo ? '${m.nombre} (tú)' : m.nombre,
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: m.abandono
          ? Text(n != null && n > 0
              ? 'Abandonó en la jornada $n'
              : 'Abandonó antes de empezar')
          : FutureBuilder<Pick?>(
              future: _pick,
              builder: (context, s) {
                final base = 'Eliminado en la jornada ${n ?? '-'}';
                if (s.connectionState != ConnectionState.done) {
                  return Text(base);
                }
                if (s.hasError) return Text(base);
                final equipo = Equipos.porCodigo(s.data?.equipo);
                return Text(equipo == null
                    ? '$base sin pick'
                    : '$base con ${equipo.nombre}');
              },
            ),
      trailing: Text('Eliminado',
          style: tema.textTheme.labelLarge?.copyWith(
              color: tema.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w700)),
    );
  }
}
