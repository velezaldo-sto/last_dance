import 'package:flutter/material.dart';

import '../../core/fechas.dart';
import '../../data/equipos.dart';
import '../../logic/partidos.dart';
import '../../widgets/equipo_chip.dart';
import '../../widgets/formulario.dart';
import '../../widgets/selector_equipo.dart';

/// Datos de una jornada capturada y válida.
typedef JornadaCapturada = ({
  int jornadaPL,
  List<PartidoBorrador> partidos,
  DateTime cierre,
});

/// Formulario para capturar la jornada de la Premier y sus partidos.
///
/// Se usa al iniciar la liga y (fase 5) al abrir cada jornada siguiente.
/// Los partidos se eligen del catálogo, la hora se elige en hora local y se
/// guarda en UTC, y el cierre es el kickoff más temprano.
class CapturaPartidos extends StatefulWidget {
  const CapturaPartidos({
    super.key,
    required this.textoBoton,
    required this.onGuardar,
    this.jornadaInicial,
    this.jornadaMinima = 1,
    this.error,
    this.ocupado = false,
  });

  final String textoBoton;
  final VoidCallback onGuardar;

  /// Jornada de la Premier sugerida (por ejemplo, la anterior + 1).
  final int? jornadaInicial;

  /// La jornada de la Premier no puede ser menor (la Premier solo avanza):
  /// al abrir la siguiente jornada es la anterior + 1.
  final int jornadaMinima;
  final String? error;
  final bool ocupado;

  @override
  State<CapturaPartidos> createState() => CapturaPartidosState();
}

class CapturaPartidosState extends State<CapturaPartidos> {
  int? _jornadaPL;
  final List<PartidoBorrador> _partidos = [const PartidoBorrador()];
  bool _intentado = false;
  String? _errorJornada;

  @override
  void initState() {
    super.initState();
    final inicial = widget.jornadaInicial;
    _jornadaPL = inicial != null &&
            inicial >= widget.jornadaMinima &&
            inicial <= 38
        ? inicial
        : null;
  }

  /// Valida todo. Si es válido devuelve los datos; si no, muestra los errores
  /// y devuelve `null`.
  JornadaCapturada? validar() {
    setState(() => _intentado = true);
    final jornada = _jornadaPL;
    _errorJornada =
        jornada == null ? 'Elige la jornada de la Premier.' : null;
    final general = ValidacionPartidos.errorGeneral(_partidos);
    final errores =
        ValidacionPartidos.errores(_partidos, ahora: DateTime.now());
    if (jornada == null || general != null || errores.isNotEmpty) return null;
    return (
      jornadaPL: jornada,
      partidos: List.unmodifiable(_partidos),
      cierre: ValidacionPartidos.cierre(_partidos)!,
    );
  }

  Future<void> _elegirEquipo(int i, {required bool local}) async {
    final p = _partidos[i];
    final ocupados = ValidacionPartidos.equiposOcupados(_partidos, excepto: i);
    final otro = local ? p.visitante : p.local;
    final deshabilitados = <String, String>{
      for (final c in ocupados) c: 'Ya juega en otro partido de la jornada',
      ?otro: 'Es el otro equipo de este partido',
    };
    final codigo = await elegirEquipo(
      context,
      titulo: local ? 'Equipo local' : 'Equipo visitante',
      deshabilitados: deshabilitados,
      seleccionado: local ? p.local : p.visitante,
    );
    if (codigo == null || !mounted) return;
    setState(() => _partidos[i] =
        local ? p.copyWith(local: codigo) : p.copyWith(visitante: codigo));
  }

  Future<void> _elegirHora(int i) async {
    final p = _partidos[i];
    final ahora = DateTime.now();
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final inicial = p.kickoff ?? ahora.add(const Duration(days: 1));
    final dia = await showDatePicker(
      context: context,
      initialDate: inicial.isBefore(hoy) ? hoy : inicial,
      firstDate: hoy,
      lastDate: hoy.add(const Duration(days: 365)),
      helpText: 'Fecha del partido',
    );
    if (dia == null || !mounted) return;
    final hora = await showTimePicker(
      context: context,
      initialTime: p.kickoff != null
          ? TimeOfDay.fromDateTime(p.kickoff!)
          : const TimeOfDay(hour: 9, minute: 0),
      helpText: 'Hora del partido (tu hora local)',
    );
    if (hora == null || !mounted) return;
    setState(() => _partidos[i] = p.copyWith(
          kickoff:
              DateTime(dia.year, dia.month, dia.day, hora.hour, hora.minute),
        ));
  }

  void _agregar() => setState(() => _partidos.add(const PartidoBorrador()));

