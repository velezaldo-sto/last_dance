import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../data/modelos.dart';
import '../../logic/codigo_invitacion.dart';
import '../../widgets/formulario.dart';
import 'sala_liga_screen.dart';
import 'union.dart';

/// Unirme con código: busca la invitación, muestra "¿Unirte a {liga}?" y al
/// confirmar crea members/{miUid}.
class UnirmeScreen extends StatefulWidget {
  const UnirmeScreen({
    super.key,
    required this.uid,
    required this.misMembresias,
  });

  final String uid;

  /// Mis ligas actuales (leagueId → mi lugar), para avisar si ya estoy.
  final Map<String, Miembro> misMembresias;

  @override
  State<UnirmeScreen> createState() => _UnirmeScreenState();
}

class _UnirmeScreenState extends State<UnirmeScreen> {
  final _form = GlobalKey<FormState>();
  final _codigo = TextEditingController();
  bool _buscando = false;
  bool _uniendo = false;
  Invitacion? _encontrada;
  String? _error;

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  static String? _validar(String? v) {
    final c = CodigoInvitacion.normalizar(v ?? '');
    if (c.isEmpty) return 'Escribe el código.';
    if (!CodigoInvitacion.esValido(c)) {
      return 'El código tiene 6 letras o números.';
    }
    return null;
  }

  Future<void> _buscar() async {
    setState(() {
      _error = null;
      _encontrada = null;
    });
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _buscando = true);
    try {
      final inv = await Dependencias.of(context)
          .ligas
          .buscarInvitacion(CodigoInvitacion.normalizar(_codigo.text));
      if (!mounted) return;
      if (inv == null) {
        setState(() => _error = 'No encontramos una liga con ese código.');
        return;
      }
      final yo = widget.misMembresias[inv.leagueId];
      if (yo != null) {
        setState(() => _error = yo.abandono
            ? 'Abandonaste esta liga y ya no puedes volver.'
            : 'Ya estás en esta liga.');
        return;
      }
      setState(() => _encontrada = inv);
    } on ErrorApp catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted) setState(() => _error = MensajesError.generico);
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  Future<void> _unirme() async {
    final inv = _encontrada!;
    setState(() {
      _uniendo = true;
      _error = null;
    });
    try {
      await unirseALiga(Dependencias.of(context),
          uid: widget.uid, leagueId: inv.leagueId, codigo: inv.codigo);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => SalaLigaScreen(leagueId: inv.leagueId, uid: widget.uid),
      ));
    } on ErrorApp catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted) setState(() => _error = MensajesError.generico);
    } finally {
      if (mounted) setState(() => _uniendo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final inv = _encontrada;
    return Scaffold(
      appBar: AppBar(title: const Text('Unirme con código')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Escribe el código de 6 caracteres que te pasó el admin de '
                'la liga.',
                style: tema.textTheme.bodyLarge
                    ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 24),
              Form(
                key: _form,
                child: TextFormField(
                  controller: _codigo,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  maxLength: CodigoInvitacion.longitud,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: TextInputType.visiblePassword,
                  textInputAction: TextInputAction.search,
                  inputFormatters: [
                    TextInputFormatter.withFunction((anterior, nuevo) =>
                        nuevo.copyWith(text: nuevo.text.toUpperCase())),
                    FilteringTextInputFormatter.allow(RegExp('[A-Z0-9]')),
                  ],
                  style: tema.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: 8,
                  ),
                  validator: _validar,
                  onChanged: (_) {
                    if (_encontrada != null || _error != null) {
                      setState(() {
                        _encontrada = null;
                        _error = null;
                      });
                    }
                  },
                  onFieldSubmitted: (_) => _buscar(),
                  decoration: const InputDecoration(
                    labelText: 'Código',
                    counterText: '',
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (_error != null) ...[
                MensajeError(_error!),
                const SizedBox(height: 16),
              ],
              if (inv == null)
                BotonConCarga(
                  texto: 'Buscar liga',
                  cargando: _buscando,
                  onPressed: _buscar,
                )
              else
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text.rich(
                          TextSpan(children: [
                            const TextSpan(text: '¿Unirte a '),
                            TextSpan(
                              text: inv.leagueNombre,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800),
                            ),
                            const TextSpan(text: '?'),
                          ]),
                          textAlign: TextAlign.center,
                          style: tema.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Empiezas con 2 vidas.',
                          textAlign: TextAlign.center,
                          style: tema.textTheme.bodyMedium?.copyWith(
                              color: tema.colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 20),
                        BotonConCarga(
                          texto: 'Unirme',
                          cargando: _uniendo,
                          onPressed: _unirme,
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: _uniendo
                              ? null
                              : () => setState(() => _encontrada = null),
                          child: const Text('Cancelar'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
