import 'package:coach/core/api.dart';
import 'package:coach/core/config_liga.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/pivots/ajustes_liga_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Nombre de la liga (Victor, 2026-12-16): debajo del logo, con el nombre de
/// un equipo o uno escrito a mano, y se guarda en `config_app.nombre_liga`.
class _ApiFalsa extends Api {
  final llamadas = <(String, Map<String, Object?>)>[];
  Map<String, Object?> config = {
    'exito': true,
    'nombreLiga': 'Liga Vieja',
    'pais': 'EC',
    'ciudad': 'Quito',
    'zonaHoraria': 'America/Guayaquil',
    'moneda': r'$',
    'monedaCodigo': 'USD',
    'logo': '',
    'logoEquipo': '',
    'logoLiga': '',
    'reglas': <String, dynamic>{},
  };

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    llamadas.add((action, params));
    if (action == 'getConfigLiga') return Map<String, dynamic>.from(config);
    if (action == 'getEquipoPublico') {
      return {
        'tiers': [
          {'id': 'q1', 'nombre': 'Quindes', 'logo': ''},
          {'id': 'm1', 'nombre': 'Mirlxs', 'logo': ''},
        ],
      };
    }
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

void main() {
  testWidgets('Ajustes de la liga: Nombre de la liga debajo del logo, con equipo o texto', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(390 * 3, 1000 * 3);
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

    // Debajo de la fila Logo (Victor, 2026-12-16).
    expect(find.text('Nombre de la liga'), findsOneWidget);
    expect(find.text('Liga Vieja'), findsOneWidget);
    expect(t.getTopLeft(find.text('Nombre de la liga')).dy, greaterThan(t.getTopLeft(find.text('Logo')).dy));
    expect(ConfigLiga.de(s).nombreLiga, 'Liga Vieja');

    // Usar el nombre de uno de los equipos.
    await t.tap(find.text('Nombre de la liga'));
    await t.pumpAndSettle();
    expect(find.text('Usar el nombre de un equipo'), findsOneWidget);
    await t.tap(find.text('Mirlxs'));
    await t.pumpAndSettle();
    expect(api.ultimoGuardado?['nombreLiga'], 'Mirlxs');
    expect(ConfigLiga.de(s).nombreLiga, 'Mirlxs');
    expect(find.text('Mirlxs'), findsWidgets);

    // Esperar a que se vaya el aviso "Guardado" para que no tape el botón.
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();

    // Escribir un nombre propio.
    await t.tap(find.text('Nombre de la liga'));
    await t.pumpAndSettle();
    await t.tap(find.text('Escribir un nombre'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Liga del Sur');
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Guardar'));
    await t.pumpAndSettle();
    expect(api.ultimoGuardado?['nombreLiga'], 'Liga del Sur');
    expect(ConfigLiga.de(s).nombreLiga, 'Liga del Sur');
    expect(find.text('Liga del Sur'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
