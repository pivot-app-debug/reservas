import 'package:coach/core/api.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/social/social_repo.dart';
import 'package:coach/eventos/social/social_vista.dart';
import 'package:coach/eventos/social/social_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Arrastre en Qué llevar (Victor, 2026-12-15): el gesto cambia de pestaña
/// desde toda la vista, también en el espacio vacío de abajo, y acepta
/// distancia o velocidad como las demás pestañas.
void main() {
  testWidgets('el arrastre en el espacio vacío de abajo cambia de pestaña', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(360 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    final estado = EstadoSocial({
      'yo': {'asiste': true},
      'conteo': {'total': 10, 'invitados': 0},
      'social': {'comida': true},
      'modulos': {'comida': true},
      'comida': [
        {
          'id': 'a',
          'nombre': 'Hielo',
          'unidad': 'bolsas',
          'porPersona': 1,
          'meta': 3,
          'aportado': 3,
          'modo': 'total',
          'total': 3,
          'mias': 1,
          'falta': false,
          'sugerencias': [],
          'cerrada': false,
          'aportes': [
            {'id': 'x', 'nombre': 'Victor', 'cantidad': 3, 'detalle': '', 'mio': true, 'paraTodxs': true, 'foto': ''},
          ],
        },
      ],
    });
    estadosSociales['e'] = estado;
    addTearDown(() {
      estadosSociales.remove('e');
      versionSocial.value = 0;
    });
    final repo = SocialRepo.miembro(Api(), idEvento: 'e');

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
                  cabeceraEnBarra: true,
                  cuerpoLibre: true,
                  contenido: (e) => QueLlevarVista(repo: repo, estado: e, alCambiar: () {}),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    expect(t.widget<ComidaTarjeta>(find.byType(ComidaTarjeta)).vista, 'mio');

    // Arrastre largo en el espacio vacío de abajo: el TabBarView sigue al dedo
    // y, pasada la mitad del ancho, se queda en la página siguiente.
    final abajo = t.getRect(find.byType(ListView).first).bottom - 30;
    await t.dragFrom(Offset(200, abajo), const Offset(-220, 0));
    await t.pumpAndSettle();
    expect(t.widget<ComidaTarjeta>(find.byType(ComidaTarjeta)).vista, 'resto');

    // Deslizamiento corto pero rápido: por velocidad.
    await t.flingFrom(Offset(200, abajo), const Offset(-50, 0), 2000);
    await t.pumpAndSettle();
    expect(t.widget<ComidaTarjeta>(find.byType(ComidaTarjeta)).vista, 'falta');

    // Vuelve a Yo llevo y arrastra sobre el banner (fuera del TabBarView): el
    // gesto de toda la subsección mueve el TabController real.
    await t.tap(find.byTooltip('Yo llevo').first);
    await t.pumpAndSettle();
    expect(t.widget<ComidaTarjeta>(find.byType(ComidaTarjeta)).vista, 'mio');
    final banner = t.getCenter(find.text('¿Hay que llegar al 100 %?'));
    await t.dragFrom(Offset(banner.dx + 120, banner.dy), const Offset(-160, 0));
    await t.pumpAndSettle();
    expect(t.widget<ComidaTarjeta>(find.byType(ComidaTarjeta)).vista, 'resto');
    expect(find.text('¿Hay que llegar al 100 %?'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
