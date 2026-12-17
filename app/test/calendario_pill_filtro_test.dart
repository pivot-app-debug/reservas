import 'package:coach/core/api.dart';
import 'package:coach/core/campo_busqueda.dart';
import 'package:coach/core/filtros.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/eventos/timeline_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Calendario: el pill de filtro y lupa de Tareas aparece y desaparece entre
/// Tareas y Novedades deslizando el ancho, como el filtro de Liga, sin cortar
/// de golpe (Victor, 2026-12-17). En Calendario sigue su propio pill y Tareas
/// conserva sus filtros y su lupa.
void main() {
  testWidgets('el pill de filtro y lupa de Tareas crece y se achica como en Liga', (t) async {
    SharedPreferences.setMockInitialValues({'tour.calendario.v5': true});
    t.view.physicalSize = const Size(430, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    Future<void> esperar([int vueltas = 10]) async {
      for (var i = 0; i < vueltas; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    final sesion = Sesion(_ApiVacia());
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: TimelineScreen(repo: EventosRepo(sesion), irAHoy: SenalHoy()),
      ),
    );
    await esperar();

    final pill = find.byKey(const ValueKey('pills-filtro-barra'));
    double ancho() => t.getSize(pill).width;
    Finder enPill(Finder que) => find.descendant(of: pill, matching: que);

    // Calendario: sigue su pill de filtros y búsqueda, con la lupa.
    expect(enPill(find.byType(BotonFiltros)), findsOneWidget);
    expect(enPill(find.byTooltip('Buscar')), findsOneWidget);
    expect(ancho(), greaterThan(0));

    // Tareas: el mismo pill, con los filtros y la lupa de tareas.
    await t.tap(find.byTooltip('Tareas').first);
    await esperar();
    expect(enPill(find.byType(BotonFiltros)), findsOneWidget);
    expect(enPill(find.byTooltip('Buscar tareas')), findsOneWidget);
    final anchoTareas = ancho();
    expect(anchoTareas, greaterThan(0));

    // Novedades: el pill desaparece achicando el ancho, no de golpe.
    await t.tap(find.byTooltip('Novedades').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(ancho(), greaterThan(0), reason: 'el pill se fue de golpe en vez de achicarse');
    expect(ancho(), lessThan(anchoTareas), reason: 'el pill no se está achicando');
    expect(enPill(find.byTooltip('Buscar tareas')), findsNothing);
    await esperar(4);
    expect(ancho(), closeTo(0, 0.5), reason: 'el pill no terminó de desaparecer');

    // Volver a Tareas: vuelve a crecer deslizando el ancho.
    await t.tap(find.byTooltip('Tareas').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(ancho(), greaterThan(0), reason: 'el pill apareció de golpe en vez de crecer');
    expect(ancho(), lessThan(anchoTareas), reason: 'el pill ya estaba entero antes de terminar de crecer');
    expect(enPill(find.byTooltip('Buscar tareas')), findsOneWidget);
    await esperar(4);
    expect(ancho(), closeTo(anchoTareas, 0.5));
    expect(enPill(find.byType(BotonFiltros)), findsOneWidget);

    // La lupa de Tareas sigue abriendo la búsqueda de tareas.
    await t.tap(enPill(find.byTooltip('Buscar tareas')));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    final buscador = t.widget<CampoBusquedaBarra>(find.byType(CampoBusquedaBarra));
    expect(buscador.hint, 'Buscar en tareas');

    expect(t.takeException(), isNull);
  });
}

/// Api falsa: todas las lecturas vuelven vacías y las escrituras dicen que sí.
class _ApiVacia extends Api {
  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async => {'exito': true};

  @override
  Future<List<dynamic>> getLista(String action, [Map<String, Object?> params = const {}]) async => [];

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async => {'exito': true};

  @override
  Future<List<dynamic>> restGet(String ruta) async => [];
}
