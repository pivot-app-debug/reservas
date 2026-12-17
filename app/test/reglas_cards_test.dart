import 'package:coach/core/api.dart';
import 'package:coach/core/campo_busqueda.dart';
import 'package:coach/core/config_liga.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/pivots/recompensas_screen.dart';
import 'package:coach/pivots/reglas_liga_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reglas: sin FAB, Recompensas como una sola card y filtro de estado
/// (Victor, 2026-12-16).
class _ApiReglas extends Api {
  final reglas = <String, dynamic>{
    'cuponBienvenida': false,
    'racha': {'cada': 3, 'puntos': 2},
    'finanzasActiva': false,
  };
  final recompensas = <Map<String, dynamic>>[
    {
      'id': 'r1',
      'nombre': 'Racha de 5',
      'activa': true,
      'equipo': null,
      'condicion': {'tipo': 'racha', 'valor': 5},
      'premio': {'puntos': 2},
      'otorgadas': 0,
      'condicionTexto': 'asistir 5 veces seguidas',
      'premioTexto': '2 puntos extra',
    },
  ];

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    if (action == 'reglasLiga') {
      return {
        'exito': true,
        'gestiona': true,
        'tarjetas': [
          {
            'id': 'cuota',
            'titulo': 'Cuota y pagos',
            'regla': ['La cuota se paga hasta el día 15.'],
          },
          {
            'id': 'premios',
            'titulo': 'Recompensas por pagos a tiempo',
            'regla': ['La liga no tiene recompensas por ahora.'],
          },
        ],
        'usadas': const [],
        'mesPasado': 'noviembre',
      };
    }
    if (action == 'getTiers') return {'exito': true, 'tiers': const []};
    if (action == 'getReglasLiga') {
      return {
        'exito': true,
        'corte': {'modo': 'revisar', 'dia': 1, 'avisoDias': 7, 'autoAprobar': true},
        'cortePorEquipo': const {},
      };
    }
    if (action == 'getConfigLiga') return {'exito': true, 'reglas': reglas};
    return {'exito': true};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    if (action == 'adminPagoCoaches')
      return {
        'exito': true,
        'regla': {'activa': false},
      };
    if (action == 'adminRecompensas') return {'exito': true, 'reglas': recompensas};
    return {'exito': true};
  }
}

