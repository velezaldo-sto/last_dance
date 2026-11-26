import 'package:flutter/material.dart';

import '../data/equipos.dart';
import 'equipo_chip.dart';

/// Hoja inferior para elegir un equipo del catálogo (nunca texto libre).
///
/// [deshabilitados] mapea código → motivo; esos equipos se ven pero no se
/// pueden elegir, y el motivo se muestra debajo.
Future<String?> elegirEquipo(
  BuildContext context, {
  required String titulo,
  Map<String, String> deshabilitados = const {},
  String? seleccionado,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainer,
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              titulo,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: scroll,
              itemCount: Equipos.todos.length,
              itemBuilder: (context, i) {
                final e = Equipos.todos[i];
                final motivo = deshabilitados[e.codigo];
                final tema = Theme.of(context);
                return ListTile(
                  enabled: motivo == null,
                  selected: e.codigo == seleccionado,
                  leading: Opacity(
                    opacity: motivo == null ? 1 : 0.45,
                    child: SizedBox(width: 64, child: EquipoChip(equipo: e)),
                  ),
                  title: Text(e.nombre),
                  subtitle: motivo == null
                      ? null
                      : Text(
                          motivo,
                          style: tema.textTheme.bodySmall?.copyWith(
                              color: tema.colorScheme.onSurfaceVariant),
                        ),
                  trailing: e.codigo == seleccionado
                      ? Icon(Icons.check, color: tema.colorScheme.primary)
                      : null,
                  onTap: motivo == null
                      ? () => Navigator.of(context).pop(e.codigo)
                      : null,
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
