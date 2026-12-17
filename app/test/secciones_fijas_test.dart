import 'package:coach/core/desplegable.dart';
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
    FondoCopia copiaDe(String titulo) => t.widget<FondoCopia>(
      find
          .descendant(
            of: find.ancestor(of: find.text(titulo), matching: find.byType(MascaraFija)),
            matching: find.byType(FondoCopia),
          )
          .first,
    );
    double separacion() => t.getRect(find.text('Segunda')).top - t.getRect(find.text('Primera')).top;
    expect(alto('Primera'), SeccionesFijas.altoEncabezado);
    final separacionCerrada = separacion();

    // Abrir la primera: su encabezado no cambia de alto y la máscara tapa la
    // tarjeta del todo, con el desvanecido solo en el aire de abajo (Victor,
    // 2026-12-15).
    abierta.value = 'a';
    await t.pumpAndSettle();
    expect(alto('Primera'), SeccionesFijas.altoEncabezado);
    expect(mascara('Primera').fundido, SeccionesFijas.aireTarjeta);
    expect(copiaDe('Primera').fundido, SeccionesFijas.aireTarjeta);
    expect(copiaDe('Primera').solido, closeTo(SeccionesFijas.altoEncabezado + 1 - SeccionesFijas.aireTarjeta, 0.001));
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
    expect(mascara('Segunda').fundido, SeccionesFijas.aireTarjeta);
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

  // Al cambiar de sección o cerrar, el contenido anterior se pliega con
  // animación en vez de desaparecer de golpe (Victor, 2026-12-16): a mitad
  // del cierre la sección que se va sigue montada.
  testWidgets('SeccionesFijas: al cerrar, el contenido sigue montado a mitad de la animación', (t) async {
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
    expect(find.text('a0'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('contenido')), matching: find.byType(ContenidoDesplegable)), findsOneWidget);

    // Cambiar de sección: la primera sigue montada mientras se pliega.
    await t.tap(find.text('Segunda'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('a0'), findsOneWidget, reason: 'el contenido anterior se cortó de golpe al cambiar de sección');
    expect(find.text('b0'), findsOneWidget);
    await t.pumpAndSettle();
    expect(find.text('a0'), findsNothing);
    expect(find.text('b0'), findsOneWidget);

    // Cerrar: el contenido de la abierta sigue montado a mitad del cierre.
    abierta.value = '';
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('b0'), findsOneWidget, reason: 'el contenido desapareció de golpe al cerrar');
    await t.pumpAndSettle();
    expect(find.text('b0'), findsNothing);
  });

  // Cierre de una sección con otras debajo (como Archivadas en Tareas): el
  // contenido no se corre y su alto baja con la animación (Victor, 2026-12-17).
  // Antes, las secciones de abajo volvían a la lista por encima del contenido
  // y el contenido saltaba 58 px al empezar a cerrarse.
  testWidgets('SeccionesFijas: al cerrar, el contenido no salta y se pliega con su alto', (t) async {
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final abierta = ValueNotifier<String>('archivadas');
    Widget tarjeta(int i) => Container(key: ValueKey('tarea-$i'), height: 100, margin: const EdgeInsets.only(bottom: 8), child: Text('Tarea $i'));
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: SeccionesFijas(
            abierta: abierta,
            margenArriba: 80,
            secciones: [
              const SeccionFija(id: 'a', titulo: 'Primera', hijo: SizedBox(height: 40)),
              SeccionFija(
                id: 'archivadas',
                titulo: 'Archivadas',
                cantidad: 12,
                hijo: Column(children: [for (var i = 0; i < 12; i++) tarjeta(i)]),
              ),
              const SeccionFija(id: 'recurrentes', titulo: 'Recurrentes', hijo: SizedBox(height: 40)),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final contenido = find.descendant(of: find.byKey(const ValueKey('contenido')), matching: find.byType(ContenidoDesplegable));
    final altoAbierto = t.getRect(contenido).height;
    final topAbierto = t.getRect(find.byKey(const ValueKey('tarea-0'))).top;
    expect(altoAbierto, greaterThan(600));

    abierta.value = '';
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('tarea-0')), findsOneWidget, reason: 'el contenido desapareció de golpe al cerrar');
    final altoMitad = t.getRect(contenido).height;
    expect(altoMitad, greaterThan(0), reason: 'el contenido se cerró de golpe');
    expect(altoMitad, lessThan(altoAbierto));
    expect(t.getRect(find.byKey(const ValueKey('tarea-0'))).top, closeTo(topAbierto, 0.001), reason: 'el contenido saltó al empezar a cerrarse');
    await t.pump(const Duration(milliseconds: 100));
    expect(t.getRect(contenido).height, lessThan(altoMitad), reason: 'el contenido dejó de plegarse a mitad del cierre');
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('tarea-0')), findsNothing);
  });

  // El sliver común (Habilidades dentro de Contenidos) también se queda
  // montado mientras se cierra (Victor, 2026-12-16).
  testWidgets('SliverContenidoDesplegable: al cerrar, el contenido sigue montado a mitad de la animación', (t) async {
    final abierto = ValueNotifier<bool>(true);
    const hijo = SliverToBoxAdapter(child: SizedBox(height: 200, child: Text('dentro')));
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: CustomScrollView(
            slivers: [
              const SliverToBoxAdapter(child: Text('antes')),
              ValueListenableBuilder<bool>(
                valueListenable: abierto,
                builder: (_, si, _) => SliverContenidoDesplegable(abierto: si, claveContenido: 'x', hijo: si ? hijo : null),
              ),
              const SliverToBoxAdapter(child: Text('despues')),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('dentro'), findsOneWidget);

    abierto.value = false;
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('dentro'), findsOneWidget, reason: 'el sliver desapareció de golpe al cerrar');
    await t.pumpAndSettle();
    expect(find.text('dentro'), findsNothing);
    expect(find.text('antes'), findsOneWidget);
    expect(find.text('despues'), findsOneWidget);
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

  // Al scrollear, la tarea de arriba no queda cortada por un borde sólido
  // justo debajo de la pill del desplegable (Victor, 2026-12-15): la máscara
  // tapa la tarjeta y se desvanece en el aire; la tarea entra a la vista a
  // través de ese desvanecido.
  testWidgets('SeccionesFijas: al scrollear, la tarea de arriba se desvanece bajo el encabezado y no la tapa un borde sólido', (t) async {
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final abierta = ValueNotifier<String>('archivadas');
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Widget tarjeta(int i) => Container(key: ValueKey('tarea-$i'), height: 100, margin: const EdgeInsets.only(bottom: 8), child: Text('Tarea $i'));
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: SeccionesFijas(
            controller: scroll,
            abierta: abierta,
            margenArriba: 80,
            secciones: [
              SeccionFija(
                id: 'archivadas',
                titulo: 'Archivadas',
                cantidad: 12,
                hijo: Column(children: [for (var i = 0; i < 12; i++) tarjeta(i)]),
              ),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    // Mover el scroll: la tarea de arriba queda parcialmente detrás del
    // encabezado, justo en el aire bajo la pill (Victor, 2026-12-15).
    scroll.jumpTo(6);
    await t.pumpAndSettle();
    final encabezado = t.getRect(find.ancestor(of: find.text('Archivadas'), matching: find.byType(MascaraFija)));
    final tarea = t.getRect(find.byKey(const ValueKey('tarea-0')));
    expect(tarea.top, greaterThan(encabezado.top + SeccionesFijas.altoTarjeta), reason: 'la tarea de arriba no entró en el aire bajo la pill');
    expect(tarea.top, lessThan(encabezado.bottom), reason: 'la tarea de arriba no quedó parcialmente detrás del encabezado');
    final copia = t.widget<FondoCopia>(
      find
          .descendant(
            of: find.ancestor(of: find.text('Archivadas'), matching: find.byType(MascaraFija)),
            matching: find.byType(FondoCopia),
          )
          .first,
    );
    // La parte sólida termina en el borde de la pill (con el píxel de costura
    // de arriba): el aire de abajo es desvanecido, no un borde sólido
    // (Victor, 2026-12-15).
    final finSolido = encabezado.top - 1 + copia.solido;
    expect(copia.fundido, greaterThan(0), reason: 'el aire bajo la pill quedó sólido');
    expect(finSolido, lessThanOrEqualTo(encabezado.top + SeccionesFijas.altoTarjeta + 0.001), reason: 'la copia sólida tapa la tarea');
    // La tarea de arriba empieza después de la parte sólida: no la tapa un
    // borde sólido, se ve a través del desvanecido (Victor, 2026-12-15).
    expect(tarea.top, greaterThan(finSolido), reason: 'la tarea de arriba queda tapada por un borde sólido');
  });
}
