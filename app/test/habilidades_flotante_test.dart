import 'dart:convert';

import 'package:coach/core/api.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/equipo/habilidades_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Contenidos › Habilidades (Victor, 2026-12-11 noche): el botón flotante
/// dice «Añadir subgrupo» mientras se ven los subgrupos del grupo abierto y
/// «Añadir grupo» al pasar su final. Antes se quedaba en «Añadir subgrupo».
void main() {
  Map<String, dynamic> datos() => {
    'niveles': [
      {'clave': 'basica', 'nombre': 'Básicas'},
      {'clave': 'avanzada', 'nombre': 'Avanzadas'},
      {'clave': 'experta', 'nombre': 'Expertas'},
    ],
    'habilidades': [
      for (final n in ['basica', 'avanzada', 'experta'])
        for (var g = 0; g < 3; g++)
          for (var h = 0; h < 5; h++) {'id': '$n-$g-$h', 'nombre': 'Habilidad $n $g $h', 'categoria': 'Grupo $g', 'nivel': n, 'activa': true},
    ],
  };

  testWidgets('el botón flotante pasa a Añadir grupo al terminar el grupo abierto', (t) async {
    SharedPreferences.setMockInitialValues({});
    final api = Api(
      client: MockClient(
        (req) async => http.Response(
          jsonEncode(req.url.queryParameters['action'] == 'getHabilidades' ? datos() : {}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    )..token = 't';
    final s = Sesion(api)..nombre = 'YO';
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: SizedBox(height: 120)),
              HabilidadesEnLinea(sesion: s, sliver: true, arribaVisible: 120),
              const SliverToBoxAdapter(child: SizedBox(height: 200)),
            ],
          ),
        ),
      ),
    );
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pumpAndSettle();
    expect(find.text('Básicas'), findsOneWidget);

    // Sin grupo abierto: «Añadir grupo».
    expect(HabilidadesEnLinea.anadirFlotante.value?.$2, 'Añadir grupo');

    // Abrir Básicas: con sus subgrupos a la vista, «Añadir subgrupo».
    await t.tap(find.text('Básicas'));
    await t.pumpAndSettle();
    expect(HabilidadesEnLinea.anadirFlotante.value?.$2, 'Añadir subgrupo');

    // Bajar más allá del final del grupo: «Añadir grupo».
    for (var i = 0; i < 12; i++) {
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, -150));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(HabilidadesEnLinea.anadirFlotante.value?.$2, 'Añadir grupo');

    // Volver arriba: otra vez «Añadir subgrupo».
    for (var i = 0; i < 20; i++) {
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, 150));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(HabilidadesEnLinea.anadirFlotante.value?.$2, 'Añadir subgrupo');

    // El último grupo nunca sube hasta los encabezados: al llegar al final de
    // la lista con su final a la vista, también «Añadir grupo».
    await t.tap(find.text('Básicas'));
    await t.pumpAndSettle();
    await t.tap(find.text('Expertas'));
    await t.pumpAndSettle();
    expect(HabilidadesEnLinea.anadirFlotante.value?.$2, 'Añadir subgrupo');
    for (var i = 0; i < 30; i++) {
      await t.drag(find.byType(CustomScrollView).first, const Offset(0, -150));
      await t.pump();
    }
    await t.pumpAndSettle();
    expect(HabilidadesEnLinea.anadirFlotante.value?.$2, 'Añadir grupo');
    await t.pump(const Duration(seconds: 13));
  });
}
