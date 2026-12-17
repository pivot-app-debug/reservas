import 'dart:convert';

import 'package:coach/core/api.dart';
import 'package:coach/core/campo_busqueda.dart';
import 'package:coach/core/fondo_pivot.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/finanzas/tesoreria_repo.dart';
import 'package:coach/finanzas/tesoreria_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Api falsa para Finanzas: guarda lo que se manda y devuelve personas (Victor, 2026-12-17).
class _ApiFinanzas extends Api {
  _ApiFinanzas({this.saldos = const []});
  final List<Map<String, dynamic>> saldos;
  final llamadas = <Map<String, Object?>>[];

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    if (action == 'getEquipo') {
      return {
        'exito': true,
        'personas': [
          {'username': 'ana', 'nombreDerby': 'Ana'},
          {'username': 'beto', 'nombreDerby': 'Beto'},
        ],
      };
    }
    if (action == 'getRolesEquipo') return {'exito': true, 'roles': const <String>[]};
    if (action == 'getEquipoPublico') return {'exito': true, 'tiers': const []};
    return {'exito': true};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    llamadas.add(params);
    final accion = '${params['accion']}';
    if (accion == 'saldos') return {'exito': true, 'personas': saldos};
    if (accion == 'saldoPersona') return {'exito': true, 'saldo': 0, 'movimientos': const []};
    return {'exito': true, 'id': 'mov1'};
  }
}

Map<String, dynamic> _datos(Map<String, Object?> params) => jsonDecode('${params['datos']}') as Map<String, dynamic>;

const _cuentas = [
  {'id': 'c1', 'nombre': 'Caja', 'tipo': 'efectivo', 'activa': true, 'archivada': false},
];

Future<void> _pantalla(WidgetTester tester, Widget pantalla) async {
  tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: construirTema(Brightness.light),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => FondoPivot(child: pantalla))),
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
}

Future<void> _abrirMovimiento(WidgetTester tester, _ApiFinanzas api, {String tipo = 'egreso', Map<String, dynamic>? corregir}) async {
  SharedPreferences.setMockInitialValues({});
  final sesion = Sesion(api);
  await _pantalla(
    tester,
    MovimientoScreen(repo: TesoreriaRepo(sesion), cuentas: [for (final c in _cuentas) Map<String, dynamic>.from(c)], tipo: tipo, corregir: corregir),
  );
}

