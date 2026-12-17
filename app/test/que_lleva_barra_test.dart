import 'package:coach/core/api.dart';
import 'package:coach/core/flotante.dart';
import 'package:coach/core/tabs_flotantes.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/social/social_repo.dart';
import 'package:coach/eventos/social/social_vista.dart';
import 'package:coach/eventos/social/social_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Barra de arriba de Qué llevar (Victor, 2026-12-11): las pestañas van en la
/// barra y a la derecha de «Falta» no se dibuja nada más. Antes se veía una
/// barrita fina que no hacía nada: el pill de las acciones del `BarraPivot`,
/// armado vacío porque esta subsección no tiene lápiz en la barra.
void main() {
  /// Estado mínimo de una fiesta con Qué llevar.
  EstadoSocial estadoDePrueba() => EstadoSocial({
    'yo': {'asiste': true},
    'conteo': {'total': 12},
    'social': {'comida': true},
    'modulos': {'comida': true},
    'comida': [
      {
        'id': 'a',
        'nombre': 'Hielo',
        'unidad': 'bolsas',
        'porPersona': 1,
        'meta': 3,
        'aportado': 1,
        'modo': 'total',
        'total': 3,
        'mias': 0,
        'falta': true,
        'sugerencias': [],
        'cerrada': false,
        'aportes': [],
      },
    ],
  });

  /// Abre la subsección como lo hace la fiesta (barra flotante incluida).
  Future<void> abrir(
    WidgetTester t, {
    required Widget Function(EstadoSocial) contenido,
    bool cabeceraEnBarra = false,
    bool cuerpoLibre = false,
    EstadoSocial? estado,
    Size tam = const Size(360 * 3, 800 * 3),
  }) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = tam;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final e = estado ?? estadoDePrueba();
    estadosSociales['e'] = e;
    addTearDown(() {
      estadosSociales.remove('e');
      versionSocial.value = 0;
    });
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Builder(
          builder: (c) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => abrirSubseccionSocial(
                  c,
                  idEvento: 'e',
                  titulo: 'Qué llevar',
                  cabeceraEnBarra: cabeceraEnBarra,
                  cuerpoLibre: cuerpoLibre,
                  contenido: contenido,
                ),
                child: const Text('Abrir Qué llevar'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Abrir Qué llevar'));
    await t.pumpAndSettle();
  }

  testWidgets('Qué llevar: a la derecha de las pestañas de la barra no queda una barrita vacía', (t) async {
    await abrir(
      t,
      cabeceraEnBarra: true,
      cuerpoLibre: true,
      contenido: (e) => QueLlevarVista(
        repo: SocialRepo.miembro(Api(), idEvento: 'e'),
        estado: e,
        alCambiar: () {},
      ),
    );

    // Las pestañas siguen en la barra, con «Falta» a la derecha.
    final falta = find.text('Falta');
    expect(falta, findsOneWidget);
    expect(t.getRect(falta).top, lessThan(120));

    // Nada se dibuja a la derecha de la pestaña «Falta» en esa fila.
    Rect rectPill(Element e) {
      final caja = e.renderObject! as RenderBox;
      return caja.localToGlobal(Offset.zero) & caja.size;
    }

    final rectFalta = t.getRect(falta);
    final sobrantes = [
      for (final e in find.byType(PillFlotante).evaluate())
        if (rectPill(e).left > rectFalta.center.dx && rectPill(e).top < rectFalta.bottom + 24) rectPill(e),
    ];
    expect(sobrantes, isEmpty, reason: 'Hay pills vacíos a la derecha de las pestañas: $sobrantes');
    expect(t.takeException(), isNull);
  });

  testWidgets('Con una acción, su pill sigue a la derecha de la barra', (t) async {
    await abrir(
      t,
      contenido: (e) => TarjetaSocial(
        titulo: 'Playlist',
        accion: IconButton(tooltip: 'Editar', onPressed: () {}, icon: const Icon(Icons.edit)),
        children: const [Text('Canciones')],
      ),
    );

    // El lápiz no desaparece: la barra sigue mostrando la acción de la tarjeta.
    final lapiz = find.byTooltip('Editar');
    expect(lapiz, findsOneWidget);
    final rect = t.getRect(lapiz);
    expect(rect.top, lessThan(120));
    expect(rect.left, greaterThan(360 / 2));
    // Con un solo ícono la barra arma un círculo, no un óvalo (Victor, 2026-12-11).
    final pill = find.ancestor(of: lapiz, matching: find.byType(PillFlotante)).first;
    expect(t.widget<PillFlotante>(pill).circulo, isTrue);
    expect(t.getSize(pill).width, t.getSize(pill).height);
    expect(t.takeException(), isNull);
  });

  testWidgets('Qué llevar: la píldora va directo a la elegida, sin pasar por El resto lleva', (t) async {
    // Con algo anotado, la subsección abre en Yo llevo (la primera pestaña).
    final conMio = EstadoSocial({
      'yo': {'asiste': true},
      'conteo': {'total': 12},
      'social': {'comida': true},
      'modulos': {'comida': true},
      'comida': [
        {
          'id': 'a',
          'nombre': 'Hielo',
          'unidad': 'bolsas',
          'porPersona': 1,
          'meta': 3,
          'aportado': 1,
          'modo': 'total',
          'total': 3,
          'mias': 1,
          'falta': false,
          'sugerencias': [],
          'cerrada': false,
          'aportes': [
            {'id': 'x', 'nombre': 'Vic', 'cantidad': 1, 'detalle': '', 'mio': true, 'paraTodxs': true, 'foto': ''},
          ],
        },
      ],
    });
    await abrir(
      t,
      estado: conMio,
      cabeceraEnBarra: true,
      cuerpoLibre: true,
      // Un teléfono normal: la letra de los tests es más ancha que la de la app.
      tam: const Size(420 * 3, 800 * 3),
      contenido: (e) => QueLlevarVista(
        repo: SocialRepo.miembro(Api(), idEvento: 'e'),
        estado: e,
        alCambiar: () {},
      ),
    );
    expect(find.text('Yo llevo'), findsOneWidget);
    expect(find.text('El resto lleva'), findsNothing);

    await t.tap(find.byTooltip('Falta').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 40));
    // La píldora pasa enseguida a la elegida: no muestra el nombre de la del
    // medio al saltar dos pestañas (Victor, 2026-12-17).
    expect(t.widget<TabsFlotantes>(find.byType(TabsFlotantes)).indice, 2);
    var pasoPorElMedio = false;
    for (var i = 0; i < 16; i++) {
      await t.pump(const Duration(milliseconds: 25));
      if (find.text('El resto lleva').evaluate().isNotEmpty) pasoPorElMedio = true;
    }
    expect(pasoPorElMedio, isFalse, reason: 'la píldora no pasa por la del medio al saltar dos pestañas');
    await t.pumpAndSettle();
    expect(find.text('Falta'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Qué llevar: la recarga del estado no pierde la pestaña elegida', (t) async {
    await abrir(
      t,
      cabeceraEnBarra: true,
      cuerpoLibre: true,
      contenido: (e) => QueLlevarVista(
        repo: SocialRepo.miembro(Api(), idEvento: 'e'),
        estado: e,
        alCambiar: () {},
      ),
    );
    // Sin aportes propios abre en Falta; pasa a El resto lleva.
    expect(t.widget<TabsFlotantes>(find.byType(TabsFlotantes)).indice, 2);
    await t.tap(find.byTooltip('El resto lleva').first);
    await t.pumpAndSettle();
    expect(t.widget<TabsFlotantes>(find.byType(TabsFlotantes)).indice, 1);
    expect(t.widget<ComidaTarjeta>(find.byType(ComidaTarjeta)).vista, 'resto');

    // Recarga del estado (versionSocial): la pestaña elegida se mantiene.
    versionSocial.value++;
    await t.pumpAndSettle();
    expect(t.widget<TabsFlotantes>(find.byType(TabsFlotantes)).indice, 1);
    expect(t.widget<ComidaTarjeta>(find.byType(ComidaTarjeta)).vista, 'resto');
    expect(t.takeException(), isNull);
  });
}
