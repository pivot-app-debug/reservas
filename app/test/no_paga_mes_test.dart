import 'dart:convert';

import 'package:coach/core/api.dart';
import 'package:coach/core/fechas.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/equipo/equipo_modelos.dart';
import 'package:coach/equipo/equipo_repo.dart';
import 'package:coach/equipo/persona_screen.dart';
import 'package:coach/equipo/registrar_pago_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// «No paga un mes» (Victor, 2026-12-17): la guía debajo de cada mes sale de
/// `adminMesesCuota`, sin pregunta ni subtítulo. Registrar un pago: el botón
/// queda fijo abajo y sube con el teclado.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final hoy = Fechas.hoy();
  DateTime mes(int desdeHoy) => DateTime(hoy.year, hoy.month + desdeHoy);
  String clave(DateTime m) => '${m.year}-${m.month.toString().padLeft(2, '0')}';

  http.Response json(Map<String, dynamic> m) => http.Response(jsonEncode(m), 200, headers: {'content-type': 'application/json; charset=utf-8'});

  /// La pantalla deja que lleguen los datos de los pedidos simulados.
  Future<void> asentar(WidgetTester tester) async {
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('No paga un mes: la guía va debajo de cada mes y no hay pregunta ni subtítulo', (tester) async {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final meses = {
      clave(mes(-6)): {'estado': '', 'guia': 'debe'},
      clave(mes(-5)): {'estado': 'pagado', 'guia': 'gracia'},
      clave(mes(-4)): {'estado': 'no_paga', 'guia': 'no_asistio'},
      clave(mes(-3)): {'estado': 'en_revision', 'guia': 'no_asistio'},
      clave(mes(-2)): {'estado': '', 'guia': 'gracia'},
      // El mes en curso y los futuros no muestran guía aunque el servidor la mande.
      clave(mes(0)): {'estado': '', 'guia': 'no_asistio'},
      clave(mes(1)): {'estado': '', 'guia': 'debe'},
    };
    final api = Api(
      client: MockClient((r) async {
        final p = r.method == 'POST' ? Uri.splitQueryString(r.body) : r.url.queryParameters;
        switch (p['action']) {
          case 'getConfigLiga':
            return json({'exito': true, 'reglas': const <String, dynamic>{}});
          case 'adminPivots':
            return json({'exito': true, 'pivots': const [], 'misAreas': const []});
          case 'adminMesesCuota':
            return json({
              'exito': true,
              'meses': [
                for (final e in meses.entries) {'mes': e.key, ...e.value},
              ],
            });
        }
        return json({'exito': true});
      }),
    )..token = 'A';
    final sesion = Sesion(api)..nombre = 'ana';
    sesion.adminToken = 'T';
    sesion.esAdmin = true;
    final repo = EquipoRepo.de(sesion);
    repo.personas = [
      Integrante({'username': 'lola', 'nombreDerby': 'Lola', 'rol': 'Quindes', 'estado': 'Activx', 'tierModo': 'auto', 'roles': const []}),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: PersonaScreen(repo: repo, username: 'lola'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('No paga un mes'), 300, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('No paga un mes'));
    await tester.pumpAndSettle();

    // La pregunta y el subtítulo ya no están.
    expect(find.text('¿Qué mes no paga Lola?'), findsNothing);
    expect(find.text('Los meses pagados no se pueden elegir.'), findsNothing);
    // El estado de siempre.
    expect(find.text('Pagado'), findsOneWidget);
    expect(find.text('No paga'), findsOneWidget);
    expect(find.text('En revisión'), findsOneWidget);
    // La guía nueva: solo en meses cerrados y que se pueden elegir. En los
    // pagados o marcados como no paga va solo su estado, y el mes en curso y
    // los futuros no llevan guía.
    expect(find.text('No asistió'), findsOneWidget);
    expect(find.text('Usó clase de gracia pero no vino el resto del mes'), findsOneWidget);
    expect(find.text('Debe pagar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Registrar un pago: el botón queda fijo abajo y sube con el teclado', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final api = Api(
      client: MockClient((r) async {
        final p = r.method == 'POST' ? Uri.splitQueryString(r.body) : r.url.queryParameters;
        switch (p['action']) {
          case 'adminClasesParaPago':
            return json({'exito': true, 'clases': const [], 'precioPorClase': 0, 'precioMensual': 20, 'saldo': 0});
          case 'adminMesesCuota':
            return json({'exito': true, 'meses': const []});
        }
        return json({'exito': true});
      }),
    )..token = 'A';
    final sesion = Sesion(api)..nombre = 'pivot';
    sesion.adminToken = 'T';
    final repo = EquipoRepo.de(sesion);
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: RegistrarPagoScreen(repo: repo, persona: Integrante({'username': 'lola', 'nombreDerby': 'Lola', 'rol': 'Quindes'})),
      ),
    );
    await asentar(tester);

    final boton = find.byType(FilledButton);
    expect(boton, findsOneWidget);
    final sinTeclado = tester.getRect(boton);
    // Pegado al borde de abajo de la pantalla (800 de alto en la prueba).
    expect(sinTeclado.bottom, greaterThan(800 - 24));

    // Aparece el teclado: el botón sube y sigue a la vista.
    tester.view.viewInsets = FakeViewPadding(bottom: 300 * tester.view.devicePixelRatio);
    await asentar(tester);
    final conTeclado = tester.getRect(boton);
    expect(conTeclado.bottom, lessThan(sinTeclado.bottom));
    expect(conTeclado.bottom, lessThanOrEqualTo(800 - 300 + 1));
    expect(conTeclado.top, greaterThan(0));
    expect(tester.takeException(), isNull);
  });
}
