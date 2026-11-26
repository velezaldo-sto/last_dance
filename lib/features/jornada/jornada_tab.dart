import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../core/fechas.dart';
import '../../core/theme/colores.dart';
import '../../data/equipos.dart';
import '../../data/modelos.dart';
import '../../logic/jornada.dart';
import '../../widgets/equipo_chip.dart';
import '../../widgets/estados.dart';
import '../../widgets/formulario.dart';
import '../../widgets/vidas_indicator.dart';
import 'picks_revelados_screen.dart';

/// Jornada actual: cuenta regresiva, mi pick, mis vidas, partidos y equipos
/// usados. Es la pantalla más importante de la app.
class JornadaTab extends StatefulWidget {
  const JornadaTab({
    super.key,
    required this.liga,
    required this.yo,
    required this.miembros,
  });

  final Liga liga;

  /// Mi lugar en la liga (`null` si no soy miembro, solo lectura).
  final Miembro? yo;
  final List<Miembro> miembros;

  @override
  State<JornadaTab> createState() => _JornadaTabState();
}

class _JornadaTabState extends State<JornadaTab> {
  Stream<Ronda?>? _ronda;
  Stream<List<Partido>>? _partidos;
  Stream<Pick?>? _miPick;

  /// Equipo que se está guardando en este momento.
  String? _guardando;

  /// Aviso del último intento de guardar: error o "sin conexión".
  ErrorApp? _aviso;

