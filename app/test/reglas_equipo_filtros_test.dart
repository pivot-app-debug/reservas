import 'package:coach/core/api.dart';
import 'package:coach/core/config_liga.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/pivots/categorias_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reglas de un equipo (Victor, 2026-12-17): las secciones tienen títulos
/// claros, el filtro de Reglas (cobros, asistencia, equipos) deja solo lo que
/// corresponde y al cambiar de equipo se actualizan los datos.
class _ApiEquipo extends Api {
  final tiers = <Map<String, dynamic>>[
    {
      'id': 'q',
      'nombre': 'Quindes',
      'orden': 1,
      'es_default': false,
      'min_clases': 2,
      'min_puntos': 0,
      'logica': 'O',
      'ventana_meses': 1,
      'periodo_unidad': 'mes',
      'puntos_fuente': 'tareas',
      'meses_consecutivos_ascenso': 3,
      'meses_gracia_demotion': 1,
      'gracia_unidad': 'mes',
      'dividir_puntos_mitad': false,
      'califica_fondos_viaje': false,
      'requisitos': <String, dynamic>{},
      'codigo_invitacion': 'cod-q',
    },
    {
      'id': 'r',
      'nombre': 'Ravens',
      'orden': 2,
      'es_default': false,
      'min_clases': 3,
      'min_puntos': 0,
      'logica': 'O',
      'ventana_meses': 1,
      'periodo_unidad': 'mes',
      'puntos_fuente': 'tareas',
      'meses_consecutivos_ascenso': 2,
      'meses_gracia_demotion': 1,
      'gracia_unidad': 'mes',
      'dividir_puntos_mitad': false,
      'califica_fondos_viaje': false,
      'requisitos': <String, dynamic>{},
      'codigo_invitacion': 'cod-r',
    },
    {
      'id': 'm',
      'nombre': 'Mirlxs',
      'orden': 3,
      'es_default': true,
      'min_clases': 4,
      'min_puntos': 0,
      'logica': 'O',
      'ventana_meses': 1,
      'periodo_unidad': 'mes',
      'puntos_fuente': 'tareas',
      'meses_consecutivos_ascenso': 2,
      'meses_gracia_demotion': 0,
      'gracia_unidad': 'mes',
      'dividir_puntos_mitad': false,
      'califica_fondos_viaje': false,
      'requisitos': <String, dynamic>{},
      'codigo_invitacion': 'cod-m',
    },
  ];

  final reglas = <String, dynamic>{
    'cobroEquipos': {
      'Quindes': {'modo': 'mes', 'precioMensual': 10, 'precioClase': null},
      'Mirlxs': {'modo': 'segun_equipamiento', 'precioMensual': null, 'precioClase': 5},
    },
    'graciaClases': {'Quindes': 1},
    'recompensaPago': {'activa': true, 'puntos': 1, 'claseGratis': false, 'saldo': 0},
    'tiposCuentan': null,
    'tardeCuentaClase': true,
    'queCuentaEquipos': <String, dynamic>{},
  };

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    switch (action) {
      case 'getConfigLiga':
        return {'exito': true, 'reglas': reglas, 'precioMensual': 10, 'precioPorClase': 5};
      case 'getTiers':
        return {'exito': true, 'tiers': tiers};
      case 'adminDatosCategorias':
        return {'exito': true, 'personas': const []};
      case 'getReglasLiga':
        return {
          'exito': true,
          'reglas': reglas,
          'corte': {'modo': 'revisar', 'dia': 1, 'avisoDias': 7, 'autoAprobar': true},
          'cortePorEquipo': const {},
          'puntosEquipos': {
            'Quindes': {
              'actual': {'aTiempo': 1, 'tarde': 0.5, 'tardeCuenta': true},
            },
            'Ravens': {
              'actual': {'aTiempo': 3, 'tarde': 1.5, 'tardeCuenta': true},
            },
            'Mirlxs': {
              'actual': {'aTiempo': 2, 'tarde': 1, 'tardeCuenta': false},
            },
          },
        };
      case 'getRecompensasEquipo':
        return {'exito': true, 'reglas': const []};
      case 'getReglasPrestamo':
        return {'exito': true, 'reglas': const []};
    }
    return {'exito': true};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    if (action == 'miCasoEquipo') return {'exito': true, 'equipo': 'Quindes', 'congela': false, 'personal': false};
    return {'exito': true};
  }
}

Future<Sesion> _sesion() async {
  SharedPreferences.setMockInitialValues({});
  final s = Sesion(_ApiEquipo())
    ..esAdmin = true
    ..adminToken = 'x';
  await ConfigLiga.de(s).cargar();
  return s;
}