void main() {
  Future<_ApiReglas> abrir(WidgetTester t, {double alto = 2400}) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = Size(400 * 3, alto * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final api = _ApiReglas();
    final s = Sesion(api)
      ..esAdmin = true
      ..adminToken = 'x';
    await ConfigLiga.de(s).cargar();
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: ReglasLigaScreen(sesion: s),
      ),
    );
    await t.pumpAndSettle();
    return api;
  }

  testWidgets('sin FAB y con Recompensas y Meses sin cobro como cards', (t) async {
    await abrir(t);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Crear regla'), findsNothing);
    expect(find.text('Recompensas'), findsOneWidget);
    expect(find.text('Meses sin cobro'), findsOneWidget);
    expect(find.text('Ninguno por ahora'), findsOneWidget);
  });

  testWidgets('el filtro de estado muestra activas, inactivas o todas', (t) async {
    await abrir(t);
    // Estado inicial: todas, con la marca en las que tienen on/off.
    expect(find.text('Racha de asistencia'), findsOneWidget);
    expect(find.text('Clase gratis de bienvenida'), findsOneWidget);
    expect(find.text('Activa'), findsNWidgets(2));
    expect(find.text('Desactivada'), findsNWidgets(3));

    Future<void> elegir(String opcion) async {
      await t.tap(find.descendant(of: find.byType(CampoBusqueda), matching: find.byIcon(Symbols.tune_rounded)));
      await t.pumpAndSettle();
      expect(find.text('ESTADO'), findsOneWidget);
      await t.tap(find.widgetWithText(FilterChip, opcion));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Listo'));
      await t.pumpAndSettle();
    }

    await elegir('Inactivas');
    // Las inactivas se muestran; las activas no.
    expect(find.text('Recompensas'), findsOneWidget);
    expect(find.text('Clase gratis de bienvenida'), findsOneWidget);
    expect(find.text('Cuentas de la liga'), findsOneWidget);
    expect(find.text('Racha de asistencia'), findsNothing);
    expect(find.text('Equipo técnico'), findsNothing);
    // Las que no tienen on/off se muestran siempre.
    expect(find.text('Cuota y pagos'), findsOneWidget);
    expect(find.text('Meses sin cobro'), findsOneWidget);

    await elegir('Activas');
    expect(find.text('Racha de asistencia'), findsOneWidget);
    expect(find.text('Equipo técnico'), findsOneWidget);
    expect(find.text('Recompensas'), findsNothing);
    expect(find.text('Clase gratis de bienvenida'), findsNothing);
    expect(find.text('Cuota y pagos'), findsOneWidget);
  });

  testWidgets('Recompensas abre la pantalla con todas y el editor que ya existe', (t) async {
    await abrir(t);
    await t.ensureVisible(find.text('Recompensas'));
    await t.pumpAndSettle();
    await t.tap(find.text('Recompensas'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Cambiar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cambiar'));
    await t.pumpAndSettle();

    expect(find.byType(RecompensasScreen), findsOneWidget);
    expect(find.text('Pagar a tiempo'), findsOneWidget);
    expect(find.text('Racha de 5'), findsOneWidget);
    expect(find.text('Agregar recompensa'), findsOneWidget);

    await t.tap(find.text('Racha de 5'));
    await t.pumpAndSettle();
    expect(find.text('Editar recompensa'), findsOneWidget);

    // Cerrar el editor y abrir el de una recompensa nueva.
    await t.tap(find.byIcon(Symbols.close_rounded));
    await t.pumpAndSettle();
    await t.tap(find.text('Agregar recompensa'));
    await t.pumpAndSettle();
    expect(find.text('Nueva recompensa'), findsOneWidget);
  });

  testWidgets('el filtro por secciones agrupa la lista y muestra solo la sección elegida', (t) async {
    await abrir(t, alto: 4000);

    // Cada bloque de la lista tiene su título y cada título es una opción.
    expect(find.text('LIGA'), findsOneWidget);
    expect(find.text('RECOMPENSAS'), findsOneWidget);
    expect(find.text('CAMBIOS DE EQUIPO'), findsOneWidget);
    expect(find.text('AVISOS'), findsOneWidget);

    Future<void> filtrar(String seccion) async {
      await t.tap(find.descendant(of: find.byType(CampoBusqueda), matching: find.byIcon(Symbols.tune_rounded)));
      await t.pumpAndSettle();
      expect(find.text('SECCIONES'), findsOneWidget);
      await t.tap(find.widgetWithText(FilterChip, seccion));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Listo'));
      await t.pumpAndSettle();
    }

    await filtrar('Recompensas');
    expect(find.text('RECOMPENSAS'), findsOneWidget);
    expect(find.text('Recompensas'), findsOneWidget);
    expect(find.text('LIGA'), findsNothing);
    expect(find.text('Cuota y pagos'), findsNothing);
    expect(find.text('CAMBIOS DE EQUIPO'), findsNothing);
    expect(find.text('AVISOS'), findsNothing);

    await filtrar('Avisos');
    expect(find.text('AVISOS'), findsOneWidget);
    expect(find.text('Resumen antes de cada evento'), findsOneWidget);
    expect(find.text('RECOMPENSAS'), findsNothing);
    expect(find.text('Recompensas'), findsNothing);
    expect(find.text('LIGA'), findsNothing);
    expect(find.text('Cuota y pagos'), findsNothing);

    await filtrar('Liga');
    expect(find.text('LIGA'), findsOneWidget);
    expect(find.text('Cuota y pagos'), findsOneWidget);
    expect(find.text('Recompensas'), findsNothing);
    expect(find.text('AVISOS'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Meses sin cobro abre su pantalla propia', (t) async {
    await abrir(t);
    await t.tap(find.text('Meses sin cobro'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cambiar'));
    await t.pumpAndSettle();
    expect(find.text('Meses y periodos sin cobro'), findsOneWidget);
  });
}
