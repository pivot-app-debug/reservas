import 'dart:convert';

import 'package:coach/core/api.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:coach/tareas/tareas_archivadas_screen.dart';
import 'package:coach/tareas/tareas_repo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ApiArchivadasEditar extends Api {
  _ApiArchivadasEditar(this.lista);

  List<Map<String, dynamic>> lista;
  final acciones = <Map<String, dynamic>>[];

  @override
  Future<List<dynamic>> getLista(String action, [Map<String, Object?> params = const {}]) async =>
      action == 'getTareasArchivadas' ? [for (final t in lista) Map<String, dynamic>.from(t)] : <dynamic>[];

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async => switch (action) {
    'getTareasApp' => {
      'exito': true,
      'misTareas': <dynamic>[],
      'terminadas': <dynamic>[],
      'tablero': <dynamic>[],
      'baul': <dynamic>[],
      'limite': 3,
      'iniciadas': 0,
      'puntosMes': 0,
      'meta': null,
    },
    'getEquipo' => {
      'personas': [
        {'username': 'ana', 'nombreDerby': 'Ana', 'ultimaAsistencia': DateTime.now().toIso8601String()},
        {'username': 'beto', 'nombreDerby': 'Beto', 'ultimaAsistencia': DateTime.now().toIso8601String()},
      ],
    },
    'getEquipoPublico' => {'tiers': <dynamic>[]},
    'getRolesEquipo' => {'roles': <dynamic>[], 'enUso': <String, dynamic>{}},
    _ => {'exito': true},
  };

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    acciones.add({'action': action, ...params});
    if (action == 'adminEditarTarea') {
      final datos = jsonDecode('${params['datosJson']}') as Map<String, dynamic>;
      lista = [
        for (final t in lista)
          if (t['idTarea'] == params['idTarea']) {...t, ...datos} else t,
      ];
    }
    return {'exito': true};
  }
}

Map<String, dynamic> _tarea() => {
  'idTarea': '1',
  'titulo': 'Tarea de Ana',
  'notas': 'Llevar el botiquín',
  'area': 'Logística',
  'puntos': 5,
  'fechaArchivado': '2026-12-10T10:00:00',
  'cuposTotales': 2,
  'puntosNuevoIntegrante': 5,
  'personas': [
    {'nombre': 'ana', 'nombreDerby': 'Ana', 'estado': 'aprobada', 'puntosCreditados': 5, 'diasTarde': 0},
  ],
};

Future<_ApiArchivadasEditar> _abrir(WidgetTester t) async {
  SharedPreferences.setMockInitialValues({});
  final api = _ApiArchivadasEditar([_tarea()]);
  final sesion = Sesion(api)
    ..nombre = 'pivot'
    ..esAdmin = true
    ..adminToken = 'x';
  t.view.physicalSize = const Size(400, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: construirTema(Brightness.light),
      home: TareasArchivadasScreen(repo: TareasRepo.de(sesion)),
    ),
  );
  await t.pumpAndSettle();
  await t.tap(find.text('Tarea de Ana'));
  await t.pumpAndSettle();
  return api;
}

/// Tareas archivadas: al tocar la tarjeta se abre su detalle y se pueden
/// editar título, notas, área, puntos y personas, con aviso de los puntos que
/// se ajustan (Victor, 2026-12-17).
void main() {
  testWidgets('Tareas archivadas: detalle, editar y aviso de puntos', (t) async {
    final api = await _abrir(t);
    expect(find.text('Tarea archivada'), findsOneWidget);
    expect(find.text('Editar'), findsOneWidget);
    expect(find.text('Personas'), findsOneWidget);
    expect(find.text('Borrar'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);

    await t.tap(find.text('Editar'));
    await t.pumpAndSettle();
    expect(find.text('Título'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Tarea editada');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();

    // Detalles: se deja igual y se sigue.
    expect(find.text('Detalles'), findsOneWidget);
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();

    // Áreas: se deja la misma y se sigue.
    expect(find.text('Áreas'), findsOneWidget);
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();

    // Puntos: de 5 a 7.
    expect(find.text('Puntos'), findsOneWidget);
    await t.enterText(find.byType(TextField), '7');
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();

    expect(find.textContaining('Se ajustan los puntos ya dados: a Ana se le restan 5 puntos y se le suman 7 puntos'), findsOneWidget);
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();

    final edit = api.acciones.singleWhere((a) => a['action'] == 'adminEditarTarea');
    final datos = jsonDecode('${edit['datosJson']}') as Map<String, dynamic>;
    expect(datos['titulo'], 'Tarea editada');
    expect(datos['puntos'], 7);
    expect(datos['area'], 'Logística');
    expect(find.text('Tarea editada'), findsOneWidget);
  });

  testWidgets('Tareas archivadas: cambiar personas suma los puntos al que entra', (t) async {
    final api = await _abrir(t);
    await t.tap(find.text('Personas'));
    await t.pumpAndSettle();

    // Lista de personas activas: se agrega Beto y se guarda.
    expect(find.text('Beto'), findsOneWidget);
    await t.tap(find.text('Beto'));
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();

    expect(find.textContaining('a Beto se le suman 5 puntos'), findsOneWidget);
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();

    final cambio = api.acciones.singleWhere((a) => a['action'] == 'adminPersonasArchivada');
    final nombres = jsonDecode('${cambio['nombresJson']}') as List<dynamic>;
    expect(nombres, containsAll(['ana', 'beto']));
    expect(cambio['idTarea'], '1');
  });
}
