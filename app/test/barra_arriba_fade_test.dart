import 'package:coach/ajustes/componentes.dart';
import 'package:coach/core/flotante.dart';
import 'package:coach/core/fondo_pivot.dart';
import 'package:coach/core/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// La barra de arriba nunca termina en un borde sólido (Victor, 2026-12-17):
/// el espacio de la barra que se pinta dentro de la lista se desvanece.
void main() {
  // Con encabezados fijos, sólido hasta el primero: con el desvanecido se
  // leía lo de atrás entre la barra y el encabezado (Victor, 18-12-2026).
  testWidgets('EspacioFijo con encabezados fijos es sólido hasta el fijo', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(body: Builder(builder: (c) => EspacioFijo(96, conFijos: true).build(c, 0, false))),
      ),
    );
    final copia = t.widget<FondoCopia>(find.byType(FondoCopia));
    expect(copia.fundido, 0);
    expect(copia.solido, greaterThanOrEqualTo(97));
  });

  testWidgets('FilaAjuste usa el leading en lugar del ícono a la izquierda', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: FilaAjuste(
            icono: Icons.image_rounded,
            titulo: 'Logo',
            leading: const SizedBox(key: Key('logo-liga'), width: 36, height: 36, child: Text('L')),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('logo-liga')), findsOneWidget);
    expect(find.byIcon(Icons.image_rounded), findsNothing);
    final leading = t.getRect(find.byKey(const Key('logo-liga')));
    final titulo = t.getRect(find.text('Logo'));
    expect(leading.right, lessThanOrEqualTo(titulo.left));
  });
}
