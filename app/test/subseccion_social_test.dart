import 'package:coach/core/espacio_barra.dart';
import 'package:coach/core/flotante.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/social/social_repo.dart';
import 'package:coach/eventos/social/social_vista.dart';
import 'package:coach/eventos/social/social_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Subsecciones de la fiesta (Victor, 2026-12-11): el contenido pasa por
/// detrás de la barra y se llega hasta abajo. La playlist trae su cabecera
/// (portada y acciones) dentro de la misma lista, no fija arriba.
void main() {
  EstadoSocial estadoDePrueba() => EstadoSocial({
    'yo': {'asiste': true},
    'conteo': {'total': 10},
    'social': {
      'comida': true,
      'playlist': {'link': 'https://open.spotify.com/lista'},
    },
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
        'falta': true,
        'sugerencias': [],
        'cerrada': false,
        'aportes': [],
      },
    ],
  });

  testWidgets('La subsección es una sola lista: la cabecera va adentro y se scrollea hasta abajo', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(360 * 3, 740 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    estadosSociales['e'] = estadoDePrueba();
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
                onPressed: () => abrirSubseccionSocial(c, idEvento: 'e', titulo: 'Playlist', contenido: (e) => const _ContenidoConCabecera()),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();

    // El contenido pasa por detrás de la barra.
    expect(t.widgetList<Scaffold>(find.byType(Scaffold)).any((s) => s.extendBodyBehindAppBar), isTrue);
    expect(find.byType(ListView), findsOneWidget);

    // Arriba, debajo de la barra; abajo, el aire global (aireAbajo).
    final lista = t.widget<ListView>(find.byType(ListView));
    final relleno = lista.padding! as EdgeInsets;
    expect(relleno.top, greaterThanOrEqualTo(8 + kToolbarHeight));
    expect(relleno.bottom, aireAbajo(t.element(find.byType(ListView))));

    // La cabecera (la de la playlist) está dentro de la lista, no fija.
    final cabecera = find.text('CABECERA PLAYLIST');
    expect(cabecera, findsOneWidget);
    expect(find.ancestor(of: cabecera, matching: find.byType(ListView)), findsOneWidget);
    final arriba = t.getRect(cabecera).top;

    // Se puede llegar hasta la última fila.
    await t.drag(find.byType(ListView), const Offset(0, -4000));
    await t.pumpAndSettle();
    expect(find.text('Última fila'), findsOneWidget);
    expect(t.getRect(find.text('Última fila')).bottom, lessThanOrEqualTo(740));
    // La cabecera se fue con el scroll (no queda fija tapando contenido).
    if (cabecera.evaluate().isNotEmpty) expect(t.getRect(cabecera).top, lessThan(arriba));
    expect(t.takeException(), isNull);
  });

  testWidgets('Ojo de Amigo secreto: círculo de 44 y la barra lo pone en un círculo', (t) async {
    SharedPreferences.setMockInitialValues({});
    final visible = ValueNotifier<bool>(false);
    addTearDown(visible.dispose);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: Scaffold(
          appBar: BarraPivot(
            title: const Text('Tu amigo secreto'),
            actions: [OjoAmigo(visible: visible)],
          ),
          body: const SizedBox.shrink(),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.getSize(find.byType(OjoAmigo)), const Size(44, 44));
    final pill = find.ancestor(of: find.byType(OjoAmigo), matching: find.byType(PillFlotante)).first;
    expect(t.widget<PillFlotante>(pill).circulo, isTrue);
    final caja = t.getRect(pill);
    expect(caja.width, caja.height);
    expect(t.takeException(), isNull);
  });
}

/// Contenido que, como la playlist, deja su cabecera en el marco de la
/// subsección.
class _ContenidoConCabecera extends StatelessWidget {
  const _ContenidoConCabecera();

  @override
  Widget build(BuildContext context) {
    final marco = SinMarcoSocial.marco(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      marco?.cabecera?.value = (_) => const Padding(
        padding: EdgeInsets.only(bottom: 8),
        child: SizedBox(height: 72, child: Center(child: Text('CABECERA PLAYLIST'))),
      );
    });
    return Column(
      children: [
        for (var i = 0; i < 40; i++) SizedBox(height: 40, child: Text('Fila $i')),
        const SizedBox(height: 40, child: Text('Última fila')),
      ],
    );
  }
}
