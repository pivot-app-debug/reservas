import 'package:coach/core/api.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/crear_evento_screen.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ApiFalsa extends Api {
  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async => {};
}

class _RepoFalso extends EventosRepo {
  _RepoFalso(super.sesion);

  @override
  Future<List<Map<String, dynamic>>> venues() async => [
    {'id': 1, 'lugar': 'Cancha'},
  ];
}

/// Paso Detalles de Nuevo evento (Victor, 2026-12-15): el campo se llama
/// «Descripción» y debajo muestra la vista previa como quedará en el calendario.
void main() {
  testWidgets('Detalles: Descripción y vista previa de la tarjeta', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(360 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final s = Sesion(_ApiFalsa())
      ..esAdmin = true
      ..adminToken = 'x';
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: CrearEventoScreen(repo: _RepoFalso(s)),
      ),
    );
    await t.pumpAndSettle();

    // Tipo único, lugar de la liga y Siguiente hasta Detalles (Victor, 2026-12-15).
    await t.tap(find.text('Único'));
    await t.pumpAndSettle();
    await t.tap(find.text('Entrenamiento, partido u otro'));
    await t.pump(const Duration(milliseconds: 200));
    await t.pumpAndSettle();
    await t.tap(find.text('Cancha'));
    await t.pump();
    await t.tap(find.text('Siguiente'));
    await t.pumpAndSettle();

    expect(find.text('Detalles'), findsOneWidget);
    expect(find.text('Descripción'), findsOneWidget);
    expect(find.text('Descripción (opcional)'), findsNothing);
    expect(find.text('Nota para el equipo'), findsNothing);
    expect(find.text('Así se verá'), findsOneWidget);
    expect(find.textContaining('Día y hora'), findsOneWidget);
    expect(find.textContaining('Cancha'), findsOneWidget);
    expect(find.text('En el detalle del evento'), findsNothing);

    await t.enterText(find.byType(TextField), 'Llevar agua');
    await t.pumpAndSettle();
    expect(find.text('En el detalle del evento'), findsOneWidget);
    expect(find.text('Llevar agua'), findsWidgets);
    expect(t.takeException(), isNull);
  });
}
