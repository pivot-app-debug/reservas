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

/// Api falsa para Movimientos: devuelve los movimientos pedidos sin red.
class _ApiMovimientos extends Api {
  _ApiMovimientos({this.cantidad = 0});
  final int cantidad;

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async => {'exito': true};

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async => {
    'exito': true,
    'movimientos': [
      for (var i = 0; i < cantidad; i++)
        {
          'descripcion': 'Movimiento ${i + 1}',
          'tipo': 'ingreso',
          'monto': 10,
          'fecha': '2026-12-15',
          'cuenta': 'Caja',
          'categoria': 'cuota',
          'personaNombre': 'Ana',
          'anulado': false,
        },
    ],
    'totales': {'ingresos': cantidad * 10, 'egresos': 0},
  };
}

Future<void> _abrir(WidgetTester tester, int cantidad) async {
  final sesion = Sesion(_ApiMovimientos(cantidad: cantidad));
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

void main() {
  testWidgets('Movimientos: título en su pill, buscador y filtros en un solo pill de íconos', (tester) async {
    await _abrir(tester, 0);
    // El título va en su pill (TituloFlotante), como en las otras pantallas.
    expect(find.text('Movimientos'), findsOneWidget);
    expect(find.ancestor(of: find.text('Movimientos'), matching: find.byType(TituloFlotante)), findsOneWidget);
    // Sin el campo visible ni el ícono de descarga en la barra.
    expect(find.byType(TextField), findsNothing);
    expect(find.byIcon(Symbols.file_download_rounded), findsNothing);
    // Los dos íconos están en el mismo pill, grandes (IconoFlotante).
    final filtro = find.byIcon(Symbols.tune_rounded);
    final buscar = find.byIcon(Symbols.search_rounded);
    expect(find.ancestor(of: filtro, matching: find.byType(IconoFlotante)), findsOneWidget);
    expect(find.ancestor(of: buscar, matching: find.byType(IconoFlotante)), findsOneWidget);
    final pill = find.ancestor(of: filtro, matching: find.byType(PillFlotante));
    expect(find.descendant(of: pill, matching: buscar), findsOneWidget);
    // El buscador se abre desde su ícono y ocupa el lugar del título.
    await tester.tap(buscar);
    await tester.pumpAndSettle();
    expect(find.byType(CampoBusquedaBarra), findsOneWidget);
    expect(find.text('Buscar en movimientos'), findsOneWidget);
    expect(find.text('Movimientos'), findsNothing);
    // El filtro sigue en su pill mientras se busca.
    expect(find.byIcon(Symbols.tune_rounded), findsOneWidget);
    // La × cierra la búsqueda vacía y vuelve el título.
    await tester.tap(find.byIcon(Symbols.close_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(CampoBusquedaBarra), findsNothing);
    expect(find.text('Movimientos'), findsOneWidget);
  });

  testWidgets('Movimientos: la lista pasa por debajo del resumen y se oculta a la mitad del pill', (tester) async {
    await _abrir(tester, 24);
    // La barra no tiene el ícono de descarga; el exportar queda en la lista.
    expect(find.descendant(of: find.byType(BarraPivot), matching: find.byIcon(Symbols.file_download_rounded)), findsNothing);
    // La lista llega hasta el borde de arriba: el contenido pasa por detrás
    // de la barra y del resumen.
    final lista = find.byType(ListView);
    expect(tester.getRect(lista).top, 0);
    // La máscara global usada en el resumen es MascaraFija con FondoCopia.
    final pill = find.ancestor(of: find.textContaining('Ingresos'), matching: find.byType(PillFlotante));
    final mascara = find.byType(MascaraFija);
    expect(mascara, findsOneWidget);
    final copia = find.descendant(of: mascara, matching: find.byType(FondoCopia));
    expect(copia, findsOneWidget);
    final datos = tester.widget<FondoCopia>(copia);
    final cuerpo = tester.getRect(copia);
    final cajaPill = tester.getRect(pill);
    // La parte sólida termina justo a la mitad del pill y el desvanecido
    // llega hasta su borde de abajo.
    expect(datos.fundido, 24);
    expect((cuerpo.top + datos.solido - cajaPill.center.dy).abs(), lessThanOrEqualTo(1));
    expect((cuerpo.top + datos.solido + datos.fundido - cajaPill.bottom).abs(), lessThanOrEqualTo(1));
    // El scroll sigue funcionando y el contenido pasa por debajo del pill.
    await tester.drag(lista, const Offset(0, -250));
    await tester.pumpAndSettle();
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
    expect(scroll.position.pixels, greaterThan(0));
  });
}
