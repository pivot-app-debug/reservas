import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:coach/core/campo_busqueda.dart';
import 'package:coach/core/tema.dart';
import 'package:material_symbols_icons/symbols.dart';

/// El buscador compartido mide siempre lo mismo y la × borra (Victor, 2026-12-09).
void main() {
  Widget app(Widget child) => MaterialApp(
    theme: construirTema(Brightness.light),
    home: Scaffold(body: child),
  );

  testWidgets('CampoBusqueda y CampoBusquedaBarra miden el alto único (58 desde el 11/12, Victor: más grandes)', (tester) async {
    final a = TextEditingController();
    final b = TextEditingController();
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    await tester.pumpWidget(
      app(
        Column(
          children: [
            CampoBusqueda(controller: a),
            CampoBusquedaBarra(controller: b),
          ],
        ),
      ),
    );
    expect(tester.getSize(find.byType(CampoBusqueda).first).height, CampoBusqueda.alto);
    expect(tester.getSize(find.byType(CampoBusquedaBarra)).height, CampoBusqueda.alto);
  });

  testWidgets('La × aparece con texto y vacía el campo', (tester) async {
    final c = TextEditingController();
    addTearDown(c.dispose);
    final cambios = <String>[];
    var limpiezas = 0;
    await tester.pumpWidget(app(CampoBusqueda(controller: c, hint: 'Buscar', onChanged: cambios.add, onLimpiar: () => limpiezas++)));
    expect(find.byIcon(Symbols.close_rounded), findsNothing);
    // El texto y la lupa quedan centrados en el alto único.
    expect((tester.getCenter(find.text('Buscar')).dy - tester.getCenter(find.byType(CampoBusqueda)).dy).abs(), lessThan(1.5));
    expect((tester.getCenter(find.byIcon(Symbols.search_rounded)).dy - tester.getCenter(find.byType(CampoBusqueda)).dy).abs(), lessThan(1.5));
    await tester.enterText(find.byType(TextField), 'hola');
    await tester.pump();
    expect(find.byIcon(Symbols.close_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pump();
    expect(c.text, isEmpty);
    expect(cambios.last, isEmpty);
    expect(limpiezas, 1);
    expect(find.byIcon(Symbols.close_rounded), findsNothing);
  });
}
