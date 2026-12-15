import 'package:coach/core/api.dart';
import 'package:coach/core/encabezado_seccion.dart';
import 'package:coach/core/fechas.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/calendario_panel.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/eventos/modelos.dart';
import 'package:coach/eventos/social/social_repo.dart';
import 'package:coach/eventos/social/social_vista.dart' show estadosSociales, versionSocial;
import 'package:coach/eventos/timeline_screen.dart';
import 'package:coach/eventos/tipos_evento.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Api falsa para el calendario sin datos: todas las lecturas vuelven vacías
/// (Victor, 2026-12-15).
class _ApiVacia extends Api {
  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async => {};

  @override
  Future<List<dynamic>> getLista(String action, [Map<String, Object?> params = const {}]) async => [];

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async => {'exito': true};
}

Evento _eventoCalendario(String id, DateTime fecha, String tipo, String lugar) => Evento(
  id: id,
  fecha: fecha,
  lugar: lugar,
  tipo: tipo,
  horaInicio: '00:00',
  horaFin: '00:01',
  estado: EstadoEvento.programado,
  rsvps: const [],
  miEstado: null,
  mapsUrl: '',
  descripcion: '',
  videoInstructivo: '',
);

void main() {
  testWidgets('calendario se abre, se cierra arrastrando y los filtros se guardan', (t) async {
    SharedPreferences.setMockInitialValues({'eventos.filtroTipo': 'Partido'});
    final repo = EventosRepo(Sesion(Api()));
    final senal = SenalHoy();
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: TimelineScreen(repo: repo, irAHoy: senal),
      ),
    );
    await t.pump(const Duration(seconds: 1));
    // Abrir tocando el mes.
    await t.tap(find.byIcon(Symbols.keyboard_arrow_down_rounded));
    await t.pumpAndSettle();
    expect(find.byType(PanelCalendario), findsOneWidget);
    // Tocar un día deja el panel abierto.
    await t.tap(find.text('15').first);
    await t.pumpAndSettle();
    expect(find.byType(PanelCalendario), findsOneWidget);
    // Arrastrar hacia arriba lo cierra.
    await t.drag(find.byType(PanelCalendario), const Offset(0, -400));
    await t.pumpAndSettle();
    expect(find.byType(PanelCalendario), findsNothing);
    // Con el panel abierto, scrollear el timeline lo cierra.
    await t.tap(find.byIcon(Symbols.keyboard_arrow_down_rounded));
    await t.pumpAndSettle();
    expect(find.byType(PanelCalendario), findsOneWidget);
    // Arrastrar el timeline hacia arriba cierra el calendario (se mueven juntos).
    await t.dragFrom(const Offset(200, 560), const Offset(0, -450));
    await t.pumpAndSettle();
    expect(find.byType(PanelCalendario), findsNothing);
    // El filtro guardado se cargó: la lupa tiene el punto.
    expect(find.byType(Badge), findsWidgets);
    // Barra nueva (2026-11-20): campana, Filtros y Buscar; sin Tareas, Cursos ni ⋯.
    expect(find.byIcon(Symbols.more_vert_rounded), findsNothing);
    expect(find.byIcon(Symbols.checklist_rounded), findsNothing);
    expect(find.byIcon(Symbols.tune_rounded), findsOneWidget);
    // Una sola × en el buscador: con texto borra y, vacía, cierra
    // (Victor, 2026-12-11).
    await t.tap(find.byIcon(Symbols.search_rounded));
    await t.pumpAndSettle();
    expect(find.byIcon(Symbols.arrow_back_rounded), findsNothing);
    expect(find.byIcon(Symbols.close_rounded), findsOneWidget);
    await t.enterText(find.byType(TextField), 'entreno');
    await t.pump();
    await t.tap(find.byIcon(Symbols.close_rounded));
    await t.pump();
    expect(t.widget<TextField>(find.byType(TextField)).controller?.text, isEmpty);
    expect(find.byIcon(Symbols.close_rounded), findsOneWidget);
    // Atrás con el buscador abierto lo cierra (no sale de la app).
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.byIcon(Symbols.close_rounded), findsNothing);
    expect(find.byType(TimelineScreen), findsOneWidget);
    // Vacía, la × también cierra la búsqueda.
    await t.tap(find.byIcon(Symbols.search_rounded));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Symbols.close_rounded));
    await t.pumpAndSettle();
    expect(find.byIcon(Symbols.close_rounded), findsNothing);
    expect(find.byType(TimelineScreen), findsOneWidget);
    senal.disparar();
    await t.pumpAndSettle();
  });

  testWidgets('la tarjeta de una fiesta suma a lxs invitadxs y no repite a quien asiste', (t) async {
    SharedPreferences.setMockInitialValues({'tour.calendario.v5': true});
    const ana = Persona(username: 'ana', nombreDerby: 'Ana', fotoPerfil: '');
    const beto = Persona(username: 'beto', nombreDerby: 'Beto', fotoPerfil: '');
    const caro = Persona(username: 'caro', nombreDerby: 'Caro', fotoPerfil: '');
    final manana = DateTime.now().add(const Duration(days: 1));
    Evento fiesta(String id, List<Rsvp> rsvps) => Evento(
      id: id,
      fecha: manana,
      lugar: 'Casa',
      tipo: kTipoSocial,
      horaInicio: '19:00',
      horaFin: '23:00',
      estado: EstadoEvento.programado,
      rsvps: rsvps,
      miEstado: null,
      mapsUrl: '',
      descripcion: '',
      videoInstructivo: '',
      socialTitulo: 'Fiesta',
      socialEstado: 'publicado',
    );
    final conInvitadxs = fiesta('EV-SOCIAL-1', const [Rsvp(persona: ana, estado: EstadoRsvp.asistire), Rsvp(persona: beto, estado: EstadoRsvp.asistire)]);
    final sinInvitadxs = fiesta('EV-SOCIAL-2', const [Rsvp(persona: caro, estado: EstadoRsvp.asistire)]);
    // +1 confirmados: dos cuentan y el tercero es Ana, que ya está en la lista
    // de asistentes (no se cuenta dos veces).
    estadosSociales[conInvitadxs.id] = EstadoSocial({
      'evento': {'idEvento': conInvitadxs.id},
      'social': {'titulo': 'Fiesta', 'estado': 'publicado'},
      'yo': {'asiste': false},
      'conteo': {'asistentes': 2, 'invitados': 3, 'total': 5},
      'invitadosAsistencia': [
        {'nombre': 'Ana', 'anfitrion': 'ana', 'confirmado': true},
        {'nombre': 'Primx', 'anfitrion': 'ana', 'confirmado': true},
        {'nombre': 'Segundx', 'anfitrion': 'beto', 'confirmado': true},
        {'nombre': 'Tercerx', 'anfitrion': 'beto', 'confirmado': false},
      ],
    });
    addTearDown(() {
      estadosSociales.remove(conInvitadxs.id);
      estadosSociales.remove(sinInvitadxs.id);
    });
    final repo = EventosRepo(Sesion(Api()));
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: TimelineScreen(repo: repo, irAHoy: SenalHoy()),
      ),
    );
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    repo.eventos = [conInvitadxs, sinInvitadxs];
    repo.notifyListeners();
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    // 2 dijeron que van + 2 invitadxs (Tercerx no confirmó y Ana ya estaba).
    expect(find.text('4 asistirán'), findsOneWidget);
    // Sin invitadxs, el número es el de quienes dijeron que van.
    expect(find.text('1 asistirá'), findsOneWidget);
    // Se queda sin invitadxs: el número de la misma tarjeta vuelve a 2.
    estadosSociales[conInvitadxs.id] = EstadoSocial({
      'evento': {'idEvento': conInvitadxs.id},
      'social': {'titulo': 'Fiesta', 'estado': 'publicado'},
      'yo': {'asiste': false},
      'conteo': {'asistentes': 2, 'invitados': 0, 'total': 2},
      'invitadosAsistencia': const <Map<String, dynamic>>[],
    });
    versionSocial.value++;
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('2 asistirán'), findsOneWidget);
    expect(find.text('4 asistirán'), findsNothing);
  });

  // Calendario vacío (Victor, 2026-12-15): TarjetaCrear como en Cursos, con el
  // botón de crear solo para quien puede.
  testWidgets('Calendario vacío: tarjeta para crear con botón para un Pivot', (t) async {
    SharedPreferences.setMockInitialValues({'tour.calendario.v5': true});
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final sesion = Sesion(_ApiVacia())
      ..esAdmin = true
      ..adminToken = 'x';
    final repo = EventosRepo(sesion);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: TimelineScreen(repo: repo, irAHoy: SenalHoy()),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(TarjetaCrear), findsOneWidget);
    expect(find.text('Está un poco vacío…'), findsOneWidget);
    expect(find.textContaining('Aquí aparecen los eventos de la liga'), findsOneWidget);
    expect(find.text('Crear un evento'), findsOneWidget);
    expect(find.text('Sin más eventos hoy'), findsNothing);
    // El estado vacío es solo del Calendario: en Tareas no aparece.
    await t.tap(find.byIcon(Symbols.checklist));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Está un poco vacío…'), findsNothing);
  });

  testWidgets('Calendario vacío: sin botón de crear para quien no puede', (t) async {
    SharedPreferences.setMockInitialValues({'tour.calendario.v5': true});
    final repo = EventosRepo(Sesion(_ApiVacia()));
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: TimelineScreen(repo: repo, irAHoy: SenalHoy()),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.byType(TarjetaCrear), findsOneWidget);
    expect(find.text('Está un poco vacío…'), findsOneWidget);
    expect(find.text('Crear un evento'), findsNothing);
    expect(find.text('Crear una fiesta'), findsNothing);
  });

  test('Fecha de la tarjeta: Hoy, Mañana, Ayer y día corto', () {
    final hoy = Fechas.hoy();
    expect(Fechas.fechaTarjeta(hoy), 'Hoy');
    expect(Fechas.fechaTarjeta(DateTime(hoy.year, hoy.month, hoy.day + 1)), 'Mañana');
    expect(Fechas.fechaTarjeta(DateTime(hoy.year, hoy.month, hoy.day - 1)), 'Ayer');
    final d = DateTime(hoy.year, hoy.month, hoy.day + 10);
    const dias = ['Lunes', 'Martes', 'Miércoles', 'Jueves', 'Viernes', 'Sábado', 'Domingo'];
    expect(Fechas.fechaTarjeta(d), '${dias[d.weekday - 1]} ${d.day}/${d.month}');
  });

  testWidgets('La tarjeta del evento muestra la fecha antes de la hora y el lugar', (t) async {
    SharedPreferences.setMockInitialValues({'tour.calendario.v5': true});
    t.view.physicalSize = const Size(390 * 3, 1400 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final repo = EventosRepo(Sesion(_ApiVacia()));
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: TimelineScreen(repo: repo, irAHoy: SenalHoy()),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    final hoy = Fechas.hoy();
    repo.eventos = [
      _eventoCalendario('EV-ENT', hoy, 'Entrenamiento', 'Cancha'),
      _eventoCalendario('EV-FIESTA', hoy, kTipoSocial, 'Casa'),
      _eventoCalendario('EV-PARTIDO', hoy, 'Partido', 'Pista'),
    ];
    repo.notifyListeners();
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Hoy · 00:00 – 00:01 · Cancha'), findsOneWidget);
    expect(find.text('Hoy · 00:00 – 00:01 · Casa'), findsOneWidget);
    expect(find.text('Hoy · 00:00 – 00:01 · Pista'), findsOneWidget);
  });
}
