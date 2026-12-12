import 'package:coach/core/api.dart';
import 'package:coach/core/campo_busqueda.dart';
import 'package:coach/core/flotante.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/pivots/categorias_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Historial de cambios con todo en la barra (Victor, 2026-12-12): un solo
/// buscador con el botón de filtros adentro y las fechas y el grupo en una
/// hoja, como en Reglas y Finanzas.
class _ApiHistorial extends Api {
  final llamadas = <Map<String, Object?>>[];

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    if (action == 'adminHistorialAjustes') {
      llamadas.add(Map<String, Object?>.of(params));
      return {
        'exito': true,
        'desdeAnio': 2024,
        'historial': [
          {
            'clave': 'equipo',
            'fecha': '2026-12-10T12:00:00Z',
            'por': 'Victor',
            'antes': null,
            'despues': {'nombre': 'Quindes'},
          },
          {
            'clave': 'puntos',
            'fecha': '2026-12-09T12:00:00Z',
            'por': 'Victor',
            'antes': {'aTiempo': 10, 'tarde': 5},
            'despues': {'aTiempo': 12, 'tarde': 6, 'desde': '2026-12-01'},
          },
          {
            'clave': 'cuenta',
            'fecha': '2026-12-08T12:00:00Z',
            'por': 'Victor',
            'antes': null,
            'despues': {'nombre': 'Caja', 'saldo_inicial': 0},
          },
        ],
      };
    }
    return {'exito': true};
  }
}

void main() {
  Future<_ApiHistorial> abrir(WidgetTester t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(400 * 3, 860 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final api = _ApiHistorial();
    final s = Sesion(api)
      ..esAdmin = true
      ..adminToken = 'x';
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: HistorialAjustesScreen(sesion: s),
      ),
    );
    await t.pumpAndSettle();
    return api;
  }

  testWidgets('la barra tiene el buscador con el botón de filtros y sin chips debajo', (t) async {
    final api = await abrir(t);
    expect(api.llamadas, hasLength(1));
    // El buscador está en la barra, con el botón de filtros adentro.
    expect(find.descendant(of: find.byType(BarraPivot), matching: find.byType(CampoBusqueda)), findsOneWidget);
    expect(find.descendant(of: find.byType(CampoBusqueda), matching: find.byIcon(Symbols.tune_rounded)), findsOneWidget);
    // Ya no quedan la fila de chips ni el título aparte.
    expect(find.byType(FilterChip), findsNothing);
    expect(find.text('Historial de cambios'), findsNothing);
    expect(find.text('Puntos por asistencia'), findsOneWidget);
  });

  testWidgets('la hoja aplica las fechas y el grupo', (t) async {
    final api = await abrir(t);
    await t.tap(find.byIcon(Symbols.tune_rounded));
    await t.pumpAndSettle();
    expect(find.text('Filtros'), findsOneWidget);
    expect(find.text('FECHAS'), findsOneWidget);
    expect(find.text('GRUPO'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Finanzas'), findsOneWidget);

    // Fechas: se entra a la lista y se elige Todo.
    await t.tap(find.widgetWithText(ListTile, 'Fechas'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ListTile, 'Todas las fechas'));
    await t.pumpAndSettle();
    expect(find.text('Todo'), findsOneWidget);

    // Grupo: Finanzas, y Listo para aplicar.
    await t.tap(find.widgetWithText(FilterChip, 'Finanzas'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Listo'));
    await t.pumpAndSettle();

    // Las fechas se pidieron de nuevo sin rango y el grupo filtró la lista.
    expect(api.llamadas, hasLength(2));
    expect(api.llamadas.last.containsKey('desde'), isFalse);
    expect(api.llamadas.last.containsKey('hasta'), isFalse);
    expect(find.text('Cuenta de Finanzas'), findsOneWidget);
    expect(find.text('Puntos por asistencia'), findsNothing);
    expect(find.text('Equipos'), findsNothing);
    expect(find.byType(FilterChip), findsNothing);
  });
}
