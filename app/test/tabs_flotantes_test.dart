import 'package:coach/core/flotante.dart';
import 'package:coach/core/tabs_flotantes.dart';
import 'package:coach/core/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Barra de Liga como está hoy (Victor, 2026-12-12): la pestaña elegida con el
/// nombre de lo que estás viendo (nombre, número y flecha), la otra pestaña,
/// Filtros y Buscar. En 390 y 412 dp la fila se recortaba y tapaba el ícono de
/// la pestaña de al lado.
Widget _barraLiga(String vista) => MaterialApp(
  theme: construirTema(Brightness.light),
  home: Scaffold(
    body: SafeArea(
      child: Builder(
        builder: (context) {
          final p = context.pivot;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: TabsFlotantes(
                    ancho: true,
                    indice: 0,
                    alElegir: (_) {},
                    tabs: [
                      TabFlotante(
                        icono: Symbols.groups_rounded,
                        texto: vista,
                        etiqueta: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 120),
                              child: Text(vista, maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              height: 24,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.chip)),
                              child: Text(
                                '12',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: PivotExpresivo.sobreActivo(p)),
                              ),
                            ),
                            Icon(Symbols.keyboard_arrow_down_rounded, size: 20, color: PivotExpresivo.sobreActivo(p)),
                          ],
                        ),
                      ),
                      const TabFlotante(icono: Symbols.stadium_rounded, texto: 'Más sobre la liga'),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: PillFlotante(
                    alto: 58,
                    circulo: true,
                    child: IconoFlotante(tooltip: 'Filtros', alTocar: () {}, icono: const Icon(Symbols.tune_rounded)),
                  ),
                ),
                const SizedBox(width: 8),
                PillFlotante(
                  alto: 58,
                  circulo: true,
                  child: IconoFlotante(tooltip: 'Buscar en la liga', alTocar: () {}, icono: const Icon(Symbols.search_rounded)),
                ),
              ],
            ),
          );
        },
      ),
    ),
  ),
);

void main() {
  for (final ancho in [390.0, 412.0]) {
    testWidgets('Liga a $ancho dp: la fila de pestañas entra sin recortar el nombre ni tapar el ícono de al lado', (t) async {
      t.view.physicalSize = Size(ancho, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(_barraLiga('Pivots de la liga'));
      await t.pumpAndSettle();
      final fila = t.getRect(find.byType(TabsFlotantes));
      // El nombre de la vista se lee entero y queda adentro de la fila.
      final nombre = t.getRect(find.text('Pivots de la liga'));
      expect(nombre.left, greaterThanOrEqualTo(fila.left));
      expect(nombre.right, lessThanOrEqualTo(fila.right));
      expect(nombre.width, greaterThan(60), reason: 'el nombre se achicó de más');
      // La otra pestaña está a la vista al deslizar la fila (no queda debajo
      // de los filtros ni cortada por el borde).
      await t.drag(find.byType(TabsFlotantes), const Offset(-80, 0));
      await t.pumpAndSettle();
      final icono = t.getRect(find.byIcon(Symbols.stadium_rounded));
      expect(icono.left, greaterThanOrEqualTo(fila.left));
      expect(icono.right, lessThanOrEqualTo(fila.right));
    });
  }

  testWidgets('las pestañas de Progreso siguen repartidas a lo ancho cuando entran', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TabsFlotantes(
              ancho: true,
              indice: 0,
              alElegir: (_) {},
              tabs: const [
                TabFlotante(icono: Symbols.space_dashboard_rounded, texto: 'Resumen'),
                TabFlotante(icono: Symbols.rate_review_rounded, texto: 'Evaluar'),
                TabFlotante(icono: Symbols.library_books_rounded, texto: 'Contenidos'),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final fila = t.getRect(find.byType(TabsFlotantes));
    // Primera a la izquierda y última a la derecha: se reparte el ancho.
    final primera = t.getRect(find.byType(ItemPill).first);
    final ultima = t.getRect(find.byType(ItemPill).last);
    expect(primera.left - fila.left, lessThan(5));
    expect(fila.right - ultima.right, lessThan(5));
    // El nombre de la elegida, completo y sin achicarse.
    final nombre = t.getRect(find.text('Resumen'));
    expect(nombre.width, greaterThan(40));
    expect(nombre.height, greaterThan(15));
  });
}