void main() {
  testWidgets('el filtro de Reglas deja solo las secciones que corresponden', (t) async {
    t.view.physicalSize = const Size(500, 5000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await _sesion();
    final filtros = ValueNotifier<Set<String>>({'cobros'});
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ValueListenableBuilder<Set<String>>(
              valueListenable: filtros,
              builder: (_, f, _) => ReglasDeEquipo(sesion: s, nombre: 'Quindes', filtrosTipo: f),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('COBROS Y PAGOS'), findsOneWidget);
    expect(find.text('REQUISITOS DEL EQUIPO'), findsNothing);
    expect(find.text('EQUIPAMIENTO Y CURSOS'), findsNothing);
    expect(find.text('PUNTOS Y ASISTENCIA'), findsNothing);
    expect(find.text('¿Cómo se paga en Quindes?'), findsWidgets);

    filtros.value = {'equipos'};
    await t.pumpAndSettle();
    expect(find.text('REQUISITOS DEL EQUIPO'), findsOneWidget);
    expect(find.text('EQUIPAMIENTO Y CURSOS'), findsOneWidget);
    expect(find.text('COBROS Y PAGOS'), findsNothing);
    expect(find.text('PUNTOS Y ASISTENCIA'), findsNothing);
    expect(find.text('¿Qué pide para seguir en Quindes?'), findsOneWidget);
    expect(find.text('¿Pide equipamiento propio?'), findsOneWidget);
    expect(find.text('¿Pide tener un curso aprobado?'), findsOneWidget);

    filtros.value = {'asistencia'};
    await t.pumpAndSettle();
    expect(find.text('PUNTOS Y ASISTENCIA'), findsOneWidget);
    expect(find.text('REQUISITOS DEL EQUIPO'), findsNothing);
    expect(find.text('EQUIPAMIENTO Y CURSOS'), findsNothing);
    expect(find.text('COBROS Y PAGOS'), findsNothing);
    expect(find.text('¿Venir a entrenar suma puntos?'), findsOneWidget);
    expect(find.text('¿Qué cuenta como clase?'), findsOneWidget);
    expect(t.takeException(), isNull);

    filtros.value = <String>{};
    await t.pumpAndSettle();
    expect(find.text('REQUISITOS DEL EQUIPO'), findsOneWidget);
    expect(find.text('COBROS Y PAGOS'), findsOneWidget);
    expect(find.text('PUNTOS Y ASISTENCIA'), findsOneWidget);
    expect(find.text('EQUIPAMIENTO Y CURSOS'), findsOneWidget);
    expect(find.text('DE TODA LA LIGA'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('los resultados de equipo muestran una respuesta y buscan por palabras aparte', (t) async {
    final s = await _sesion();
    final entradas = ReglasDeEquipo.entradasBusqueda(_ApiEquipo().tiers, ConfigLiga.de(s), conFinanzas: true);
    final cobros = entradas.firstWhere((e) => e.equipo == 'Quindes' && e.clave == 'Cobros');
    expect(cobros.texto, 'En Quindes se paga por mes: la cuota es de \$10.');
    expect(cobros.texto, isNot(contains('mensualidad')));
    expect(cobros.palabras, contains('mensualidad'));
    final sube = entradas.firstWhere((e) => e.equipo == 'Quindes' && e.clave == 'cómo se sube');
    expect(sube.texto, startsWith('Cumplir lo que pide Quindes durante 3 meses seguidos'));
    expect(sube.texto, isNot(contains('ascenso')));
    final baja = entradas.firstWhere((e) => e.equipo == 'Quindes' && e.clave == 'cuándo se baja');
    expect(baja.texto, isNot(contains('cálculo')));
    expect(t.takeException(), isNull);
  });

  testWidgets('al cambiar de equipo se actualizan las tarjetas y no quedan datos del anterior', (t) async {
    t.view.physicalSize = const Size(500, 6000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await _sesion();
    final equipo = ValueNotifier<String>('Quindes');
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ValueListenableBuilder<String>(
              valueListenable: equipo,
              builder: (_, nombre, _) => ReglasDeEquipo(sesion: s, nombre: nombre),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('¿Qué pide para seguir en Quindes?'), findsOneWidget);
    expect(find.textContaining('1 punto a tiempo'), findsWidgets);
    expect(find.textContaining('3 puntos a tiempo'), findsNothing);

    equipo.value = 'Ravens';
    await t.pumpAndSettle();
    expect(find.text('¿Qué pide para seguir en Quindes?'), findsNothing);
    expect(find.text('¿Qué pide para seguir en Ravens?'), findsOneWidget);
    expect(find.text('¿Cómo se sube desde Mirlxs?'), findsOneWidget);
    expect(find.textContaining('1 punto a tiempo'), findsNothing);
    expect(find.textContaining('3 puntos a tiempo'), findsWidgets);
    expect(find.text('¿Se puede entrenar sin haber pagado el mes?'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('con un filtro activo, al cambiar de equipo solo se ve lo del filtro y del equipo nuevo', (t) async {
    t.view.physicalSize = const Size(500, 4000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final s = await _sesion();
    final equipo = ValueNotifier<String>('Quindes');
    const filtros = {'equipos'};
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ValueListenableBuilder<String>(
              valueListenable: equipo,
              builder: (_, nombre, _) => ReglasDeEquipo(sesion: s, nombre: nombre, filtrosTipo: filtros),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('REQUISITOS DEL EQUIPO'), findsOneWidget);
    expect(find.text('EQUIPAMIENTO Y CURSOS'), findsOneWidget);
    expect(find.text('COBROS Y PAGOS'), findsNothing);
    expect(find.text('¿Pide equipamiento propio?'), findsOneWidget);

    equipo.value = 'Mirlxs';
    await t.pumpAndSettle();
    // El equipo inicial no pide requisitos ni equipamiento: no queda la
    // tarjeta vacía del equipo anterior.
    expect(find.text('¿Qué pide para seguir en Quindes?'), findsNothing);
    expect(find.text('¿Pide equipamiento propio?'), findsNothing);
    expect(find.text('¿Pide tener un curso aprobado?'), findsNothing);
    expect(find.text('EQUIPAMIENTO Y CURSOS'), findsOneWidget);
    expect(find.text('COBROS Y PAGOS'), findsNothing);
    expect(find.text('REQUISITOS DEL EQUIPO'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
