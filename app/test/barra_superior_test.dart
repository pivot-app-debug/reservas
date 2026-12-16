import 'package:coach/ajustes/ajustes_screen.dart';
import 'package:coach/coach/entrenamiento_screen.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/barra_superior.dart';
import 'package:coach/core/campo_busqueda.dart';
import 'package:coach/core/flotante.dart';
import 'package:coach/core/tabs_flotantes.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/equipo/equipo_repo.dart';
import 'package:coach/equipo/equipo_screen.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/eventos/timeline_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Barras de arriba de las secciones principales (Victor, 2026-12-16): Liga,
/// Calendario, Progreso y Mi perfil tienen que medir y quedar en el mismo
/// lugar, para que al cambiar de sección la barra no salte ni cambie de
/// tamaño. Antes Calendario medía 74, Liga 68, Progreso 78 y Mi perfil 70.
void main() {
  testWidgets('las barras de arriba de las secciones principales miden igual y empiezan en el mismo lugar', (t) async {
    SharedPreferences.setMockInitialValues({'tour.calendario.v5': true});
    // Ancho grande por la letra de prueba (es más ancha que la de la app):
    // así el contenido de las pantallas no desborda y solo se mide la barra.
    t.view.physicalSize = const Size(520 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    // Un teléfono con barra de estado (24 lógicos) y barra de abajo (100).
    t.view.padding = const FakeViewPadding(top: 72, bottom: 300);
    addTearDown(t.view.reset);

    Future<void> esperar() async {
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    /// Mide la barra (su borde de abajo) y su control principal (las pills o
    /// el buscador), que es lo que se ve cambiar de sección.
    Future<(Rect, Rect)> medir(Widget pantalla, Finder barra, Finder control) async {
      await t.pumpWidget(MaterialApp(theme: construirTema(Brightness.dark), home: pantalla));
      await esperar();
      return (t.getRect(barra.first), t.getRect(control.first));
    }

    final calendario = await medir(
      TimelineScreen(repo: EventosRepo(Sesion(_ApiVacia())), irAHoy: SenalHoy()),
      find.byKey(const ValueKey('normal')),
      find.byKey(const ValueKey('con')),
    );

    final liga = await medir(
      EquipoScreen(repo: EquipoRepo.de(Sesion(_ApiVacia()))),
      find.byType(BarraPivot),
      find.descendant(of: find.byType(BarraPivot), matching: find.byWidgetPredicate((w) => w is TabsFlotantes || w is CampoBusqueda)),
    );

    final sProgreso = Sesion(_ApiVacia())
      ..nombre = 'yo'
      ..esAdmin = true
      ..adminToken = 'x'
      ..coachEstado = 'aprobado'
      ..datos = {'personalLiga': false};
    final progreso = await medir(
      EntrenamientoScreen(sesion: sProgreso, eventos: EventosRepo(sProgreso)),
      find.byType(VeloArriba),
      find.descendant(of: find.byType(VeloArriba), matching: find.byType(TabsFlotantes)),
    );

    final sPerfil = Sesion(_ApiVacia())
      ..nombre = 'yo'
      ..datos = {'personalLiga': false};
    final perfil = await medir(
      AjustesScreen(sesion: sPerfil, eventos: EventosRepo(sPerfil)),
      find.byType(BarraPivot),
      find.descendant(of: find.byType(BarraPivot), matching: find.byWidgetPredicate((w) => w is CampoBusquedaBarra || w is CampoBusqueda)),
    );

    await t.pumpWidget(const SizedBox());
    await t.pump();

    final status = t.view.padding.top / t.view.devicePixelRatio;
    for (final (nombre, (barra, control)) in [('Calendario', calendario), ('Liga', liga), ('Progreso', progreso), ('Mi perfil', perfil)]) {
      expect(barra.bottom, status + BarraPivot.alto, reason: '$nombre: borde de abajo de la barra');
      expect(control.height, PillFlotante.altoBase, reason: '$nombre: alto del control de la barra');
      expect(control.top, status + margenVerticalBarra, reason: '$nombre: posición del control de la barra');
      expect(control.bottom, status + margenVerticalBarra + PillFlotante.altoBase, reason: '$nombre: borde de abajo del control');
    }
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
