import 'dart:async';
import 'dart:convert';

import 'package:coach/core/api.dart';
import 'package:coach/core/campo_busqueda.dart';
import 'package:coach/core/cola_offline.dart';
import 'package:coach/core/fechas.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/eventos/modelos.dart';
import 'package:coach/eventos/tomar_asistencia_screen.dart';
import 'package:coach/eventos/widgets_comunes.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Evento _evento({List<Rsvp> rsvps = const []}) => Evento(
  id: 'EV-1',
  fecha: Fechas.hoy(),
  lugar: 'Pista',
  tipo: 'Entrenamiento',
  horaInicio: '19:00',
  horaFin: '21:00',
  estado: EstadoEvento.programado,
  rsvps: rsvps,
  miEstado: null,
  mapsUrl: '',
  descripcion: '',
  videoInstructivo: '',
);

const _ana = Persona(username: 'Ana', nombreDerby: 'Ana', fotoPerfil: '');

Map<String, String> _parametros(http.Request req) => Uri.splitQueryString(req.body);

http.Response _json(Map<String, Object?> cuerpo) => http.Response(jsonEncode(cuerpo), 200, headers: {'content-type': 'application/json; charset=utf-8'});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  test('marcarReal cambia la fila al instante y guarda en la cola antes de que responda el servidor', () async {
    final respuesta = Completer<http.Response>();
    final envios = <Map<String, String>>[];
    final api = Api(
      client: MockClient((req) async {
        if (req.method == 'POST') {
          final p = _parametros(req);
          if (p['action'] == 'adminMarcarAsistencia') {
            envios.add(p);
            return respuesta.future;
          }
        }
        return _json({'exito': true});
      }),
    )..token = 'SESION';
    final repo = EventosRepo(Sesion(api)..adminToken = 'ADMIN');
    final ev = _evento();
    repo.eventos = [ev];

    final marca = repo.marcarReal(ev, _ana, EstadoReal.aTiempo);
    // La fila ya cambió, antes de esperar al servidor.
    expect(ev.asistentes.single.estado, EstadoReal.aTiempo);
    await marca.timeout(const Duration(seconds: 2));
    // Quedó guardada en la cola aunque el servidor todavía no contestó.
    expect(repo.cola.pendientes, 1);
    for (var i = 0; i < 100 && envios.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(envios.single['estado'], 'A tiempo');

    respuesta.complete(_json({'exito': true}));
    for (var i = 0; i < 100 && repo.cola.pendientes > 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(repo.cola.pendientes, 0);
  });

  test('sin conexión la marca queda pendiente y se reintenta al volver la red', () async {
    var enLinea = false;
    final envios = <Map<String, String>>[];
    final api = Api(
      client: MockClient((req) async {
        if (req.method == 'POST') {
          final p = _parametros(req);
          if (p['action'] == 'adminMarcarAsistencia') {
            envios.add(p);
            if (!enLinea) return http.Response('<html>Sin red</html>', 502);
            return _json({'exito': true});
          }
        }
        return _json({'exito': true});
      }),
    )..token = 'SESION';
    final repo = EventosRepo(Sesion(api)..adminToken = 'ADMIN');
    final ev = _evento();
    repo.eventos = [ev];

    await repo.marcarReal(ev, _ana, EstadoReal.tarde);
    for (var i = 0; i < 100 && !repo.cola.sinConexion; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(ev.asistentes.single.estado, EstadoReal.tarde);
    expect(repo.cola.pendientes, 1);
    expect(repo.cola.sinConexion, isTrue);

    enLinea = true;
    for (var i = 0; i < 100 && repo.cola.pendientes > 0; i++) {
      await repo.cola.sincronizar();
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(repo.cola.pendientes, 0);
    expect(envios.last['estado'], 'Tarde');
  });

  test('si se toca de nuevo mientras sube, la última marca no se pierde', () async {
    final respuestas = <Completer<http.Response>>[];
    final estados = <String>[];
    final api = Api(
      client: MockClient((req) async {
        estados.add('${_parametros(req)['estado']}');
        final c = Completer<http.Response>();
        respuestas.add(c);
        return c.future;
      }),
    )..token = 'A';
    final cola = ColaOffline(api);
    await cola.encolar('adminMarcarAsistencia', {'estado': 'A tiempo'}, clave: 'real|EV-1|ANA');
    final subida = cola.sincronizar();
    for (var i = 0; i < 100 && respuestas.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(estados, ['A tiempo']);
    await cola.encolar('adminMarcarAsistencia', {'estado': 'Tarde'}, clave: 'real|EV-1|ANA', marcarSinConexion: false);
    respuestas.first.complete(_json({'exito': true}));
    for (var i = 0; i < 100 && respuestas.length < 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 2));
    }
    expect(estados, ['A tiempo', 'Tarde']);
    respuestas[1].complete(_json({'exito': true}));
    await subida;
    expect(cola.pendientes, 0);
  });

  testWidgets('la barra lleva el buscador y el contador, y no sugiere a quienes suelen venir', (t) async {
    final acciones = <String>[];
    final api = Api(
      client: MockClient((req) async {
        final q = Uri.splitQueryString(req.url.query);
        final accion = q['action'] ?? '';
        acciones.add(accion);
        if (accion == 'adminGetRosterEquipo') {
          return _json({
            'personas': [
              {'nombre': 'Ana', 'nombreDerby': 'Ana', 'fotoPerfil': ''},
              {'nombre': 'Beto', 'nombreDerby': 'Beto', 'fotoPerfil': ''},
            ],
          });
        }
        if (accion == 'adminSugeridosAsistencia') {
          return _json({
            'exito': true,
            'sugeridos': ['Beto'],
          });
        }
        return _json({'exito': true});
      }),
    )..token = 'SESION';
    final repo = EventosRepo(Sesion(api)..adminToken = 'ADMIN');
    final ev = _evento(
      rsvps: const [Rsvp(persona: _ana, estado: EstadoRsvp.asistire)],
    );
    repo.eventos = [ev];

    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: TomarAsistenciaScreen(repo: repo, eventoId: ev.id),
      ),
    );
    for (var i = 0; i < 20 && find.text('Ana').evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('Beto'), findsOneWidget);
    expect(find.byType(CampoBusquedaBarra), findsOneWidget);
    expect(find.byType(Etiqueta), findsNothing);
    expect(find.textContaining('DIJERON QUE ASISTIRÁN'), findsOneWidget);
    expect(find.textContaining('Suelen venir'), findsNothing);
    expect(acciones, isNot(contains('adminSugeridosAsistencia')));
  });
}
