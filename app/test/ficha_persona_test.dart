import 'dart:convert';

import 'package:coach/core/api.dart';
import 'package:coach/core/banner_ayuda.dart';
import 'package:coach/core/flotante.dart';
import 'package:coach/core/movimiento.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/equipo/emergencia_screen.dart';
import 'package:coach/equipo/equipo_modelos.dart';
import 'package:coach/equipo/equipo_repo.dart';
import 'package:coach/equipo/persona_screen.dart';
import 'package:coach/eventos/widgets_comunes.dart' show AvatarPersona;
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ficha de una persona (Victor, 2026-12-15): el pill con avatar y nombre al
/// scrollear y el selector de equipo cuando la liga no tiene reglas.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  http.Response json(Map<String, dynamic> m) => http.Response(jsonEncode(m), 200, headers: {'content-type': 'application/json; charset=utf-8'});

  (Sesion, EquipoRepo) armar({bool conReglas = false, List<Map<String, dynamic>> pivots = const [], List<String>? llamadas}) {
    SharedPreferences.setMockInitialValues({});
    final api = Api(
      client: MockClient((r) async {
        final p = r.method == 'POST' ? Uri.splitQueryString(r.body) : r.url.queryParameters;
        if (llamadas != null && p['action'] != null) llamadas.add(p['action']!);
        switch (p['action']) {
          case 'getConfigLiga':
            return json({'exito': true, 'reglas': const <String, dynamic>{}});
          case 'getTiers':
            return json({
              'tiers': [
                {'nombre': 'Quindes', 'es_default': false, 'min_clases': 0, 'min_puntos': 0, 'requisitos': const <String, dynamic>{}},
                {'nombre': 'Mirlxs', 'es_default': true, 'min_clases': 0, 'min_puntos': 0, 'requisitos': const <String, dynamic>{}},
              ],
            });
          case 'adminPivots':
            return json({'exito': true, 'pivots': pivots, 'misAreas': const <String>[]});
        }
        return json({'exito': true});
      }),
    )..token = 'A';
    final sesion = Sesion(api)..nombre = 'ana';
    sesion.adminToken = 'T';
    sesion.esAdmin = true;
    final repo = EquipoRepo.de(sesion);
    repo.tiers = {
      'Quindes': {'nombre': 'Quindes', 'es_default': false, 'min_clases': conReglas ? 8 : 0, 'min_puntos': 0, 'requisitos': const <String, dynamic>{}},
      'Mirlxs': {'nombre': 'Mirlxs', 'es_default': true, 'min_clases': 0, 'min_puntos': 0, 'requisitos': const <String, dynamic>{}},
    };
    repo.personas = [
      Integrante({'username': 'lola', 'nombreDerby': 'Lola', 'rol': 'Quindes', 'estado': 'Activx', 'tierModo': 'auto', 'roles': const []}),
    ];
    return (sesion, repo);
  }

  testWidgets('Al scrollear, avatar y nombre van en un pill; si el nombre no entra, queda el avatar', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (_, repo) = armar();
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: PersonaScreen(repo: repo, username: 'lola'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();

    final avatar = find.descendant(of: find.byType(BarraPivot), matching: find.byType(AvatarPersona));
    expect(avatar, findsOneWidget);
    final pill = find.ancestor(of: avatar, matching: find.byType(PillFlotante));
    expect(pill, findsOneWidget);
    expect(find.descendant(of: pill, matching: find.text('Lola')), findsOneWidget);

    // En un teléfono angosto el nombre ya no entra: queda solo el avatar.
    tester.view.physicalSize = const Size(240, 800);
    await tester.pumpAndSettle();
    expect(find.descendant(of: pill, matching: find.text('Lola')), findsNothing);
    expect(avatar, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Sin reglas de subir o bajar de equipo, el selector no ofrece Automático', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (_, repo) = armar();
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: PersonaScreen(repo: repo, username: 'lola'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('En Quindes'), findsOneWidget);
    await tester.tap(find.text('En Quindes'));
    await tester.pumpAndSettle();
    expect(find.text('Automático'), findsNothing);
    expect(find.text('En Mirlxs'), findsOneWidget);
    Navigator.of(tester.element(find.text('En Mirlxs'))).pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Estado: textos nuevos y la explicación va en una tarjeta con clave', (tester) async {
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    TarjetasOcultas.instancia.reiniciar();
    final (_, repo) = armar(conReglas: true);
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: PersonaScreen(repo: repo, username: 'lola'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Activx'));
    await tester.pumpAndSettle();
    expect(find.text('Fuera por un tiempo.'), findsOneWidget);
    expect(find.text('Fuera por enfermedad.'), findsOneWidget);
    expect(find.text('Situación personal o fuerza mayor.'), findsOneWidget);
    expect(find.text('Fuera por otro motivo.'), findsOneWidget);
    expect(find.text('De viaje por un tiempo definido'), findsOneWidget);
    final banner = tester.widget<BannerAyuda>(find.byType(BannerAyuda));
    expect(banner.clave, 'ficha_estados');
    await tester.ensureVisible(find.text('¿Cómo funcionan los estados?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('¿Cómo funcionan los estados?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ausente es el único estado en el que el equipo puede cambiar'), findsOneWidget);
    expect(find.textContaining('pasa automáticamente a Activx'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ficha de emergencia: muestra el seguro con su contacto', (tester) async {
    final (_, repo) = armar();
    repo.fichaPrueba = {'seguro': 'Saludsa', 'seguro_contacto': '0991234567'};
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: EmergenciaScreen(repo: repo, persona: Integrante({'username': 'lola', 'nombreDerby': 'Lola'})),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Saludsa'), findsOneWidget);
    expect(find.text('Seguro privado · 0991234567'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Consultas o dudas: la lista se adelanta con la ficha, no sugiere a quien se ve y no vuelve a pedirse', (tester) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final llamadas = <String>[];
    final (_, repo) = armar(
      pivots: [
        {'username': 'lola', 'nombre': 'Lola Pivot', 'areas': const <String>[]},
        {'username': 'mara', 'nombre': 'Mara Pivot', 'areas': const <String>[]},
      ],
      llamadas: llamadas,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: PersonaScreen(repo: repo, username: 'lola'),
      ),
    );
    await tester.pumpAndSettle();
    expect(llamadas.where((a) => a == 'adminPivots').length, 1);
    await tester.scrollUntilVisible(find.text('¿Consultas o dudas?'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.widget<Plegable>(find.byType(Plegable)).abierto, isTrue);

    await tester.tap(find.text('¿Consultas o dudas?'));
    await tester.pumpAndSettle();
    expect(find.text('Mara Pivot'), findsOneWidget);
    expect(find.text('Lola Pivot'), findsNothing);
    // La hoja usa la lista que ya se había adelantado al abrir la ficha.
    expect(llamadas.where((a) => a == 'adminPivots').length, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Consultas o dudas: no aparece si no queda nadie a quien escribir', (tester) async {
    tester.view.physicalSize = const Size(390, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (_, repo) = armar(
      pivots: [
        {'username': 'ana', 'nombre': 'Ana Pivot', 'areas': const <String>[]},
        {'username': 'lola', 'nombre': 'Lola Pivot', 'areas': const <String>[]},
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: PersonaScreen(repo: repo, username: 'lola'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Asistencias externas'), 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(tester.widget<Plegable>(find.byType(Plegable)).abierto, isFalse);
    expect(find.text('¿Consultas o dudas?'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
