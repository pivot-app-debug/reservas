import 'package:coach/core/api.dart';
import 'package:coach/core/config_liga.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/pivots/ajustes_liga_screen.dart';
import 'package:coach/pivots/editores_liga.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// País y región de la liga (Victor, 2026-12-15): los cuatro ajustes van juntos
/// y, al cambiar el país, la ciudad se vacía y la moneda y la zona horaria se
/// ponen según el país con el mapa de crear liga.
void main() {
  test('cambiosDePais: ciudad vacía y moneda y zona del país', () {
    final c = cambiosDePais('AR');
    expect(c['pais'], 'AR');
    expect(c['ciudad'], '');
    expect(c['monedaCodigo'], 'ARS');
    expect(c['moneda'], r'$');
    expect(c['zonaHoraria'], 'America/Argentina/Buenos_Aires');
  });

  testWidgets('Ajustes de la liga: País y región agrupa sus filas y el país manda', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(390 * 3, 1200 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    final api = _ApiFalsa();
    final s = Sesion(api)
      ..esAdmin = true
      ..adminToken = 'x';
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: AjustesLigaScreen(sesion: s, pestana: true),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('PAÍS Y REGIÓN'), findsOneWidget);
    await t.ensureVisible(find.text('País'));
    await t.pumpAndSettle();
    await t.tap(find.text('País'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Argentina');
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(ListTile, 'Argentina'));
    await t.pumpAndSettle();

    // Cambiar el país pide confirmación (Victor, 2026-12-16).
    expect(find.text('¿Cambiar el país?'), findsOneWidget);
    expect(find.textContaining('restablece la ciudad'), findsOneWidget);
    await t.tap(find.widgetWithText(FilledButton, 'Cambiar'));
    await t.pumpAndSettle();

    final guardado = api.ultimoGuardado;
    expect(guardado?['pais'], 'AR');
    expect(guardado?['ciudad'], '');
    expect(guardado?['monedaCodigo'], 'ARS');
    expect(guardado?['moneda'], r'$');
    expect(guardado?['zonaHoraria'], 'America/Argentina/Buenos_Aires');
    // La pantalla muestra los valores nuevos sin recargar (Victor, 2026-12-16).
    expect(find.text('Argentina'), findsOneWidget);
    expect(ConfigLiga.de(s).pais, 'AR');
    expect(ConfigLiga.de(s).ciudad, '');
    expect(ConfigLiga.de(s).monedaCodigo, 'ARS');
    expect(ConfigLiga.de(s).zonaHoraria, 'America/Argentina/Buenos_Aires');
    expect(t.takeException(), isNull);
  });
}

class _ApiFalsa extends Api {
  final llamadas = <(String, Map<String, Object?>)>[];
  Map<String, Object?> config = {'exito': true, 'pais': 'EC', 'ciudad': 'Quito', 'zonaHoraria': 'America/Guayaquil', 'moneda': r'$', 'monedaCodigo': 'USD'};

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    llamadas.add((action, params));
    if (action == 'getConfigLiga') return Map<String, dynamic>.from(config);
    if (action == 'getEquipoPublico') return {'tiers': []};
    if (action == 'getEquipo') return {'personas': []};
    return {};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    llamadas.add((action, params));
    if (action == 'adminGuardarConfigLiga') {
      config = {...config, ...params};
      return Map<String, dynamic>.from(config);
    }
    return {'exito': true};
  }

  Map<String, Object?>? get ultimoGuardado {
    for (final (accion, params) in llamadas.reversed) {
      if (accion == 'adminGuardarConfigLiga') return params;
    }
    return null;
  }
}