  void _quitar(int i) => setState(() => _partidos.removeAt(i));

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final errores = _intentado
        ? ValidacionPartidos.errores(_partidos, ahora: DateTime.now())
        : const <int, String>{};
    final general =
        _intentado ? ValidacionPartidos.errorGeneral(_partidos) : null;
    final cierre = ValidacionPartidos.cierre(_partidos);
    final lleno = _partidos.length >= ValidacionPartidos.maxPartidos;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<int>(
                initialValue: _jornadaPL,
                decoration: InputDecoration(
                  labelText: 'Jornada de la Premier',
                  helperText: widget.jornadaMinima > 1
                      ? 'La jornada real de la Premier (de '
                          '${widget.jornadaMinima} a 38). Con la 38 termina '
                          'la temporada.'
                      : 'La jornada real (1 a 38). Con la 38 termina '
                          'la temporada.',
                  helperMaxLines: 2,
                  errorText: _errorJornada,
                  prefixIcon: const Icon(Icons.event_note_outlined),
                ),
                items: [
                  for (var j = widget.jornadaMinima; j <= 38; j++)
                    DropdownMenuItem(value: j, child: Text('Jornada $j')),
                ],
                onChanged: widget.ocupado
                    ? null
                    : (v) => setState(() {
                          _jornadaPL = v;
                          _errorJornada = null;
                        }),
              ),
              const SizedBox(height: 24),
              Text(
                'Partidos (${_partidos.length} de '
                '${ValidacionPartidos.maxPartidos})',
                style: tema.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < _partidos.length; i++) ...[
                _FilaPartido(
                  numero: i + 1,
                  partido: _partidos[i],
                  error: errores[i],
                  habilitado: !widget.ocupado,
                  onLocal: () => _elegirEquipo(i, local: true),
                  onVisitante: () => _elegirEquipo(i, local: false),
                  onHora: () => _elegirHora(i),
                  onQuitar: _partidos.length > 1 ? () => _quitar(i) : null,
                ),
                const SizedBox(height: 12),
              ],
              OutlinedButton.icon(
                onPressed: lleno || widget.ocupado ? null : _agregar,
                icon: const Icon(Icons.add),
                label: Text(lleno
                    ? 'Máximo ${ValidacionPartidos.maxPartidos} partidos'
                    : 'Agregar partido'),
              ),
              if (general != null) ...[
                const SizedBox(height: 16),
                MensajeError(general),
              ],
            ],
          ),
        ),
        // Resumen fijo: el cierre de picks se calcula solo.
        Material(
          color: tema.colorScheme.surfaceContainer,
          child: SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.lock_clock,
                        size: 20, color: tema.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        cierre == null
                            ? 'Cierre de picks: elige la hora de los partidos.'
                            : 'Cierre de picks: ${Fechas.diaYHora(cierre)} '
                                '(el primer partido)',
                        style: tema.textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (widget.error != null) ...[
                  MensajeError(widget.error!),
                  const SizedBox(height: 12),
                ],
                BotonConCarga(
                  texto: widget.textoBoton,
                  cargando: widget.ocupado,
                  onPressed: widget.onGuardar,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _FilaPartido extends StatelessWidget {
  const _FilaPartido({
    required this.numero,
    required this.partido,
    required this.error,
    required this.habilitado,
    required this.onLocal,
    required this.onVisitante,
    required this.onHora,
    required this.onQuitar,
  });

  final int numero;
  final PartidoBorrador partido;
  final String? error;
  final bool habilitado;
  final VoidCallback onLocal;
  final VoidCallback onVisitante;
  final VoidCallback onHora;
  final VoidCallback? onQuitar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      shape: error == null
          ? null
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: tema.colorScheme.error),
            ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Partido $numero',
                      style: tema.textTheme.labelLarge?.copyWith(
                          color: tema.colorScheme.onSurfaceVariant)),
                ),
                if (onQuitar != null)
                  IconButton(
                    tooltip: 'Quitar partido $numero',
                    onPressed: habilitado ? onQuitar : null,
                    icon: const Icon(Icons.delete_outline),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Row(
                children: [
                  Expanded(
                    child: _BotonEquipo(
                      etiqueta: 'Local',
                      codigo: partido.local,
                      onTap: habilitado ? onLocal : null,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('vs'),
                  ),
                  Expanded(
                    child: _BotonEquipo(
                      etiqueta: 'Visitante',
                      codigo: partido.visitante,
                      onTap: habilitado ? onVisitante : null,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: OutlinedButton.icon(
                onPressed: habilitado ? onHora : null,
                icon: const Icon(Icons.schedule),
                label: Text(partido.kickoff == null
                    ? 'Elegir fecha y hora'
                    : Fechas.diaYHora(partido.kickoff!)),
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(error!,
                    style: tema.textTheme.bodySmall
                        ?.copyWith(color: tema.colorScheme.error)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BotonEquipo extends StatelessWidget {
  const _BotonEquipo({
    required this.etiqueta,
    required this.codigo,
    required this.onTap,
  });

  final String etiqueta;
  final String? codigo;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final equipo = Equipos.porCodigo(codigo);
    return Semantics(
      button: true,
      label: equipo == null
          ? 'Elegir equipo $etiqueta'
          : '$etiqueta: ${equipo.nombre}. Cambiar',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Center(
            child: equipo == null
                ? Text('Elegir ${etiqueta.toLowerCase()}',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.primary))
                : EquipoChip(equipo: equipo, mostrarNombre: false),
          ),
        ),
      ),
    );
  }
}
