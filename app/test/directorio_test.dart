import 'dart:convert';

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
/// guardan al instante. Contacto con el número, WhatsApp y llamar al lado
/// (Victor, 2026-12-17).
class _ApiFalsa extends Api {
  _ApiFalsa({this.canal = 'whatsapp'});
  final String canal;
  final llamadas = <(String, Map<String, Object?>)>[];
  bool publicaPropia = true;
  Map<String, dynamic> contactoPropio = {
    'nombre': 'Ana Derby',
    'username': 'Ana',
    'persona': 'ana',
    'telefono': '+593998690423',
    'correo': 'ana@example.com',
    'foto_perfil': '',
  };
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
      'canal': 'whatsapp',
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
      'canal': 'whatsapp',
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
        'canal': canal,
        'ligas': [
          for (final x in ligas)
            if (x['mia'] == true && x['visible'] != false)
              {...Map<String, dynamic>.from(x), 'contacto': Map<String, dynamic>.from(contactoPropio)}
            else
              Map<String, dynamic>.from(x),
        ],
      };
    }
    if (action == 'getComunidad') return {'exito': true, 'enlaces': <dynamic>[]};
    if (action == 'adminMiLigaDirectorio') {
      return {
        'exito': true,
        'liga': {'nombre': 'Mi Liga', 'visible': publicaPropia, 'mostrar_comunidad': publicaPropia, 'contacto': Map<String, dynamic>.from(contactoPropio)},
      };
    }
    if (action == 'getEquipo') {
      return {
        'personas': [
          {
            'username': 'caro',
            'nombreDerby': 'Carolina',
            'fotoPerfil': '',
            'prefijo': '593',
            'telefono': '0991234567',
            'email': 'caro@example.com',
            'rol': 'Mirlxs',
          },
        ],
      };
    }
    if (action == 'getRolesEquipo') return {'roles': <dynamic>[]};
    if (action == 'getEquipoPublico') return {'tiers': <dynamic>[]};
    return {};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    llamadas.add((action, params));
    if (action == 'adminMiLigaDirectorio' && params['accion'] == 'guardar') {
      // Así llega el contacto al servidor: como texto del formulario. Un Map
      // de Dart se vuelve "{clave: valor}" y no se puede leer como JSON.
      final crudo = params['contacto'];
      final texto = crudo is String ? crudo : '$crudo';
      try {
        final m = jsonDecode(texto);
        contactoPropio = m is Map ? Map<String, dynamic>.from(m) : <String, dynamic>{};
      } catch (_) {
        contactoPropio = <String, dynamic>{};
      }
      if (params['publica'] is bool) publicaPropia = params['publica']! as bool;
    }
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
    expect(find.byTooltip('Editar tu liga en Pivot'), findsOneWidget);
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

    expect(find.text('Tu liga en Pivot'), findsOneWidget);
    expect(find.text('Tu liga en el directorio'), findsNothing);
    expect(find.text('Liga pública'), findsOneWidget);
    expect(find.text('Aparecer en Ligas en Pivot'), findsNothing);
    expect(find.text('Mostrar la comunidad'), findsNothing);
    expect(find.text('Enlaces de comunidad visibles para otras ligas, menos los grupos de WhatsApp.'), findsOneWidget);
    expect(find.text('Ciudad'), findsNothing);
    expect(find.text('Crear comunidades'), findsOneWidget);
    expect(find.text('Persona de contacto'), findsNothing);
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('Ana Derby'), findsNothing);
    expect(find.text('+593998690423'), findsOneWidget);

    await t.tap(find.byType(SwitchListTile).first);
    await t.pumpAndSettle();
    final guardado = api.ultimoGuardadoDirectorio;
    expect(guardado?['publica'], isFalse);
    expect(guardado?.containsKey('visible'), isFalse);
    expect(guardado?.containsKey('mostrarComunidad'), isFalse);
    expect(guardado?.containsKey('ciudad'), isFalse);
    expect(t.takeException(), isNull);
  });

  testWidgets('panel: la persona de contacto se guarda, se conserva al volver y sale en el directorio', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(390 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    final api = _ApiFalsa();
    final sesion = _sesion(api);
    await t.pumpWidget(_app(MiLigaDirectorioScreen(sesion: sesion)));
    await t.pumpAndSettle();

    await t.tap(find.text('Ana'));
    await t.pumpAndSettle();
    expect(find.text('Carolina'), findsOneWidget);
    await t.tap(find.text('Carolina'));
    await t.pumpAndSettle();

    // El contacto viaja como JSON y guarda persona, usuario, teléfono y correo.
    final guardado = api.ultimoGuardadoDirectorio;
    final contacto = jsonDecode('${guardado?['contacto']}') as Map<String, dynamic>;
    expect(contacto['persona'], 'caro');
    expect(contacto['username'], 'caro');
    expect(contacto['telefono'], '+593991234567');
    expect(contacto['correo'], 'caro@example.com');
    expect(find.text('caro'), findsOneWidget);
    expect(find.text('+593991234567'), findsOneWidget);
    expect(find.text('Ana'), findsNothing);

    // Salir y volver: la pantalla se abre de nuevo y carga lo guardado.
    await t.pumpWidget(_app(const SizedBox()));
    await t.pumpWidget(_app(MiLigaDirectorioScreen(sesion: sesion)));
    await t.pumpAndSettle();
    expect(find.text('caro'), findsOneWidget);
    expect(find.text('+593991234567'), findsOneWidget);
    expect(find.text('Ana'), findsNothing);

    // Si la liga es pública, la persona se ve en el directorio.
    await t.pumpWidget(_app(DirectorioLigasScreen(sesion: sesion)));
    await t.pumpAndSettle();
    expect(find.text('caro'), findsOneWidget);
    expect(find.text('+593991234567'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('directorio: contacto con avatar y nombre, número con WhatsApp y llamar, y correo', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(390 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    final api = _ApiFalsa();
    api.ligas[0]['contacto'] = <String, dynamic>{
      'username': 'Beto',
      'nombre': 'Beto Derby',
      'telefono': '+51999888777',
      'correo': 'beto@example.com',
      'foto_perfil': '',
    };
    await t.pumpWidget(_app(DirectorioLigasScreen(sesion: _sesion(api))));
    await t.pumpAndSettle();

    expect(find.text('Beto'), findsOneWidget);
    expect(find.text('Beto Derby'), findsNothing);
    expect(find.text('+51999888777'), findsOneWidget);
    await t.tap(find.text('Otra Liga'));
    await t.pumpAndSettle();
    expect(find.text('Beto'), findsWidgets);
    expect(find.text('+51999888777'), findsWidgets);
    expect(find.text('beto@example.com'), findsOneWidget);
    expect(find.text('Abrir WhatsApp'), findsNothing);
    expect(find.byTooltip('Escribir por WhatsApp'), findsOneWidget);
    expect(find.byTooltip('Llamar'), findsOneWidget);
    expect(find.text('Persona de contacto'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('directorio: sin botón de WhatsApp si la liga de quien mira no usa WhatsApp', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(390 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    final api = _ApiFalsa(canal: 'telegram');
    api.ligas[0]['contacto'] = <String, dynamic>{'username': 'Beto', 'telefono': '+51999888777', 'correo': 'beto@example.com'};
    await t.pumpWidget(_app(DirectorioLigasScreen(sesion: _sesion(api))));
    await t.pumpAndSettle();
    await t.tap(find.text('Otra Liga'));
    await t.pumpAndSettle();
    expect(find.text('Abrir WhatsApp'), findsNothing);
    expect(find.byTooltip('Escribir por WhatsApp'), findsNothing);
    expect(find.byTooltip('Llamar'), findsNothing);
    expect(find.text('+51999888777'), findsWidgets);
    expect(find.text('beto@example.com'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('directorio: sin botón de WhatsApp si la liga que muestra el contacto no usa WhatsApp', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(390 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    final api = _ApiFalsa();
    api.ligas[0]['contacto'] = <String, dynamic>{'username': 'Beto', 'telefono': '+51999888777', 'correo': 'beto@example.com'};
    api.ligas[0]['canal'] = 'signal';
    await t.pumpWidget(_app(DirectorioLigasScreen(sesion: _sesion(api))));
    await t.pumpAndSettle();
    await t.tap(find.text('Otra Liga'));
    await t.pumpAndSettle();
    expect(find.text('Abrir WhatsApp'), findsNothing);
    expect(find.byTooltip('Escribir por WhatsApp'), findsNothing);
    expect(find.byTooltip('Llamar'), findsNothing);
    expect(find.text('+51999888777'), findsWidgets);
    expect(find.text('beto@example.com'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('directorio: una liga oculta no muestra su contacto', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(390 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    final api = _ApiFalsa();
    api.ligas[1]['visible'] = false;
    api.ligas[1]['contacto'] = <String, dynamic>{'username': 'Carla', 'telefono': '+593900000000'};
    await t.pumpWidget(_app(DirectorioLigasScreen(sesion: _sesion(api))));
    await t.pumpAndSettle();
    expect(find.textContaining('Oculta'), findsOneWidget);
    expect(find.text('Carla'), findsNothing);
    await t.tap(find.text('Mi Liga'));
    await t.pumpAndSettle();
    expect(find.text('Tu liga no es pública: su contacto y su comunidad no se muestran a otras ligas.'), findsOneWidget);
    expect(find.text('Carla'), findsNothing);
    expect(find.text('+593900000000'), findsNothing);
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
