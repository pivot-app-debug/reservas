import 'dart:async';

import 'package:coach/ajustes/ajustes_screen.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/esqueleto.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mi perfil precargado (Victor, 2026-12-16): Equipamiento sale al abrir sin
/// esperar el pedido, se pide una sola vez en paralelo y la sección abre con
/// lo ya cargado, sin esqueleto ni otro pedido.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Equipamiento sale al abrir Mi perfil y se pide una sola vez', (t) async {
    _pantallaGrande(t);
    final api = _ApiFalsa('tok-mi-perfil-1');
    final s = _sesion(api);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: AjustesScreen(sesion: s, eventos: EventosRepo(s)),
      ),
    );
    await t.pump();

    // La fila está desde el primer cuadro, aunque inventario todavía no
    // responde (Victor, 2026-12-16): antes esperaba a la regla de préstamo.
    expect(find.text('Equipamiento'), findsOneWidget);
    expect(api.veces['getInventario'], 1);

    api.inventario.complete({
      'exito': true,
      'listas': <dynamic>[],
      'prestamos': <dynamic>[],
      'reglaPrestamo': {'presta': 'excepcional'},
    });
    await t.pumpAndSettle();

    // Todos los pedidos de Mi perfil corren una sola vez al abrir.
    expect(api.veces['getInventario'], 1);
    expect(api.veces['getMiEquipoLiga'], 1);
    expect(api.veces['getMisExcepciones'], 1);
    expect(api.veces['getMiSaldo'], 1);
    expect(api.veces['getConfigEquipo'], 1);
    expect(api.veces['getEquipo'], 1);
    expect(api.posts['getTransparencia'], 1);
    expect(api.veces['getCatalogoNotificaciones'], 1);
    expect(api.veces['getPreferenciasPush'], 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('Equipamiento y Mi equipamiento abren con lo precargado, sin esqueleto ni otro pedido', (t) async {
    _pantallaGrande(t);
    final api = _ApiFalsa('tok-mi-perfil-2');
    final s = _sesion(api);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: AjustesScreen(sesion: s, eventos: EventosRepo(s)),
      ),
    );
    api.inventario.complete({
      'exito': true,
      'listas': <dynamic>[],
      'prestamos': <dynamic>[],
      'reglaPrestamo': {'presta': 'excepcional'},
    });
    await t.pumpAndSettle();

    await t.tap(find.text('Equipamiento'));
    await t.pumpAndSettle();
    expect(find.text('Tu equipamiento'), findsOneWidget);
    expect(find.byType(Esqueleto), findsNothing);
    expect(api.veces['getInventario'], 1);

    // Dentro, «Tu equipamiento» (Mi equipamiento) también abre al instante
    // con lo que trajo Mi perfil.
    await t.tap(find.text('Tu equipamiento'));
    await t.pumpAndSettle();
    expect(find.text('Mi equipamiento'), findsOneWidget);
    expect(find.byType(Esqueleto), findsNothing);
    expect(api.veces['getMiEquipoLiga'], 1);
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
  _ApiFalsa(String token) {
    this.token = token;
  }

  final Map<String, int> veces = {};
  final Map<String, int> posts = {};
  final inventario = Completer<Map<String, dynamic>>();

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    veces[action] = (veces[action] ?? 0) + 1;
    if (action == 'getInventario') return inventario.future;
    if (action == 'getMiEquipoLiga') return {'exito': true, 'mio': <String, dynamic>{}, 'listas': <dynamic>[], 'propio': <dynamic>[], 'equipo': 'Mirlxs'};
    if (action == 'getConfigEquipo') return {'exito': true, 'paisEquipo': 'EC'};
    return {'exito': true};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    posts[action] = (posts[action] ?? 0) + 1;
    return {'exito': true};
  }

  @override
  Future<List<dynamic>> getLista(String action, [Map<String, Object?> params = const {}]) async => [];

  @override
  Future<List<dynamic>> restGet(String ruta) async => [];
}
