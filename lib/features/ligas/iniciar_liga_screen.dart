import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../core/fechas.dart';
import '../../data/modelos.dart';
import 'captura_partidos.dart';

/// Iniciar liga (solo el admin): jornada de la Premier y partidos de la
/// jornada 1. Todo se guarda en un batch junto con el cambio de estado.
class IniciarLigaScreen extends StatefulWidget {
  const IniciarLigaScreen({
    super.key,
    required this.liga,
    required this.jugadores,
  });

  final Liga liga;

  /// Jugadores vivos que se ven en la sala al momento de abrir esta pantalla.
  final List<Miembro> jugadores;

  @override
  State<IniciarLigaScreen> createState() => _IniciarLigaScreenState();
}

class _IniciarLigaScreenState extends State<IniciarLigaScreen> {
  final _captura = GlobalKey<CapturaPartidosState>();
  bool _cargando = false;
  String? _error;

  Future<bool> _confirmar(int jornadaPL, DateTime cierre) async {
    final nombres = widget.jugadores.map((m) => m.nombre).join(', ');
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Iniciar la liga?'),
        content: SingleChildScrollView(
          child: Text(
            'Ya no se podrán unir más jugadores.\n\n'
            'Se inicia con ${widget.jugadores.length} jugadores: $nombres.\n\n'
            'Jornada $jornadaPL de la Premier. Los picks cierran el '
            '${Fechas.diaYHora(cierre)}.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Iniciar liga'),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _iniciar() async {
    setState(() => _error = null);
    final captura = _captura.currentState!;
    final datos = captura.validar();
    if (datos == null) return;
    if (!await _confirmar(datos.jornadaPL, datos.cierre)) return;
    if (!mounted) return;
    setState(() => _cargando = true);
    try {
      await Dependencias.of(context).ligas.iniciarLiga(
            leagueId: widget.liga.id,
            jornadaPL: datos.jornadaPL,
            partidos: datos.partidos,
            jugadoresEsperados: widget.jugadores.map((m) => m.uid).toSet(),
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('¡La liga empezó! Ya pueden elegir.')),
      );
      Navigator.of(context).pop();
    } on ErrorApp catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted) setState(() => _error = MensajesError.generico);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Iniciar liga')),
      body: SafeArea(
        child: CapturaPartidos(
          key: _captura,
          error: _error,
          ocupado: _cargando,
          textoBoton: 'Iniciar liga',
          onGuardar: _iniciar,
        ),
      ),
    );
  }
}
