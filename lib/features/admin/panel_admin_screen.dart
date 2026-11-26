import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../core/fechas.dart';
import '../../core/theme/colores.dart';
import '../../data/equipos.dart';
import '../../data/modelos.dart';
import '../../logic/jornada.dart';
import '../../logic/resolucion.dart';
import '../../widgets/equipo_chip.dart';
import '../../widgets/estados.dart';
import '../../widgets/formulario.dart';
import 'abrir_jornada_screen.dart';

/// Panel de admin: muestra en qué paso va la jornada y SOLO la acción que
/// corresponde (cerrar, capturar resultados, resolver o abrir la siguiente).
/// Ocultar botones es comodidad; lo que protege son las reglas.
class PanelAdminScreen extends StatefulWidget {
  const PanelAdminScreen({super.key, required this.leagueId});

  final String leagueId;

  @override
  State<PanelAdminScreen> createState() => _PanelAdminScreenState();
}

class _PanelAdminScreenState extends State<PanelAdminScreen> {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Panel de admin')),
      body: SafeArea(
        child: StreamBuilder<Liga?>(
          stream: _liga,
          builder: (context, sLiga) => StreamBuilder<List<Miembro>>(
            stream: _miembros,
            builder: (context, sMiembros) {
              final error = sLiga.error ?? sMiembros.error;
              if (error != null) {
                return EstadoError(
                  mensaje: error is ErrorApp
                      ? error.mensaje
                      : MensajesError.generico,
                  onReintentar: () => setState(_suscribir),
                );
              }
              if (sLiga.connectionState == ConnectionState.waiting ||
                  !sMiembros.hasData) {
                return const EstadoCargando(mensaje: 'Cargando la liga…');
              }
              final liga = sLiga.data;
              if (liga == null || liga.jornadaActual < 1) {
                return const EstadoVacio(
                  icono: Icons.search_off,
                  titulo: 'No hay jornada que administrar',
                  mensaje: 'La liga todavía no ha iniciado.',
                );
              }
              return _PanelJornada(
                // Al abrirse otra jornada, el panel se suscribe a la nueva.
                key: ValueKey(liga.jornadaActual),
                liga: liga,
                miembros: sMiembros.data!,
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PanelJornada extends StatefulWidget {
  const _PanelJornada({super.key, required this.liga, required this.miembros});

  final Liga liga;
  final List<Miembro> miembros;

  @override
  State<_PanelJornada> createState() => _PanelJornadaState();
}

class _PanelJornadaState extends State<_PanelJornada> {
  Stream<Ronda?>? _ronda;
  Stream<List<Partido>>? _partidos;
  Stream<List<Pick>>? _picks;
  Timer? _alCierre;

  /// Acción en curso (cerrar o resolver) o partido cuyo resultado se guarda.
  String? _ocupado;
  String? _error;

  int get _numero => widget.liga.jornadaActual;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ronda == null) _suscribir();
  }

  @override
  void dispose() {
    _alCierre?.cancel();
    super.dispose();
  }

  void _suscribir() {
    final repo = Dependencias.of(context).jornada;
    _ronda = repo.ronda(widget.liga.id, _numero);
    _partidos = repo.partidos(widget.liga.id, _numero);
    _picks = null;
  }

  /// Reconstruye justo al llegar el cierre, para habilitar "Cerrar jornada".
  void _programarCierre(Ronda r) {
    if (_alCierre != null) return;
    final falta = r.cierre.difference(DateTime.now());
    if (falta <= Duration.zero) return;
    _alCierre = Timer(falta + const Duration(seconds: 1), () {
      if (mounted) setState(() {});
    });
  }

  Future<void> _accion(String clave, Future<void> Function() op,
      {String? exito}) async {
    setState(() {
      _ocupado = clave;
      _error = null;
    });
    try {
      await op();
      if (mounted && exito != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(exito)));
      }
    } on ErrorApp catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted) setState(() => _error = MensajesError.generico);
    } finally {
      if (mounted) setState(() => _ocupado = null);
    }
  }