void main() {
  testWidgets('Gasto: ¿Quién pagó? con alguien del equipo manda pagadoPor y no cuentaId (Victor, 2026-12-17)', (tester) async {
    final api = _ApiFinanzas();
    await _abrirMovimiento(tester, api);
    expect(find.text('¿Quién pagó?'), findsOneWidget);
    expect(find.text('Una cuenta del equipo'), findsOneWidget);
    expect(find.text('Alguien del equipo (de su bolsillo)'), findsOneWidget);
    expect(find.text('¿De qué cuenta salió?'), findsOneWidget);
    expect(find.text('Persona (opcional)'), findsOneWidget);

    await tester.tap(find.text('Alguien del equipo (de su bolsillo)'));
    await tester.pumpAndSettle();
    expect(find.text('¿De qué cuenta salió?'), findsNothing);
    expect(find.text('Persona (opcional)'), findsNothing);
    expect(find.text('Elegir persona'), findsOneWidget);

    await tester.tap(find.text('Elegir persona'));
    await tester.pumpAndSettle();
    expect(find.byType(CampoBusquedaBarra), findsOneWidget);
    expect(find.text('¿De quién es el saldo?'), findsNothing);
    await tester.tap(find.text('Ana'));
    await tester.pumpAndSettle();
    expect(find.text('Ana'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '25');
    await tester.pump(); // el botón se habilita al ver el monto (Victor, 2026-12-17)
    await tester.tap(find.text('Registrar'));
    await tester.pumpAndSettle();
    final datos = _datos(api.llamadas.last);
    expect('${datos['tipo']}', 'egreso');
    expect(datos['monto'], 25);
    expect('${datos['pagadoPor']}', 'ana');
    expect(datos.containsKey('cuentaId'), isFalse);
  });

  testWidgets('Ingreso y transferencia no ofrecen ¿Quién pagó? (Victor, 2026-12-17)', (tester) async {
    await _abrirMovimiento(tester, _ApiFinanzas(), tipo: 'ingreso');
    expect(find.text('¿Quién pagó?'), findsNothing);
    expect(find.text('¿A qué cuenta entró?'), findsOneWidget);

    await _abrirMovimiento(tester, _ApiFinanzas(), tipo: 'transferencia');
    expect(find.text('¿Quién pagó?'), findsNothing);
    expect(find.text('Desde'), findsOneWidget);
  });

  testWidgets('Corregir un gasto de bolsillo arranca con la persona y manda pagadoPor (Victor, 2026-12-17)', (tester) async {
    final api = _ApiFinanzas();
    await _abrirMovimiento(
      tester,
      api,
      corregir: {
        'id': 'mov1',
        'monto': 25,
        'descripcion': 'Balones',
        'fecha': '2026-12-15',
        'cuentaId': null,
        'cuenta': 'Pagado por Ana',
        'persona': 'ana',
        'personaNombre': 'Ana',
        'categoria': 'otro',
      },
    );
    final chip = tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Alguien del equipo (de su bolsillo)'));
    expect(chip.selected, isTrue);
    expect(find.text('¿De qué cuenta salió?'), findsNothing);
    expect(find.text('Ana'), findsOneWidget);
    await tester.tap(find.text('Corregir'));
    await tester.pumpAndSettle();
    final llamada = api.llamadas.last;
    expect('${llamada['accion']}', 'corregir');
    final datos = _datos(llamada);
    final nuevo = (datos['nuevo'] as Map).cast<String, dynamic>();
    expect('${nuevo['pagadoPor']}', 'ana');
    expect(nuevo.containsKey('cuentaId'), isFalse);
  });

  testWidgets('Saldos: el + va directo al formulario y guarda aparte (Victor, 2026-12-17)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = _ApiFinanzas();
    final sesion = Sesion(api);
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: FondoPivot(
          child: SaldosScreen(repo: TesoreriaRepo(sesion), cuentas: [for (final c in _cuentas) Map<String, dynamic>.from(c)]),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Registrar saldo'));
    await tester.pumpAndSettle();
    expect(find.byType(CampoBusquedaBarra), findsOneWidget);
    expect(find.text('¿De quién es el saldo?'), findsNothing);
    await tester.tap(find.text('Ana'));
    await tester.pumpAndSettle();
    expect(find.byType(RegistrarSaldoScreen), findsOneWidget);
    expect(find.byType(SaldoPersonaScreen), findsNothing);
    expect(find.text('Saldo de Ana'), findsOneWidget);
    expect(find.text('Se llevó algo del equipo y lo tiene que pagar'), findsOneWidget);
    expect(find.text('Le prestamos plata del equipo'), findsOneWidget);
    expect(find.text('Le devolvemos lo que le debemos'), findsOneWidget);
    expect(find.text('Nos está pagando lo que debe'), findsOneWidget);
    expect(find.text('Puso plata por el equipo'), findsOneWidget);
    expect(find.text('¿Cómo se aplica?'), findsNothing);

    await tester.tap(find.text('Puso plata por el equipo'));
    await tester.pumpAndSettle();
    expect(find.text('¿Entró el dinero a una cuenta del equipo? (opcional)'), findsOneWidget);
    expect(find.text('Caja'), findsOneWidget);

    await tester.tap(find.text('Se llevó algo del equipo y lo tiene que pagar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '30');
    await tester.enterText(find.byType(TextField).last, 'Balones');
    await tester.tap(find.text('Registrar'));
    await tester.pumpAndSettle();
    final llamada = api.llamadas.where((x) => '${x['accion']}' == 'registrarSaldo').last;
    final datos = _datos(llamada);
    expect('${datos['tipo']}', 'cargo');
    expect('${datos['aplicar']}', 'aparte');
    expect(datos.containsKey('montoPorCuota'), isFalse);
  });

  testWidgets('Saldos: tocar una persona sigue abriendo su historial con su botón (Victor, 2026-12-17)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390 * 3, 1400 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final api = _ApiFinanzas(
      saldos: [
        {'username': 'ana', 'nombre': 'Ana', 'foto': '', 'saldo': 20, 'sinCuenta': false},
      ],
    );
    final sesion = Sesion(api);
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: FondoPivot(
          child: SaldosScreen(repo: TesoreriaRepo(sesion), cuentas: [for (final c in _cuentas) Map<String, dynamic>.from(c)]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ana'));
    await tester.pumpAndSettle();
    expect(find.byType(SaldoPersonaScreen), findsOneWidget);
    expect(find.byTooltip('Registrar'), findsOneWidget);
  });

  testWidgets('Movimientos: un gasto sin cuenta se lee Pagado por y no repite la persona (Victor, 2026-12-17)', (tester) async {
    tester.view.physicalSize = const Size(390 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: FilaMovimiento(
            m: {
              'descripcion': 'Balones',
              'tipo': 'egreso',
              'monto': 25,
              'fecha': '2026-12-15',
              'cuenta': 'Pagado por Ana',
              'cuentaId': null,
              'categoria': 'otro',
              'personaNombre': 'Ana',
              'anulado': false,
            },
            alTocar: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Pagado por Ana'), findsOneWidget);
    expect(find.textContaining('Pagado por Ana · Ana'), findsNothing);

    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: FilaMovimiento(
            m: {
              'descripcion': 'Balones',
              'tipo': 'egreso',
              'monto': 25,
              'fecha': '2026-12-15',
              'cuenta': '',
              'cuentaId': null,
              'categoria': 'otro',
              'anulado': false,
            },
            alTocar: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('De su bolsillo'), findsOneWidget);
  });
}
