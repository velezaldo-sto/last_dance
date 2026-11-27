import 'package:flutter/material.dart';

import '../../core/theme/colores.dart';
import '../../data/modelos.dart';
import '../../widgets/vidas_indicator.dart';

/// Liga finalizada: ganador o ganadores en dorado y el premio.
class ResultadoTab extends StatelessWidget {
  const ResultadoTab({
    super.key,
    required this.liga,
    required this.miembros,
    required this.uid,
    required this.onVerTabla,
    required this.onVerHistorial,
  });

  final Liga liga;
  final List<Miembro> miembros;
  final String uid;
  final VoidCallback onVerTabla;
  final VoidCallback onVerHistorial;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final ganadores = [
      for (final m in miembros)
        if (liga.ganadores.contains(m.uid)) m,
    ]..sort((a, b) => a.nombre.compareTo(b.nombre));
    final gane = liga.ganadores.contains(uid);

    final String titulo;
    if (ganadores.isEmpty) {
      titulo = 'La liga terminó sin ganador';
    } else if (ganadores.length == 1) {
      titulo = gane ? '¡Ganaste!' : '¡Ganó ${ganadores.single.nombre}!';
    } else {
      titulo = gane ? '¡Compartes el premio!' : 'Comparten el premio';
    }

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: Icon(
            ganadores.isEmpty ? Icons.flag_outlined : Icons.emoji_events,
            size: 96,
            color: ganadores.isEmpty
                ? AppColores.textoSecundario
                : AppColores.dorado,
          ),
        ),
        const SizedBox(height: 16),
        Semantics(
          header: true,
          child: Text(
            titulo,
            textAlign: TextAlign.center,
            style: tema.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: ganadores.isEmpty ? null : AppColores.dorado,
            ),
          ),
        ),
        if (ganadores.isEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Ningún jugador siguió vivo hasta el final.',
            textAlign: TextAlign.center,
            style: tema.textTheme.bodyLarge
                ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
          ),
        ],
        const SizedBox(height: 24),
        for (final g in ganadores)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppColores.dorado, width: 1.5),
            ),
            child: ListTile(
              leading: const Icon(Icons.emoji_events, color: AppColores.dorado),
              // Texto plano: nombres escritos por los usuarios (OWASP M4).
              title: Text(
                g.uid == uid ? '${g.nombre} (tú)' : g.nombre,
                style: tema.textTheme.titleMedium?.copyWith(
                    color: AppColores.dorado, fontWeight: FontWeight.w800),
              ),
              subtitle: const Text('Ganador'),
              trailing: VidasIndicator(
                vidas: g.vidas,
                revivido: g.revivido,
                tamano: 18,
              ),
            ),
          ),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            leading: const Icon(Icons.card_giftcard, color: AppColores.dorado),
            title: const Text('Premio'),
            subtitle: Text(
              liga.premio.isEmpty ? 'Sin premio' : liga.premio,
              style: tema.textTheme.bodyLarge,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Terminó en la jornada ${liga.jornadaActual}. El premio se maneja '
          'fuera de la app.',
          textAlign: TextAlign.center,
          style: tema.textTheme.bodySmall
              ?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onVerTabla,
                icon: const Icon(Icons.leaderboard_outlined),
                label: const Text('Tabla final'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onVerHistorial,
                icon: const Icon(Icons.history),
                label: const Text('Historial'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
