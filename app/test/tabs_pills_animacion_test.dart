import 'package:coach/core/barra_flotante.dart';
import 'package:coach/core/tabs_flotantes.dart';
import 'package:coach/core/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// La pill de las pestañas (ancho: true, como Progreso, Liga y Qué llevar)
/// crece y se achica con animación al cambiar de pestaña, igual que en
/// Calendario (Victor, 2026-12-17). Antes el árbol cambiaba de forma al
/// elegir (ConstrainedBox solo en la elegida) y el AnimatedSize del ItemPill
/// se recreaba: el cambio se veía de golpe.
class _Host extends StatefulWidget {
  const _Host();
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  int _i = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SizedBox(
        width: 360,
        child: TabsFlotantes(
          ancho: true,
          indice: _i,
          alElegir: (i) => setState(() => _i = i),
          tabs: const [
            TabFlotante(clave: ValueKey('uno'), icono: Icons.home_rounded, texto: 'Uno'),
            TabFlotante(clave: ValueKey('dos'), icono: Icons.star_rounded, texto: 'Dos'),
          ],
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('la pill crece con animación al elegir otra pestaña (ancho: true)', (t) async {
    await t.pumpWidget(MaterialApp(theme: construirTema(Brightness.dark), home: const _Host()));
    await t.pump();
    final antes = t.getSize(find.byKey(const ValueKey('dos'))).width;
    await t.tap(find.byKey(const ValueKey('dos')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    final medio = t.getSize(find.byKey(const ValueKey('dos'))).width;
    await t.pumpAndSettle();
    final despues = t.getSize(find.byKey(const ValueKey('dos'))).width;
    expect(despues, greaterThan(antes + 10), reason: 'la pill elegida crece');
    expect(medio, greaterThan(antes + 1), reason: 'a los 60 ms ya empezó a crecer');
    expect(medio, lessThan(despues - 1), reason: 'a los 60 ms todavía no llegó al tamaño final: anima');
  });

  testWidgets('la barra de abajo también anima el agrandar/achicar', (t) async {
    var i = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: StatefulBuilder(
          builder: (context, set) => Scaffold(
            bottomNavigationBar: BarraFlotante(
              indice: i,
              alElegir: (v) => set(() => i = v),
              destinos: const [
                NavigationDestination(icon: Icon(Icons.calendar_month_rounded), label: 'Calendario'),
                NavigationDestination(icon: Icon(Icons.bar_chart_rounded), label: 'Progreso'),
              ],
            ),
            body: const SizedBox(),
          ),
        ),
      ),
    );
    await t.pump();
    final antes = t.getSize(find.byType(ItemPill).at(1)).width;
    await t.tap(find.byType(ItemPill).at(1));
    await t.pump();
    await t.pump(const Duration(milliseconds: 60));
    final medio = t.getSize(find.byType(ItemPill).at(1)).width;
    await t.pumpAndSettle();
    final despues = t.getSize(find.byType(ItemPill).at(1)).width;
    expect(despues, greaterThan(antes + 10), reason: 'la sección elegida crece');
    expect(medio, greaterThan(antes + 1), reason: 'a los 60 ms ya empezó a crecer');
    expect(medio, lessThan(despues - 1), reason: 'a los 60 ms todavía no llegó al tamaño final: anima');
  });
}
