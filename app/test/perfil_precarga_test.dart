import 'package:coach/ajustes/ajustes_screen.dart';
import 'package:coach/ajustes/identidad_screen.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mi perfil precargado (Victor, 2026-12-16): al abrir Mi perfil se buscan en
/// paralelo los datos de las secciones; el pin de la dirección queda listo para
/// que Identidad y dirección abra sin esperar, y no se pide dos veces.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('cargarPaisEquipo: dos pedidos a la vez usan la misma respuesta', () async {
    final api = _ApiFalsa();
    final s = Sesion(api);
    await Future.wait([s.cargarPaisEquipo(), s.cargarPaisEquipo()]);
    expect(api.veces['getConfigEquipo'], 1);
    expect(s.paisEquipo, 'EC');
  });

  test('Identidad y dirección: precargar pide el pin una sola vez', () async {
    final s = _sesionConDireccion();
    var pedidos = 0;
    await http.runWithClient(
      () => Future.wait([IdentidadScreen.precargar(s), IdentidadScreen.precargar(s)]),
      () => MockClient((_) async {
        pedidos++;
        return http.Response('[{"lat":"0.1","lon":"-78.5"}]', 200);
      }),
    );
    expect(pedidos, 1);
  });

  test('Identidad y dirección: con el pin guardado no se busca de nuevo', () async {
    final s = _sesionConDireccion();
    s.datos = {...s.datos, 'direccionLat': '0.1', 'direccionLng': '-78.5'};
    var pedidos = 0;
    await http.runWithClient(
      () => IdentidadScreen.precargar(s),
      () => MockClient((_) async {
        pedidos++;
        return http.Response('[]', 200);
      }),
    );
    expect(pedidos, 0);
  });

  testWidgets('Identidad y dirección abre con el pin precargado, sin carga visible', (t) async {
    _pantallaGrande(t);
    final s = _sesionConDireccion();
    await http.runWithClient(() => IdentidadScreen.precargar(s), () => MockClient((_) async => http.Response('[{"lat":"0.1","lon":"-78.5"}]', 200)));

    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: IdentidadScreen(sesion: s),
      ),
    );
    await t.pump();

    // El mapa ya tiene el pin de la dirección y no queda el indicador de
    // búsqueda (Victor, 2026-12-16).
    expect(find.text('Mover el pin'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Abrir Mi perfil lanza en paralelo la búsqueda del pin de la dirección', (t) async {
    _pantallaGrande(t);
    final api = _ApiFalsa();
    final s = _sesionConDireccion(api);
    final repo = EventosRepo(s);
    var pedidos = 0;
    await http.runWithClient(
      () async {
        await t.pumpWidget(
          MaterialApp(
            theme: construirTema(Brightness.dark),
            home: AjustesScreen(sesion: s, eventos: repo),
          ),
        );
        await t.pump();
        await t.pump(const Duration(milliseconds: 100));
      },
      () => MockClient((_) async {
        pedidos++;
        return http.Response('[{"lat":"0.1","lon":"-78.5"}]', 200);
      }),
    );

    // El pin de identidad/dirección se pide al abrir Mi perfil, antes de
    // entrar a la sección, y una sola vez (Victor, 2026-12-16).
    expect(pedidos, 1);
    // El país del equipo y la ficha de Equipo también se pidieron una sola vez
    // aunque la sección de identidad y la fila de roles los vuelvan a pedir.
    expect(api.veces['getConfigEquipo'], 1);
    expect(api.veces['getEquipo'], 1);
    expect(t.takeException(), isNull);
  });
}

Sesion _sesionConDireccion([Api? api]) =>
    Sesion(api ?? _ApiFalsa())..datos = {'callePrincipal': 'Calle 1', 'numeracion': '10', 'sector': 'Centro', 'canton': 'Quito'};

void _pantallaGrande(WidgetTester t) {
  t.view.physicalSize = const Size(700 * 3, 1800 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

class _ApiFalsa extends Api {
  final Map<String, int> veces = {};

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    veces[action] = (veces[action] ?? 0) + 1;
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