  Future<bool> _confirmar(String titulo, String texto, String boton) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(titulo),
          content: SingleChildScrollView(child: Text(texto)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(boton),
            ),
          ],
        ),
      ) ==
      true;

  Future<void> _cerrar() async {
    if (!await _confirmar(
      '¿Cerrar la jornada $_numero?',
      'Ya nadie podrá elegir ni cambiar su pick. Después podrás capturar '
          'los resultados.',
      'Cerrar jornada',
    )) {
      return;
    }
    if (!mounted) return;
    final admin = Dependencias.of(context).admin;
    await _accion('cerrar', () => admin.cerrarJornada(widget.liga.id, _numero),
        exito: 'Jornada cerrada.');
  }

  Future<void> _resultado(Partido p, Resultado r) async {
    if (p.resultado == r) return;
    if (r == Resultado.suspendido &&
        !await _confirmar(
          '¿Marcar como suspendido?',
          '${_nombre(p.local)} vs ${_nombre(p.visitante)}.\n\nQuien eligió '
              'uno de estos equipos no pierde vida y el equipo no cuenta como '
              'usado.\n\nNo se puede regresar a "sin resultado": solo podrás '
              'cambiarlo a un resultado real después de la hora del partido.',
          'Marcar suspendido',
        )) {
      return;
    }
    if (!mounted) return;
    final admin = Dependencias.of(context).admin;
    await _accion(
        p.id, () => admin.guardarResultado(widget.liga.id, _numero, p.id, r));
  }

  Future<void> _resolver(
      Ronda ronda, List<Partido> partidos, List<Pick> picks) async {
    // Vista previa con la misma lógica que usará la transacción.
    final List<String> lineas;
    try {
      final r = ResolucionJornada.resolver(
        ronda: ronda,
        liga: widget.liga,
        miembrosAlInicio: [
          for (final m in widget.miembros)
            if (ronda.vivosAlInicio.contains(m.uid)) m,
        ],
        picks: {for (final p in picks) p.uid: p},
        partidos: {for (final p in partidos) p.id: p},
      );
      lineas = ResolucionJornada.resumen(
          r, {for (final m in widget.miembros) m.uid: m.nombre});
    } on ErrorApp catch (e) {
      setState(() => _error = e.mensaje);
      return;
    }
    if (!await _confirmar(
      '¿Resolver la jornada $_numero?',
      '${lineas.join('\n')}\n\nEsto no se puede deshacer.',
      'Resolver',
    )) {
      return;
    }
    if (!mounted) return;
    final admin = Dependencias.of(context).admin;
    await _accion('resolver',
        () => admin.resolverJornada(widget.liga.id, _numero),
        exito: 'Jornada resuelta.');
  }

  void _abrirSiguiente(Ronda ronda) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => AbrirJornadaScreen(liga: widget.liga, anterior: ronda),
    ));
  }

  static String _nombre(String codigo) =>
      Equipos.porCodigo(codigo)?.nombre ?? codigo;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Ronda?>(
      stream: _ronda,
      builder: (context, sRonda) => StreamBuilder<List<Partido>>(
        stream: _partidos,
        builder: (context, sPartidos) {
          final error = sRonda.error ?? sPartidos.error;
          if (error != null) {
            return EstadoError(
              mensaje:
                  error is ErrorApp ? error.mensaje : MensajesError.generico,
              onReintentar: () => setState(_suscribir),
            );
          }
          if (sRonda.connectionState == ConnectionState.waiting ||
              !sPartidos.hasData) {
            return const EstadoCargando(mensaje: 'Cargando la jornada…');
          }
          final ronda = sRonda.data;
          if (ronda == null) {
            return EstadoError(
              mensaje: 'No encontramos la jornada $_numero.',
              onReintentar: () => setState(_suscribir),
            );
          }
          final ahora = DateTime.now();
          _programarCierre(ronda);
          // Los picks solo se pueden leer después del cierre (reglas).
          if (ronda.revelada(ahora)) {
            _picks ??= Dependencias.of(context)
                .jornada
                .picks(widget.liga.id, _numero);
          }
          return StreamBuilder<List<Pick>>(
            stream: _picks,
            builder: (context, sPicks) => _contenido(
              ronda,
              sPartidos.data!,
              sPicks.data,
              ahora,
            ),
          );
        },
      ),
    );
  }

  Widget _contenido(
    Ronda ronda,
    List<Partido> partidos,
    List<Pick>? picks,
    DateTime ahora,
  ) {
    final tema = Theme.of(context);
    final liga = widget.liga;
    final enCurso = liga.status == EstadoLiga.enCurso;
    final editable = enCurso && ronda.status != EstadoRonda.resuelta;
    final faltan = partidos.where((p) => p.resultado == null).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text(
          'Jornada ${ronda.numero} · J${ronda.jornadaPL} de la Premier',
          style: tema.textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        _Pasos(ronda: ronda, liga: liga, ahora: ahora, faltan: faltan),
        const SizedBox(height: 16),
        _accionPrincipal(ronda, partidos, picks, ahora, faltan),
        if (_error != null) ...[
          const SizedBox(height: 12),
          MensajeError(_error!),
        ],
        if (picks != null) ...[
          const SizedBox(height: 12),
          Text(
            '${picks.where((p) => ronda.vivosAlInicio.contains(p.uid)).length}'
            ' de ${ronda.vivosAlInicio.length} jugadores eligieron.',
            style: tema.textTheme.bodyMedium
                ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 20),
        Text('Partidos',
            style: tema.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        for (final p in partidos) ...[
          _PartidoAdmin(
            partido: p,
            editable: editable && _ocupado == null,
            // Abierta: solo se puede suspender. Cerrada: todo.
            soloSuspender: ronda.status == EstadoRonda.abierta,
            ahora: ahora,
            guardando: _ocupado == p.id,
            onResultado: (r) => _resultado(p, r),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _accionPrincipal(
    Ronda ronda,
    List<Partido> partidos,
    List<Pick>? picks,
    DateTime ahora,
    int faltan,
  ) {
    final liga = widget.liga;
    if (liga.status == EstadoLiga.finalizada) {
      final nombres = [
        for (final m in widget.miembros)
          if (liga.ganadores.contains(m.uid)) m.nombre,
      ];
      return _Tarjeta(
        icono: Icons.emoji_events,
        color: AppColores.dorado,
        texto: nombres.isEmpty
            ? 'La liga terminó sin ganador.'
            : 'La liga terminó. Ganador: ${nombres.join(', ')}.',
      );
    }
    switch (ronda.status) {
      case EstadoRonda.abierta:
        if (ahora.isBefore(ronda.cierre)) {
          final falta = ronda.cierre.difference(ahora);
          return _Tarjeta(
            icono: Icons.timer_outlined,
            texto: 'Los picks cierran en '
                '${LogicaJornada.cuentaRegresiva(falta)} '
                '(${Fechas.diaYHora(ronda.cierre)}). Podrás cerrar la jornada '
                'después. Si un partido se pospone, márcalo suspendido.',
          );
        }
        return _Tarjeta(
          icono: Icons.lock_clock,
          texto: 'Ya pasó la hora de cierre. Cierra la jornada para capturar '
              'los resultados.',
          accion: BotonConCarga(
            texto: 'Cerrar jornada',
            cargando: _ocupado == 'cerrar',
            onPressed: _ocupado == null ? _cerrar : null,
          ),
        );
      case EstadoRonda.cerrada:
        return _Tarjeta(
          icono: Icons.fact_check_outlined,
          texto: faltan == 0
              ? 'Todos los resultados están capturados.'
              : faltan == 1
                  ? 'Falta 1 resultado por capturar.'
                  : 'Faltan $faltan resultados por capturar.',
          accion: BotonConCarga(
            texto: 'Resolver jornada',
            cargando: _ocupado == 'resolver',
            onPressed: faltan == 0 && picks != null && _ocupado == null
                ? () => _resolver(ronda, partidos, picks)
                : null,
          ),
        );
      case EstadoRonda.resuelta:
        return _Tarjeta(
          icono: Icons.check_circle_outline,
          color: AppColores.primario,
          texto: 'Jornada resuelta. Captura los partidos de la siguiente '
              'jornada para que puedan elegir.',
          accion: FilledButton.icon(
            onPressed: () => _abrirSiguiente(ronda),
            icon: const Icon(Icons.add),
            label: Text('Abrir jornada ${ronda.numero + 1}'),
          ),
        );
    }
  }
}

// ---------------------------------------------------------------------------

/// Línea de pasos: Abierta → Cerrada → Resultados → Resuelta → Siguiente.
class _Pasos extends StatelessWidget {
  const _Pasos({
    required this.ronda,
    required this.liga,
    required this.ahora,
    required this.faltan,
  });

  final Ronda ronda;
  final Liga liga;
  final DateTime ahora;
  final int faltan;

  @override
  Widget build(BuildContext context) {
    const nombres = [
      'Abierta',
      'Cerrada',
      'Resultados',
      'Resuelta',
      'Siguiente',
    ];
    final actual = switch (ronda.status) {
      EstadoRonda.abierta => 0,
      EstadoRonda.cerrada => faltan == 0 ? 3 : 2,
      EstadoRonda.resuelta =>
        liga.status == EstadoLiga.finalizada ? 3 : 4,
    };
    final tema = Theme.of(context);
    return Semantics(
      label: 'Paso actual: ${nombres[actual]}',
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < nombres.length; i++) ...[
            Expanded(
              child: Column(
                children: [
                  Icon(
                    i < actual
                        ? Icons.check_circle
                        : i == actual
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                    size: 20,
                    color: i <= actual
                        ? AppColores.primario
                        : tema.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    nombres[i],
                    textAlign: TextAlign.center,
                    style: tema.textTheme.labelSmall?.copyWith(
                      fontWeight:
                          i == actual ? FontWeight.w800 : FontWeight.w500,
                      color: i == actual
                          ? tema.colorScheme.onSurface
                          : tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.icono,
    required this.texto,
    this.color,
    this.accion,
  });

  final IconData icono;
  final String texto;
  final Color? color;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = color ?? tema.colorScheme.onSurfaceVariant;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icono, color: c),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(texto, style: tema.textTheme.bodyLarge)),
              ],
            ),
            if (accion != null) ...[
              const SizedBox(height: 16),
              accion!,
            ],
          ],
        ),
      ),
    );
  }
}

class _PartidoAdmin extends StatelessWidget {
  const _PartidoAdmin({
    required this.partido,
    required this.editable,
    required this.soloSuspender,
    required this.ahora,
    required this.guardando,
    required this.onResultado,
  });

  final Partido partido;
  final bool editable;
  final bool soloSuspender;
  final DateTime ahora;
  final bool guardando;
  final ValueChanged<Resultado> onResultado;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final p = partido;
    final yaEmpezo = !ahora.isBefore(p.kickoff);
    final local = Equipos.porCodigo(p.local)?.nombre ?? p.local;
    final visitante = Equipos.porCodigo(p.visitante)?.nombre ?? p.visitante;

    // Las reglas solo aceptan un resultado real después del kickoff;
    // "suspendido" en cualquier momento.
    bool puede(Resultado r) =>
        editable &&
        (r == Resultado.suspendido || (!soloSuspender && yaEmpezo));

    final opciones = soloSuspender
        ? const [Resultado.suspendido]
        : const [
            Resultado.local,
            Resultado.empate,
            Resultado.visitante,
            Resultado.suspendido,
          ];
    String etiqueta(Resultado r) => switch (r) {
          Resultado.local => 'Gana $local',
          Resultado.visitante => 'Gana $visitante',
          Resultado.empate => 'Empate',
          Resultado.suspendido =>
            soloSuspender ? 'Marcar suspendido' : 'Suspendido',
        };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                EquipoChip.desdeCodigo(p.local),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text('vs'),
                ),
                EquipoChip.desdeCodigo(p.visitante),
                const Spacer(),
                if (guardando)
                  const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ),
            const SizedBox(height: 6),
            Text(Fechas.diaYHora(p.kickoff),
                style: tema.textTheme.bodySmall
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant)),
            if (p.resultado == Resultado.suspendido && soloSuspender) ...[
              const SizedBox(height: 8),
              const Text('Suspendido',
                  style: TextStyle(
                      color: AppColores.dorado, fontWeight: FontWeight.w800)),
            ] else if (editable || p.resultado != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final r in opciones)
                    ChoiceChip(
                      label: Text(etiqueta(r)),
                      selected: p.resultado == r,
                      showCheckmark: true,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: puede(r) ? (_) => onResultado(r) : null,
                    ),
                ],
              ),
              if (!soloSuspender && editable && !yaEmpezo) ...[
                const SizedBox(height: 6),
                Text(
                  'El resultado se puede capturar después de la hora del '
                  'partido.',
                  style: tema.textTheme.bodySmall
                      ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
