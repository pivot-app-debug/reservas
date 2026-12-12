import 'dart:convert';

import 'package:coach/core/api.dart';
import 'package:coach/core/fechas.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/equipo/equipo_modelos.dart';
import 'package:coach/equipo/equipo_repo.dart';
import 'package:coach/equipo/registrar_pago_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pago de una persona (Victor, 2026-12-12): la pantalla no tiene las pills
/// Mensualidad y A favor, se cargan varios meses de una vez y los meses que ya
/// están pagados no aparecen en la lista.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final hoy = Fechas.hoy();
  DateTime mes(int desdeHoy) => DateTime(hoy.year, hoy.month + desdeHoy);
  // Con el año cuando no es el de hoy (QA-063).
  String nombre(DateTime m) => m.year == hoy.year ? Fechas.mes(m) : '${Fechas.mes(m)} de ${m.year}';
  String clave(DateTime m) => '${m.year}-${m.month.toString().padLeft(2, '0')}';
  String etiqueta(DateTime m) => Fechas.mesAnio(m);

  http.Response json(Map<String, dynamic> m) => http.Response(jsonEncode(m), 200, headers: {'content-type': 'application/json; charset=utf-8'});

  /// La pantalla abre con transición y carga precios y meses detrás: se le dan
  /// unos cuadros para que todo llegue antes de mirar.
  Future<void> asentar(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('Sin pills, varios meses adelantados y sin los meses pagados', (tester) async {
    // Una pantalla alta para que la lista arme todo de una vez.
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});

    // El mes de hoy ya está pagado y el siguiente no paga: ninguno se ofrece.
    final estados = {clave(mes(0)): 'pagado', clave(mes(1)): 'no_paga'};
    final registrados = <Map<String, dynamic>>[];
    final api = Api(
      client: MockClient((r) async {
        final p = r.method == 'POST' ? Uri.splitQueryString(r.body) : r.url.queryParameters;
        switch (p['action']) {
          case 'adminClasesParaPago':
            return json({'exito': true, 'clases': const [], 'precioPorClase': 0, 'precioMensual': 20, 'saldo': 0});
          case 'adminMesesCuota':
            return json({
              'exito': true,
              'meses': [
                for (final e in estados.entries) {'mes': e.key, 'estado': e.value},
              ],
            });
          case 'adminRegistrarPago':
            registrados.add(Map<String, dynamic>.from(jsonDecode('${p['datosJson']}') as Map));
            return json({'exito': true});
        }
        return json({'exito': true});
      }),
    )..token = 'A';
    final sesion = Sesion(api)..nombre = 'pivot';
    sesion.adminToken = 'T';
    final repo = EquipoRepo.de(sesion);
    final persona = Integrante({'username': 'lola', 'nombreDerby': 'Lola', 'rol': 'Quindes'});

    bool? resultado;
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () async {
                  resultado = await Navigator.of(c).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => RegistrarPagoScreen(repo: repo, persona: persona),
                    ),
                  );
                },
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Abrir'));
    await asentar(tester);

    // Sin pills: no queda el registro de saldo a favor a mano (Victor, 2026-12-12).
    expect(find.text('Mensualidad'), findsNothing);
    expect(find.text('A favor'), findsNothing);
    // Su equipo cobra por mes: no hay nada más que elegir.
    expect(find.text('Registrar una clase'), findsNothing);

    // Los meses pagados y los que no paga no se muestran.
    expect(find.text(etiqueta(mes(0))), findsNothing);
    expect(find.text(etiqueta(mes(1))), findsNothing);
    // El primero por pagar (dos meses adelante) viene elegido.
    expect(find.text(etiqueta(mes(2))), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Registrar \$20.00 de ${nombre(mes(2))}'), findsOneWidget);

    // Se puede sumar otro mes adelantado: el monto es por mes y el botón muestra el total.
    await tester.tap(find.text(etiqueta(mes(3))));
    await tester.pumpAndSettle();
    expect(find.text('2 meses de \$20.00: \$40.00'), findsOneWidget);
    final boton = find.widgetWithText(FilledButton, 'Registrar \$40.00 de 2 meses');
    expect(boton, findsOneWidget);

    await tester.tap(boton);
    for (var i = 0; i < 40 && resultado == null; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    await asentar(tester);

    // Un registro por mes, con su mes y su año (la mensualidad de cada uno).
    expect(registrados, hasLength(2));
    expect([for (final r in registrados) '${r['mes']}/${r['anio']}'], ['${mes(2).month}/${mes(2).year}', '${mes(3).month}/${mes(3).year}']);
    expect([for (final r in registrados) r['monto']], [20, 20]);
    expect([for (final r in registrados) r['tipo']], ['mensual', 'mensual']);
    expect(resultado, isTrue);
  });

  testWidgets('Un mes ya elegido se puede sacar de la selección', (tester) async {
    tester.view.physicalSize = const Size(390, 2400);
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

    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: RegistrarPagoScreen(repo: EquipoRepo.de(sesion), persona: Integrante({'username': 'lola', 'nombreDerby': 'Lola', 'rol': 'Quindes'})),
      ),
    );
    await asentar(tester);

    // Los 13 meses de siempre: se suman dos y se saca el de hoy.
    expect(find.byType(FilterChip), findsNWidgets(13));
    await tester.tap(find.text(etiqueta(mes(1))));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Registrar \$40.00 de 2 meses'), findsOneWidget);

    await tester.tap(find.text(etiqueta(mes(0))));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Registrar \$20.00 de ${nombre(mes(1))}'), findsOneWidget);
  });

  testWidgets('Un mes en revisión lo dice, no viene elegido y avisa al elegirlo (QA-061)', (tester) async {
    tester.view.physicalSize = const Size(390, 2400);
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
            return json({
              'exito': true,
              'meses': [
                {'mes': clave(mes(0)), 'estado': 'en_revision'},
              ],
            });
        }
        return json({'exito': true});
      }),
    )..token = 'A';
    final sesion = Sesion(api)..nombre = 'pivot';
    sesion.adminToken = 'T';

    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: RegistrarPagoScreen(repo: EquipoRepo.de(sesion), persona: Integrante({'username': 'lola', 'nombreDerby': 'Lola', 'rol': 'Quindes'})),
      ),
    );
    await asentar(tester);

    final enRevision = '${etiqueta(mes(0))} · en revisión';
    expect(find.text(enRevision), findsOneWidget);
    // Viene elegido el siguiente, no el que ya tiene comprobante.
    expect(find.widgetWithText(FilledButton, 'Registrar \$20.00 de ${nombre(mes(1))}'), findsOneWidget);
    expect(find.textContaining('comprobante subido'), findsNothing);

    await tester.tap(find.text(enRevision));
    await tester.pumpAndSettle();
    expect(find.textContaining('comprobante subido'), findsOneWidget);
  });
}
