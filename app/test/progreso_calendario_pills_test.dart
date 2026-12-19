import 'package:coach/coach/entrenamiento_screen.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/tabs_flotantes.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/eventos/timeline_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// La pill de Progreso cambia como la de Calendario (Victor, 2026-12-17): al
/// tocar otra pestaña, el índice pasa enseguida a la elegida y la pill sigue
/// montada y animando, sin esperar a la mitad del cambio ni cortarse.
void main() {
  testWidgets('la pill de Progreso cambia de índice enseguida, como Calendario', (t) async {
    SharedPreferences.setMockInitialValues({'tour.calendario.v5': true});
    t.view.physicalSize = const Size(520 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    Future<void> esperar() async {
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    // Comprueba que, al tocar la pestaña de texto [etiqueta], la pill pasa
    // enseguida al índice [destino] y la pill elegida queda activa, con su
    // animación todavía en curso (no corta).
    Future<void> comprobar(String etiqueta, int destino) async {
      await t.tap(find.byTooltip(etiqueta).first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 40));
      expect(t.widget<TabsFlotantes>(find.byType(TabsFlotantes).first).indice, destino, reason: 'el índice pasa enseguida a la elegida');
      final elegida = t.widgetList<ItemPill>(find.byType(ItemPill)).firstWhere((p) => p.texto == etiqueta);
      expect(elegida.activo, isTrue, reason: 'la pill elegida ya está activa');
      expect(t.binding.hasScheduledFrame, isTrue, reason: 'la pill sigue animando a mitad del cambio');
    }

    // Progreso: Resumen, Evaluar, Contenidos.
    final sProgreso = Sesion(_ApiVacia())
      ..nombre = 'yo'
      ..esAdmin = true
      ..adminToken = 'x'
      ..coachEstado = 'aprobado'
      ..datos = {'personalLiga': false};
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: EntrenamientoScreen(sesion: sProgreso, eventos: EventosRepo(sProgreso)),
      ),
    );
    await esperar();
    expect(t.widget<TabsFlotantes>(find.byType(TabsFlotantes).first).indice, 0);
    await comprobar('Evaluaciones', 1);

    // Calendario: Calendario, Novedades, Tareas.
    await t.pumpWidget(const SizedBox());
    await t.pump();
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: TimelineScreen(repo: EventosRepo(Sesion(_ApiVacia())), irAHoy: SenalHoy()),
      ),
    );
    await esperar();
    expect(t.widget<TabsFlotantes>(find.byType(TabsFlotantes).first).indice, 0);
    await comprobar('Novedades', 1);

    expect(t.takeException(), isNull);
  });
}

/// Api falsa: todas las lecturas vuelven vacías y las escrituras dicen que sí.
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
