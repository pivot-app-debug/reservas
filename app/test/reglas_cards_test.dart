import 'package:coach/core/api.dart';
import 'package:coach/core/campo_busqueda.dart';
import 'package:coach/core/config_liga.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/core/texto_expandible.dart';
import 'package:coach/pivots/recompensas_screen.dart';
import 'package:coach/pivots/reglas_liga_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reglas: sin FAB, Recompensas como una sola card, filtro de estado y temas
/// con Ver más (Victor, 2026-12-16 y 2026-12-17).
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

  final tarjetas = <Map<String, dynamic>>[
    {
      'id': 'cuota',
      'titulo': 'Cuota y pagos',
      'regla': ['La cuota se paga hasta el día 15.'],
    },
    {
      'id': 'clases',
      'titulo': 'Clases sueltas',
      'regla': ['Se puede pagar por clase sin cuota mensual. Cada clase cuesta 5.'],
    },
    {
      'id': 'puntos',
      'titulo': 'Asistencia y puntos',
      'regla': ['Cada vez que vienes a tiempo sumas 1 punto. Si llegas tarde, sumas medio punto.'],
    },
    {
      'id': 'equipos',
      'titulo': 'Equipos y cambios de equipo',
      'regla': [
        'Para estar en Quindes hay que venir a 4 clases al mes o sumar 10 puntos. Quien no cumple tiene 1 mes para ponerse al día sin que lo cambien de equipo.',
        'El mínimo se ajusta a lo que de verdad hubo ese mes: si hay descanso, se cancelan clases o no hay tareas suficientes, el mínimo baja a lo que hubo y nunca se pide más de eso; si no hubo nada, esa parte no cuenta.',
        'Los cambios de equipo se revisan el día 1 de cada mes: la lista llega a Notificaciones y un Pivot la aprueba. Nada cambia solo. Lo ya cobrado o ya dado no cambia.',
      ],
    },
    {
      'id': 'premios',
      'titulo': 'Recompensas por pagos a tiempo',
      'regla': ['La liga no tiene recompensas por ahora.'],
    },
    {
      'id': 'ausencias',
      'titulo': 'Ausencias: viaje, lesión y otras',
      'regla': ['Si avisas que estás de viaje, tu equipo y tu racha quedan como están. Los días que no estás no cuentan como faltas.'],
    },
  ];

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    if (action == 'reglasLiga') {
      return {'exito': true, 'gestiona': true, 'tarjetas': tarjetas, 'usadas': const [], 'mesPasado': 'noviembre'};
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
    if (action == 'adminPagoCoaches') {
      return {
        'exito': true,
        'regla': {'activa': false},
      };
    }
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

  Future<void> seccion(WidgetTester t, String titulo) async {
    await t.ensureVisible(find.text(titulo));
    await t.tap(find.text(titulo));
    await t.pumpAndSettle();
  }

  testWidgets('Reglas: secciones agrupadas como en Mi perfil, en orden', (t) async {
    await abrir(t, alto: 5000);
    // Sin títulos por tema ni filtros en la lista (Victor, 18-12-2026).
    expect(find.text('CUOTAS Y PAGOS'), findsNothing);
    expect(find.byIcon(Symbols.tune_rounded), findsNothing);
    double y(String texto) => t.getTopLeft(find.text(texto)).dy;
    for (final x in ['DINERO', 'PARTICIPACIÓN', 'EQUIPOS', 'PERSONAS']) {
      expect(find.text(x), findsOneWidget, reason: x);
    }
    expect(y('Cuotas y pagos'), lessThan(y('Puntos y recompensas')));
    expect(y('Puntos y recompensas'), lessThan(y('Asistencia')));
    expect(y('Asistencia'), lessThan(y('Viajes y ausencias')));
    expect(y('Viajes y ausencias'), lessThan(y('Equipos y requisitos')));
    expect(y('Equipos y requisitos'), lessThan(y('Cambios de equipo')));
    expect(y('Cambios de equipo'), lessThan(y('Equipo técnico y personal')));
    expect(y('Equipo técnico y personal'), lessThan(y('Cuentas y privacidad')));
    // Las tarjetas no están en la pantalla principal: están en su sección.
    expect(find.text('Racha de asistencia'), findsNothing);
    await seccion(t, 'Puntos y recompensas');
    expect(find.text('Racha de asistencia'), findsOneWidget);
    expect(find.text('Recompensas'), findsOneWidget);
    // El interruptor del tema, en su sección.
    expect(find.byType(SwitchListTile), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('sin FAB y con Recompensas y Meses y periodos sin cobro como cards', (t) async {
    await abrir(t);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Crear regla'), findsNothing);
    await seccion(t, 'Cuotas y pagos');
    expect(find.text('Meses y periodos sin cobro'), findsOneWidget);
    expect(find.text('No hay meses ni periodos sin cobro por ahora.'), findsOneWidget);
  });

  testWidgets('Recompensas abre la pantalla con todas y el editor que ya existe', (t) async {
    await abrir(t, alto: 6000);
    await seccion(t, 'Puntos y recompensas');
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

  testWidgets('una regla larga se corta y se abre con Ver más', (t) async {
    await abrir(t, alto: 5000);
    await seccion(t, 'Equipos y requisitos');
    final largo = find.textContaining('Para estar en Quindes');
    await t.ensureVisible(largo);
    await t.pumpAndSettle();
    expect(t.widget<Text>(largo).maxLines, 5);
    final expandible = find.ancestor(of: largo, matching: find.byType(TextoExpandible));
    expect(find.descendant(of: expandible, matching: find.text('Ver más')), findsOneWidget);

    await t.tap(find.descendant(of: expandible, matching: find.text('Ver más')));
    await t.pumpAndSettle();
    expect(t.widget<Text>(largo).maxLines, isNull);
    expect(find.descendant(of: expandible, matching: find.text('Ver menos')), findsOneWidget);
    // Abrir el texto no abre la tarjeta (Victor, 2026-12-17).
    expect(find.text('Cambiar'), findsNothing);

    await t.tap(find.descendant(of: expandible, matching: find.text('Ver menos')));
    await t.pumpAndSettle();
    expect(t.widget<Text>(largo).maxLines, 5);
    expect(find.descendant(of: expandible, matching: find.text('Ver más')), findsOneWidget);
    expect(find.text('Cambiar'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Meses y periodos sin cobro abre su pantalla propia', (t) async {
    await abrir(t);
    await seccion(t, 'Cuotas y pagos');
    await t.tap(find.text('Meses y periodos sin cobro'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cambiar'));
    await t.pumpAndSettle();
    expect(find.text('Meses y periodos sin cobro'), findsWidgets);
  });
}
