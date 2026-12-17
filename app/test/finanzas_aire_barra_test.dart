import 'package:coach/core/api.dart';
import 'package:coach/core/espacio_barra.dart';
import 'package:coach/core/fondo_pivot.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/core/vidrio.dart';
import 'package:coach/finanzas/tesoreria_repo.dart';
import 'package:coach/finanzas/tesoreria_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Formularios de Finanzas: el contenido arranca bajo la barra con aire y el
/// botón va fijo en BarraAbajo (Victor, 2026-12-17).
class _Api extends Api {
  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async => {'exito': true};

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async => {'exito': true};
}

void main() {
  testWidgets('Registrar saldo: arranca con aireArriba y el botón va fijo en BarraAbajo (Victor, 2026-12-17)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final repo = TesoreriaRepo(Sesion(_Api()));
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: FondoPivot(
          child: RegistrarSaldoScreen(
            repo: repo,
            username: 'ana',
            nombre: 'Ana',
            cuentas: const [
              {'id': 'c1', 'nombre': 'Caja', 'tipo': 'efectivo', 'activa': true, 'archivada': false},
            ],
            alGuardar: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scroll = find.descendant(of: find.byType(RegistrarSaldoScreen), matching: find.byType(SingleChildScrollView));
    expect(scroll, findsOneWidget);
    final relleno = tester.widget<SingleChildScrollView>(scroll).padding! as EdgeInsets;
    final ctx = tester.element(scroll);
    expect(relleno.top, aireArriba(ctx));
    expect(relleno.top - altoBarra(ctx), aireBajoBarra);
    expect(relleno.bottom, 16 + BarraAbajo.fundido);

    // El primer contenido no arranca en 0 ni en el alto de la barra: lo hace
    // con el aire de aireArriba.
    final primero = find.ancestor(of: find.text('Puso plata por el equipo'), matching: find.byType(ListTile));
    expect(tester.getTopLeft(primero).dy, relleno.top);

    final scaffold = tester.widget<Scaffold>(find.descendant(of: find.byType(RegistrarSaldoScreen), matching: find.byType(Scaffold)));
    final pie = scaffold.bottomNavigationBar;
    expect(pie, isA<Padding>());
    expect((pie! as Padding).child, isA<BarraAbajo>());
    expect(find.ancestor(of: find.text('Registrar'), matching: find.byType(BarraAbajo)), findsOneWidget);
    expect(find.descendant(of: find.byType(BarraAbajo), matching: find.byType(FondoCopia)), findsOneWidget);

    // Sigue deshabilitado sin monto válido y se habilita al escribir uno.
    final boton = find.widgetWithText(FilledButton, 'Registrar');
    expect(tester.widget<FilledButton>(boton).onPressed, isNull);
    await tester.enterText(find.byType(TextField).first, '30');
    await tester.pump();
    expect(tester.widget<FilledButton>(boton).onPressed, isNotNull);
  });
}
