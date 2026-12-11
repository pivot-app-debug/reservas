import 'package:coach/ajustes/componentes.dart';
import 'package:coach/core/banner_ayuda.dart';
import 'package:coach/core/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ninguna transparencia entre la página nueva y la pantalla: si hubiera un
/// fundido, se verían las dos pantallas a la vez (Victor, 2026-12-11).
void _sinFundido(WidgetTester t, Finder pagina) {
  for (final e in t.widgetList<FadeTransition>(find.ancestor(of: pagina, matching: find.byType(FadeTransition)))) {
    expect(e.opacity.value, 1.0, reason: 'la página nueva no debe fundirse con la anterior');
  }
  for (final e in t.widgetList<Opacity>(find.ancestor(of: pagina, matching: find.byType(Opacity)))) {
    expect(e.opacity, 1.0);
  }
}

Widget _pagina(String t) => Scaffold(body: Center(child: Text(t)));

void main() {
  for (final plataforma in [TargetPlatform.android, TargetPlatform.linux]) {
    testWidgets('a mitad de la transición la página nueva tapa a la anterior (${plataforma.name})', (t) async {
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          theme: construirTema(Brightness.dark).copyWith(platform: plataforma),
          home: _pagina('A'),
        ),
      );
      nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => _pagina('B')));
      await t.pump();
      await t.pump(const Duration(milliseconds: 170));
      expect(find.text('B'), findsOneWidget);
      _sinFundido(t, find.text('B'));
      // La página nueva tiene fondo opaco (FondoPivot).
      final fondos = t.widgetList<ColoredBox>(find.ancestor(of: find.text('B'), matching: find.byType(ColoredBox)));
      expect(fondos.any((c) => c.color.a == 1.0), isTrue);
      // Al volver, lo mismo al revés.
      await t.pumpAndSettle();
      nav.currentState!.pop();
      await t.pump();
      await t.pump(const Duration(milliseconds: 170));
      _sinFundido(t, find.text('B'));
      await t.pumpAndSettle();
      expect(find.text('B'), findsNothing);
    });
  }

  testWidgets('las subsecciones (SubAjustes.abrir) tampoco se funden', (t) async {
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: nav, theme: construirTema(Brightness.dark), home: _pagina('A')));
    SubAjustes.abrir<void>(nav.currentContext!, _pagina('Sub'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 170));
    _sinFundido(t, find.text('Sub'));
    final fondos = t.widgetList<ColoredBox>(find.ancestor(of: find.text('Sub'), matching: find.byType(ColoredBox)));
    expect(fondos.any((c) => c.color.a == 1.0), isTrue);
    await t.pumpAndSettle();
  });

  testWidgets('una tarjeta informativa oculta no vuelve a aparecer', (t) async {
    SharedPreferences.setMockInitialValues({});
    TarjetasOcultas.instancia.reiniciar();
    Widget pantalla() => MaterialApp(
      theme: construirTema(Brightness.light),
      home: const Scaffold(
        body: BannerAyuda(clave: 'ayuda.prueba', titulo: '¿Qué es esto?', texto: 'Explicación'),
      ),
    );
    await t.pumpWidget(pantalla());
    await t.pumpAndSettle();
    expect(find.text('¿Qué es esto?'), findsOneWidget);
    await t.tap(find.byIcon(Symbols.visibility_off_rounded));
    await t.pumpAndSettle();
    await t.tap(find.text('Ocultar'));
    await t.pumpAndSettle();
    expect(find.text('¿Qué es esto?'), findsNothing);
    // Se guardó en el teléfono.
    final pr = await SharedPreferences.getInstance();
    expect(pr.getStringList(TarjetasOcultas.clavePrefs), contains('ayuda.prueba'));
    // Como si se abriera la app de nuevo: se lee lo guardado y sigue oculta.
    TarjetasOcultas.instancia.reiniciar();
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(pantalla());
    await t.pumpAndSettle();
    expect(find.text('¿Qué es esto?'), findsNothing);
    // Restablecer la vuelve a mostrar.
    await TarjetasOcultas.instancia.restablecer();
    await t.pumpAndSettle();
    expect(find.text('¿Qué es esto?'), findsOneWidget);
  });
}
