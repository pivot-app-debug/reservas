import 'package:coach/core/api.dart';
import 'package:coach/core/flotante.dart';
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
  EstadoSocial estado() => EstadoSocial({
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
  Future<void> abrir(WidgetTester t, {required Widget Function(EstadoSocial) contenido, bool cabeceraEnBarra = false}) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(360 * 3, 800 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final e = estado();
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
                onPressed: () => abrirSubseccionSocial(c, idEvento: 'e', titulo: 'Qué llevar', cabeceraEnBarra: cabeceraEnBarra, contenido: contenido),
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
    expect(t.takeException(), isNull);
  });
}
