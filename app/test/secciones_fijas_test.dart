import 'package:coach/core/flotante.dart';
import 'package:coach/core/fondo_pivot.dart';
import 'package:coach/core/secciones_fijas.dart';
import 'package:coach/core/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('SeccionesFijas: la abierta queda fija debajo de la barra y las de abajo sobre la barra de abajo', (t) async {
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final abierta = ValueNotifier<String>('a');
    Widget filas(String id) => Column(children: [for (var i = 0; i < 30; i++) SizedBox(height: 50, child: Text('$id$i'))]);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: SeccionesFijas(
            abierta: abierta,
            margenArriba: 80,
            secciones: [
              SeccionFija(id: 'a', titulo: 'Primera', hijo: filas('a')),
              SeccionFija(id: 'b', titulo: 'Segunda', hijo: filas('b')),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    // La de abajo queda fija abajo de la pantalla.
    expect(t.getTopLeft(find.text('Segunda')).dy, greaterThan(650));
    await t.drag(find.text('a3'), const Offset(0, -600));
    await t.pumpAndSettle();
    // La abierta sigue a la vista, justo debajo del espacio de la barra.
    final y = t.getTopLeft(find.text('Primera')).dy;
    expect(y, inInclusiveRange(80, 100));
    // Al abrir la segunda, su encabezado sube y el contenido aparece.
    await t.tap(find.text('Segunda'));
    await t.pumpAndSettle();
    expect(find.text('b0'), findsOneWidget);
    expect(t.getTopLeft(find.text('Segunda')).dy, lessThan(200));
  });

  // Punto 23 (Victor, 2026-12-12): los desplegables de Tareas se abren y se
  // cierran como los de Contenidos, sin correr las demás secciones ni dejar
  // un hueco. El encabezado ocupa el mismo alto abierta o cerrada (tarjeta y
  // aire) y la máscara tapa todo su alto.
  testWidgets('SeccionesFijas: abrir y cerrar no corre las secciones ni deja hueco', (t) async {
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final abierta = ValueNotifier<String>('');
    Widget filas(String id) => Column(children: [for (var i = 0; i < 30; i++) SizedBox(height: 50, child: Text('$id$i'))]);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: SeccionesFijas(
            abierta: abierta,
            margenArriba: 80,
            secciones: [
              SeccionFija(id: 'a', titulo: 'Primera', hijo: filas('a')),
              SeccionFija(id: 'b', titulo: 'Segunda', hijo: filas('b')),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    double alto(String titulo) => t.getRect(find.ancestor(of: find.text(titulo), matching: find.byType(MascaraFija))).height;
    MascaraFija mascara(String titulo) => t.widget<MascaraFija>(find.ancestor(of: find.text(titulo), matching: find.byType(MascaraFija)));
    double separacion() => t.getRect(find.text('Segunda')).top - t.getRect(find.text('Primera')).top;
    expect(alto('Primera'), SeccionesFijas.altoEncabezado);
    final separacionCerrada = separacion();

    // Abrir la primera: su encabezado no cambia de alto y la máscara tapa todo
    // su alto (antes el aire de abajo se desvanecía y se veía lo de atrás).
    abierta.value = 'a';
    await t.pumpAndSettle();
    expect(alto('Primera'), SeccionesFijas.altoEncabezado);
    expect(mascara('Primera').fundido, 0);
    // El contenido arranca en el borde del encabezado: el aire queda adentro,
    // así no se ve un hueco entre la tarjeta y su lista.
    final m1 = t.getRect(find.ancestor(of: find.text('Primera'), matching: find.byType(MascaraFija)));
    expect(t.getRect(find.text('a0')).top, closeTo(m1.bottom, 0.001));

    // Abrir la segunda (que estaba en la barra de abajo): los dos
    // encabezados quedan pegados, sin una franja entre ellos.
    await t.tap(find.text('Segunda'));
    await t.pumpAndSettle();
    final ma = t.getRect(find.ancestor(of: find.text('Primera'), matching: find.byType(MascaraFija)));
    final mb = t.getRect(find.ancestor(of: find.text('Segunda'), matching: find.byType(MascaraFija)));
    expect(alto('Segunda'), SeccionesFijas.altoEncabezado);
    expect(mascara('Segunda').fundido, 0);
    expect(mb.top - ma.top, SeccionesFijas.altoEncabezado, reason: 'entre los dos encabezados fijos queda un hueco');
    expect(t.getRect(find.text('b0')).top, closeTo(mb.bottom, 0.001));

    // Cerrar: vuelve a como estaba, con los encabezados pegados y sin
    // contenido colgado.
    await t.tap(find.text('Segunda'));
    await t.pumpAndSettle();
    expect(alto('Primera'), SeccionesFijas.altoEncabezado);
    expect(separacion(), separacionCerrada);
    expect(find.text('a0'), findsNothing);
    expect(find.text('b0'), findsNothing);
  });

  // Las barras de abajo (las secciones cerradas) quedan pegadas al final del
  // contenido: antes la lista reservaba 64 px de más y al llegar al final
  // quedaba una franja en blanco (Victor, 2026-12-12).
  testWidgets('SeccionesFijas: el final de la lista termina donde empiezan las barras de abajo', (t) async {
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final abierta = ValueNotifier<String>('a');
    Widget filas(String id) => Column(children: [for (var i = 0; i < 30; i++) SizedBox(height: 50, child: Text('$id$i'))]);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: SeccionesFijas(
            abierta: abierta,
            margenArriba: 80,
            secciones: [
              SeccionFija(id: 'a', titulo: 'Primera', hijo: filas('a')),
              const SeccionFija(id: 'b', titulo: 'Segunda', hijo: SizedBox(height: 40)),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.drag(find.byType(CustomScrollView), const Offset(0, -4000));
    await t.pumpAndSettle();
    // La copia de la barra de abajo arranca donde termina el contenido.
    final tapa = t.getRect(find.byWidgetPredicate((w) => w is FondoCopia && w.desdeAbajo));
    final ultima = t.getRect(find.text('a29'));
    expect(ultima.bottom, closeTo(tapa.top - 10, 0.001), reason: 'entre el contenido y las barras de abajo queda un hueco');
  });
}
