import 'package:coach/core/api.dart';
import 'package:coach/core/flotante.dart';
import 'package:coach/core/fondo_pivot.dart';
import 'package:coach/core/secciones_fijas.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/core/vidrio.dart' show aireArriba;
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/eventos/modelos.dart';
import 'package:coach/eventos/timeline_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:coach/tareas/tareas_modelos.dart';
import 'package:coach/tareas/tareas_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Línea de 1 px entre la barra y el contenido en Novedades y Tareas (Victor,
/// 2026-12-12). La cabecera del Calendario y el espacio que reservan las
/// secciones embebidas se pintan con la copia del fondo: si la medida cae
/// entre píxeles, en el borde asoma una línea. Este test mide las posiciones:
/// las dos piezas tienen que terminar en el mismo píxel del teléfono.
Evento _evento(int dias) => Evento(
  id: 'EV-$dias',
  fecha: DateTime.now().add(Duration(days: dias)),
  lugar: 'Pista',
  tipo: 'Entrenamiento',
  horaInicio: '19:00',
  horaFin: '21:00',
  estado: EstadoEvento.programado,
  rsvps: [],
  miEstado: null,
  mapsUrl: '',
  descripcion: '',
  videoInstructivo: '',
);

void main() {
  testWidgets('Novedades y Tareas: la cabecera y el espacio de la barra terminan en el mismo píxel, sin línea de 1 px', (t) async {
    SharedPreferences.setMockInitialValues({'tour.calendario.v5': true});
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    // Un teléfono con barra de estado (24) y barra de abajo (100).
    t.view.padding = const FakeViewPadding(top: 72, bottom: 300);
    addTearDown(t.view.reset);
    final dpr = t.view.devicePixelRatio;

    /// Si una medida cae justo en el píxel del teléfono.
    void enElPixel(double v, String donde) =>
        expect(v * dpr, closeTo((v * dpr).roundToDouble(), 0.001), reason: '$donde queda en $v, entre dos píxeles (${v * dpr} físicos)');

    final repo = EventosRepo(Sesion(Api()));
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: TimelineScreen(repo: repo, irAHoy: SenalHoy()),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    repo.eventos = [for (var i = 0; i < 6; i++) _evento(i)];
    repo.notifyListeners();
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }

    // ── Tareas ─────────────────────────────────────────────────────────────
    await t.tap(find.byIcon(Symbols.checklist));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    final estado = t.state<TareasScreenState>(find.byType(TareasScreen));
    estado.widget.repo
      ..cargado = true
      ..mias = [
        MiTarea({
          'idAsignacion': 'a1',
          'estado': 'tomada',
          'fechaVencimiento': DateTime.now().add(const Duration(days: 4)).toIso8601String(),
          'tarea': {'idTarea': 't1', 'titulo': 'Llevar las banderas', 'area': 'Logística', 'puntos': 10, 'cuposTotales': 1, 'cuposLibres': 0},
        }),
      ]
      ..tablero = [
        for (var i = 0; i < 12; i++)
          Tarea({
            'idTarea': 'd$i',
            'titulo': 'Disponible ${i + 1}',
            'area': 'Organización',
            'puntos': 10,
            'cuposTotales': 2,
            'cuposLibres': 2,
            'estado': 'publicada',
            'fechaVencimiento': DateTime.now().add(Duration(days: 2 + i)).toIso8601String(),
          }),
      ];
    estado.widget.repo.notifyListeners();
    for (var i = 0; i < 14; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }

    final cabecera = t.getRect(find.byType(VeloArriba));
    enElPixel(cabecera.bottom, 'la cabecera del Calendario');
    // El espacio que reserva la barra (pieza global `EspacioFijo`) y la
    // cabecera terminan en el mismo píxel: no queda una franja de 1 px.
    final copias = find.descendant(of: find.byType(SeccionesFijas), matching: find.byType(FondoCopia));
    final espacio = t.getRect(copias.first);
    expect(espacio.top, 0);
    enElPixel(espacio.bottom, 'el borde de abajo del espacio de la barra en Tareas');
    // La pieza global llega un píxel más abajo que la cabecera para tapar la
    // costura con el primer encabezado fijo: ni menos (hueco) ni una franja
    // de otro tono.
    expect(espacio.bottom - cabecera.bottom, inInclusiveRange(0, 1.001), reason: 'el espacio de la barra no coincide con la cabecera');
    // Al bajar, el primer encabezado queda fijo justo en el borde de la
    // cabecera (sin una franja entre los dos).
    await t.drag(find.descendant(of: find.byType(TareasScreen), matching: find.byType(CustomScrollView)), const Offset(0, -400));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    final encabezado = t.getRect(find.ancestor(of: find.text('Para tomar'), matching: find.byType(MascaraFija)));
    expect(encabezado.top, closeTo(cabecera.bottom, 0.001), reason: 'el encabezado fijo no arranca en el borde de la cabecera');

    // ── Novedades ──────────────────────────────────────────────────────────
    await t.tap(find.byIcon(Symbols.inbox));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    final cabeceraNovedades = t.getRect(find.byType(VeloArriba));
    final lista = t.widgetList<ListView>(find.byType(ListView)).firstWhere((w) => ((w.padding as EdgeInsets?)?.top ?? 0) > 100);
    final relleno = lista.padding! as EdgeInsets;
    enElPixel(relleno.top, 'el arranque de la lista de Novedades');
    expect(relleno.top, closeTo(cabeceraNovedades.bottom + 12, 0.001), reason: 'la lista de Novedades no arranca con el aire de la cabecera');
    expect(relleno.top, closeTo(aireArriba(t.element(find.byWidget(lista))), 0.001));
  });
}
