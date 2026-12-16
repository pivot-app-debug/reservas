import 'package:coach/core/api.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:coach/tareas/tareas_archivadas_screen.dart';
import 'package:coach/tareas/tareas_repo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _ApiArchivadas extends Api {
  @override
  Future<List<dynamic>> getLista(String action, [Map<String, Object?> params = const {}]) async => [
    {
      'idTarea': '1',
      'titulo': 'Tarea de Ana',
      'notas': '',
      'area': 'Logística',
      'puntos': 5,
      'fechaArchivado': '2026-12-10T10:00:00',
      'personas': [
        {'nombre': 'ana', 'nombreDerby': 'Ana'},
      ],
    },
    {
      'idTarea': '2',
      'titulo': 'Tarea de Beto',
      'notas': '',
      'area': 'Organización',
      'puntos': 5,
      'fechaArchivado': '2026-12-09T10:00:00',
      'personas': [
        {'nombre': 'beto', 'nombreDerby': 'Beto'},
      ],
    },
  ];
}

/// Tareas archivadas: buscador y filtros por fecha, personas y área (Victor,
/// 2026-12-15).
void main() {
  testWidgets('Tareas archivadas: filtra por persona', (t) async {
    t.view.physicalSize = const Size(400, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final sesion = Sesion(_ApiArchivadas())
      ..esAdmin = true
      ..adminToken = 'x';
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: TareasArchivadasScreen(repo: TareasRepo.de(sesion)),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Tarea de Ana'), findsOneWidget);
    expect(find.text('Tarea de Beto'), findsOneWidget);
    // Los filtros se abren con la tuerca de la barra (Victor, 2026-12-15).
    expect(find.widgetWithText(FilterChip, 'Logística'), findsNothing);
    await t.tap(find.byTooltip('Filtros'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(FilterChip, 'Logística'), findsOneWidget);
    expect(find.text('Ana'), findsOneWidget);

    await t.tap(find.text('Ana'));
    await t.pumpAndSettle();
    expect(find.text('Tarea de Ana'), findsOneWidget);
    expect(find.text('Tarea de Beto'), findsNothing);
  });
}
