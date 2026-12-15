import 'package:coach/core/api.dart';
import 'package:coach/core/fechas.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/eventos/timeline_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mientras hay una temporada de descanso en curso, la línea de "hoy" se ubica
/// antes del inicio de la temporada (Victor, 2026-12-15): no lo sobrepasa.
class _ApiDescanso extends Api {
  _ApiDescanso(this.fila);
  final Map<String, dynamic> fila;

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async => {};

  @override
  Future<List<dynamic>> getLista(String action, [Map<String, Object?> params = const {}]) async => [];

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async => {'exito': true};

  @override
  Future<List<dynamic>> restGet(String ruta) async => ruta.startsWith('temporadas_descanso') ? [fila] : [];
}

void main() {
  testWidgets('la línea de hoy se corta antes del inicio de la temporada de descanso', (t) async {
    SharedPreferences.setMockInitialValues({'tour.calendario.v5': true});
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);

    final hoy = Fechas.hoy();
    final desde = hoy.subtract(const Duration(days: 2));
    final hasta = hoy.add(const Duration(days: 3));
    final repo = EventosRepo(
      Sesion(
        _ApiDescanso({
          'id': 't-descanso',
          'nombre': 'Vacaciones',
          'fecha_inicio': Fechas.iso(desde),
          'fecha_fin': Fechas.iso(hasta),
          'reglas': <String, dynamic>{},
        }),
      ),
    );
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: TimelineScreen(repo: repo, irAHoy: SenalHoy()),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }

    expect(repo.temporadas, hasLength(1));
    expect(find.text('Vacaciones'), findsOneWidget);
    expect(find.text(Fechas.hora(Fechas.ahoraEcuador())), findsOneWidget);
    // La línea de hoy queda arriba de la tarjeta, no después del inicio.
    expect(t.getRect(find.text(Fechas.hora(Fechas.ahoraEcuador()))).top, lessThan(t.getRect(find.text('Vacaciones')).top));
    // No se agrega el día de hoy después de la temporada.
    expect(find.text('Sin más eventos hoy'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
