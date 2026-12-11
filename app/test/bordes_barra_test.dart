import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:coach/ajustes/componentes.dart';
import 'package:coach/core/espacio_barra.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/core/vidrio.dart';

/// Bordes duros arriba y fondo de la barra de abajo (Victor, 2026-12-11):
/// las subsecciones dejan el contenido detrás de la barra y terminan con
/// 96 más el borde del sistema de aire, para que la barra de abajo no tape
/// nada y no quede una franja sólida arriba.
void main() {
  Widget app(Widget child) => MaterialApp(theme: construirTema(Brightness.dark), home: child);

  testWidgets('SubAjustes: el contenido pasa por detrás de la barra y arranca debajo de ella', (tester) async {
    await tester.pumpWidget(
      app(
        SubAjustes(
          titulo: 'Prueba',
          hijos: [for (var i = 0; i < 30; i++) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('Fila $i'))],
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.extendBodyBehindAppBar, isTrue);

    final lista = tester.widget<ListView>(find.byType(ListView));
    final relleno = lista.padding! as EdgeInsets;
    // Arriba: debajo de la barra (que mide al menos lo de una barra normal).
    expect(relleno.top, greaterThanOrEqualTo(aireBajoBarra + kToolbarHeight));
    // Abajo: el aire global (lo que mide la barra de abajo más 72).
    expect(relleno.bottom, greaterThanOrEqualTo(72));
    expect(relleno.bottom, aireAbajo(tester.element(find.byType(ListView))));
  });

  testWidgets('SubAjustes: al desplazar, el contenido se desliza por detrás de la barra', (tester) async {
    await tester.pumpWidget(
      app(
        SubAjustes(
          titulo: 'Prueba',
          hijos: [for (var i = 0; i < 40; i++) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('Fila $i'))],
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fila = find.text('Fila 2');
    final antes = tester.getTopLeft(fila).dy;
    expect(antes, greaterThanOrEqualTo(altoBarra(tester.element(find.byType(ListView))) - 16));

    await tester.drag(find.byType(ListView), const Offset(0, -90));
    await tester.pumpAndSettle();

    // Se fue para arriba de la barra: pasa por detrás, sin un corte sólido.
    expect(tester.getTopLeft(fila).dy, lessThan(antes));
    expect(tester.getTopLeft(fila).dy, lessThan(altoBarra(tester.element(find.byType(ListView)))));
  });
}
