import 'package:coach/core/secciones_fijas.dart';
import 'package:coach/core/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('SeccionesFijas: la abierta queda fija debajo de la barra y las de abajo sobre la barra de abajo', (t) async {
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final abierta = ValueNotifier<String>('a');
    Widget filas(String id) => Column(children: [for (var i = 0; i < 30; i++) SizedBox(height: 50, child: Text('$id$i'))]);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: SeccionesFijas(
            abierta: abierta,
            margenArriba: 80,
            secciones: [
              SeccionFija(id: 'a', titulo: 'Primera', hijo: filas('a')),
              SeccionFija(id: 'b', titulo: 'Segunda', hijo: filas('b')),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    // La de abajo queda fija abajo de la pantalla.
    expect(t.getTopLeft(find.text('Segunda')).dy, greaterThan(650));
    await t.drag(find.text('a3'), const Offset(0, -600));
    await t.pumpAndSettle();
    // La abierta sigue a la vista, justo debajo del espacio de la barra.
    final y = t.getTopLeft(find.text('Primera')).dy;
    expect(y, inInclusiveRange(80, 100));
    // Al abrir la segunda, su encabezado sube y el contenido aparece.
    await t.tap(find.text('Segunda'));
    await t.pumpAndSettle();
    expect(find.text('b0'), findsOneWidget);
    expect(t.getTopLeft(find.text('Segunda')).dy, lessThan(200));
  });
}
