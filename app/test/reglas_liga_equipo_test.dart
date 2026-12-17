import 'package:coach/core/api.dart';
import 'package:coach/core/campo_busqueda.dart';
import 'package:coach/core/config_liga.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/core/texto_expandible.dart';
import 'package:coach/pivots/categorias_screen.dart';
import 'package:coach/pivots/reglas_liga_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reglas de un equipo dentro de Reglas (Victor, 2026-12-17): al entrar o
/// cambiar de equipo se ve el título del equipo, la sección de la liga no se
/// arrastra y cada filtro aparece donde aplica.
class _ApiEquipo extends Api {
  final reglas = <String, dynamic>{
    'cuponBienvenida': false,
    'racha': {'cada': 3, 'puntos': 2},
    'finanzasActiva': false,
  };
  final tiers = <Map<String, dynamic>>[
    {
      'id': 't1',
      'nombre': 'Quindes',
      'orden': 1,
      'es_default': false,
      'min_clases': 4,
      'min_puntos': 10,
      'logica': 'O',
      'ventana_meses': 1,
      'periodo_unidad': 'mes',
      'meses_gracia_demotion': 1,
      'meses_consecutivos_ascenso': 3,
    },
    {
      'id': 't2',
      'nombre': 'Mirlxs',
      'orden': 2,
      'es_default': true,
      'min_clases': 0,
      'min_puntos': 0,
      'logica': 'O',
      'ventana_meses': 1,
      'periodo_unidad': 'mes',
    },
  ];
  final tarjetas = <Map<String, dynamic>>[
    {
      'id': 'cuota',
      'titulo': 'Cuota y pagos',
      'regla': ['La cuota se paga hasta el día 15.'],
    },
    {
      'id': 'equipos',
      'titulo': 'Equipos y cambios de equipo',
      'regla': ['Los cambios de equipo se revisan el día 1 de cada mes.'],
    },
  ];

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    if (action == 'reglasLiga') {
      return {'exito': true, 'gestiona': true, 'tarjetas': tarjetas, 'usadas': const [], 'mesPasado': 'noviembre'};
    }
    if (action == 'getTiers') return {'exito': true, 'tiers': tiers};
    if (action == 'getReglasLiga') {
      return {
        'exito': true,
        'corte': {'modo': 'revisar', 'dia': 1, 'avisoDias': 7, 'autoAprobar': true},
        'cortePorEquipo': const {},
      };
    }
    if (action == 'getConfigLiga') return {'exito': true, 'reglas': reglas};
    if (action == 'adminDatosCategorias') return {'exito': true, 'personas': const []};
    if (action == 'getReglasPrestamo') return {'exito': true, 'reglas': const []};
    if (action == 'getRecompensasEquipo') return {'exito': true, 'reglas': const []};
    if (action == 'getPreferenciasPush') return {'exito': true, 'preferencias': const {}};
    return {'exito': true};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    if (action == 'miCasoEquipo') return {'exito': true, 'equipo': 'Quindes'};
    if (action == 'adminPagoCoaches') {
      return {
        'exito': true,
        'regla': {'activa': false},
      };
    }
    return {'exito': true};
  }
}

