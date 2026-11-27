import 'package:flutter/material.dart';

import '../../app/dependencias.dart';
import '../../core/errores.dart';
import '../../data/modelos.dart';

/// Confirma y abandona una liga (regla 22). Se usa desde el Perfil y desde
/// el menú de la liga. Devuelve `true` si se abandonó.
Future<bool> confirmarYAbandonar(
  BuildContext context, {
  required Liga liga,
  required String uid,
}) async {
  final esAdmin = liga.esAdmin(uid);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('¿Abandonar "${liga.nombre}"?'),
      content: SingleChildScrollView(
        child: Text(
          'Quedarás eliminado y no podrás volver a unirte. Tu historial se '
          'conserva.'
          '${esAdmin ? '\n\nComo eres el admin, seguirás administrando la '
              'liga (cerrar, resolver y abrir jornadas), pero ya no jugarás.' : ''}'
          '\n\nEsto no se puede deshacer.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Abandonar'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await Dependencias.of(context).ligas.abandonar(
          leagueId: liga.id,
          uid: uid,
          jornada: liga.jornadaActual,
        );
    messenger.showSnackBar(
        SnackBar(content: Text('Abandonaste "${liga.nombre}".')));
    return true;
  } on ErrorApp catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.mensaje)));
  } catch (_) {
    messenger.showSnackBar(
        const SnackBar(content: Text(MensajesError.generico)));
  }
  return false;
}
