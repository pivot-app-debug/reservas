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

  testWidgets('sin FAB y con Recompensas y Meses y periodos sin cobro como cards', (t) async {
    await abrir(t);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Crear regla'), findsNothing);
    expect(find.text('Recompensas'), findsOneWidget);
    expect(find.text('Meses y periodos sin cobro'), findsOneWidget);
    expect(find.text('No hay meses ni periodos sin cobro por ahora.'), findsOneWidget);
  });

  testWidgets('el filtro de estado muestra activas, inactivas o todas', (t) async {
    await abrir(t);
    // Estado inicial: todas, con la marca en las que tienen on/off.
    expect(find.text('Racha de asistencia'), findsOneWidget);
    expect(find.text('Clase gratis de bienvenida'), findsOneWidget);
    // Sin pill Activa (Victor, 18-12-2026); solo se marcan las desactivadas.
    expect(find.text('Activa'), findsNothing);
    expect(find.text('Desactivada'), findsNWidgets(3));

    Future<void> elegir(String opcion) async {
      await t.tap(find.descendant(of: find.byType(CampoBusqueda), matching: find.byIcon(Symbols.tune_rounded)));
      await t.pumpAndSettle();
      expect(find.text('ESTADO'), findsOneWidget);
      final chip = find.widgetWithText(FilterChip, opcion);
      await t.ensureVisible(chip);
      await t.pumpAndSettle();
      await t.tap(chip);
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
    expect(find.text('Meses y periodos sin cobro'), findsOneWidget);

    await elegir('Activas');
    expect(find.text('Racha de asistencia'), findsOneWidget);
    expect(find.text('Equipo técnico'), findsOneWidget);
    expect(find.text('Recompensas'), findsNothing);
    expect(find.text('Clase gratis de bienvenida'), findsNothing);
    expect(find.text('Cuota y pagos'), findsOneWidget);
  });

  testWidgets('Recompensas abre la pantalla con todas y el editor que ya existe', (t) async {
    await abrir(t, alto: 6000);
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

  testWidgets('las tarjetas se agrupan por temas, con su título y en orden', (t) async {
    await abrir(t, alto: 5000);

    // Cada tema tiene su título visible en la lista (Victor, 2026-12-17).
    for (final titulo in [
      'CUOTAS Y PAGOS',
      'PUNTOS Y RECOMPENSAS',
      'ASISTENCIA',
      'VIAJES Y AUSENCIAS',
      'EQUIPOS Y CAMBIOS DE EQUIPO',
      'EQUIPO TÉCNICO Y PERSONAL',
      'CUENTAS Y PRIVACIDAD',
    ]) {
      expect(find.text(titulo), findsOneWidget, reason: titulo);
    }
    // Ya no hay una sección llamada Liga ni una Recompensas separada: la
    // tarjeta sigue llamándose Recompensas y va dentro de Puntos y recompensas
    // (Victor, 2026-12-17).
    expect(find.text('LIGA'), findsNothing);
    expect(find.text('RECOMPENSAS'), findsNothing);
    expect(find.text('Recompensas'), findsOneWidget);

    // Cuotas primero y después el resto en orden lógico (Victor, 2026-12-17).
    double y(String texto) => t.getTopLeft(find.text(texto)).dy;
    // Sin tema Descuentos: la clase gratis va en Cuotas y pagos (Victor, 17-12-2026).
    expect(find.text('DESCUENTOS'), findsNothing);
    expect(y('CUOTAS Y PAGOS'), lessThan(y('PUNTOS Y RECOMPENSAS')));
    expect(y('PUNTOS Y RECOMPENSAS'), lessThan(y('ASISTENCIA')));
    expect(y('ASISTENCIA'), lessThan(y('VIAJES Y AUSENCIAS')));
    expect(y('VIAJES Y AUSENCIAS'), lessThan(y('EQUIPOS Y CAMBIOS DE EQUIPO')));
    expect(y('EQUIPOS Y CAMBIOS DE EQUIPO'), lessThan(y('EQUIPO TÉCNICO Y PERSONAL')));
    expect(y('EQUIPO TÉCNICO Y PERSONAL'), lessThan(y('CUENTAS Y PRIVACIDAD')));
    expect(y('CUENTAS Y PRIVACIDAD'), lessThan(y('CAMBIOS DE EQUIPO')));
    expect(y('CAMBIOS DE EQUIPO'), lessThan(y('AVISOS')));
    expect(t.takeException(), isNull);
  });

  testWidgets('el filtro por sección agrupa la lista y muestra solo la sección elegida', (t) async {
    await abrir(t, alto: 5000);

    Future<void> abrirFiltros() async {
      await t.tap(find.descendant(of: find.byType(CampoBusqueda), matching: find.byIcon(Symbols.tune_rounded)));
      await t.pumpAndSettle();
      expect(find.text('SECCIÓN'), findsOneWidget);
      expect(find.text('ESTADO'), findsOneWidget);
      // El viejo filtro por tipo no se muestra en la liga: los temas de la
      // lista (con el mismo título) lo reemplazan (Victor, 2026-12-17).
      expect(find.text('TIPO DE REGLA'), findsNothing);
      expect(find.text('PARTE DE LAS REGLAS'), findsNothing);
    }

    Future<void> filtrar(String seccion) async {
      await abrirFiltros();
      final chip = find.widgetWithText(FilterChip, seccion);
      // Las secciones van en dos filas que se deslizan: se trae el chip a la
      // vista antes de tocarlo (Victor, 2026-12-17).
      await t.ensureVisible(chip);
      await t.pumpAndSettle();
      await t.tap(chip);
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FilledButton, 'Listo'));
      await t.pumpAndSettle();
    }

    await filtrar('Puntos y recompensas');
    expect(find.text('PUNTOS Y RECOMPENSAS'), findsOneWidget);
    expect(find.text('Recompensas'), findsOneWidget);
    expect(find.text('Racha de asistencia'), findsOneWidget);
    expect(find.text('CUOTAS Y PAGOS'), findsNothing);
    expect(find.text('Cuota y pagos'), findsNothing);
    expect(find.text('CAMBIOS DE EQUIPO'), findsNothing);
    expect(find.text('AVISOS'), findsNothing);

    await filtrar('Cuotas y pagos');
    expect(find.text('CUOTAS Y PAGOS'), findsOneWidget);
    expect(find.text('Cuota y pagos'), findsOneWidget);
    expect(find.text('Clases sueltas'), findsOneWidget);
    expect(find.text('Si alguien debe'), findsOneWidget);
    expect(find.text('Meses y periodos sin cobro'), findsOneWidget);
    expect(find.text('PUNTOS Y RECOMPENSAS'), findsNothing);
    expect(find.text('Recompensas'), findsNothing);

    await filtrar('Avisos');
    expect(find.text('AVISOS'), findsOneWidget);
    expect(find.text('Resumen antes de cada evento'), findsOneWidget);
    expect(find.text('PUNTOS Y RECOMPENSAS'), findsNothing);
    expect(find.text('Recompensas'), findsNothing);
    expect(find.text('CUOTAS Y PAGOS'), findsNothing);
    expect(find.text('Cuota y pagos'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('una regla larga se corta y se abre con Ver más', (t) async {
    await abrir(t, alto: 5000);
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
    await t.tap(find.text('Meses y periodos sin cobro'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cambiar'));
    await t.pumpAndSettle();
    expect(find.text('Meses y periodos sin cobro'), findsWidgets);
  });

  testWidgets('filtros: Sección en dos filas que se deslizan y la hoja sigue compacta', (t) async {
    await abrir(t, alto: 2400);
    await t.tap(find.descendant(of: find.byType(CampoBusqueda), matching: find.byIcon(Symbols.tune_rounded)));
    await t.pumpAndSettle();

    expect(find.text('ESTADO'), findsOneWidget);
    expect(find.text('SECCIÓN'), findsOneWidget);

    final secciones = find.byKey(const ValueKey('secciones-deslizables'));
    expect(secciones, findsOneWidget);
    expect(t.widget<SingleChildScrollView>(secciones).scrollDirection, Axis.horizontal);

    // Dos filas de chips, no una columna larga (Victor, 2026-12-17).
    final chips = find.descendant(of: secciones, matching: find.byType(FilterChip));
    expect(chips, findsWidgets);
    final filas = {for (var i = 0; i < t.widgetList(chips).length; i++) t.getCenter(chips.at(i)).dy.round()};
    expect(filas.length, lessThanOrEqualTo(2));
    expect(t.getSize(secciones).height, lessThan(140));

    // Hay más para deslizar y se alcanza con el scroll horizontal.
    final scroll = t.state<ScrollableState>(find.descendant(of: secciones, matching: find.byType(Scrollable)).first);
    expect(scroll.position.maxScrollExtent, greaterThan(0));
    final avisos = find.widgetWithText(FilterChip, 'Avisos');
    await t.ensureVisible(avisos);
    await t.pumpAndSettle();
    expect(t.getCenter(avisos).dx, inInclusiveRange(0, 400));
    await t.tap(avisos);
    await t.pumpAndSettle();
    expect(t.state<ScrollableState>(find.descendant(of: secciones, matching: find.byType(Scrollable)).first).position.pixels, greaterThan(0));
    expect(t.takeException(), isNull);
  });
}
