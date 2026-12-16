import 'package:coach/core/api.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/liga/directorio_screen.dart';
import 'package:coach/pivots/buscador_liga.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ligas en Pivot (Victor, 2026-12-16): tu liga primero y con tuerca, el
/// buscador en la barra, y el panel sin ciudad y con los interruptores que
/// guardan al instante.
class _ApiFalsa extends Api {
  final llamadas = <(String, Map<String, Object?>)>[];
  final ligas = [
    {
      'id': 'otra',
      'nombre': 'Otra Liga',
      'deporte': 'roller_derby',
      'ciudad': 'Lima',
      'pais': 'Perú',
      'logo': '',
      'contacto': <String, dynamic>{},
      'comunidad': <dynamic>[],
      'mia': false,
      'visible': true,
    },
    {
      'id': 'mía',
      'nombre': 'Mi Liga',
      'deporte': 'roller_derby',
      'ciudad': 'Quito',
      'pais': 'Ecuador',
      'logo': '',
      'contacto': <String, dynamic>{},
      'comunidad': <dynamic>[],
      'mia': true,
      'visible': true,
    },
  ];

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    llamadas.add((action, params));
    if (action == 'getDirectorioLigas') {
      return {
        'exito': true,
        'ligas': [for (final x in ligas) Map<String, dynamic>.from(x)],
      };
    }
    if (action == 'getComunidad') return {'exito': true, 'enlaces': <dynamic>[]};
    if (action == 'adminMiLigaDirectorio') {
      return {
        'exito': true,
        'liga': {
          'nombre': 'Mi Liga',
          'visible': true,
          'mostrar_comunidad': false,
          'contacto': {'nombre': 'Ana', 'telefono': '+593998690423'},
        },
      };
    }
    if (action == 'getEquipo') return {'personas': <dynamic>[]};
    if (action == 'getRolesEquipo') return {'roles': <dynamic>[]};
    if (action == 'getEquipoPublico') return {'tiers': <dynamic>[]};
    return {};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    llamadas.add((action, params));
    return {'exito': true};
  }

  Map<String, Object?>? get ultimoGuardadoDirectorio {
    for (final (accion, params) in llamadas.reversed) {
      if (accion == 'adminMiLigaDirectorio' && params['accion'] == 'guardar') return params;
    }
    return null;
  }
}

Sesion _sesion(_ApiFalsa api) => Sesion(api)
  ..esAdmin = true
  ..adminToken = 'x';

Widget _app(Widget home) => MaterialApp(theme: construirTema(Brightness.dark), home: home);

void main() {
  testWidgets('directorio: Buscar en la barra, tu liga primero con su ícono y tuerca para tu panel', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(390 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    final api = _ApiFalsa();
    await t.pumpWidget(_app(DirectorioLigasScreen(sesion: _sesion(api))));
    await t.pumpAndSettle();

    expect(find.text('Ligas en Pivot'), findsNothing);
    expect(find.text('Buscar'), findsOneWidget);
    expect(find.byTooltip('Tu liga'), findsOneWidget);
    expect(find.textContaining('(tu liga)'), findsNothing);
    expect(find.byTooltip('Editar tu liga en el directorio'), findsOneWidget);
    expect(t.getTopLeft(find.text('Mi Liga')).dy, lessThan(t.getTopLeft(find.text('Otra Liga')).dy));

    await t.tap(find.text('Buscar'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Otra');
    await t.pumpAndSettle();
    expect(find.text('Otra Liga'), findsOneWidget);
    expect(find.text('Mi Liga'), findsNothing);
    expect(find.byTooltip('Tu liga'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('panel: sin ciudad, redes de Comunidad y los interruptores guardan al instante', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(390 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    final api = _ApiFalsa();
    await t.pumpWidget(_app(MiLigaDirectorioScreen(sesion: _sesion(api))));
    await t.pumpAndSettle();

    expect(find.text('Aparecer en Ligas en Pivot'), findsOneWidget);
    expect(find.text('Mostrar la comunidad'), findsOneWidget);
    expect(find.text('Ciudad'), findsNothing);
    expect(find.text('Crear comunidades'), findsOneWidget);
    expect(find.text('Ana · +593998690423'), findsOneWidget);

    await t.tap(find.byType(SwitchListTile).first);
    await t.pumpAndSettle();
    final guardado = api.ultimoGuardadoDirectorio;
    expect(guardado?['visible'], isFalse);
    expect(guardado?.containsKey('ciudad'), isFalse);
    expect(t.takeException(), isNull);
  });

  testWidgets('ajustes de la liga: Ligas en Pivot sin el Panel de Pivot', (t) async {
    SharedPreferences.setMockInitialValues({});
    final api = _ApiFalsa();
    await t.pumpWidget(_app(Scaffold(body: FilasDirectorio(sesion: _sesion(api)))));
    await t.pumpAndSettle();
    expect(find.text('Ligas en Pivot'), findsOneWidget);
    expect(find.text('Panel de Pivot'), findsNothing);
    expect(t.takeException(), isNull);
  });

  test('el buscador de ajustes ya no encuentra el Panel de Pivot', () {
    expect(buscarAjustes('panel'), isEmpty);
  });
}
