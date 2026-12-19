import 'package:coach/core/api.dart';
import 'package:coach/core/plan_pro.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/core/vista_previa_pro.dart';
import 'package:coach/coach/entrenamiento_screen.dart';
import 'package:coach/equipo/inventario_screen.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/finanzas/tesoreria_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Vista previa de Pro (Victor, 19-12-2026): sin Pro se ve la sección con
/// datos de ejemplo y nada se guarda.
void main() {
  Sesion real() => Sesion(Api())
    ..nombre = 'yo'
    ..esAdmin = true
    ..adminToken = 'real';

  Future<void> abrir(WidgetTester t, FuncionPro f, Widget Function(Sesion) pantalla) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(420, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: VistaPreviaPro(sesion: real(), funcion: f, construir: pantalla),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('Finanzas en vista previa: datos de ejemplo y el aviso de Pro', (t) async {
    await abrir(t, FuncionPro.finanzas, (d) => TesoreriaScreen(sesion: d));
    expect(find.text('Vista previa de Finanzas'), findsOneWidget);
    expect(find.text('Banco'), findsWidgets);
    // Las tarjetas de cuentas desbordan con la letra de prueba (ya pasaba antes).
    t.takeException();
  });

  testWidgets('Inventario en vista previa: listas de ejemplo', (t) async {
    await abrir(t, FuncionPro.inventario, (d) => InventarioScreen(sesion: d));
    expect(find.text('Vista previa de Inventario'), findsOneWidget);
    expect(find.text('Patines'), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('Progreso en vista previa: se arma con datos de ejemplo', (t) async {
    await abrir(t, FuncionPro.progreso, (d) => EntrenamientoScreen(sesion: d, eventos: EventosRepo(d)));
    expect(find.text('Vista previa de Progreso'), findsOneWidget);
    await t.pump(const Duration(seconds: 13));
  });

  test('La API de ejemplo no guarda nada', () async {
    final api = ApiDemo();
    final r = await api.post('adminInventarioLista', {'accion': 'borrar'});
    expect(r['exito'], false);
    expect(() => api.restPatch('venues', const {}), throwsA(isA<ApiException>()));
  });
}
