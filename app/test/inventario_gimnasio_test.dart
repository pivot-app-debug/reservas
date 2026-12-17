import 'package:coach/core/api.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/equipo/inventario_asistentes.dart';
import 'package:coach/equipo/inventario_modelos.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Inventario › Equipamiento de gimnasio (Victor, 2026-12-17): el subtítulo del
/// paso Sección dice solo los ejemplos pedidos y sin puntos suspensivos.
void main() {
  testWidgets('Equipamiento de gimnasio: subtítulo exacto y renglones sugeridos iguales', (t) async {
    t.view.physicalSize = const Size(400 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final s = Sesion(Api());
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: NuevaListaAsistente(repo: InventarioRepo(s)),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Equipamiento de gimnasio'), findsOneWidget);
    expect(find.text('Pesas, mancuernas, bandas elásticas'), findsOneWidget);
    expect(find.text('Pesas, mancuernas, bandas elásticas…'), findsNothing);
    expect(renglonesGimnasio, ['Pesas', 'Mancuernas', 'Cintas de resistencia', 'Bandas elásticas', 'Kettlebells', 'Colchonetas']);
  });
}
