import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../core/theme/colores.dart';
import '../../data/modelos.dart';
import '../../logic/jornada.dart';
import '../../widgets/equipo_chip.dart';
import '../../widgets/estados.dart';
import 'picks_revelados_screen.dart';

/// Historial: mis jornadas pasadas con mi pick y su resultado.
class HistorialTab extends StatefulWidget {
  const HistorialTab({
    super.key,
    required this.liga,
    required this.miembros,
    required this.uid,
  });

  final Liga liga;
  final List<Miembro> miembros;
  final String uid;

  @override
  State<HistorialTab> createState() => _HistorialTabState();
}

class _HistorialTabState extends State<HistorialTab> {
  Stream<List<Ronda>>? _rondas;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _rondas ??= Dependencias.of(context).jornada.rondas(widget.liga.id);
  }

  void _reintentar() => setState(
      () => _rondas = Dependencias.of(context).jornada.rondas(widget.liga.id));

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Ronda>>(
      stream: _rondas,
      builder: (context, s) {
        if (s.hasError) {
          final e = s.error;
          return EstadoError(
            mensaje: e is ErrorApp ? e.mensaje : MensajesError.generico,
            onReintentar: _reintentar,
          );
        }
        if (!s.hasData) {
          return const EstadoCargando(mensaje: 'Cargando tu historial…');
        }
        final ahora = DateTime.now();
        // Solo jornadas que ya cerraron: la abierta está en "Jornada".
        final pasadas = s.data!.where((r) => r.revelada(ahora)).toList();
        if (pasadas.isEmpty) {
          return const EstadoVacio(
            icono: Icons.history,
            titulo: 'Todavía no termina ninguna jornada',
            mensaje: 'Aquí verás tu pick y su resultado de cada jornada '
                'cuando cierre.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: pasadas.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, i) => _FilaHistorial(
            key: ValueKey(pasadas[i].numero),
            liga: widget.liga,
            ronda: pasadas[i],
            miembros: widget.miembros,
            uid: widget.uid,
          ),
        );
      },
    );
  }
}

/// Una jornada del historial. Escucha mi pick y el partido en tiempo real:
/// el resultado aparece en cuanto el admin lo captura.
class _FilaHistorial extends StatefulWidget {
  const _FilaHistorial({
    super.key,
    required this.liga,
    required this.ronda,
    required this.miembros,
    required this.uid,
  });

  final Liga liga;
  final Ronda ronda;
  final List<Miembro> miembros;
  final String uid;

  @override
  State<_FilaHistorial> createState() => _FilaHistorialState();
}

class _FilaHistorialState extends State<_FilaHistorial> {
  Stream<Pick?>? _pick;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _pick ??= Dependencias.of(context)
        .jornada
        .miPick(widget.liga.id, widget.ronda.numero, widget.uid);
  }

  void _abrir() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PicksReveladosScreen(
        liga: widget.liga,
        numero: widget.ronda.numero,
        miembros: widget.miembros,
        uid: widget.uid,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final r = widget.ronda;
    final participe = r.vivosAlInicio.contains(widget.uid);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _abrir,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: StreamBuilder<Pick?>(
            stream: _pick,
            builder: (context, sPick) {
              final pick = sPick.data;
              final cargando =
                  sPick.connectionState == ConnectionState.waiting;
              return Row(
                children: [
                  SizedBox(
                    width: 64,
                    child: pick == null
                        ? Text(cargando ? '' : '—',
                            textAlign: TextAlign.center,
                            style: tema.textTheme.titleMedium)
                        : EquipoChip.desdeCodigo(pick.equipo),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Jornada ${r.numero} · J${r.jornadaPL} de la '
                            'Premier',
                            style: tema.textTheme.bodyLarge
                                ?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        if (!participe)
                          Text('No participaste (ya estabas fuera).',
                              style: tema.textTheme.bodySmall?.copyWith(
                                  color: tema.colorScheme.onSurfaceVariant))
                        else if (sPick.hasError)
                          const Text('No pudimos cargar tu pick.')
                        else if (!cargando)
                          _Desenlace(
                            liga: widget.liga,
                            ronda: r,
                            pick: pick,
                          ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right,
                      color: tema.colorScheme.onSurfaceVariant),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Desenlace extends StatefulWidget {
  const _Desenlace({required this.liga, required this.ronda, required this.pick});

  final Liga liga;
  final Ronda ronda;
  final Pick? pick;

  @override
  State<_Desenlace> createState() => _DesenlaceState();
}

class _DesenlaceState extends State<_Desenlace> {
  Stream<Partido?>? _partido;
  String? _matchId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _actualizar();
  }

  @override
  void didUpdateWidget(covariant _Desenlace old) {
    super.didUpdateWidget(old);
    _actualizar();
  }

  void _actualizar() {
    final id = widget.pick?.matchId;
    if (id == _matchId) return;
    _matchId = id;
    _partido = id == null
        ? null
        : Dependencias.of(context)
            .jornada
            .partido(widget.liga.id, widget.ronda.numero, id);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.pick == null) {
      return _texto(context, Desenlace.sinPick);
    }
    return StreamBuilder<Partido?>(
      stream: _partido,
      builder: (context, s) => s.connectionState == ConnectionState.waiting
          ? const SizedBox(height: 16)
          : _texto(context, LogicaJornada.desenlace(widget.pick, s.data)),
    );
  }

  Widget _texto(BuildContext context, Desenlace d) {
    final (texto, color) = switch (d) {
      Desenlace.sobrevive => ('Ganó · sobreviviste', AppColores.primario),
      Desenlace.salvadoSuspendido =>
        ('Suspendido · no perdiste vida', AppColores.dorado),
      Desenlace.pierdeVida => ('No ganó · −1 vida', AppColores.error),
      Desenlace.sinPick => ('Sin pick · −1 vida', AppColores.error),
      Desenlace.pendiente =>
        ('Esperando resultado', AppColores.textoSecundario),
    };
    return Text(texto,
        style: Theme.of(context)
            .textTheme
            .bodySmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700));
  }
}
