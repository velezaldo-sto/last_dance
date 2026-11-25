import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/core/theme/app_theme.dart';
import 'package:last_dance/data/equipos.dart';
import 'package:last_dance/widgets/equipo_chip.dart';

Widget _envolver(Widget hijo) => MaterialApp(
      theme: AppTheme.oscuro,
      home: Scaffold(body: Center(child: hijo)),
    );

void main() {
  testWidgets('muestra el código y anuncia el nombre', (tester) async {
    final handle = tester.ensureSemantics();
    await tester
        .pumpWidget(_envolver(EquipoChip(equipo: Equipos.porCodigo('TOT')!)));
    expect(find.text('TOT'), findsOneWidget);
    expect(find.bySemanticsLabel('Tottenham Hotspur'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('con mostrarNombre incluye el nombre completo', (tester) async {
    await tester.pumpWidget(_envolver(
      EquipoChip(equipo: Equipos.porCodigo('LIV')!, mostrarNombre: true),
    ));
    expect(find.text('LIV · Liverpool'), findsOneWidget);
  });

  testWidgets('fondo ajustado, texto sobre primario y borde secundario',
      (tester) async {
    final ars = Equipos.porCodigo('ARS')!;
    await tester.pumpWidget(_envolver(EquipoChip(equipo: ars)));
    final caja = tester.widget<Container>(
      find.descendant(
          of: find.byType(EquipoChip), matching: find.byType(Container)),
    );
    final deco = caja.decoration! as BoxDecoration;
    expect(deco.color, ars.fondoChip);
    expect((deco.border! as Border).top.color, ars.secundario);
    expect(tester.widget<Text>(find.text('ARS')).style?.color,
        ars.textoSobrePrimario);
  });

  testWidgets('un código desconocido muestra un chip neutro', (tester) async {
    await tester.pumpWidget(_envolver(EquipoChip.desdeCodigo('XYZ')));
    expect(find.text('?'), findsOneWidget);
  });
}
