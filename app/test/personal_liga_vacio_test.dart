import 'package:coach/core/api.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/pivots/categorias_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Personal de liga vacío (Victor, 2026-12-17): sin Copiar enlace, con Crear
/// un enlace nuevo justo debajo de Invitar a tu liga y con Ver más cuando el
/// texto es largo. Con miembros queda como estaba.
class _ApiPersonal extends Api {
  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    if (action == 'adminPersonalLiga') return {'exito': true, 'codigo': 'abc123'};
    return {'exito': true};
  }

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async => {'exito': true};
}

Future<void> _abrir(WidgetTester t, {required bool conMiembros, required String token}) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = const Size(400, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final s = Sesion(_ApiPersonal())
    ..esAdmin = true
    ..adminToken = token;
  await t.pumpWidget(
    MaterialApp(
      theme: construirTema(Brightness.light),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: PersonalLigaScreen(sesion: s, embebido: true, conMiembros: conMiembros),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('vacío: un solo botón Invitar a Personal de liga, sin Copiar ni Crear un enlace nuevo', (t) async {
    await _abrir(t, conMiembros: false, token: 'personal-vacio-1');
    // Un solo botón (Victor, 18-12-2026).
    expect(find.text('Invitar a Personal de liga'), findsOneWidget);
    expect(find.text('Copiar enlace'), findsNothing);
    expect(find.text('Crear un enlace nuevo'), findsNothing);
    expect(find.text('Invitar a alguien de la liga'), findsNothing);
  });

  testWidgets('vacío: Ver más aparece si el texto es largo y expande con animación', (t) async {
    await _abrir(t, conMiembros: false, token: 'personal-vacio-2');
    expect(find.text('Ver más'), findsOneWidget);
    final intro = find.byKey(const ValueKey('personal-intro'));
    final altoAntes = t.getSize(intro).height;
    expect(altoAntes, lessThanOrEqualTo(160));

    await t.tap(find.text('Ver más'));
    await t.pumpAndSettle();
    expect(find.text('Ver menos'), findsOneWidget);
    final altoDespues = t.getSize(intro).height;
    expect(altoDespues, greaterThan(altoAntes));

    await t.tap(find.text('Ver menos'));
    await t.pumpAndSettle();
    expect(find.text('Ver más'), findsOneWidget);
    expect(t.getSize(intro).height, closeTo(altoAntes, 0.5));
  });

  testWidgets('con miembros: un solo botón Invitar a Personal de liga', (t) async {
    await _abrir(t, conMiembros: true, token: 'personal-miembros-1');
    expect(find.text('Invitar a Personal de liga'), findsOneWidget);
    expect(find.text('Copiar enlace'), findsNothing);
    expect(find.text('Crear un enlace nuevo'), findsNothing);
    expect(find.text('Ver más'), findsNothing);
    expect(find.text('Enlace de invitación'), findsOneWidget);
    expect(find.text('Todavía no hay personal de liga'), findsNothing);
  });
}
