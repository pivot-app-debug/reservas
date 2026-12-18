import 'package:coach/core/api.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/social/que_lleva_calculo.dart';
import 'package:coach/eventos/social/social_widgets.dart';
import 'package:flutter/material.dart';
import 'package:coach/eventos/social/social_repo.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _sec(String id, String unidad, num pp, num meta, List<Map<String, dynamic>> aportes, {String modo = 'meta'}) => {
  'id': id,
  'nombre': id,
  'unidad': unidad,
  'porPersona': pp,
  'meta': meta,
  'aportado': 0,
  'modo': modo,
  'aportes': aportes,
};

void main() {
  test('Rendimientos: reconoce cosas comunes, cantidades y litros escritos', () {
    expect(rendimientoDe('Pollo entero')?.personas, 4);
    expect(rendimientoDe('2 pollos asados')?.personas, 8);
    expect(rendimientoDe('dos pizzas grandes')?.personas, 8);
    expect(rendimientoDe('Una botella de vino tinto')?.litros, 0.75);
    expect(rendimientoDe('Coca cola 3 litros')?.litros, 3);
    expect(rendimientoDe('Pastel de chocolate')?.personas, 10);
    expect(rendimientoDe('Algo rico'), isNull);
  });

  test('¿Para quién? solo con cosas de uso personal', () {
    expect(esDeUsoPersonal('Vasos y platos'), isTrue);
    expect(esDeUsoPersonal('Cubiertos'), isTrue);
    expect(esDeUsoPersonal('Snacks'), isFalse);
    expect(esDeUsoPersonal('Servilletas'), isFalse);
    expect(esDeUsoPersonal('Postres navideños'), isFalse);
  });

  test('Tu parte: lo que llevas para todxs compensa entre secciones', () {
    // 10 personas; salado y postre a 2 porciones, bebida a 1 litro. Desde la
    // ronda del 2026-11-23 cualquier aporte suma a Tu parte, también el hielo.
    EstadoSocial con(List<Map<String, dynamic>> bebida) => EstadoSocial({
      'yo': {'asiste': true},
      'conteo': {'total': 10},
      'comida': [
        _sec('Salado', 'porciones', 2, 20, []),
        _sec('Postre', 'porciones', 2, 20, []),
        _sec('Bebidas', 'litros', 1, 10, bebida),
        _sec('Hielo', 'bolsas', 0.3, 3, [], modo: 'total'),
      ],
    });
    final e = con([]);
    expect(e.seccionesParte.length, 4);
    expect(e.miParte, 0);
    // 4 litros = 4 personas en una sección: más que las 3 que te tocan.
    expect(
      con([
        {'mio': true, 'cantidad': 4, 'paraTodxs': true},
      ]).miParte,
      greaterThanOrEqualTo(1),
    );
    // Solo para mí no cuenta.
    expect(
      con([
        {'mio': true, 'cantidad': 4, 'paraTodxs': false},
      ]).miParte,
      0,
    );
    // Un pollo (4 personas = 8 porciones) en salado: 4 personas de 4 secciones.
    final s = e.seccionesParte.first;
    expect(e.parteDe(s, 8), closeTo(4 / 4, 0.001));
  });

  test('Tu parte: cada sección libre anotada suma 1 / n (Victor, 2026-12-16)', () {
    Map<String, dynamic> aporte(String usuario, {bool mio = true, bool paraTodxs = true}) => {
      'usuario': usuario,
      'mio': mio,
      'cantidad': 1,
      'paraTodxs': paraTodxs,
    };
    EstadoSocial evento(List<Map<String, dynamic>> vasos, {List<Map<String, dynamic>> meta = const []}) => EstadoSocial({
      'yo': {'asiste': true},
      'conteo': {'total': 10},
      'comida': [_sec('Salado', 'porciones', 2, 20, meta), _sec('Postre', 'porciones', 2, 20, []), _sec('Vasos', 'cosas', 0, 0, vasos, modo: 'libre')],
    });

    // 2 secciones con meta: la libre suma lo mismo que una con meta (1 / 2).
    final uno = evento([aporte('Ana')]);
    expect(uno.seccionesParte.length, 2);
    expect(uno.seccionesLibres.length, 1);
    expect(uno.miParte, closeTo(0.5, 0.001));
    expect(uno.parteDeUsuario('Ana'), closeTo(0.5, 0.001));
    expect(uno.parteDeUsuario('Otra'), 0);
    // Varios aportes en la misma sección libre suman una sola vez.
    final repetido = evento([aporte('Ana'), aporte('Ana')]);
    expect(repetido.miParte, closeTo(0.5, 0.001));
    expect(repetido.parteDeUsuario('Ana'), closeTo(0.5, 0.001));
    // Solo para mí o para una sola persona no suma.
    expect(evento([aporte('Ana', paraTodxs: false)]).miParte, 0);
    expect(evento([aporte('Ana', paraTodxs: false)]).parteDeUsuario('Ana'), 0);

    // Si no hay secciones con meta, se reparte entre las libres.
    EstadoSocial soloLibres(List<Map<String, dynamic>> vasos, List<Map<String, dynamic>> platos) => EstadoSocial({
      'yo': {'asiste': true},
      'conteo': {'total': 10},
      'comida': [_sec('Vasos', 'cosas', 0, 0, vasos, modo: 'libre'), _sec('Platos', 'cosas', 0, 0, platos, modo: 'libre')],
    });
    final unaLibre = soloLibres([aporte('Victor')], []);
    expect(unaLibre.seccionesParte, isEmpty);
    expect(unaLibre.hayParte, isTrue);
    expect(unaLibre.miParte, closeTo(0.5, 0.001));
    expect(unaLibre.parteDeUsuario('Victor'), closeTo(0.5, 0.001));
    final todasLibres = soloLibres([aporte('Victor')], [aporte('Victor')]);
    expect(todasLibres.miParte, closeTo(1, 0.001));
    expect(todasLibres.parteDeUsuario('Victor'), closeTo(1, 0.001));

    // El total nunca pasa de 100 %.
    final deMas = evento(
      [aporte('Ana')],
      meta: [
        {'usuario': 'Ana', 'mio': true, 'cantidad': 40, 'paraTodxs': true},
      ],
    );
    expect(deMas.miParte, 1);
    expect(deMas.parteDeUsuario('Ana'), 1);
  });

  testWidgets('Tu parte se muestra aunque solo haya secciones libres', (t) async {
    t.view.physicalSize = const Size(360 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    Map<String, dynamic> aporte() => {
      'id': 'v1',
      'usuario': 'Victor',
      'nombre': 'Victor',
      'cantidad': 1,
      'detalle': '',
      'mio': true,
      'paraTodxs': true,
      'foto': '',
    };
    final estado = EstadoSocial({
      'yo': {'asiste': true},
      'conteo': {'total': 10},
      'social': {'comida': true},
      'modulos': {'comida': true},
      'comida': [
        {
          ..._sec('Vasos', 'cosas', 0, 0, [aporte()], modo: 'libre'),
          'mias': 1,
          'sugerencias': [],
          'cerrada': false,
        },
        {..._sec('Platos', 'cosas', 0, 0, [], modo: 'libre'), 'mias': 0, 'sugerencias': [], 'cerrada': false},
      ],
    });
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ComidaTarjeta(
              repo: SocialRepo.miembro(Api(), idEvento: 'e'),
              estado: estado,
              alCambiar: () {},
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Tu parte'), findsOneWidget);
    expect(find.text('Algo anotado'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Anotarse en comida: cada quien dice cuánto rinde y se puede llevar de más', (t) async {
    t.view.physicalSize = const Size(360 * 3, 640 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final estado = EstadoSocial({
      'yo': {'asiste': true},
      'conteo': {'total': 10},
      'comida': [
        {..._sec('Platos salados', 'porciones', 2, 20, []), 'cerrada': true, 'aportado': 20, 'sugerencias': []},
        {..._sec('Bebidas', 'litros', 1, 10, []), 'sugerencias': []},
      ],
    });
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ComidaTarjeta(
              repo: SocialRepo.miembro(Api(), idEvento: 'e'),
              estado: estado,
              alCambiar: () {},
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Tu parte'), findsOneWidget);
    expect(find.text('Sin anotar'), findsOneWidget);
    // La sección completa igual deja llevar más.
    await t.tap(find.text('Completadas (1)'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Llevar más'));
    await t.pumpAndSettle();
    // Cuánto rinde lo decide quien lleva: sin cálculos ni sugerencias de la app.
    expect(find.text('¿Cuántas porciones rinde lo que llevas?'), findsOneWidget);
    expect(find.text('Tú decides cuánto rinde.'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'Pollo entero');
    await t.enterText(find.byType(TextField).at(1), '8');
    await t.pumpAndSettle();
    expect(find.textContaining('suele alcanzar'), findsNothing);
    // 8 porciones = 4 personas en una de 2 secciones: cubre la parte.
    expect(find.text('Con esto cubres tu parte ✓'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Cupo: una sección de cosas llena no deja anotarse', (t) async {
    t.view.physicalSize = const Size(360 * 3, 640 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final estado = EstadoSocial({
      'yo': {'asiste': true},
      'conteo': {'total': 10},
      'comida': [
        {..._sec('Adornos', 'cosas', 1, 0, [], modo: 'libre'), 'aportado': 5, 'cupoTipo': 'fijo', 'cupo': 5, 'limite': 5, 'cerrada': true, 'sugerencias': []},
      ],
    });
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ComidaTarjeta(
              repo: SocialRepo.miembro(Api(), idEvento: 'e'),
              estado: estado,
              alCambiar: () {},
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Completadas (1)'));
    await t.pumpAndSettle();
    expect(find.text('Libre · Cupo: 5'), findsOneWidget);
    expect(find.byTooltip('Llevar más'), findsNothing);
    expect(find.byTooltip('Me anoto'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
