import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../core/logger.dart';
import '../../core/validadores.dart';
import '../../widgets/formulario.dart';
import 'sala_liga_screen.dart';
import 'union.dart';

/// Crear liga: nombre y premio. Crea la liga + invitación y después inscribe
/// al admin como jugador.
class CrearLigaScreen extends StatefulWidget {
  const CrearLigaScreen({super.key, required this.uid});

  final String uid;

  /// Reintentos para inscribir al admin después de crear la liga.
  static const intentosUnirse = 3;

  @override
  State<CrearLigaScreen> createState() => _CrearLigaScreenState();
}

class _CrearLigaScreenState extends State<CrearLigaScreen> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _premio = TextEditingController();
  bool _cargando = false;
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    _premio.dispose();
    super.dispose();
  }

  Future<void> _crear() async {
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _cargando = true);
    final deps = Dependencias.of(context);
    try {
      final inv = await deps.ligas.crearLiga(
        uid: widget.uid,
        nombre: Validadores.limpiarNombre(_nombre.text),
        premio: _premio.text.trim(),
      );
      // La liga ya existe; ahora el admin se inscribe como jugador.
      ErrorApp? ultimo;
      for (var i = 1; i <= CrearLigaScreen.intentosUnirse; i++) {
        try {
          await unirseALiga(deps,
              uid: widget.uid, leagueId: inv.leagueId, codigo: inv.codigo);
          ultimo = null;
          break;
        } on ErrorApp catch (e) {
          ultimo = e;
          logDebug('Inscribir al admin, intento $i falló: ${e.codigo}');
          if (i < CrearLigaScreen.intentosUnirse) {
            await Future<void>.delayed(Duration(seconds: i));
          }
        }
      }
      if (!mounted) return;
      if (ultimo != null) {
        setState(() => _error = 'Tu liga se creó, pero no pudimos '
            'inscribirte. Regresa a Mis ligas y pulsa "Unirme a mi liga".');
        return;
      }
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) =>
            SalaLigaScreen(leagueId: inv.leagueId, uid: widget.uid),
      ));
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
    final tema = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Crear liga')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _nombre,
                  autofocus: true,
                  maxLength: Validadores.nombreMax,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  autovalidateMode: AutovalidateMode.onUnfocus,
                  validator: Validadores.nombreLiga,
                  decoration: const InputDecoration(
                    labelText: 'Nombre de la liga',
                    prefixIcon: Icon(Icons.shield_outlined),
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _premio,
                  maxLength: Validadores.premioMax,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                  autovalidateMode: AutovalidateMode.onUnfocus,
                  validator: Validadores.premio,
                  onFieldSubmitted: (_) => _crear(),
                  decoration: const InputDecoration(
                    labelText: 'Premio',
                    prefixIcon: Icon(Icons.emoji_events_outlined),
                    helperText: 'El premio se maneja fuera de la app; aquí '
                        'solo queda escrito.',
                    helperMaxLines: 2,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Al crearla quedas inscrito como jugador y como admin. Para '
                  'iniciar se necesitan al menos 6 jugadores.',
                  style: tema.textTheme.bodyMedium
                      ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 24),
                if (_error != null) ...[
                  MensajeError(_error!),
                  const SizedBox(height: 16),
                ],
                BotonConCarga(
                  texto: 'Crear liga',
                  cargando: _cargando,
                  onPressed: _crear,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