  int get _numero => widget.liga.jornadaActual;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ronda == null) _suscribir();
  }

  void _suscribir() {
    final repo = Dependencias.of(context).jornada;
    final id = widget.liga.id;
    _ronda = repo.ronda(id, _numero);
    _partidos = repo.partidos(id, _numero);
    final yo = widget.yo;
    _miPick = yo == null ? null : repo.miPick(id, _numero, yo.uid);
  }

  void _reintentar() => setState(_suscribir);

  Future<void> _elegir(Partido partido, String equipo, Pick? actual) async {
    if (actual?.equipo == equipo && actual?.pendiente == false) return;
    setState(() {
      _guardando = equipo;
      _aviso = null;
    });
    try {
      await Dependencias.of(context).jornada.guardarPick(
            leagueId: widget.liga.id,
            numero: _numero,
            uid: widget.yo!.uid,
            equipo: equipo,
            matchId: partido.id,
          );
    } on ErrorApp catch (e) {
      if (mounted) setState(() => _aviso = e);
    } catch (_) {
      if (mounted) {
        setState(() => _aviso = const ErrorApp(MensajesError.generico));
      }
    } finally {
      if (mounted) setState(() => _guardando = null);
    }
  }

  void _verPicks(Ronda ronda) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => PicksReveladosScreen(
        liga: widget.liga,
        numero: ronda.numero,
        miembros: widget.miembros,
        uid: widget.yo?.uid ?? '',
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Ronda?>(
      stream: _ronda,
      builder: (context, sRonda) {
        return StreamBuilder<List<Partido>>(
          stream: _partidos,
          builder: (context, sPartidos) {
            return StreamBuilder<Pick?>(
              stream: _miPick,
              builder: (context, sPick) {
                final error = sRonda.error ?? sPartidos.error ?? sPick.error;
                if (error != null) {
                  return EstadoError(
                    mensaje: error is ErrorApp
                        ? error.mensaje
                        : MensajesError.generico,
                    onReintentar: _reintentar,
                  );
                }
                final cargandoPick = _miPick != null &&
                    sPick.connectionState == ConnectionState.waiting;
                if (sRonda.connectionState == ConnectionState.waiting ||
                    !sPartidos.hasData ||
                    cargandoPick) {
                  return const EstadoCargando(
                      mensaje: 'Cargando la jornada…');
                }
                final ronda = sRonda.data;
                if (ronda == null) {
                  return EstadoError(
                    mensaje: 'No encontramos la jornada $_numero.',
                    onReintentar: _reintentar,
                  );
                }
                return _contenido(ronda, sPartidos.data!, sPick.data);
              },
            );
          },
        );
      },
    );
  }

  Widget _contenido(Ronda ronda, List<Partido> partidos, Pick? pick) {
    final tema = Theme.of(context);
    final liga = widget.liga;
    final yo = widget.yo;
    final ahora = DateTime.now();
    final puede = LogicaJornada.puedeElegir(
        liga: liga, ronda: ronda, yo: yo, ahora: ahora);
    final disponibles =
        yo == null ? <String>{} : LogicaJornada.disponibles(partidos, yo);
    Partido? partidoDe(String? id) {
      for (final p in partidos) {
        if (p.id == id) return p;
      }
      return null;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (liga.status == EstadoLiga.finalizada)
          _BannerFinalizada(liga: liga, miembros: widget.miembros),
        if (liga.fase == FaseLiga.final_ && liga.status == EstadoLiga.enCurso)
          const _BannerFaseFinal(),
        _Cabecera(
          ronda: ronda,
          activa: ronda.status == EstadoRonda.abierta,
          onCierre: () => setState(() {}),
        ),
        const SizedBox(height: 12),
        if (yo != null)
          _TarjetaMiPick(
            yo: yo,
            pick: pick,
            partido: partidoDe(pick?.matchId),
            puedeCambiar: puede,
            guardando: _guardando,
            aviso: _aviso,
          ),
        if (ronda.revelada(ahora)) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _verPicks(ronda),
            icon: const Icon(Icons.visibility_outlined),
            label: const Text('Ver picks revelados'),
          ),
        ],
        const SizedBox(height: 16),
        ..._avisosDeEstado(
            ronda, yo, puede, disponibles, pick, partidoDe(pick?.matchId)),
        Text(
          'Partidos',
          style:
              tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (partidos.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Esta jornada no tiene partidos.'),
          ),
        for (final p in partidos) ...[
          _FilaPartido(
            partido: p,
            yo: yo,
            miEquipo: pick?.equipo,
            puedeElegir: puede && _guardando == null,
            guardando: _guardando,
            onElegir: (equipo) => _elegir(p, equipo, pick),
          ),
          const SizedBox(height: 8),
        ],
        if (yo != null) ...[
          const SizedBox(height: 8),
          _EquiposUsados(yo: yo),
        ],
      ],
    );
  }

  List<Widget> _avisosDeEstado(
    Ronda ronda,
    Miembro? yo,
    bool puede,
    Set<String> disponibles,
    Pick? pick,
    Partido? partidoDelPick,
  ) {
    final avisos = <Widget>[];
    void agregar(IconData icono, String texto, {Color? color}) {
      avisos
        ..add(_Aviso(icono: icono, texto: texto, color: color))
        ..add(const SizedBox(height: 12));
    }

    if (yo != null && !yo.vivo) {
      agregar(
        Icons.block,
        yo.abandono
            ? 'Abandonaste esta liga. Puedes ver los partidos, pero ya no '
                'puedes elegir.'
            : 'Estás eliminado desde la jornada ${yo.eliminadoEn ?? '-'}. '
                'Puedes ver los partidos, pero ya no puedes elegir.',
      );
    } else if (puede && pick == null && disponibles.isEmpty) {
      // Sección 12: no le queda ningún equipo disponible que juegue.
      agregar(
        Icons.warning_amber_rounded,
        'Ninguno de tus equipos disponibles juega esta jornada. Por la regla '
        'del juego, perderás una vida al resolverse.',
        color: AppColores.dorado,
      );
    }
    if (pick != null &&
        partidoDelPick?.resultado == Resultado.suspendido &&
        ronda.status != EstadoRonda.resuelta) {
      // Regla 15: el partido de mi pick se suspendió.
      agregar(
        Icons.shield_outlined,
        puede
            ? 'Tu partido se suspendió. Si te quedas con este pick, no pierdes '
                'vida y el equipo no cuenta como usado. También puedes '
                'cambiarlo antes del cierre.'
            : 'Tu partido se suspendió: no pierdes vida y el equipo no cuenta '
                'como usado.',
        color: AppColores.dorado,
      );
    }
    if (ronda.status == EstadoRonda.cerrada) {
      agregar(Icons.hourglass_bottom,
          'Jornada cerrada. El admin está capturando los resultados.');
    } else if (ronda.status == EstadoRonda.resuelta &&
        widget.liga.status == EstadoLiga.enCurso) {
      agregar(Icons.check_circle_outline,
          'Jornada resuelta. Esperando a que el admin abra la jornada '
          '${ronda.numero + 1}.');
    }
    return avisos;
  }
}

// ---------------------------------------------------------------------------
// Piezas de la pantalla
// ---------------------------------------------------------------------------

class _Cabecera extends StatefulWidget {
  const _Cabecera({
    required this.ronda,
    required this.activa,
    required this.onCierre,
  });

  final Ronda ronda;

  /// `false` si la jornada ya no está abierta (cerrada o resuelta).
  final bool activa;

  /// Se llama una vez cuando la cuenta regresiva llega a cero.
  final VoidCallback onCierre;

  @override
  State<_Cabecera> createState() => _CabeceraState();
}

