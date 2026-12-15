import 'package:coach/core/api.dart';
import 'package:coach/core/fechas.dart';
import 'package:coach/core/selector_fechas.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:coach/tareas/crear_tarea_screen.dart';
import 'package:coach/tareas/tareas_repo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Wizard de tareas recurrentes (Victor, 2026-12-15): mismo asistente que los
/// eventos, con Días / Semanas / Meses, contador y calendario con los días
/// en que se repite marcados.
void main() {
  testWidgets('recurrente: Días / Semanas / Meses, contador y calendario con repite', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(390 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final repo = TareasRepo.de(Sesion(Api()));
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: CrearTareaScreen(repo: repo, modo: ModoTarea.crear),
      ),
    );
    await t.pumpAndSettle();

    await t.tap(find.text('Recurrente'));
    await t.pumpAndSettle();
    expect(find.text('Días'), findsOneWidget);
    expect(find.text('Semanas'), findsOneWidget);
    expect(find.text('Meses'), findsOneWidget);
    expect(find.text('Cada'), findsOneWidget);
    expect(find.text('Cada mes'), findsOneWidget);

    await t.tap(find.text('Semanas'));
    await t.pumpAndSettle();
    expect(find.text('Cada semana'), findsOneWidget);
    await t.tap(find.byIcon(Symbols.add_circle_outline_rounded));
    await t.pumpAndSettle();
    expect(find.text('Cada 2 semanas'), findsOneWidget);

    await t.tap(find.text('Continuar'));
    await t.pumpAndSettle();
    final selector = t.widget<SelectorFechas>(find.byType(SelectorFechas));
    final hoy = Fechas.hoy();
    expect(selector.desde, hoy);
    expect(selector.repite, isNotNull);
    // Cada 2 semanas el mismo día: a los 7 días no, a los 14 sí.
    expect(selector.repite!(hoy.add(const Duration(days: 7))), isFalse);
    expect(selector.repite!(hoy.add(const Duration(days: 14))), isTrue);
    expect(find.textContaining('La tarea se repetirá cada 2 semanas'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
