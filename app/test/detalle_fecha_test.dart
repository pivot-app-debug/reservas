import 'package:coach/core/api.dart';
import 'package:coach/core/fechas.dart';
import 'package:coach/core/flotante.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/detalle_screen.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/eventos/modelos.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Detalle de un evento (Victor, 2026-12-11): la fecha ya no va en la barra
/// (ahí se cortaba) sino en un pill arriba de la primera tarjeta, antes de
/// «Cómo llegar», con la fecha completa.
void main() {
  testWidgets('Detalle: la fecha va en un pill arriba de la primera tarjeta, no en la barra', (t) async {
    t.view.physicalSize = const Size(420 * 3, 900 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final sesion = Sesion(Api());
    final repo = EventosRepo(sesion);
    final ev = Evento(
      id: 'ev-prueba',
      fecha: DateTime(2026, 12, 19),
      lugar: 'Cancha de prueba',
      tipo: 'Entrenamiento',
      horaInicio: '19:00',
      horaFin: '21:00',
      estado: EstadoEvento.programado,
      rsvps: const [],
      miEstado: null,
      mapsUrl: 'https://www.google.com/maps/search/?api=1&query=-0.2,-78.5',
      descripcion: '',
      videoInstructivo: '',
    );
    repo.eventos = [ev];
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: DetalleScreen(repo: repo, eventoId: ev.id),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 350));

    final fecha = Fechas.encabezado(ev.fecha);
    expect(find.text(fecha), findsWidgets);
    // Ya no está en la barra.
    expect(find.descendant(of: find.byType(BarraPivot), matching: find.text(fecha)), findsNothing);
    // El nombre del evento sí sigue en la barra.
    expect(find.descendant(of: find.byType(BarraPivot), matching: find.text('Entrenamiento')), findsWidgets);
    // El pill queda arriba de «Cómo llegar» y con la fecha completa.
    final pill = t.getRect(find.text(fecha).first);
    final llegar = t.getRect(find.text('Cómo llegar'));
    expect(pill.top, lessThan(llegar.top));
    expect(t.takeException(), isNull);
  });
}
