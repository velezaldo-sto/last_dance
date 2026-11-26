import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../core/theme/colores.dart';
import '../../data/modelos.dart';
import '../../logic/jornada.dart';
import '../../widgets/equipo_chip.dart';
import '../../widgets/estados.dart';

/// Picks revelados de una jornada: qué eligió cada quien y su desenlace.
/// Solo existe después del cierre (las reglas no permiten verlos antes).
class PicksReveladosScreen extends StatefulWidget {
  const PicksReveladosScreen({
    super.key,
    required this.liga,
    required this.numero,
    required this.miembros,
    required this.uid,
  });

  final Liga liga;
  final int numero;
  final List<Miembro> miembros;
  final String uid;

  @override
  State<PicksReveladosScreen> createState() => _PicksReveladosScreenState();
}

class _PicksReveladosScreenState extends State<PicksReveladosScreen> {
  Stream<Ronda?>? _ronda;
  Stream<List<Partido>>? _partidos;
  Stream<List<Pick>>? _picks;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ronda == null) _suscribir();
  }

  void _suscribir() {
    final repo = Dependencias.of(context).jornada;
    _ronda = repo.ronda(widget.liga.id, widget.numero);
    _partidos = repo.partidos(widget.liga.id, widget.numero);
    _picks = repo.picks(widget.liga.id, widget.numero);
  }

  void _reintentar() => setState(_suscribir);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Picks · Jornada ${widget.numero}')),
      body: SafeArea(
        child: StreamBuilder<Ronda?>(
          stream: _ronda,
          builder: (context, sRonda) => StreamBuilder<List<Partido>>(
            stream: _partidos,
            builder: (context, sPartidos) => StreamBuilder<List<Pick>>(
              stream: _picks,
              builder: (context, sPicks) {
                final error = sRonda.error ?? sPartidos.error ?? sPicks.error;
                if (error != null) {
                  return EstadoError(
                    mensaje: error is ErrorApp
                        ? error.mensaje
                        : MensajesError.generico,
                    onReintentar: _reintentar,
                  );
                }
                if (sRonda.connectionState == ConnectionState.waiting ||
                    !sPartidos.hasData ||
                    !sPicks.hasData) {
                  return const EstadoCargando(mensaje: 'Cargando los picks…');
                }
                final ronda = sRonda.data;
                if (ronda == null) {
                  return EstadoError(
                    mensaje: 'No encontramos esta jornada.',
                    onReintentar: _reintentar,
                  );
                }
                return _Lista(
                  ronda: ronda,
                  partidos: sPartidos.data!,
                  picks: sPicks.data!,
                  miembros: widget.miembros,
                  uid: widget.uid,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Fila {
  _Fila(this.uid, this.nombre, this.pick, this.partido, this.desenlace);

  final String uid;
  final String nombre;
  final Pick? pick;
  final Partido? partido;
  final Desenlace desenlace;
}

class _Lista extends StatelessWidget {
  const _Lista({
    required this.ronda,
    required this.partidos,
    required this.picks,
    required this.miembros,
    required this.uid,
  });

  final Ronda ronda;
  final List<Partido> partidos;
  final List<Pick> picks;
  final List<Miembro> miembros;
  final String uid;

  static int _orden(Desenlace d) => switch (d) {
        Desenlace.sobrevive => 0,
        Desenlace.salvadoSuspendido => 1,
        Desenlace.pendiente => 2,
        Desenlace.pierdeVida => 3,
        Desenlace.sinPick => 4,
      };

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final nombres = {for (final m in miembros) m.uid: m.nombre};
    final porUid = {for (final p in picks) p.uid: p};
    final partidosPorId = {for (final p in partidos) p.id: p};
    // Se evalúa a quienes estaban vivos al inicio de la jornada.
    final filas = [
      for (final u in ronda.vivosAlInicio)
        _Fila(
          u,
          nombres[u] ?? 'Jugador',
          porUid[u],
          partidosPorId[porUid[u]?.matchId],
          LogicaJornada.desenlace(
              porUid[u], partidosPorId[porUid[u]?.matchId]),
        ),
    ]..sort((a, b) {
        if (a.uid == uid) return -1;
        if (b.uid == uid) return 1;
        final o = _orden(a.desenlace) - _orden(b.desenlace);
        return o != 0 ? o : a.nombre.compareTo(b.nombre);
      });

    if (filas.isEmpty) {
      return const EstadoVacio(
        icono: Icons.group_off_outlined,
        titulo: 'Nadie jugó esta jornada',
        mensaje: 'No había jugadores vivos al inicio de la jornada.',
      );
    }

    final sobreviven = filas
        .where((f) =>
            f.desenlace == Desenlace.sobrevive ||
            f.desenlace == Desenlace.salvadoSuspendido)
        .length;
    final pierden = filas
        .where((f) =>
            f.desenlace == Desenlace.pierdeVida ||
            f.desenlace == Desenlace.sinPick)
        .length;
    final pendientes =
        filas.where((f) => f.desenlace == Desenlace.pendiente).length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Jornada ${ronda.numero} · J${ronda.jornadaPL} de la Premier',
          style: tema.textTheme.labelLarge
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 4),
        Text(
          [
            '$sobreviven sobreviven',
            '$pierden pierden vida',
            if (pendientes > 0) '$pendientes esperando resultado',
          ].join(' · '),
          style: tema.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        for (final f in filas) _FilaPick(fila: f, esYo: f.uid == uid),
      ],
    );
  }
}

class _FilaPick extends StatelessWidget {
  const _FilaPick({required this.fila, required this.esYo});

  final _Fila fila;
  final bool esYo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final (icono, color) = switch (fila.desenlace) {
      Desenlace.sobrevive => (Icons.check_circle, AppColores.primario),
      Desenlace.salvadoSuspendido => (Icons.shield_outlined, AppColores.dorado),
      Desenlace.pendiente => (Icons.hourglass_empty, AppColores.textoSecundario),
      Desenlace.pierdeVida || Desenlace.sinPick =>
        (Icons.heart_broken_outlined, AppColores.error),
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            SizedBox(
              width: 64,
              child: fila.pick == null
                  ? Text('—',
                      textAlign: TextAlign.center,
                      style: tema.textTheme.titleMedium)
                  : EquipoChip.desdeCodigo(fila.pick!.equipo),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Texto plano: nombres escritos por otros (OWASP M4).
                  Text(esYo ? '${fila.nombre} (tú)' : fila.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodyLarge
                          ?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(icono, size: 16, color: color),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(fila.desenlace.texto,
                            style: tema.textTheme.bodySmall?.copyWith(
                                color: color, fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
