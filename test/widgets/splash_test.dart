import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_dance/app/app.dart';

void main() {
  testWidgets('muestra el logo y un indicador mientras inicializa',
      (tester) async {
    final completer = Completer<void>();
    await tester.pumpWidget(LastDanceApp(inicializar: () => completer.future));
    expect(find.byType(Image), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    completer.complete();
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('los textos de Material están en español de México',
      (tester) async {
    await tester.pumpWidget(LastDanceApp(inicializar: () async {}));
    await tester.pumpAndSettle();
    final contexto = tester.element(find.byType(Scaffold));
    expect(Localizations.localeOf(contexto).toString(), 'es_MX');
    expect(MaterialLocalizations.of(contexto).cancelButtonLabel, 'Cancelar');
  });

  testWidgets('si falla la inicialización ofrece reintentar', (tester) async {
    var intentos = 0;
    Future<void> init() async {
      intentos++;
      if (intentos == 1) throw Exception('sin red');
    }

    await tester.pumpWidget(LastDanceApp(inicializar: init));
    await tester.pumpAndSettle();
    expect(find.text('Reintentar'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(intentos, 2);
    expect(find.text('Reintentar'), findsNothing);
  });
}
