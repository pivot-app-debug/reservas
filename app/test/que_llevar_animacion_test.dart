import 'package:animations/animations.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/movimiento.dart';
import 'package:coach/core/tabs_flotantes.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/social/social_repo.dart';
import 'package:coach/eventos/social/social_vista.dart';
import 'package:coach/eventos/social/social_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Qué llevar anima las pestañas como Progreso (Victor, 2026-12-17): la
/// píldora acompaña el controlador y el contenido se desliza de lado a lado,
/// sin mostrar la pestaña del medio al saltar de Yo llevo a Falta.
void main() {
  testWidgets('la píldora acompaña la animación y las dos vistas conviven a mitad del cambio', (t) async {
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
          body: SingleChildScrollView(
            child: QueLlevarVista(
              repo: SocialRepo.miembro(Api(), idEvento: 'e'),
              estado: estado,
              alCambiar: () {},
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.widget<TabsFlotantes>(find.byType(TabsFlotantes)).indice, 0);
    expect(t.widget<ComidaTarjeta>(find.byType(ComidaTarjeta)).vista, 'mio');

    // Salto de Yo llevo (0) a Falta (2): como en Progreso, la píldora pasaría
    // por la del medio, pero su nombre no se muestra en ningún cuadro.
    await t.tap(find.byTooltip('Falta').first);
    var pasoPorElMedio = false;
    var dosVistas = false;
    var hayDeslizamiento = false;
    for (var i = 0; i < 14; i++) {
      await t.pump(const Duration(milliseconds: 25));
      final indice = t.widget<TabsFlotantes>(find.byType(TabsFlotantes)).indice;
      if (indice == 1) pasoPorElMedio = true;
      expect(find.text('El resto lleva'), findsNothing, reason: 'cuadro $i');
      final vistas = t.widgetList<ComidaTarjeta>(find.byType(ComidaTarjeta)).map((c) => c.vista).toSet();
      if (vistas.containsAll({'mio', 'falta'})) {
        dosVistas = true;
        final deslizan = t.widgetList<SlideTransition>(find.descendant(of: find.byType(PageTransitionSwitcher), matching: find.byType(SlideTransition)));
        if (deslizan.any((s) => s.position.value.dx != 0)) hayDeslizamiento = true;
      }
    }
    expect(pasoPorElMedio, isTrue, reason: 'la píldora tiene que seguir la animación del controlador, como en Progreso');
    expect(dosVistas, isTrue, reason: 'a mitad del cambio conviven las dos vistas');
    expect(hayDeslizamiento, isTrue, reason: 'el contenido se desliza como en Progreso');

    await t.pumpAndSettle();
    expect(t.widget<PageTransitionSwitcher>(find.byType(PageTransitionSwitcher)).duration, Movimiento.medio);
    expect(t.widget<TabsFlotantes>(find.byType(TabsFlotantes)).indice, 2);
    expect(t.widget<ComidaTarjeta>(find.byType(ComidaTarjeta)).vista, 'falta');
    expect(t.takeException(), isNull);
  });
}
