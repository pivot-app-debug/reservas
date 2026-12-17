import 'package:coach/coach/entrenamiento_screen.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/navegacion.dart';
import 'package:coach/core/tabs_flotantes.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/eventos/timeline_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tocar la pestaña de la barra de abajo en la que ya se está vuelve al inicio
/// de esa sección (Victor, 2026-12-17). La barra ([InicioShell]) hace pop si
/// hay una subsección y, si no, manda la señal [Navegacion.arriba] con la
/// etiqueta de la pestaña. Acá se prueba esa señal en las dos secciones con
/// píldoras internas: Calendario (Calendario / Novedades / Tareas) y Progreso
/// (Resumen / Evaluar / Contenidos).

/// Api falsa: lecturas vacías y escrituras que dicen que sí.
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

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Navegacion.arriba.value = ('', 0);
  });

  /// La pill de una pestaña interna, por su nombre.
  ItemPill pill(WidgetTester t, String texto) => t.widget<ItemPill>(find.byWidgetPredicate((w) => w is ItemPill && w.texto == texto));

  /// Pumps fijos en lugar de `pumpAndSettle`: Progreso tiene animaciones que no
  /// terminan (esqueleto y onda de avance) y se colgaría.
  Future<void> esperar(WidgetTester t) async {
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tamanoTelefono(WidgetTester t) async {
    t.view.physicalSize = const Size(520 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  testWidgets('Calendario: estando en Novedades, la señal vuelve a la píldora Calendario', (t) async {
    await tamanoTelefono(t);
    final repo = EventosRepo(Sesion(_ApiVacia()));
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: TimelineScreen(repo: repo, irAHoy: SenalHoy()),
      ),
    );
    await esperar(t);
    expect(pill(t, 'Calendario').activo, isTrue);
    // Pasar a Novedades (píldora interna 1).
    await t.tap(find.byWidgetPredicate((w) => w is ItemPill && w.texto == 'Novedades'));
    await esperar(t);
    expect(pill(t, 'Novedades').activo, isTrue);
    expect(pill(t, 'Calendario').activo, isFalse);
    // Tocar de nuevo la pestaña Calendario de la barra de abajo: el shell manda
    // esta señal (ya no dispara «ir a hoy» a ciegas).
    Navegacion.arriba.value = ('Calendario', Navegacion.arriba.value.$2 + 1);
    await esperar(t);
    expect(pill(t, 'Calendario').activo, isTrue);
    expect(pill(t, 'Novedades').activo, isFalse);
  });

  testWidgets('Progreso: estando en Contenidos, la señal vuelve a Resumen', (t) async {
    await tamanoTelefono(t);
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
    await esperar(t);
    // Con coach, Progreso tiene las tres pills y empieza en Resumen.
    expect(pill(t, 'Resumen').activo, isTrue);
    // Pasar a Contenidos (píldora interna 2).
    await t.tap(find.byWidgetPredicate((w) => w is ItemPill && w.texto == 'Contenidos'));
    await esperar(t);
    expect(pill(t, 'Contenidos').activo, isTrue);
    expect(pill(t, 'Resumen').activo, isFalse);
    // Tocar de nuevo la pestaña Progreso: la barra manda la señal y vuelve a Resumen.
    Navegacion.arriba.value = ('Progreso', Navegacion.arriba.value.$2 + 1);
    await esperar(t);
    expect(pill(t, 'Resumen').activo, isTrue);
    expect(pill(t, 'Contenidos').activo, isFalse);
    // Deja correr los reintentos de Habilidades (5s y 12s) para no dejar timers
    // pendientes al terminar la prueba (Victor, 2026-12-17).
    await t.pump(const Duration(seconds: 13));
  });
}
