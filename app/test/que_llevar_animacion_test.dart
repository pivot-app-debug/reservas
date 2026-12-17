import 'package:coach/core/api.dart';
import 'package:coach/core/tabs_flotantes.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/social/social_repo.dart';
import 'package:coach/eventos/social/social_vista.dart';
import 'package:coach/eventos/social/social_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Qué llevar tiene la misma estructura que Progreso (Victor, 2026-12-17):
/// las pills leen el controlador real y el cuerpo es un TabBarView. Al tocar,
/// la pill pasa enseguida a la elegida (como Calendario, sin pasar por la del
/// medio); a mitad del cambio conviven las dos páginas y el contenido se desliza.
void main() {
  testWidgets('la píldora sigue al controlador y las dos páginas conviven a mitad del cambio', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(500 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final estado = EstadoSocial({
      'yo': {'asiste': true},
      'conteo': {'total': 12},
      'social': {'comida': true},
      'modulos': {'comida': true},
      'comida': [
        {
          'id': 'a',
          'nombre': 'Adornos',
          'unidad': 'cosas',
          'porPersona': 1,
          'meta': 3,
          'aportado': 1,
          'modo': 'meta',
          'total': 3,
          'mias': 1,
          'falta': true,
          'sugerencias': [],
          'cerrada': false,
          'aportes': [
            {'id': 'x', 'nombre': 'Vic', 'cantidad': 1, 'detalle': '', 'mio': true, 'paraTodxs': true, 'foto': ''},
          ],
        },
      ],
    });
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: QueLlevarVista(
            repo: SocialRepo.miembro(Api(), idEvento: 'e'),
            estado: estado,
            alCambiar: () {},
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.widget<TabsFlotantes>(find.byType(TabsFlotantes)).indice, 0);
    expect(find.byType(TabBarView), findsOneWidget);
    expect(t.widget<ComidaTarjeta>(find.byType(ComidaTarjeta)).vista, 'mio');

    // Salto de Yo llevo (0) a Falta (2): como Calendario, la píldora pasa
    // directo a la elegida y el TabBarView desliza de una página a la otra.
    await t.tap(find.byTooltip('Falta').first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 40));
    // La píldora se mueve enseguida: todavía no terminó el deslizamiento del
    // TabBarView y el índice ya es la elegida (no espera a la mitad).
    expect(t.widget<TabsFlotantes>(find.byType(TabsFlotantes)).indice, 2);
    var pasoPorElMedio = false;
    var dosVistas = false;
    var hayDeslizamiento = false;
    double? anterior;
    for (var i = 0; i < 16; i++) {
      await t.pump(const Duration(milliseconds: 25));
      final indice = t.widget<TabsFlotantes>(find.byType(TabsFlotantes)).indice;
      if (indice == 1) pasoPorElMedio = true;
      final vistas = t.widgetList<ComidaTarjeta>(find.byType(ComidaTarjeta)).map((c) => c.vista).toSet();
      final scroll = t.state<ScrollableState>(find.descendant(of: find.byType(TabBarView), matching: find.byType(Scrollable)).first);
      final px = scroll.position.pixels;
      if (vistas.containsAll({'mio', 'falta'})) {
        dosVistas = true;
        if (anterior != null && (px - anterior).abs() > 0.5) hayDeslizamiento = true;
      }
      anterior = px;
    }
    expect(pasoPorElMedio, isFalse, reason: 'la píldora va directo a la elegida, sin pasar por la del medio');
    expect(dosVistas, isTrue, reason: 'a mitad del cambio conviven las dos páginas del TabBarView');
    expect(hayDeslizamiento, isTrue, reason: 'el TabBarView desliza de una página a la otra');

    await t.pumpAndSettle();
    expect(t.widget<TabsFlotantes>(find.byType(TabsFlotantes)).indice, 2);
    expect(t.widget<ComidaTarjeta>(find.byType(ComidaTarjeta)).vista, 'falta');
    expect(t.widgetList<ComidaTarjeta>(find.byType(ComidaTarjeta)).map((c) => c.vista).toSet(), {'falta'});
    expect(find.byType(TabBarView), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
