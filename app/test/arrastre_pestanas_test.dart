import 'package:coach/coach/estadisticas_bloque.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/tabs_flotantes.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Arrastre entre pestañas (Victor, 2026-12-15): el cambio sigue al dedo y no
/// espera a que se suelte, como la barra de abajo.
void main() {
  testWidgets('Arrastrar sobre las pestañas cambia de pestaña con el dedo abajo', (t) async {
    var indice = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: StatefulBuilder(
                builder: (context, setState) => TabsFlotantes(
                  ancho: true,
                  indice: indice,
                  alElegir: (i) => setState(() => indice = i),
                  tabs: const [
                    TabFlotante(icono: Symbols.calendar_month_rounded, texto: 'Calendario'),
                    TabFlotante(icono: Symbols.inbox, texto: 'Novedades'),
                    TabFlotante(icono: Symbols.checklist, texto: 'Tareas'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final zona = t.getRect(find.byType(TabsFlotantes));
    final gesto = await t.startGesture(Offset(zona.left + zona.width * 0.1, zona.center.dy));
    await gesto.moveBy(Offset(zona.width * 0.35, 0));
    await gesto.moveBy(Offset(zona.width * 0.2, 0));
    await t.pump();
    // El dedo todavía está abajo y la pestaña del medio ya quedó elegida
    // (Victor, 2026-12-15).
    expect(indice, 1);
    expect(t.widget<ItemPill>(find.byType(ItemPill).at(1)).activo, isTrue);
    await gesto.up();
    await t.pumpAndSettle();
    expect(indice, 1);
  });

  testWidgets('La zona de arrastre muestra la vecina y vuelve si se suelta antes del umbral', (t) async {
    var indice = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ZonaArrastrePestanas(
              indice: indice,
              cantidad: 3,
              alElegir: (i) => setState(() => indice = i),
              child: Center(child: Text('Vista $indice')),
            ),
          ),
        ),
      ),
    );
    await t.pump();
    final centro = t.getCenter(find.text('Vista 0'));
    final gesto = await t.startGesture(centro);
    await gesto.moveBy(const Offset(-30, 0));
    await gesto.moveBy(const Offset(-30, 0));
    await t.pump();
    // Al mover el dedo, la vecina ya asoma (Victor, 2026-12-15).
    expect(indice, 1);
    await gesto.moveBy(const Offset(30, 0));
    await gesto.moveBy(const Offset(30, 0));
    await t.pump();
    // Al volver el dedo, vuelve la pestaña de origen (Victor, 2026-12-15).
    expect(indice, 0);
    await gesto.moveBy(const Offset(-40, 0));
    await gesto.moveBy(const Offset(-40, 0));
    await t.pump();
    expect(indice, 1);
    await gesto.up();
    await t.pumpAndSettle();
    // Pasado el umbral, al soltar completa y se queda (Victor, 2026-12-15).
    expect(indice, 1);
    expect(find.text('Vista 1'), findsOneWidget);
  });

  testWidgets('El selector Yo / La liga cambia arrastrando el dedo', (t) async {
    ModoResumen.laLiga.value = false;
    addTearDown(() => ModoResumen.laLiga.value = false);
    final s = Sesion(Api());
    s.nombre = 'yo';
    s.esAdmin = true;
    s.datos = {'personalLiga': false};
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: Center(
            child: SizedBox(width: 320, child: SelectorResumen(sesion: s)),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final zona = t.getRect(find.byType(TabsFlotantes));
    final gesto = await t.startGesture(Offset(zona.left + zona.width * 0.1, zona.center.dy));
    await gesto.moveBy(Offset(zona.width * 0.4, 0));
    await gesto.moveBy(Offset(zona.width * 0.2, 0));
    await t.pump();
    expect(ModoResumen.laLiga.value, isTrue);
    await gesto.up();
    await t.pumpAndSettle();
    expect(ModoResumen.laLiga.value, isTrue);
  });
}
