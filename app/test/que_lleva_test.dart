import 'package:coach/core/api.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/social/social_repo.dart';
import 'package:coach/eventos/social/social_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('unidadSocial: con 1 va en singular y con 0 o más en plural', () {
    expect(unidadSocial('cosas', 1), 'cosa');
    expect(unidadSocial('cosas', 2), 'cosas');
    expect(unidadSocial('cosas', 0), 'cosas');
    expect(unidadSocial('porciones', 1), 'porción');
    expect(unidadSocial('porciones', 2), 'porciones');
    expect(unidadSocial('porción', 2), 'porciones');
    expect(unidadSocial('litros', 1), 'litro');
    expect(unidadSocial('litros', 0.5), 'litros');
    expect(unidadSocial('bolsas', 1), 'bolsa');
    expect(unidadSocial('bolsas', 3), 'bolsas');
    expect(unidadSocial('personas', 1), 'persona');
    expect(unidadSocial('personas', 4), 'personas');
    expect(unidadSocial('unidades', 1), 'unidad');
    expect(unidadSocial('botellas', 1), 'botella');
    expect(unidadSocial('kg', 1), 'kg');
    expect(unidadSocial('kg', 2), 'kg');
  });

  testWidgets('Qué llevar: con 1 la unidad va en singular y no aparece «1 cosas»', (t) async {
    t.view.physicalSize = const Size(360 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final estado = EstadoSocial({
      'yo': {'asiste': true},
      'conteo': {'total': 10},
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
          'modo': 'total',
          'total': 3,
          'mias': 1,
          'falta': true,
          'sugerencias': [],
          'cerrada': false,
          'aportes': [
            {'id': 'x', 'usuario': 'yo', 'nombre': 'Vic', 'cantidad': 1, 'detalle': '', 'mio': true, 'paraTodxs': true, 'foto': ''},
            {'id': 'y', 'usuario': 'otra', 'nombre': 'Shu', 'cantidad': 1, 'detalle': '', 'mio': false, 'paraTodxs': true, 'foto': ''},
          ],
        },
        {
          'id': 'b',
          'nombre': 'Bebidas',
          'unidad': 'litros',
          'porPersona': 1,
          'meta': 2,
          'aportado': 1,
          'modo': 'meta',
          'mias': 0,
          'falta': true,
          'sugerencias': [],
          'cerrada': false,
          'aportes': [],
        },
      ],
    });
    Future<void> mostrar(String vista) async {
      await t.pumpWidget(
        MaterialApp(
          theme: construirTema(Brightness.light),
          home: Scaffold(
            body: SingleChildScrollView(
              child: ComidaTarjeta(
                repo: SocialRepo.miembro(Api(), idEvento: 'e'),
                estado: estado,
                alCambiar: () {},
                vista: vista,
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
    }

    // Yo llevo y El resto lleva: la cantidad y la unidad juntas en singular.
    await mostrar('mio');
    expect(find.text('Adornos · 1 cosa'), findsOneWidget);
    expect(find.textContaining('1 cosas'), findsNothing);
    await mostrar('resto');
    expect(find.text('Adornos · 1 cosa'), findsOneWidget);
    expect(find.textContaining('1 cosas'), findsNothing);
    // Tu parte, dentro de la vista completa.
    await mostrar('todo');
    await t.tap(find.text('Tu parte'));
    await t.pumpAndSettle();
    expect(find.text('Adornos · 1 cosa'), findsOneWidget);
    expect(find.textContaining('1 cosas'), findsNothing);
    // Las secciones con meta también usan el singular: "1 litro por persona".
    expect(find.text('1 litro por persona'), findsOneWidget);
    // Anotarse: la cantidad que falta también va en singular.
    await t.tap(find.byTooltip('Me anoto').last);
    await t.pumpAndSettle();
    expect(find.text('Falta 1 litro.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Qué lleva cada quien: secciones compactas, sin desbordes en un teléfono angosto', (t) async {
    t.view.physicalSize = const Size(360 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final estado = EstadoSocial({
      'yo': {'asiste': true},
      'organiza': true,
      'conteo': {'total': 12, 'invitados': 0},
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
          'aportes': [
            {'id': 'x', 'nombre': 'Shusho', 'cantidad': 1, 'detalle': '', 'mio': false, 'paraTodxs': true, 'foto': ''},
          ],
        },
        {
          'id': 'b',
          'nombre': 'Decoración navideña con luces y guirnaldas',
          'unidad': 'cosas',
          'porPersona': 2,
          'meta': 24,
          'aportado': 1,
          'modo': 'cada',
          'mias': 1,
          'falta': false,
          'sugerencias': ['Luces navideñas', 'Guirnaldas', 'Velas'],
          'cerrada': false,
          'aportes': [
            {'id': 'y', 'nombre': 'Victor', 'cantidad': 1, 'detalle': 'Luces navideñas', 'mio': true, 'paraTodxs': true, 'foto': ''},
          ],
        },
        {
          'id': 'c',
          'nombre': 'Bebidas',
          'unidad': 'litros',
          'porPersona': 1,
          'meta': 12,
          'aportado': 12,
          'modo': 'meta',
          'mias': 0,
          'falta': false,
          'sugerencias': [],
          'cerrada': true,
          'aportes': [],
        },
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
    // Títulos de tarjeta en mayúsculas (DISENO.md).
    expect(find.text('QUÉ LLEVAR'), findsOneWidget);
    // Tu parte empieza plegada: al tocarla aparece lo que llevas.
    expect(find.text('Tu parte'), findsOneWidget);
    expect(find.text('Tú llevas'), findsNothing);
    await t.tap(find.text('Tu parte'));
    await t.pumpAndSettle();
    expect(find.text('Tú llevas'), findsOneWidget);
    expect(find.text('Hace falta'), findsOneWidget);
    expect(find.text('Te falta 1'), findsOneWidget);
    expect(find.text('Completadas (1)'), findsOneWidget);
    // La idea ya tomada no se repite: solo queda quien la lleva.
    expect(find.text('Luces navideñas'), findsOneWidget);
    expect(find.text('Guirnaldas'), findsOneWidget);
    expect(t.takeException(), isNull);
    // La ventana para anotarse no se corta en un teléfono bajito.
    t.view.physicalSize = const Size(360 * 3, 560 * 3);
    await t.pumpAndSettle();
    await t.ensureVisible(find.byTooltip('Me anoto').first);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Me anoto').first);
    await t.pumpAndSettle();
    // El hielo es para todxs: no se pregunta para quién.
    expect(find.text('¿Para quién?'), findsNothing);
    expect(find.text('Me anoto'), findsOneWidget);
    expect(find.text('Faltan 2 bolsas.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
