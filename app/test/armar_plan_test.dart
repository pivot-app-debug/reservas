import 'dart:convert';

import 'package:coach/coach/armar_plan_screen.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/asistente.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/equipo/equipo_repo.dart';
import 'package:coach/eventos/modelos.dart';
import 'package:coach/pivots/categorias_screen.dart' show LogoEquipo;
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Armar plan (Victor, 2026-12-15): logos de los equipos en «Para quién»,
/// sin «Por nivel» y con «Personalizado» debajo del último equipo.
void main() {
  Evento evento() => Evento(
    id: 'EV-1',
    fecha: DateTime(2026, 12, 15),
    lugar: 'Estadio',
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

  Widget app(Sesion sesion) => MaterialApp(
    theme: construirTema(Brightness.dark),
    home: ArmarPlanScreen(sesion: sesion, entrenamientos: [evento()]),
  );

  Sesion sesion() {
    SharedPreferences.setMockInitialValues({});
    final api = Api(
      client: MockClient(
        (req) async => http.Response(
          jsonEncode({
            'exito': true,
            'esCoach': true,
            'equiposPlan': ['Quindes', 'Mirlxs'],
            'deTodaLaLiga': true,
            'planes': [
              {'id': 'p1', 'equipo': 'personas:ana,bea', 'bloques': const [], 'compartido': false, 'coach': 'coach', 'da': const []},
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    )..token = 't';
    return Sesion(api)..nombre = 'victor';
  }

  testWidgets('el logo del equipo reemplaza al ícono y está el de quien lo tiene', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = sesion();
    EquipoRepo.de(s).tiers = {
      'Quindes': {'nombre': 'Quindes', 'logo': 'https://pivot.test/quindes.png'},
      'Mirlxs': {'nombre': 'Mirlxs', 'logo': ''},
    };
    await t.pumpWidget(app(s));
    await t.pumpAndSettle();

    await t.tap(find.byType(OpcionAsistente).first);
    await t.pumpAndSettle();

    // Quindes tiene logo; Mirlxs no y conserva el ícono genérico de equipo.
    expect(find.byType(LogoEquipo), findsOneWidget);
    expect(find.byIcon(Symbols.group_rounded), findsOneWidget);
    expect(find.text('Quindes'), findsOneWidget);
    expect(find.text('Mirlxs'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('sin Por nivel y con Personalizado debajo del último equipo', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = sesion();
    EquipoRepo.de(s).tiers = {
      'Quindes': {'nombre': 'Quindes', 'logo': ''},
      'Mirlxs': {'nombre': 'Mirlxs', 'logo': ''},
    };
    await t.pumpWidget(app(s));
    await t.pumpAndSettle();
    await t.tap(find.byType(OpcionAsistente).first);
    await t.pumpAndSettle();

    expect(find.text('POR NIVEL'), findsNothing);
    expect(find.text('PARA PERSONAS'), findsNothing);
    expect(find.text('Elegir personas'), findsNothing);
    expect(find.textContaining('Un plan por nivel'), findsNothing);
    expect(find.textContaining('Un plan para personas'), findsNothing);
    expect(find.text('Personalizado'), findsOneWidget);
    expect(find.text('Un plan solo para una o unas pocas personas.'), findsOneWidget);

    // Personalizado justo debajo del último equipo; los planes armados para
    // personas puntuales se siguen viendo.
    final ultimoEquipo = t.getTopLeft(find.text('Mirlxs')).dy;
    final personalizado = t.getTopLeft(find.text('Personalizado')).dy;
    final planPersonas = t.getTopLeft(find.text('ana y bea')).dy;
    expect(personalizado, greaterThan(ultimoEquipo));
    expect(planPersonas, greaterThan(personalizado));
    expect(t.takeException(), isNull);
  });

  testWidgets('OpcionAsistente acepta un widget opcional en lugar del ícono', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: Scaffold(
          body: OpcionAsistente(
            icono: Symbols.group_rounded,
            iconoWidget: const SizedBox(key: Key('logo'), width: 28, height: 28),
            titulo: 'Equipo',
            texto: 'Sin plan',
            activa: false,
            alTocar: () {},
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('logo')), findsOneWidget);
    expect(find.byIcon(Symbols.group_rounded), findsNothing);
  });
}
