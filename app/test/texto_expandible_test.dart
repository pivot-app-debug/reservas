import 'package:coach/core/texto_expandible.dart';
import 'package:coach/core/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';

/// TextoExpandible (Victor, 2026-12-17): corta los textos de reglas largos y
/// los abre con Ver más o los cierra con Ver menos, sin cambiar de pantalla.
void main() {
  Future<void> montar(WidgetTester t, String texto) async {
    t.view.physicalSize = const Size(240, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: TextoExpandible(texto: texto, maxLineas: 3),
          ),
        ),
      ),
    );
  }

  testWidgets('un texto corto se ve completo y no muestra botón', (t) async {
    await montar(t, 'Texto corto.');
    expect(find.text('Texto corto.'), findsOneWidget);
    expect(find.text('Ver más'), findsNothing);
    expect(find.text('Ver menos'), findsNothing);
  });

  testWidgets('un texto largo se corta, se abre con Ver más y se cierra con Ver menos', (t) async {
    const largo =
        'Esta regla tiene un texto largo que ocupa varias líneas en la tarjeta. '
        'Se corta para que la tarjeta no crezca demasiado y se abre solo cuando alguien la quiere leer completa. '
        'Al abrirla el botón cambia a Ver menos y el chevron gira hacia arriba. '
        'Al cerrarla vuelve a quedar corta y el chevron apunta hacia abajo.';
    await montar(t, largo);

    expect(t.widget<Text>(find.text(largo)).maxLines, 3);
    expect(t.widget<AnimatedRotation>(find.widgetWithIcon(AnimatedRotation, Symbols.expand_more_rounded)).turns, 0);
    await t.tap(find.text('Ver más'));
    await t.pumpAndSettle();

    expect(t.widget<Text>(find.text(largo)).maxLines, isNull);
    expect(find.text('Ver menos'), findsOneWidget);
    expect(t.widget<AnimatedRotation>(find.widgetWithIcon(AnimatedRotation, Symbols.expand_more_rounded)).turns, 0.5);

    await t.tap(find.text('Ver menos'));
    await t.pumpAndSettle();
    expect(t.widget<Text>(find.text(largo)).maxLines, 3);
    expect(find.text('Ver más'), findsOneWidget);
    expect(t.widget<AnimatedRotation>(find.widgetWithIcon(AnimatedRotation, Symbols.expand_more_rounded)).turns, 0);
    expect(t.takeException(), isNull);
  });
}
