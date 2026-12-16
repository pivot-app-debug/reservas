import 'package:coach/coach/entrenamiento_screen.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/campo_busqueda.dart';
import 'package:coach/core/flotante.dart';
import 'package:coach/core/tabs_flotantes.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/core/toast.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/eventos/timeline_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Aviso pill de Pivot (Victor, 2026-12-16): arriba, uno a la vez, con error
/// legible y sin quedarse al cambiar de pantalla.
void main() {
  testWidgets('Toast: pill arriba, uno a la vez, se reemplaza y se va solo', (t) async {
    addTearDown(ocultarToast);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(onPressed: () => Avisos(context).mostrar('Guardado'), child: const Text('Uno')),
                TextButton(onPressed: () => Avisos(context).mostrar('Otro aviso'), child: const Text('Dos')),
              ],
            ),
          ),
        ),
      ),
    );

    await t.tap(find.text('Uno'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(find.text('Guardado'), findsOneWidget);
    expect(AvisoBarra.actual.value, isNull, reason: 'sin barra el aviso va al toast');
    expect(find.byIcon(Symbols.check_circle_rounded), findsOneWidget);
    final centro = t.getCenter(find.text('Guardado'));
    expect(centro.dy, lessThan(120), reason: 'el aviso va arriba de todo');
    expect((centro.dx - 400).abs(), lessThan(20), reason: 'el aviso va centrado');

    // Si llega otro, reemplaza al anterior: nunca hay dos a la vez.
    await t.tap(find.text('Dos'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(find.text('Guardado'), findsNothing);
    expect(find.text('Otro aviso'), findsOneWidget);

    // Dura unos dos segundos; el texto sigue a los 1,75 s y se va después.
    await t.pump(const Duration(milliseconds: 1500));
    expect(find.text('Otro aviso'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(find.text('Otro aviso'), findsNothing);
  });

  testWidgets('Toast: el error se lee con ícono y color de la paleta', (t) async {
    addTearDown(ocultarToast);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) =>
                TextButton(onPressed: () => Avisos(context).mostrar('No tienes permiso para guardar.', error: true), child: const Text('Error')),
          ),
        ),
      ),
    );

    await t.tap(find.text('Error'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(find.byIcon(Symbols.error_rounded), findsOneWidget);
    final texto = t.widget<Text>(find.text('No tienes permiso para guardar.'));
    expect(texto.style?.color, PivotPaleta.claro.marcaTexto);
    expect(find.text('Error'), findsOneWidget, reason: 'el botón de la pantalla sigue debajo');
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(find.text('No tienes permiso para guardar.'), findsNothing);
  });

  testWidgets('Toast: al cambiar de pantalla no queda en la siguiente', (t) async {
    addTearDown(ocultarToast);
    await t.pumpWidget(
      MaterialApp(
        navigatorObservers: [ObservadorToast()],
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () {
                Avisos(context).mostrar('Guardado');
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('Otra pantalla'))));
              },
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );

    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    expect(find.text('Otra pantalla'), findsOneWidget);
    expect(find.text('Guardado'), findsNothing);
  });

  testWidgets('Barra: la confirmación corta reemplaza la pill, se anima y vuelve', (t) async {
    addTearDown(ocultarToast);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          appBar: BarraPivot(title: const Text('Pantalla')),
          body: Builder(
            builder: (context) => TextButton(onPressed: () => Avisos(context).mostrar('Guardado'), child: const Text('Avisar')),
          ),
        ),
      ),
    );

    await t.tap(find.text('Avisar'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    // El cambio se anima: mientras tanto se ven la pill que sale y la nueva
    // (Victor, 2026-12-16).
    expect(find.text('Pantalla'), findsOneWidget);
    expect(find.descendant(of: find.byType(BarraPivot), matching: find.text('Guardado')), findsOneWidget);

    await t.pump(const Duration(milliseconds: 150));
    expect(find.text('Pantalla'), findsNothing);
    expect(find.byIcon(Symbols.check_circle_rounded), findsOneWidget);
    expect(AvisoBarra.actual.value?.texto, 'Guardado');
    // No hay toast flotante: el texto está solo dentro de la barra (Victor,
    // 2026-12-16).
    expect(find.text('Guardado'), findsOneWidget);
    expect(find.descendant(of: find.byType(BarraPivot), matching: find.text('Guardado')), findsOneWidget);

    // Sigue a los 1,75 s y vuelve la pill normal pasados los dos segundos
    // (Victor, 2026-12-16).
    await t.pump(const Duration(milliseconds: 1500));
    expect(find.text('Guardado'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle();
    expect(find.text('Guardado'), findsNothing);
    expect(find.text('Pantalla'), findsOneWidget);
    expect(AvisoBarra.actual.value, isNull);
  });

  testWidgets('Barra: con el buscador abierto el aviso va al toast y el campo conserva el foco', (t) async {
    addTearDown(ocultarToast);
    final controlador = TextEditingController();
    final foco = FocusNode();
    addTearDown(() {
      controlador.dispose();
      foco.dispose();
    });
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          appBar: BarraPivot(
            title: CampoBusquedaBarra(controller: controlador, focusNode: foco, hint: 'Buscar'),
          ),
          body: const SizedBox.expand(),
        ),
      ),
    );

    await t.tap(find.byType(TextField));
    await t.pump();
    expect(foco.hasFocus, isTrue);
    Avisos(t.element(find.byType(CampoBusquedaBarra))).mostrar('Guardado');
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));

    expect(find.text('Guardado'), findsOneWidget);
    expect(find.descendant(of: find.byType(BarraPivot), matching: find.text('Guardado')), findsNothing);
    expect(find.descendant(of: find.byType(BarraPivot), matching: find.byType(TextField)), findsOneWidget);
    expect(foco.hasFocus, isTrue);
    expect(AvisoBarra.actual.value, isNull);
  });

  testWidgets('Barra: el buscador envuelto (como el de Liga) también manda el aviso al toast', (t) async {
    addTearDown(ocultarToast);
    final controlador = TextEditingController();
    addTearDown(controlador.dispose);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          appBar: BarraPivot(
            title: KeyedSubtree(
              child: CampoBusqueda(controller: controlador, hint: 'Buscar en liga'),
            ),
          ),
          body: const SizedBox.expand(),
        ),
      ),
    );

    Avisos(t.element(find.byType(CampoBusqueda))).mostrar('Guardado');
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));

    expect(find.text('Guardado'), findsOneWidget);
    expect(find.descendant(of: find.byType(BarraPivot), matching: find.text('Guardado')), findsNothing);
    expect(find.descendant(of: find.byType(BarraPivot), matching: find.byType(TextField)), findsOneWidget);
    expect(AvisoBarra.actual.value, isNull);
  });

  testWidgets('Barra: los errores y los textos largos se quedan en el toast', (t) async {
    addTearDown(ocultarToast);
    const largo = 'Evento creado. Se avisó al equipo.';
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          appBar: BarraPivot(title: const Text('Pantalla')),
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(onPressed: () => Avisos(context).mostrar('No se pudo guardar.', error: true), child: const Text('Error')),
                TextButton(onPressed: () => Avisos(context).mostrar(largo), child: const Text('Largo')),
              ],
            ),
          ),
        ),
      ),
    );

    await t.tap(find.text('Error'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(find.byIcon(Symbols.error_rounded), findsOneWidget);
    expect(find.descendant(of: find.byType(BarraPivot), matching: find.text('No se pudo guardar.')), findsNothing);
    expect(AvisoBarra.actual.value, isNull);
    ocultarToast();
    await t.pumpAndSettle();

    await t.tap(find.text('Largo'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(find.text(largo), findsOneWidget);
    expect(find.descendant(of: find.byType(BarraPivot), matching: find.text(largo)), findsNothing);
    expect(find.text('Pantalla'), findsOneWidget);
    expect(AvisoBarra.actual.value, isNull);
  });

  testWidgets('Barra: al cambiar de pantalla se limpia la pill', (t) async {
    addTearDown(ocultarToast);
    await t.pumpWidget(
      MaterialApp(
        navigatorObservers: [ObservadorToast()],
        theme: construirTema(Brightness.light),
        home: Scaffold(
          appBar: BarraPivot(title: const Text('Pantalla')),
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () {
                Avisos(context).mostrar('Guardado');
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('Otra pantalla'))));
              },
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );

    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    expect(find.text('Otra pantalla'), findsOneWidget);
    expect(find.text('Guardado'), findsNothing);
    expect(AvisoBarra.actual.value, isNull);
  });

  testWidgets('Barra: al cerrarse la pantalla no queda aviso ni timer colgado', (t) async {
    addTearDown(ocultarToast);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          appBar: BarraPivot(title: const Text('Pantalla')),
          body: Builder(
            builder: (context) => TextButton(onPressed: () => Avisos(context).mostrar('Guardado'), child: const Text('Avisar')),
          ),
        ),
      ),
    );

    await t.tap(find.text('Avisar'));
    await t.pump();
    expect(AvisoBarra.actual.value?.texto, 'Guardado');
    await t.pumpWidget(const SizedBox());
    await t.pump();
    expect(AvisoBarra.actual.value, isNull);
  });

  testWidgets('Calendario: la confirmación corta sale en su cabecera', (t) async {
    addTearDown(ocultarToast);
    await _abrirCalendario(t);

    Avisos(t.element(find.byType(TimelineScreen))).mostrar('Guardado');
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.descendant(of: find.byType(TimelineScreen), matching: find.text('Guardado')), findsOneWidget);
    expect(AvisoBarra.actual.value?.texto, 'Guardado');

    await t.pump(const Duration(milliseconds: 1500));
    expect(find.descendant(of: find.byType(TimelineScreen), matching: find.text('Guardado')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    expect(find.text('Guardado'), findsNothing);
    expect(AvisoBarra.actual.value, isNull);
  });

  testWidgets('Calendario: con la búsqueda abierta la confirmación va al toast', (t) async {
    addTearDown(ocultarToast);
    await _abrirCalendario(t);

    await t.tap(find.byIcon(Symbols.search_rounded));
    await t.pumpAndSettle();
    Avisos(t.element(find.byType(TimelineScreen))).mostrar('Guardado');
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.descendant(of: find.byType(TimelineScreen), matching: find.text('Guardado')), findsNothing);
    expect(find.text('Guardado'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(AvisoBarra.actual.value, isNull);
  });

  testWidgets('Progreso: la confirmación corta sale en su cabecera y vuelven las pestañas', (t) async {
    addTearDown(ocultarToast);
    await _abrirProgreso(t);

    Avisos(t.element(find.byType(EntrenamientoScreen))).mostrar('Guardado');
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.descendant(of: find.byType(VeloArriba), matching: find.text('Guardado')), findsOneWidget);
    expect(find.descendant(of: find.byType(VeloArriba), matching: find.byType(TabsFlotantes)), findsNothing);
    expect(AvisoBarra.actual.value?.texto, 'Guardado');

    await t.pump(const Duration(milliseconds: 1500));
    expect(find.descendant(of: find.byType(VeloArriba), matching: find.text('Guardado')), findsOneWidget);
    await t.pump(const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    expect(find.text('Guardado'), findsNothing);
    expect(find.descendant(of: find.byType(VeloArriba), matching: find.byType(TabsFlotantes)), findsOneWidget);
  });
}

/// Abre el Calendario con una API vacía, como en `barra_superior_test.dart`
/// (Victor, 2026-12-16).
Future<void> _abrirCalendario(WidgetTester t) async {
  SharedPreferences.setMockInitialValues({'tour.calendario.v5': true});
  t.view.physicalSize = const Size(520 * 3, 844 * 3);
  t.view.devicePixelRatio = 3;
  t.view.padding = const FakeViewPadding(top: 72, bottom: 300);
  addTearDown(t.view.reset);
  final repo = EventosRepo(Sesion(_ApiVacia()));
  await t.pumpWidget(
    MaterialApp(
      theme: construirTema(Brightness.light),
      home: TimelineScreen(repo: repo, irAHoy: SenalHoy()),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

/// Abre Progreso con una sesión de coach y una API vacía (Victor,
/// 2026-12-16).
Future<void> _abrirProgreso(WidgetTester t) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = const Size(520 * 3, 844 * 3);
  t.view.devicePixelRatio = 3;
  t.view.padding = const FakeViewPadding(top: 72, bottom: 300);
  addTearDown(t.view.reset);
  final s = Sesion(_ApiVacia())
    ..nombre = 'yo'
    ..esAdmin = true
    ..adminToken = 'x'
    ..coachEstado = 'aprobado'
    ..datos = {'personalLiga': false};
  await t.pumpWidget(
    MaterialApp(
      theme: construirTema(Brightness.light),
      home: EntrenamientoScreen(sesion: s, eventos: EventosRepo(s)),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

/// Api falsa: todas las lecturas vuelven vacías y las escrituras dicen que sí
/// (Victor, 2026-12-16).
class _ApiVacia extends Api {
  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async => {'exito': true};

  @override
  Future<List<dynamic>> getLista(String action, [Map<String, Object?> params = const {}]) async => [];

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async => {'exito': true};

  @override
  Future<List<dynamic>> restGet(String ruta) async => [];
}
