import 'package:coach/core/tema.dart';
import 'package:coach/core/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Aviso pill de Pivot (Victor, 2026-12-16): arriba, uno a la vez, con error
/// legible y sin quedarse al cambiar de pantalla.
void main() {
  testWidgets('Toast: pill arriba, uno a la vez, se reemplaza y se va solo', (t) async {
    addTearDown(ocultarToast);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(onPressed: () => Avisos(context).mostrar('Guardado'), child: const Text('Uno')),
                TextButton(onPressed: () => Avisos(context).mostrar('Otro aviso'), child: const Text('Dos')),
              ],
            ),
          ),
        ),
      ),
    );

    await t.tap(find.text('Uno'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(find.text('Guardado'), findsOneWidget);
    expect(find.byIcon(Symbols.check_circle_rounded), findsOneWidget);
    final centro = t.getCenter(find.text('Guardado'));
    expect(centro.dy, lessThan(120), reason: 'el aviso va arriba de todo');
    expect((centro.dx - 400).abs(), lessThan(20), reason: 'el aviso va centrado');

    // Si llega otro, reemplaza al anterior: nunca hay dos a la vez.
    await t.tap(find.text('Dos'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(find.text('Guardado'), findsNothing);
    expect(find.text('Otro aviso'), findsOneWidget);

    // Dura unos dos segundos; el texto sigue a los 1,75 s y se va después.
    await t.pump(const Duration(milliseconds: 1500));
    expect(find.text('Otro aviso'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(find.text('Otro aviso'), findsNothing);
  });

  testWidgets('Toast: el error se lee con ícono y color de la paleta', (t) async {
    addTearDown(ocultarToast);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) =>
                TextButton(onPressed: () => Avisos(context).mostrar('No tienes permiso para guardar.', error: true), child: const Text('Error')),
          ),
        ),
      ),
    );

    await t.tap(find.text('Error'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(find.byIcon(Symbols.error_rounded), findsOneWidget);
    final texto = t.widget<Text>(find.text('No tienes permiso para guardar.'));
    expect(texto.style?.color, PivotPaleta.claro.marcaTexto);
    expect(find.text('Error'), findsOneWidget, reason: 'el botón de la pantalla sigue debajo');
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(find.text('No tienes permiso para guardar.'), findsNothing);
  });

  testWidgets('Toast: al cambiar de pantalla no queda en la siguiente', (t) async {
    addTearDown(ocultarToast);
    await t.pumpWidget(
      MaterialApp(
        navigatorObservers: [ObservadorToast()],
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () {
                Avisos(context).mostrar('Guardado');
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('Otra pantalla'))));
              },
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );

    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    expect(find.text('Otra pantalla'), findsOneWidget);
    expect(find.text('Guardado'), findsNothing);
  });
}