class _CabeceraState extends State<_Cabecera> {
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    _programar();
  }

  @override
  void didUpdateWidget(covariant _Cabecera old) {
    super.didUpdateWidget(old);
    if (old.ronda.cierre != widget.ronda.cierre ||
        old.activa != widget.activa) {
      _programar();
    }
  }

  void _programar() {
    _reloj?.cancel();
    if (!widget.activa || !DateTime.now().isBefore(widget.ronda.cierre)) {
      return;
    }
    _reloj = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (!DateTime.now().isBefore(widget.ronda.cierre)) {
        _reloj?.cancel();
        widget.onCierre();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final r = widget.ronda;
    final falta = r.cierre.difference(DateTime.now());
    final abierta = widget.activa && falta > Duration.zero;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Jornada ${r.numero} · J${r.jornadaPL} de la Premier',
              style: tema.textTheme.labelLarge
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 4),
            Semantics(
              label: abierta
                  ? LogicaJornada.cuentaRegresivaLarga(falta)
                  : 'Picks cerrados',
              excludeSemantics: true,
              child: Row(
                children: [
                  Icon(abierta ? Icons.timer_outlined : Icons.lock_outline,
                      color: abierta
                          ? AppColores.primario
                          : tema.colorScheme.onSurfaceVariant),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      abierta
                          ? 'Cierra en ${LogicaJornada.cuentaRegresiva(falta)}'
                          : 'Picks cerrados',
                      style: tema.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Cierre: ${Fechas.diaYHora(r.cierre)} (tu hora local)',
              style: tema.textTheme.bodySmall
                  ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _TarjetaMiPick extends StatelessWidget {
  const _TarjetaMiPick({
    required this.yo,
    required this.pick,
    required this.partido,
    required this.puedeCambiar,
    required this.guardando,
    required this.aviso,
  });

  final Miembro yo;
  final Pick? pick;
  final Partido? partido;
  final bool puedeCambiar;
  final String? guardando;
  final ErrorApp? aviso;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final p = pick;
    final equipo = Equipos.porCodigo(p?.equipo);
    final rival = p == null ? null : Equipos.porCodigo(partido?.rival(p.equipo));

    final Widget estado;
    if (guardando != null) {
      estado = const _EstadoGuardado(
          icono: Icons.cloud_upload_outlined, texto: 'Guardando…');
    } else if (p != null && p.pendiente) {
      estado = const _EstadoGuardado(
        icono: Icons.cloud_off,
        texto: 'Sin conexión: tu pick todavía NO está guardado.',
        color: AppColores.dorado,
      );
    } else if (p != null) {
      estado = const _EstadoGuardado(
        icono: Icons.cloud_done_outlined,
        texto: 'Guardado',
        color: AppColores.primario,
      );
    } else {
      estado = const SizedBox.shrink();
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Mi pick',
                      style: tema.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w800)),
                ),
                if (yo.vivo)
                  VidasIndicator(vidas: yo.vidas, revivido: yo.revivido)
                else
                  Text('Eliminado',
                      style: tema.textTheme.labelLarge?.copyWith(
                          color: tema.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 12),
            if (equipo == null)
              Text(
                yo.vivo
                    ? 'Todavía no eliges. Si no eliges antes del cierre, '
                        'pierdes una vida.'
                    : 'No tienes pick en esta jornada.',
                style: tema.textTheme.bodyLarge,
              )
            else ...[
              Row(
                children: [
                  EquipoChip(equipo: equipo, mostrarNombre: true, grande: true),
                ],
              ),
              if (rival != null && partido != null) ...[
                const SizedBox(height: 8),
                Text(
                  'vs ${rival.nombre} · ${Fechas.diaYHora(partido!.kickoff)}',
                  style: tema.textTheme.bodyMedium
                      ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
              ],
              if (puedeCambiar) ...[
                const SizedBox(height: 4),
                Text('Puedes cambiarlo hasta el cierre.',
                    style: tema.textTheme.bodyMedium),
              ],
            ],
            const SizedBox(height: 8),
            estado,
            if (aviso != null) ...[
              const SizedBox(height: 8),
              aviso!.codigo == 'timeout'
                  ? _Aviso(
                      icono: Icons.cloud_off,
                      texto: aviso!.mensaje,
                      color: AppColores.dorado)
                  : MensajeError(aviso!.mensaje),
            ],
          ],
        ),
      ),
    );
  }
}

class _EstadoGuardado extends StatelessWidget {
  const _EstadoGuardado({required this.icono, required this.texto, this.color});

