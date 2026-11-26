import 'package:flutter/material.dart';

import '../core/theme/colores.dart';
import '../data/modelos.dart';

/// Etiqueta con ícono y texto del estado de la liga (nunca solo color).
class EstadoLigaEtiqueta extends StatelessWidget {
  const EstadoLigaEtiqueta({super.key, required this.liga});

  final Liga liga;

  static String texto(Liga liga) => switch (liga.status) {
        EstadoLiga.inscripcion => 'Inscripción abierta',
        EstadoLiga.enCurso => liga.fase == FaseLiga.final_
            ? 'En curso · Jornada ${liga.jornadaActual} · Fase final'
            : 'En curso · Jornada ${liga.jornadaActual}',
        EstadoLiga.finalizada => 'Finalizada',
      };

  @override
  Widget build(BuildContext context) {
    final (icono, color) = switch (liga.status) {
      EstadoLiga.inscripcion => (Icons.how_to_reg_outlined, AppColores.textoSecundario),
      EstadoLiga.enCurso => (Icons.sports_soccer, AppColores.primario),
      EstadoLiga.finalizada => (Icons.emoji_events_outlined, AppColores.dorado),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icono, size: 16, color: color),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            texto(liga),
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
