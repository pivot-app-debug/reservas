import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:coach/ajustes/campos.dart';
import 'package:coach/core/ciudades.dart';
import 'package:coach/core/tema.dart';

/// Ciudades de la liga (Victor, 2026-12-15): lista por país, «Otra» y texto
/// libre cuando el país no tiene lista.
void main() {
  test('Cada país tiene sus ciudades, sin repetidas', () {
    expect(Ciudades.de('EC'), containsAll(<String>['Quito', 'Guayaquil', 'Cuenca']));
    expect(Ciudades.de('ec'), contains('Quito'));
    expect(Ciudades.hay('EC'), isTrue);
    expect(Ciudades.de('ZZ'), isEmpty);
    expect(Ciudades.hay('ZZ'), isFalse);
    for (final e in Ciudades.porPais.entries) {
      expect(e.value.toSet().length, e.value.length, reason: 'Sin ciudades repetidas en ${e.key}');
    }
  });

  Widget app(void Function(BuildContext) abrir) => MaterialApp(
    theme: construirTema(Brightness.light),
    home: Scaffold(
      body: Builder(
        builder: (c) => Center(
          child: TextButton(onPressed: () => abrir(c), child: const Text('Abrir')),
        ),
      ),
    ),
  );

  testWidgets('Ciudad: lista del país y «Otra» abre el texto libre', (tester) async {
    String? resultado;
    await tester.pumpWidget(
      app((c) async {
        resultado = await elegirCiudad(c, pais: 'EC', titulo: 'Ciudad de la liga');
      }),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Quito'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'cuenc');
    await tester.pumpAndSettle();
    expect(find.text('Cuenca'), findsOneWidget);
    expect(find.text('Quito'), findsNothing);
    expect(find.text('Otra'), findsOneWidget);

    await tester.tap(find.text('Otra'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Zaruma');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(resultado, 'Zaruma');
  });

  testWidgets('Ciudad: elegir una de la lista', (tester) async {
    String? resultado;
    await tester.pumpWidget(
      app((c) async {
        resultado = await elegirCiudad(c, pais: 'EC', titulo: 'Ciudad de la liga');
      }),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cuenca'));
    await tester.pumpAndSettle();
    expect(resultado, 'Cuenca');
  });

  testWidgets('Ciudad: país sin lista abre el texto libre', (tester) async {
    String? resultado;
    await tester.pumpWidget(
      app((c) async {
        resultado = await elegirCiudad(c, pais: 'ZZ', titulo: 'Ciudad de la liga');
      }),
    );
    await tester.tap(find.text('Abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Otra'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Zaruma');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await tester.pumpAndSettle();
    expect(resultado, 'Zaruma');
  });
}
