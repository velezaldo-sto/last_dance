import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../core/fechas.dart';
import '../../data/modelos.dart';
import '../ligas/captura_partidos.dart';

/// Abrir la siguiente jornada: mismo formulario que "Iniciar liga", con la
/// jornada de la Premier sugerida (anterior + 1) y sin permitir retroceder.
class AbrirJornadaScreen extends StatefulWidget {
  const AbrirJornadaScreen({
    super.key,
    required this.liga,
    required this.anterior,
  });

  final Liga liga;

  /// Jornada recién resuelta.
  final Ronda anterior;

  @override
  State<AbrirJornadaScreen> createState() => _AbrirJornadaScreenState();
}

class _AbrirJornadaScreenState extends State<AbrirJornadaScreen> {
  final _captura = GlobalKey<CapturaPartidosState>();
  bool _cargando = false;
  String? _error;

  int get _numero => widget.anterior.numero + 1;

  Future<void> _abrir() async {
    setState(() => _error = null);
    final datos = _captura.currentState!.validar();
    if (datos == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('¿Abrir la jornada $_numero?'),
        content: Text(
          'Jornada ${datos.jornadaPL} de la Premier con '
          '${datos.partidos.length} '
          '${datos.partidos.length == 1 ? 'partido' : 'partidos'}. '
          'Los picks cierran el ${Fechas.diaYHora(datos.cierre)}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Abrir jornada'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _cargando = true);
    try {
      await Dependencias.of(context).admin.abrirJornada(
            leagueId: widget.liga.id,
            numero: _numero,
            jornadaPL: datos.jornadaPL,
            partidos: datos.partidos,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Jornada $_numero abierta. Ya pueden elegir.')));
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
    final siguientePL = widget.anterior.jornadaPL + 1;
    return Scaffold(
      appBar: AppBar(title: Text('Abrir jornada $_numero')),
      body: SafeArea(
        child: CapturaPartidos(
          key: _captura,
          jornadaInicial: siguientePL,
          jornadaMinima: siguientePL,
          error: _error,
          ocupado: _cargando,
          textoBoton: 'Abrir jornada $_numero',
          onGuardar: _abrir,
        ),
      ),
    );
  }
}
