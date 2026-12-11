import 'package:coach/core/banner_ayuda.dart';
import 'package:coach/core/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tarjeta informativa (Victor, 2026-12-11): al cerrarla el texto se va con
/// fundido y plegándose, no desaparece de golpe.
void main() {
  testWidgets('BannerAyuda: al cerrar el texto se desvanece, no se corta', (t) async {
    SharedPreferences.setMockInitialValues({});
    TarjetasOcultas.instancia.reiniciar();
    addTearDown(TarjetasOcultas.instancia.reiniciar);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: BannerAyuda(titulo: '¿Qué es esto?', texto: 'Explicación larga de la tarjeta.'),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Explicación larga de la tarjeta.'), findsNothing);

    // Abrir: el texto entra con el mismo movimiento.
    await t.tap(find.text('¿Qué es esto?'));
    await t.pumpAndSettle();
    expect(find.text('Explicación larga de la tarjeta.'), findsOneWidget);

    // Cerrar: a mitad del movimiento el texto sigue dibujado, con menos
    // opacidad; recién al terminar se quita.
    await t.tap(find.text('¿Qué es esto?'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Explicación larga de la tarjeta.'), findsOneWidget);
    final opacidades = [
      for (final f in t.widgetList<FadeTransition>(find.ancestor(of: find.text('Explicación larga de la tarjeta.'), matching: find.byType(FadeTransition))))
        f.opacity.value,
    ];
    expect(opacidades, isNotEmpty);
    expect(opacidades.any((o) => o < 1), isTrue, reason: 'el texto debe estar saliendo con fundido');

    await t.pumpAndSettle();
    expect(find.text('Explicación larga de la tarjeta.'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