  final IconData icono;
  final String texto;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Semantics(
      liveRegion: true,
      child: Row(
        children: [
          Icon(icono, size: 18, color: c),
          const SizedBox(width: 6),
          Expanded(
            child: Text(texto,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: c, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({required this.icono, required this.texto, this.color});

  final IconData icono;
  final String texto;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final c = color ?? tema.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tema.colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: c, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(texto, style: tema.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _BannerFaseFinal extends StatelessWidget {
  const _BannerFaseFinal();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(bottom: 12),
        child: _Aviso(
          icono: Icons.local_fire_department,
          texto: 'Fase final · los equipos usados se reiniciaron al entrar.',
          color: AppColores.dorado,
        ),
      );
}

class _BannerFinalizada extends StatelessWidget {
  const _BannerFinalizada({required this.liga, required this.miembros});

  final Liga liga;
  final List<Miembro> miembros;

  @override
  Widget build(BuildContext context) {
    final nombres = [
      for (final m in miembros)
        if (liga.ganadores.contains(m.uid)) m.nombre,
    ];
    final texto = nombres.isEmpty
        ? 'La liga terminó sin ganador.'
        : nombres.length == 1
            ? 'La liga terminó. Ganó ${nombres.first}.'
            : 'La liga terminó. Comparten el premio: ${nombres.join(', ')}.';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _Aviso(
        icono: Icons.emoji_events,
        texto: texto,
        color: AppColores.dorado,
      ),
    );
  }
}

class _FilaPartido extends StatelessWidget {
  const _FilaPartido({
    required this.partido,
    required this.yo,
    required this.miEquipo,
    required this.puedeElegir,
    required this.guardando,
    required this.onElegir,
  });

  final Partido partido;
  final Miembro? yo;
  final String? miEquipo;
  final bool puedeElegir;
  final String? guardando;
  final ValueChanged<String> onElegir;

  static String textoResultado(Partido p) => switch (p.resultado) {
        Resultado.local => 'Ganó ${Equipos.porCodigo(p.local)?.nombre ?? p.local}',
        Resultado.visitante =>
          'Ganó ${Equipos.porCodigo(p.visitante)?.nombre ?? p.visitante}',
        Resultado.empate => 'Empate',
        Resultado.suspendido => 'Suspendido',
        null => '',
      };

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final resultado = partido.resultado;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.schedule,
                    size: 16, color: tema.colorScheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(Fechas.diaYHora(partido.kickoff),
                      style: tema.textTheme.bodySmall?.copyWith(
                          color: tema.colorScheme.onSurfaceVariant)),
                ),
                if (resultado != null)
                  Text(textoResultado(partido),
                      style: tema.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: resultado == Resultado.suspendido
                              ? AppColores.dorado
                              : tema.colorScheme.onSurface)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: _boton(context, partido.local, 'Local')),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text('vs'),
                ),
                Expanded(child: _boton(context, partido.visitante, 'Visitante')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _boton(BuildContext context, String codigo, String lado) {
    final tema = Theme.of(context);
    final equipo = Equipos.porCodigo(codigo);
    final yo = this.yo;
    final motivo =
        yo == null ? null : LogicaJornada.motivoNoDisponible(codigo, partido, yo);
    final elegido = miEquipo == codigo;
    final habilitado = puedeElegir && motivo == null && !elegido;
    final cargando = guardando == codigo;
    final nombre = equipo?.nombre ?? codigo;

    return Semantics(
      button: true,
      enabled: habilitado,
      selected: elegido,
      label: [
        '$lado: $nombre',
        if (elegido) 'tu pick',
        ?motivo,
      ].join('. '),
      excludeSemantics: true,
      child: InkWell(
        onTap: habilitado ? () => onElegir(codigo) : null,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: elegido ? AppColores.primario : tema.colorScheme.outline,
              width: elegido ? 2.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Opacity(
                opacity: motivo == null ? 1 : 0.4,
                child: EquipoChip.desdeCodigo(codigo),
              ),
              const SizedBox(height: 4),
              if (cargando)
                const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
              else if (elegido)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check_circle,
                        size: 16, color: AppColores.primario),
                    const SizedBox(width: 4),
                    Text('Tu pick',
                        style: tema.textTheme.labelSmall?.copyWith(
                            color: AppColores.primario,
                            fontWeight: FontWeight.w800)),
                  ],
                )
              else if (motivo != null)
                Text(motivo,
                    textAlign: TextAlign.center,
                    style: tema.textTheme.labelSmall
                        ?.copyWith(color: tema.colorScheme.onSurfaceVariant))
              else
                Text(nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.labelSmall),
            ],
          ),
        ),
      ),
    );
  }
}

class _EquiposUsados extends StatelessWidget {
  const _EquiposUsados({required this.yo});

  final Miembro yo;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final usados = yo.equiposUsados;
    return Card(
      child: ExpansionTile(
        shape: const Border(),
        title: Text('Equipos usados',
            style: tema.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700)),
        subtitle: Text('Usaste ${usados.length} de ${Equipos.total}. Al '
            'usar los ${Equipos.total}, la lista se reinicia.'),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        expandedAlignment: Alignment.centerLeft,
        children: [
          if (usados.isEmpty)
            const Text('Todavía no usas ningún equipo.')
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final c in usados) EquipoChip.desdeCodigo(c)],
            ),
        ],
      ),
    );
  }
}
