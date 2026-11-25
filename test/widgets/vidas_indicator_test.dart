import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/core/theme/app_theme.dart';
import 'package:last_dance/core/theme/colores.dart';
import 'package:last_dance/widgets/vidas_indicator.dart';

Widget _envolver(Widget hijo) => MaterialApp(
      theme: AppTheme.oscuro,
      home: Scaffold(body: Center(child: hijo)),
    );

List<Icon> _corazones(WidgetTester t) =>
    t.widgetList<Icon>(find.byType(Icon)).toList();

void main() {
  testWidgets('2 vidas: dos corazones verdes rellenos y el número',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_envolver(const VidasIndicator(vidas: 2)));
    final iconos = _corazones(tester);
    expect(iconos.map((i) => i.icon), [Icons.favorite, Icons.favorite]);
    expect(iconos.every((i) => i.color == AppColores.primario), isTrue);
    expect(find.text('2'), findsOneWidget);
    expect(find.bySemanticsLabel('2 vidas'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('1 vida: un corazón verde y uno gris de contorno',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_envolver(const VidasIndicator(vidas: 1)));
    final iconos = _corazones(tester);
    expect(iconos.map((i) => i.icon), [Icons.favorite, Icons.favorite_border]);
    expect(iconos.last.color, AppColores.gris);
    expect(find.bySemanticsLabel('1 vida'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('revivido: la vida activa es dorada y se anuncia',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
        _envolver(const VidasIndicator(vidas: 1, revivido: true)));
    expect(_corazones(tester).first.color, AppColores.dorado);
    expect(find.bySemanticsLabel('1 vida, revivida'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('valores fuera de rango se acotan', (tester) async {
    await tester.pumpWidget(_envolver(const VidasIndicator(vidas: 7)));
    expect(find.text('2'), findsOneWidget);
    await tester.pumpWidget(_envolver(const VidasIndicator(vidas: -1)));
    expect(find.text('0'), findsOneWidget);
  });
}
