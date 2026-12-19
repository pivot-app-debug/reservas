import 'package:coach/coach/coach_screen.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/flotante.dart';
import 'package:coach/core/fondo_pivot.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Progreso › Contenidos (Victor, 2026-12-17): el contenido no asoma por el
/// aire de los encabezados fijos, al abrir una sección la vista se acomoda
/// hasta el final aunque la lista todavía esté creciendo, y al cambiar de una
/// sección a otra el contenido que sale no es empujado por el que entra.
void main() {
  const niveles = <Map<String, dynamic>>[
    {'clave': 'basica', 'nombre': 'Habilidades básicas'},
    {'clave': 'avanzada', 'nombre': 'Habilidades avanzadas'},
  ];

  List<Map<String, dynamic>> habilidades(List<String> claves) => [
    for (final n in claves)
      for (var g = 0; g < 2; g++)
        for (var h = 0; h < 4; h++) {'id': '$n-$g-$h', 'nombre': 'Habilidad $n $g $h', 'categoria': 'Grupo $g', 'nivel': n, 'activa': true},
  ];

  SeccionContenidos seccionCursos() => SeccionContenidos(
    id: 'cursos',
    titulo: 'Cursos',
    hijo: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [for (var i = 0; i < 30; i++) Container(key: ValueKey('curso-$i'), height: 100, alignment: Alignment.centerLeft, child: Text('Curso $i'))],
    ),
  );

  Future<ScrollableState> abrirContenidos(WidgetTester t, {required List<String> conHabilidades, required String idSesion}) async {
    SharedPreferences.setMockInitialValues({});
    contenidosAbierto.value = 'habilidades';
    final api = _ApiContenidos(niveles: niveles, habilidades: habilidades(conHabilidades))..token = 'token-$idSesion';
    final s = Sesion(api)
      ..nombre = 'yo'
      ..esAdmin = true
      ..adminToken = 'x'
      ..coachEstado = 'aprobado'
      ..datos = {'personalLiga': false};
    late TabController tabs;
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: DefaultTabController(
          length: 3,
          child: Builder(
            builder: (ctx) {
              tabs = DefaultTabController.of(ctx);
              _tabs = tabs;
              return Scaffold(
                body: CoachScreen(
                  sesion: s,
                  eventos: EventosRepo(s),
                  embebida: true,
                  pestanas: true,
                  contenidosArriba: const [SizedBox(height: 300, child: Text('Reglamento'))],
                  contenidosExtra: [seccionCursos()],
                ),
              );
            },
          ),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    tabs.animateTo(2);
    await t.pumpAndSettle();
    return t.state<ScrollableState>(find.descendant(of: find.byKey(const PageStorageKey('contenidos')), matching: find.byType(Scrollable)).first);
  }

  // Al terminar, se pasa el tiempo de los reintentos de Habilidades (5 y 12 s).
  Future<void> cerrar(WidgetTester t) async {
    await t.pumpAndSettle();
    await t.pump(const Duration(seconds: 13));
  }

  testWidgets('Contenidos: los encabezados fijos tapan todo su alto y el contenido no asoma', (t) async {
    t.view.physicalSize = const Size(520, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await abrirContenidos(t, conHabilidades: const ['basica', 'avanzada'], idSesion: 'mascara');
    await t.tap(find.text('Habilidades básicas'));
    await t.pumpAndSettle();

    MascaraFija mascaraDe(Finder texto) => t.widget<MascaraFija>(find.ancestor(of: texto, matching: find.byType(MascaraFija)).first);
    FondoCopia copiaDe(Finder texto) => t.widget<FondoCopia>(
      find
          .descendant(
            of: find.ancestor(of: texto, matching: find.byType(MascaraFija)).first,
            matching: find.byType(FondoCopia),
          )
          .first,
    );
    for (final texto in [find.text('Habilidades'), find.text('Habilidades básicas')]) {
      final mascara = mascaraDe(texto);
      expect(mascara.fundido, 0, reason: 'el encabezado fijo deja ver el contenido en el aire');
      final copia = copiaDe(texto);
      expect(copia.fundido, 0);
      final alto = t.getRect(find.ancestor(of: texto, matching: find.byType(MascaraFija)).first).height;
      expect(copia.solido, greaterThanOrEqualTo(alto - 0.001), reason: 'la máscara no tapa todo el encabezado');
    }
    await cerrar(t);
  });

  testWidgets('Contenidos: al abrir una sección la vista se acomoda hasta el destino aunque el contenido esté creciendo', (t) async {
    t.view.physicalSize = const Size(520, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    // Habilidades casi vacía: la lista entra completa y el scroll arranca en 0
    // (Victor, 2026-12-17).
    final scroll = await abrirContenidos(t, conHabilidades: const [], idSesion: 'scroll');
    expect(scroll.position.pixels, 0);

    // Abrir Cursos (la sección de abajo, larga). La vista baja hasta dejar
    // los encabezados de arriba fijos y Cursos justo debajo (Victor,
    // 2026-12-17).
    await t.tap(find.text('Cursos'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 350));
    await t.pumpAndSettle();
    final bordeBarra = 72.0;
    double encabezado(String titulo) => t.getRect(find.ancestor(of: find.text(titulo), matching: find.byType(MascaraFija)).first).top;
    expect(scroll.position.pixels, closeTo(312, 1), reason: 'la vista no siguió hasta el destino mientras el contenido crecía');
    expect(encabezado('Habilidades'), closeTo(bordeBarra, 1));
    expect(encabezado('Cursos'), closeTo(bordeBarra + 2 * altoEncabezadoContenidos, 1));
    expect(t.getRect(find.byKey(const ValueKey('curso-0'))).top, closeTo(encabezado('Cursos') + altoEncabezadoContenidos, 1));
    final reposo = scroll.position.pixels;
    await t.pump(const Duration(milliseconds: 200));
    expect(scroll.position.pixels, closeTo(reposo, 0.01), reason: 'la vista siguió moviéndose después de acomodarse');
    await cerrar(t);
  });

  testWidgets('Contenidos: al cambiar de sección el contenido que sale no es empujado y la vista termina quieta', (t) async {
    t.view.physicalSize = const Size(520, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await abrirContenidos(t, conHabilidades: const ['basica', 'avanzada'], idSesion: 'cambio');
    await t.tap(find.text('Habilidades básicas'));
    await t.pumpAndSettle();
    final scroll = t.state<ScrollableState>(find.descendant(of: find.byKey(const PageStorageKey('contenidos')), matching: find.byType(Scrollable)).first);
    final saliendo = find.text('Habilidad basica 0 0');
    expect(saliendo, findsOneWidget);

    // Se cambia de sección estando scrolleado dentro de Habilidades: el
    // contenido que sale tiene que seguir en el mismo lugar de la lista
    // (Victor, 2026-12-17).
    scroll.position.jumpTo(900);
    await t.pumpAndSettle();

    // La posición dentro de la lista (sin contar el scroll) no debe cambiar
    // mientras se va: antes el contenido nuevo lo empujaba hacia abajo (Victor,
    // 2026-12-17).
    double enLista(Finder f) => t.getRect(f.first).top + scroll.position.pixels;
    final antes = enLista(saliendo);
    await t.tap(find.text('Cursos'));
    await t.pump();
    for (final ms in [0, 50, 100, 150, 200, 250]) {
      if (ms > 0) await t.pump(const Duration(milliseconds: 50));
      if (saliendo.evaluate().isEmpty) break;
      expect(enLista(saliendo), closeTo(antes, 1), reason: 'el contenido que sale saltó a los $ms ms');
    }
    await t.pumpAndSettle();
    expect(saliendo, findsNothing);
    expect(find.text('Curso 0'), findsOneWidget);
    final reposoCursos = scroll.position.pixels;
    await t.pump(const Duration(milliseconds: 200));
    expect(scroll.position.pixels, closeTo(reposoCursos, 0.01), reason: 'la vista se corrigió después de terminar');

    // Volver a Habilidades: el contenido de Cursos que sale tampoco salta
    // (Victor, 2026-12-17).
    final saliendoCurso = find.text('Curso 0');
    final antesCurso = enLista(saliendoCurso);
    await t.tap(find.text('Habilidades'));
    await t.pump();
    for (final ms in [0, 50, 100, 150, 200, 250]) {
      if (ms > 0) await t.pump(const Duration(milliseconds: 50));
      if (saliendoCurso.evaluate().isEmpty) break;
      expect(enLista(saliendoCurso), closeTo(antesCurso, 1), reason: 'el contenido que sale saltó a los $ms ms al volver');
    }
    await t.pumpAndSettle();
    expect(saliendoCurso, findsNothing);
    expect(find.text('Habilidades básicas'), findsOneWidget);
    final reposoHabilidades = scroll.position.pixels;
    await t.pump(const Duration(milliseconds: 200));
    expect(scroll.position.pixels, closeTo(reposoHabilidades, 0.01), reason: 'la vista se corrigió después de volver');
    await cerrar(t);
  });

  testWidgets('Contenidos: al cambiar de pestaña y volver, la vista queda donde estaba, sin tirón', (t) async {
    t.view.physicalSize = const Size(520, 990);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final scroll = await abrirContenidos(t, conHabilidades: const ['basica', 'avanzada'], idSesion: 'pestanas');
    await t.tap(find.text('Habilidades básicas'));
    await t.pumpAndSettle();
    scroll.position.jumpTo(600);
    await t.pumpAndSettle();
    final px = scroll.position.pixels;
    final fila = find.text('Habilidad basica 1 0');
    final antes = t.getRect(fila.first).top;
    _tabs!.animateTo(0);
    await t.pumpAndSettle();
    _tabs!.animateTo(2);
    for (var k = 0; k < 15; k++) {
      await t.pump(const Duration(milliseconds: 30));
      final h = find.text('Habilidades');
      if (h.evaluate().isEmpty) continue;
      expect(t.getRect(h.first).top, closeTo(84, 1), reason: 'el encabezado se movió al volver ($k)');
    }
    await t.pumpAndSettle();
    expect(scroll.position.pixels, closeTo(px, 0.5));
    expect(t.getRect(fila.first).top, closeTo(antes, 0.5));
    await cerrar(t);
  });

  testWidgets('Contenidos: con poco contenido, las secciones de abajo quedan justo después, sin quedar fijas abajo', (t) async {
    t.view.physicalSize = const Size(520, 990);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final scroll = await abrirContenidos(t, conHabilidades: const [], idSesion: 'corto');
    await t.tap(find.text('Pruebas'));
    await t.pumpAndSettle();
    expect(scroll.position.maxScrollExtent, 0, reason: 'sobra espacio para desplazar');
    final pruebas = t.getRect(find.text('Pruebas').first).top;
    final cursos = t.getRect(find.text('Cursos').first).top;
    expect(cursos, greaterThan(pruebas));
    expect(cursos, lessThan(990 - 140), reason: 'Cursos quedó fijo abajo en vez de seguir a lo abierto');
    await cerrar(t);
  });
}

TabController? _tabs;

class _ApiContenidos extends Api {
  _ApiContenidos({required this.niveles, required this.habilidades});
  final List<Map<String, dynamic>> niveles;
  final List<Map<String, dynamic>> habilidades;

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    if (action == 'getCoach') {
      return {'exito': true, 'niveles': niveles, 'habilidades': [], 'jugadorxs': [], 'pruebas': []};
    }
    if (action == 'getHabilidades') {
      return {'exito': true, 'niveles': niveles, 'habilidades': habilidades, 'subgruposOrden': {}, 'rolesJugador': []};
    }
    return {'exito': true};
  }

  @override
  Future<List<dynamic>> getLista(String action, [Map<String, Object?> params = const {}]) async => [];

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    if (action == 'coachPruebas') return {'exito': true, 'pruebas': []};
    return {'exito': true};
  }

  @override
  Future<List<dynamic>> restGet(String ruta) async => [];
}
