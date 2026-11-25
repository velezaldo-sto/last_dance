import 'package:flutter/material.dart';

import '../core/theme/colores.dart';

/// Vidas del jugador como corazones + número.
///
/// - Verde y relleno: vida activa.
/// - Dorado y relleno: vida de revivida ("last dance").
/// - Gris y solo contorno: vida perdida.
///
/// El estado no depende solo del color: cambia la forma del corazón y se
/// muestra el número, y el lector de pantalla anuncia "N vidas".
class VidasIndicator extends StatelessWidget {
  const VidasIndicator({
    super.key,
    required this.vidas,
    this.revivido = false,
    this.maximo = 2,
    this.tamano = 22,
    this.mostrarNumero = true,
  }) : assert(maximo > 0);

  final int vidas;

  /// Si es `true`, las vidas activas se pintan en dorado.
  final bool revivido;
  final int maximo;
  final double tamano;
  final bool mostrarNumero;

  static String etiqueta(int vidas) => vidas == 1 ? '1 vida' : '$vidas vidas';

  @override
  Widget build(BuildContext context) {
    // Datos de Firestore: se acotan para no dibujar valores imposibles.
    final activas = vidas.clamp(0, maximo);
    final colorActivo = revivido ? AppColores.dorado : AppColores.primario;
    final semantica = revivido
        ? '${etiqueta(activas)}, revivida'
        : etiqueta(activas);

    return Semantics(
      label: semantica,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < maximo; i++)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: Icon(
                i < activas ? Icons.favorite : Icons.favorite_border,
                size: tamano,
                color: i < activas ? colorActivo : AppColores.gris,
              ),
            ),
          if (mostrarNumero) ...[
            const SizedBox(width: 4),
            Text(
              '$activas',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: activas > 0 ? colorActivo : AppColores.textoSecundario,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}
