import 'dart:convert';

import 'package:coach/core/api.dart';
import 'package:coach/core/fechas.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/eventos/modelos.dart';
import 'package:coach/eventos/tomar_asistencia_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tomar asistencia (Victor, 2026-12-17): la lista de personas se desliza hasta
/// el final por encima de la barra flotante y sus filas se desvanecen en el
/// borde de arriba, sin corte duro. La pantalla se arma dentro de una barra
/// flotante como en la app (pestaña con Navigator y barra de abajo).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Tomar asistencia: la lista se desliza y la última persona queda encima de la barra', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(bottom: 48);
    addTearDown(t.view.reset);
    final personas = [
      for (var i = 1; i <= 13; i++)
        {'nombre': 'Persona ${i.toString().padLeft(2, '0')}', 'nombreDerby': 'Persona ${i.toString().padLeft(2, '0')}', 'fotoPerfil': ''},
    ];
    final api = Api(
      client: MockClient((req) async {
        final q = Uri.splitQueryString(req.url.query);
        if ((q['action'] ?? '') == 'adminGetRosterEquipo') {
          return http.Response(jsonEncode({'personas': personas}), 200, headers: {'content-type': 'application/json; charset=utf-8'});
        }
        return http.Response(jsonEncode({'exito': true}), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      }),
    )..token = 'SESION';
    final repo = EventosRepo(Sesion(api)..adminToken = 'ADMIN');
    final ev = Evento(
      id: 'EV-1',
      // Mañana: así el aviso de tolerancia no aparece y no cambia el alto de la lista.
      fecha: Fechas.hoy().add(const Duration(days: 1)),
      lugar: 'Pista',
      tipo: 'Entrenamiento',
      horaInicio: '19:00',
      horaFin: '21:00',
      estado: EstadoEvento.programado,
      rsvps: const [],
      miEstado: null,
      mapsUrl: '',
      descripcion: '',
      videoInstructivo: '',
    );
    repo.eventos = [ev];

    const barraAbajo = 80.0 + 48.0;
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Builder(
          builder: (context) {
            final mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(viewPadding: mq.viewPadding.copyWith(bottom: mq.padding.bottom)),
              child: Scaffold(
                extendBody: true,
                body: TomarAsistenciaScreen(repo: repo, eventoId: ev.id),
                bottomNavigationBar: const SizedBox(height: barraAbajo),
              ),
            );
          },
        ),
      ),
    );
    for (var i = 0; i < 20 && find.text('Persona 01').evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Persona 01'), findsOneWidget);

    final lista = find.descendant(of: find.byType(ListView), matching: find.byType(Scrollable));
    final pos = t.state<ScrollableState>(lista).position;
    final barraArriba = 844 - barraAbajo;
    // La última persona arranca detrás de la barra de abajo y hay que poder
    // deslizar la lista para verla: el aire de abajo lo permite.
    final antes = t.getRect(find.text('Persona 13'));
    expect(antes.bottom, greaterThan(barraArriba), reason: 'la prueba necesita que la última persona quede tapada por la barra');
    expect(pos.maxScrollExtent, greaterThan(0), reason: 'la lista no se podía deslizar para ver a lxs últimxs');
    // El borde de arriba de la lista se desvanece en vez de cortarse.
    expect(find.byType(FundidoArriba), findsOneWidget);

    await t.drag(find.text('A horario').first, const Offset(0, -300));
    await t.pumpAndSettle();
    expect(pos.pixels, greaterThan(50), reason: 'la lista no se movió con el gesto');
    final despues = t.getRect(find.text('Persona 13'));
    expect(despues.bottom, lessThanOrEqualTo(barraArriba), reason: 'la última persona sigue debajo de la barra');
  });
}
