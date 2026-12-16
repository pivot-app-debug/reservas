import 'package:coach/core/api.dart';
import 'package:coach/core/campo_busqueda.dart';
import 'package:coach/core/flotante.dart';
import 'package:coach/core/fondo_pivot.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/finanzas/tesoreria_repo.dart';
import 'package:coach/finanzas/tesoreria_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Api falsa para Movimientos y la lista de personas del selector.
class _ApiFiltros extends Api {
  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    if (action == 'getEquipo') {
      return {
        'exito': true,
        'personas': [
          for (var i = 1; i <= 30; i++) {'username': 'persona$i', 'nombreDerby': 'Persona ${i.toString().padLeft(2, '0')}'},
        ],
      };
    }
    if (action == 'getRolesEquipo') {
      return {
        'exito': true,
        'roles': const ['Jammer'],
      };
    }
    return {'exito': true};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async => {
    'exito': true,
    'movimientos': [
      {
        'descripcion': 'Cuota de Ana',
        'tipo': 'ingreso',
        'monto': 10,
        'fecha': '2026-12-15',
        'cuenta': 'Caja',
        'categoria': 'cuota',
        'personaNombre': 'Ana',
        'anulado': false,
      },
    ],
    'totales': {'ingresos': 10, 'egresos': 0},
  };
}

Future<void> _abrir(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  final sesion = Sesion(_ApiFiltros());
  await tester.pumpWidget(
    MaterialApp(
      theme: construirTema(Brightness.light),
      home: FondoPivot(
        child: MovimientosScreen(repo: TesoreriaRepo(sesion), cuentas: const []),
      ),
    ),
  );
  await tester.pump();
  await tester.pumpAndSettle();
}

Future<void> _abrirFiltros(WidgetTester tester) async {
  await tester.tap(find.byIcon(Symbols.tune_rounded));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Movimientos: el paso entre la hoja de filtros y Fechas se anima y los días exactos son una opción más', (tester) async {
    await _abrir(tester);
    await _abrirFiltros(tester);
    expect(find.text('Filtros'), findsOneWidget);
    expect(find.text('Elegir días exactos'), findsNothing);

    await tester.tap(find.widgetWithText(ListTile, 'Fechas'));
    await tester.pump(const Duration(milliseconds: 60));
    // A mitad del cambio siguen la lista anterior y la subpantalla de Fechas.
    expect(find.text('Cuenta'), findsWidgets);
    expect(find.text('Este mes'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Cuenta'), findsNothing);
    expect(find.text('Este mes'), findsOneWidget);
    // Los días exactos tienen la misma forma de fila que las demás fechas.
    expect(find.widgetWithText(ListTile, 'Elegir días exactos'), findsOneWidget);

    // Volver a Filtros también anima y devuelve la lista principal.
    await tester.tap(find.byTooltip('Volver'));
    await tester.pumpAndSettle();
    expect(find.text('Cuenta'), findsOneWidget);
    expect(find.text('Listo'), findsOneWidget);
  });

  testWidgets('Movimientos: el buscador de persona va en la barra, sin el texto Quién, y la lista se desplaza', (tester) async {
    await _abrir(tester);
    await _abrirFiltros(tester);
    await tester.tap(find.widgetWithText(ListTile, 'Persona'));
    await tester.pumpAndSettle();

    expect(find.text('¿Quién?'), findsNothing);
    expect(find.text('Quién'), findsNothing);
    expect(find.descendant(of: find.byType(BarraPivot), matching: find.byType(CampoBusquedaBarra)), findsOneWidget);
    expect(find.text('Persona 01'), findsOneWidget);

    // La lista de personas está en el contenido y se puede desplazar.
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scroll.position.pixels, greaterThan(0));
  });
}
