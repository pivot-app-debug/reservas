import 'package:coach/core/api.dart';
import 'package:coach/core/config_liga.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/pivots/ajustes_liga_screen.dart';
import 'package:coach/pivots/categorias_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Logo de la liga por defecto (Victor, 2026-12-12): el propio manda; sin logo
/// propio se usa el del equipo elegido en Ajustes de la liga o, sin elegir, el
/// del primero en el orden de Equipos.

const _quindes = {'id': 'q1', 'nombre': 'Quindes', 'logo': 'https://pivot.test/quindes.png'};
const _sinLogo = {'id': 's1', 'nombre': 'Nuevxs', 'logo': ''};
const _mirlxs = {'id': 'm1', 'nombre': 'Mirlxs', 'logo': 'https://pivot.test/mirlxs.png'};

/// Api falsa: equipos de la liga, su configuración y lo que se guarda.
class _ApiFalsa extends Api {
  final llamadas = <(String, Map<String, Object?>)>[];

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    llamadas.add((action, params));
    if (action == 'getConfigLiga') return {'exito': true, 'logo': '', 'logoEquipo': '', 'logoLiga': 'https://pivot.test/quindes.png'};
    if (action == 'getEquipoPublico') {
      return {
        'tiers': [_quindes, _sinLogo, _mirlxs],
      };
    }
    if (action == 'getEquipo') return {'personas': []};
    return {};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    llamadas.add((action, params));
    if (action == 'adminGuardarConfigLiga') return {'exito': true, ...params};
    return {};
  }

  Map<String, Object?>? get ultimoGuardado {
    for (final (accion, params) in llamadas.reversed) {
      if (accion == 'adminGuardarConfigLiga') return params;
    }
    return null;
  }
}

void main() {
  group('logoDeLaLiga: qué logo se muestra', () {
    test('sin logo propio usa el del primer equipo', () {
      final r = logoDeLaLiga(propio: '', elegido: '', equipos: [_quindes, _mirlxs]);
      expect(r.url, 'https://pivot.test/quindes.png');
      expect(r.equipo, 'Quindes');
    });

    test('el logo propio manda sobre el del equipo elegido', () {
      final r = logoDeLaLiga(propio: 'https://pivot.test/liga.png', elegido: 'm1', equipos: [_quindes, _mirlxs]);
      expect(r.url, 'https://pivot.test/liga.png');
      expect(r.equipo, '');
    });

    test('con un equipo elegido usa el suyo', () {
      final r = logoDeLaLiga(propio: '', elegido: 'm1', equipos: [_quindes, _mirlxs]);
      expect(r.url, 'https://pivot.test/mirlxs.png');
      expect(r.equipo, 'Mirlxs');
    });

    test('si el equipo elegido no tiene logo, usa el del primero que tenga', () {
      final r = logoDeLaLiga(propio: '', elegido: 's1', equipos: [_quindes, _sinLogo, _mirlxs]);
      expect(r.url, 'https://pivot.test/quindes.png');
      expect(r.equipo, 'Quindes');
    });

    test('el primer equipo sin logo no tapa al siguiente que sí tiene', () {
      final r = logoDeLaLiga(propio: '', elegido: '', equipos: [_sinLogo, _mirlxs]);
      expect(r.url, 'https://pivot.test/mirlxs.png');
      expect(r.equipo, 'Mirlxs');
    });

    test('sin ningún equipo con logo, o sin equipos, no hay logo', () {
      expect(logoDeLaLiga(propio: '', elegido: '', equipos: [_sinLogo]).url, '');
      expect(logoDeLaLiga(propio: '', elegido: 'x', equipos: const []).url, '');
    });
  });

  group('Ajustes de la liga', () {
    Widget app(Sesion s) => MaterialApp(
      theme: construirTema(Brightness.dark),
      home: AjustesLigaScreen(sesion: s, pestana: true),
    );

    Sesion sesionPivot() => Sesion(_ApiFalsa())
      ..esAdmin = true
      ..adminToken = 'x';

    testWidgets('la fila Logo dice de qué equipo es el logo que se ve', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(390 * 3, 800 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(app(sesionPivot()));
      await t.pump(const Duration(milliseconds: 600));

      expect(find.text('Logo'), findsOneWidget);
      // Sin logo propio es el del primer equipo de la liga (Victor, 2026-12-12).
      expect(find.text('El logo de Quindes'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('la fila Logo muestra el logo a la izquierda, no a la derecha', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(390 * 3, 800 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      await t.pumpWidget(app(sesionPivot()));
      await t.pump(const Duration(milliseconds: 600));

      final fila = t.getRect(find.text('Logo'));
      final logos = [for (final e in find.byType(LogoEquipo).evaluate()) (e.renderObject! as RenderBox).localToGlobal(Offset.zero)];
      final enLaFila = logos.where((o) => o.dy > fila.top - 30 && o.dy < fila.bottom + 30).toList();
      // Uno solo en la fila (no se repite a la derecha) y a la izquierda del título.
      expect(enLaFila.length, 1);
      expect(enLaFila.first.dx, lessThan(fila.left));
    });

    testWidgets('elegir el logo de un equipo lo guarda y quita el logo propio', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(390 * 3, 800 * 3);
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      final s = sesionPivot();
      await t.pumpWidget(app(s));
      await t.pump(const Duration(milliseconds: 600));

      await t.tap(find.text('Logo'));
      await t.pumpAndSettle();
      expect(find.text('Logo de la liga'), findsOneWidget);
      expect(find.text('Subir un logo propio'), findsOneWidget);
      expect(find.text('Usar el logo de un equipo'), findsOneWidget);

      await t.tap(find.text('Mirlxs'));
      await t.pumpAndSettle();

      final guardado = (s.api as _ApiFalsa).ultimoGuardado;
      expect(guardado?['logo'], '');
      expect(guardado?['logoEquipo'], 'm1');
      expect(t.takeException(), isNull);
    });
  });
}