void main() {
  Future<_ApiEquipo> abrir(WidgetTester t, {String? equipo, double alto = 5000}) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = Size(400 * 3, alto * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final api = _ApiEquipo();
    final s = Sesion(api)
      ..esAdmin = true
      ..adminToken = 'x';
    await ConfigLiga.de(s).cargar();
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: ReglasLigaScreen(sesion: s, equipo: equipo),
      ),
    );
    await t.pumpAndSettle();
    return api;
  }

  Future<void> abrirFiltros(WidgetTester t) async {
    await t.tap(find.descendant(of: find.byType(CampoBusqueda), matching: find.byIcon(Symbols.tune_rounded)));
    await t.pumpAndSettle();
  }

  Future<void> listo(WidgetTester t) async {
    await t.tap(find.widgetWithText(FilledButton, 'Listo'));
    await t.pumpAndSettle();
  }

  testWidgets('entrar a las reglas de un equipo muestra su título y solo sus reglas', (t) async {
    await abrir(t, equipo: 'Quindes');

    expect(find.text('REGLAS DE QUINDES'), findsOneWidget);
    expect(find.text('EQUIPOS'), findsNothing);
    expect(find.text('CUOTAS Y PAGOS'), findsNothing);
    expect(find.text('Cuota y pagos'), findsNothing);
    expect(find.text('CAMBIOS DE EQUIPO'), findsOneWidget);
    expect(find.byType(ReglasDeEquipo), findsOneWidget);
    expect(t.widget<ReglasDeEquipo>(find.byType(ReglasDeEquipo)).nombre, 'Quindes');
    expect(t.widget<ReglasDeEquipo>(find.byType(ReglasDeEquipo)).filtrosTipo, isEmpty);
    // Las tarjetas del equipo usan la misma pieza de Ver más que las de la liga.
    expect(find.descendant(of: find.byType(ReglasDeEquipo), matching: find.byType(TextoExpandible)), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('los filtros de un equipo muestran la sección y la parte que corresponde', (t) async {
    await abrir(t, equipo: 'Quindes');
    await abrirFiltros(t);

    expect(find.text('SECCIÓN'), findsOneWidget);
    expect(find.text('DE QUIÉN SON LAS REGLAS'), findsOneWidget);
    expect(find.text('PARTE DE LAS REGLAS DE QUINDES'), findsOneWidget);
    expect(find.text('ESTADO'), findsNothing);
    expect(find.text('TIPO DE REGLA'), findsNothing);
    expect(find.widgetWithText(FilterChip, 'Reglas de Quindes'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Cambios de equipo'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Cobros y pagos'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Puntos y asistencia'), findsOneWidget);
    expect(find.widgetWithText(FilterChip, 'Requisitos y equipamiento'), findsOneWidget);

    await t.tap(find.widgetWithText(FilterChip, 'Cobros y pagos'));
    await t.pumpAndSettle();
    await listo(t);
    expect(t.widget<ReglasDeEquipo>(find.byType(ReglasDeEquipo)).filtrosTipo, {'cobros'});
    expect(t.takeException(), isNull);
  });

  testWidgets('al cambiar de un tema de la liga a un equipo se limpia la sección y se ven sus reglas', (t) async {
    await abrir(t);
    expect(find.text('CUOTAS Y PAGOS'), findsOneWidget);

    // Se filtra la liga por un tema.
    await abrirFiltros(t);
    expect(find.text('SECCIÓN'), findsOneWidget);
    final cuotas = find.widgetWithText(FilterChip, 'Cuotas y pagos');
    await t.ensureVisible(cuotas);
    await t.pumpAndSettle();
    await t.tap(cuotas);
    await t.pumpAndSettle();
    await listo(t);
    expect(find.text('CUOTAS Y PAGOS'), findsOneWidget);
    expect(find.text('Cuota y pagos'), findsOneWidget);
    expect(find.text('PUNTOS Y RECOMPENSAS'), findsNothing);

    // Se cambia a un equipo: el tema de la liga no puede seguir escondiendo
    // las reglas del equipo.
    await abrirFiltros(t);
    await t.tap(find.widgetWithText(ListTile, 'Quindes'));
    await t.pumpAndSettle();
    expect(find.text('PARTE DE LAS REGLAS DE QUINDES'), findsOneWidget);
    expect(find.text('ESTADO'), findsNothing);
    await listo(t);
    expect(find.text('REGLAS DE QUINDES'), findsOneWidget);
    expect(find.text('CUOTAS Y PAGOS'), findsNothing);
    expect(find.text('Cuota y pagos'), findsNothing);
    expect(find.byType(ReglasDeEquipo), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('en las reglas de un equipo se puede ver solo los cambios de equipo', (t) async {
    await abrir(t, equipo: 'Quindes');
    await abrirFiltros(t);
    final cambios = find.widgetWithText(FilterChip, 'Cambios de equipo');
    await t.ensureVisible(cambios);
    await t.pumpAndSettle();
    await t.tap(cambios);
    await t.pumpAndSettle();
    await listo(t);

    expect(find.text('CAMBIOS DE EQUIPO'), findsOneWidget);
    expect(find.byType(ReglasDeEquipo), findsNothing);
    expect(find.text('REGLAS DE QUINDES'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('una regla de la liga encontrada buscando desde un equipo se abre en Toda la liga', (t) async {
    await abrir(t, equipo: 'Quindes');
    expect(find.text('REGLAS DE QUINDES'), findsOneWidget);

    await t.enterText(find.byType(CampoBusqueda), 'cuota');
    await t.pumpAndSettle();
    expect(find.text('CUOTAS Y PAGOS'), findsOneWidget);
    expect(find.text('Cuota y pagos'), findsOneWidget);

    await t.tap(find.widgetWithText(ListTile, 'Cuota y pagos'));
    await t.pumpAndSettle();

    // Vuelve a Toda la liga, con el tema de la tarjeta visible y la tarjeta
    // abierta.
    expect(find.text('REGLAS DE QUINDES'), findsNothing);
    expect(find.byType(ReglasDeEquipo), findsNothing);
    expect(find.text('CUOTAS Y PAGOS'), findsOneWidget);
    expect(find.text('Cuota y pagos'), findsOneWidget);
    expect(find.text('Cambiar'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
