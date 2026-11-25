import 'package:flutter/material.dart';

import '../data/equipos.dart';

/// Chip con los colores de un equipo. Se usa en todo lugar donde aparezca un
/// equipo: partidos, mi pick, picks revelados, equipos usados e historial.
///
/// Fondo = primario (ajustado a 4.5:1), texto = "texto sobre primario",
/// borde = secundario. El borde va siempre: en TOT y NEW evita que el chip
/// se pierda contra el fondo de la app.
class EquipoChip extends StatelessWidget {
  const EquipoChip({
    super.key,
    required this.equipo,
    this.mostrarNombre = false,
    this.grande = false,
  });

  /// Construye el chip a partir de un código que viene de Firestore.
  /// Si el código no está en el catálogo muestra un chip neutro "?"
  /// en lugar de fallar (OWASP M4).
  static Widget desdeCodigo(
    String? codigo, {
    Key? key,
    bool mostrarNombre = false,
    bool grande = false,
  }) {
    final equipo = Equipos.porCodigo(codigo);
    if (equipo == null) return _ChipDesconocido(key: key, grande: grande);
    return EquipoChip(
      key: key,
      equipo: equipo,
      mostrarNombre: mostrarNombre,
      grande: grande,
    );
  }

  final Equipo equipo;

  /// `false`: solo el código (ARS). `true`: código y nombre completo.
  final bool mostrarNombre;

  /// Versión más alta para "mi pick" y encabezados.
  final bool grande;

  @override
  Widget build(BuildContext context) {
    final estilo = (grande
            ? Theme.of(context).textTheme.titleMedium
            : Theme.of(context).textTheme.labelLarge)
        ?.copyWith(
      color: equipo.textoSobrePrimario,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.5,
    );
    final texto = mostrarNombre
        ? '${equipo.codigo} · ${equipo.nombre}'
        : equipo.codigo;

    return Semantics(
      label: equipo.nombre,
      excludeSemantics: true,
      child: Container(
        constraints: BoxConstraints(minHeight: grande ? 40 : 32),
        padding: EdgeInsets.symmetric(
          horizontal: grande ? 14 : 10,
          vertical: grande ? 8 : 6,
        ),
        decoration: BoxDecoration(
          color: equipo.fondoChip,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: equipo.secundario, width: 1.5),
        ),
        child: Text(
          texto,
          style: estilo,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

class _ChipDesconocido extends StatelessWidget {
  const _ChipDesconocido({super.key, required this.grande});

  final bool grande;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Equipo desconocido',
      excludeSemantics: true,
      child: Container(
        constraints: BoxConstraints(minHeight: grande ? 40 : 32),
        padding: EdgeInsets.symmetric(horizontal: grande ? 14 : 10, vertical: 6),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: scheme.outline, width: 1.5),
        ),
        child: Text(
          '?',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
      ),
    );
  }
}
