import 'package:coach/core/api.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:coach/tareas/tareas_repo.dart';
import 'package:coach/tareas/tareas_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _ApiTareas extends Api {
  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async => switch (action) {
    'getTareasApp' => {
      'misTareas': [],
      'terminadas': [],
      'tablero': [
        {
          'idTarea': 'disp',
          'titulo': 'Disponible',
          'area': 'Logística',
          'puntos': 5,
          'cuposTotales': 1,
          'cuposLibres': 1,
          'estado': 'publicada',
          'fechaVencimiento': DateTime.now().add(const Duration(days: 4)).toIso8601String(),
        },
      ],
      'baul': [],
      'limite': 3,
      'iniciadas': 0,
      'puntosMes': 0,
    },
    'adminGetTareasRecurrentes' => {'exito': true, 'plantillas': []},
    'getEquipo' => {'personas': []},
    'getEquipoPublico' => {'tiers': []},
    _ => {},
  };

  @override
  Future<List<dynamic>> getLista(String action, [Map<String, Object?> params = const {}]) async => [
    for (var i = 1; i <= 4; i++)
      {
        'idTarea': 'arch$i',
        'titulo': 'Archivada $i',
        'notas': '',
        'area': 'Logística',
        'puntos': 5,
        'fechaArchivado': '2026-12-0${5 - i}T10:00:00',
        'personas': [],
      },
  ];
}

/// Tablero de Tareas: la sección Archivadas muestra solo las últimas 3 y
/// «Ver todas» abre la lista completa (Victor, 2026-12-15).
void main() {
  testWidgets('Tareas › Archivadas: solo las últimas 3 y el botón Ver todas', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(400, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final sesion = Sesion(_ApiTareas())
      ..nombre = 'pivot'
      ..esAdmin = true
      ..adminToken = 'x';
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: TareasScreen(repo: TareasRepo.de(sesion)),
      ),
    );
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    await t.tap(find.text('Archivadas'));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(find.text('Archivada 1'), findsOneWidget);
    expect(find.text('Archivada 2'), findsOneWidget);
    expect(find.text('Archivada 3'), findsOneWidget);
    expect(find.text('Archivada 4'), findsNothing);
    expect(find.widgetWithText(TextButton, 'Ver todas'), findsOneWidget);
  });
}
