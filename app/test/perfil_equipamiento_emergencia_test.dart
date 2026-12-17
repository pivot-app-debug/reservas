import 'dart:async';

import 'package:coach/ajustes/ajustes_screen.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/equipo/inventario_asistentes.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mi perfil › Equipamiento según la regla de préstamo del equipo (Victor,
/// 2026-12-17): con la regla de solo casos excepcionales la fila pide directo
/// el equipamiento de emergencia; si se presta, sigue abriendo Mi equipamiento;
/// si no se presta, la fila no aparece.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Solo emergencia: la fila pide el equipamiento y abre el asistente', (t) async {
    _pantallaGrande(t);
    final api = _ApiFalsa('tok-emergencia-1', inventario: Completer<Map<String, dynamic>>());
    final s = _sesion(api);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: AjustesScreen(sesion: s, eventos: EventosRepo(s)),
      ),
    );
    await t.pump();

    // Mientras no llega la regla no se decide: se ve «Equipamiento».
    expect(find.text('Equipamiento'), findsOneWidget);
    expect(find.text('Solicita equipamiento de emergencia'), findsNothing);

    api.inventario!.complete({
      'exito': true,
      'listas': [
        {'id': 'l1', 'nombre': 'Patines', 'tipo': 'tallas', 'seccion': 'equipamiento', 'activa': true, 'stock': <dynamic>[]},
      ],
      'prestamos': <dynamic>[],
      'reglaPrestamo': {'presta': 'excepcional', 'id': 'r1'},
    });
    await t.pumpAndSettle();

    expect(find.text('Solicita equipamiento de emergencia'), findsOneWidget);
    expect(find.text('Equipamiento'), findsNothing);

    await t.tap(find.text('Solicita equipamiento de emergencia'));
    await t.pumpAndSettle();
    expect(find.byType(PrestamoAsistente), findsOneWidget);
    expect(find.text('Equipamiento de emergencia'), findsOneWidget);
    expect(api.veces['getInventario'], 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('Se presta: la fila dice Equipamiento y abre Mi equipamiento', (t) async {
    _pantallaGrande(t);
    final api = _ApiFalsa('tok-presta-1', inventario: Completer<Map<String, dynamic>>());
    final s = _sesion(api);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: AjustesScreen(sesion: s, eventos: EventosRepo(s)),
      ),
    );
    api.inventario!.complete({
      'exito': true,
      'listas': [
        {'id': 'l1', 'nombre': 'Patines', 'tipo': 'tallas', 'seccion': 'equipamiento', 'activa': true, 'stock': <dynamic>[]},
      ],
      'prestamos': <dynamic>[],
      'reglaPrestamo': {'presta': 'si', 'id': 'r1'},
    });
    await t.pumpAndSettle();

    expect(find.text('Equipamiento'), findsOneWidget);
    expect(find.text('Solicita equipamiento de emergencia'), findsNothing);
    await t.tap(find.text('Equipamiento'));
    await t.pumpAndSettle();
    expect(find.text('Tu equipamiento'), findsOneWidget);
    expect(find.byType(PrestamoAsistente), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('No se presta: la fila de Equipamiento no aparece', (t) async {
    _pantallaGrande(t);
    final api = _ApiFalsa('tok-no-presta-1', inventario: Completer<Map<String, dynamic>>());
    final s = _sesion(api);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: AjustesScreen(sesion: s, eventos: EventosRepo(s)),
      ),
    );
    api.inventario!.complete({
      'exito': true,
      'listas': [
        {'id': 'l1', 'nombre': 'Patines', 'tipo': 'tallas', 'seccion': 'equipamiento', 'activa': true, 'stock': <dynamic>[]},
      ],
      'prestamos': <dynamic>[],
      'reglaPrestamo': {'presta': 'no', 'id': 'r1'},
    });
    await t.pumpAndSettle();

    expect(find.text('Equipamiento'), findsNothing);
    expect(find.text('Solicita equipamiento de emergencia'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Solo emergencia sin listas: muestra Equipamiento para no abrir un asistente vacío', (t) async {
    _pantallaGrande(t);
    final api = _ApiFalsa('tok-emergencia-sin-listas-1', inventario: Completer<Map<String, dynamic>>());
    final s = _sesion(api);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: AjustesScreen(sesion: s, eventos: EventosRepo(s)),
      ),
    );
    api.inventario!.complete({
      'exito': true,
      'listas': [
        {'id': 'b1', 'nombre': 'Botiquín', 'tipo': 'insumo', 'seccion': 'botiquin', 'activa': true, 'stock': <dynamic>[]},
      ],
      'prestamos': <dynamic>[],
      'reglaPrestamo': {'presta': 'excepcional', 'id': 'r1'},
    });
    await t.pumpAndSettle();

    expect(find.text('Equipamiento'), findsOneWidget);
    expect(find.text('Solicita equipamiento de emergencia'), findsNothing);
    expect(t.takeException(), isNull);
  });
}

Sesion _sesion(_ApiFalsa api) => Sesion(api)
  ..nombre = 'ana'
  ..datos = {'categoria': 'Mirlxs', 'necesitaPatines': 'Sí', 'necesitaProtecciones': 'Sí'};

void _pantallaGrande(WidgetTester t) {
  t.view.physicalSize = const Size(700 * 3, 1800 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

class _ApiFalsa extends Api {
  _ApiFalsa(String token, {this.inventario}) {
    this.token = token;
  }

  final Map<String, int> veces = {};
  final Completer<Map<String, dynamic>>? inventario;

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    veces[action] = (veces[action] ?? 0) + 1;
    if (action == 'getInventario') return inventario!.future;
    if (action == 'getMiEquipoLiga') return {'exito': true, 'mio': <String, dynamic>{}, 'listas': <dynamic>[], 'propio': <dynamic>[], 'equipo': 'Mirlxs'};
    if (action == 'getConfigEquipo') return {'exito': true, 'paisEquipo': 'EC'};
    return {'exito': true};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async => {'exito': true};

  @override
  Future<List<dynamic>> getLista(String action, [Map<String, Object?> params = const {}]) async => [];

  @override
  Future<List<dynamic>> restGet(String ruta) async => [];
}
