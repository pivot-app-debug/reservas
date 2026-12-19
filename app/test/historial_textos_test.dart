import 'package:coach/core/api.dart';
import 'package:coach/core/campo_busqueda.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/pivots/categorias_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Historial de cambios: todas las claves que registra el servidor tienen
/// título y frase propia, y una clave desconocida se humaniza sin guiones
/// bajos ni paréntesis (Victor, 2026-12-17).
class _ApiHistorial extends Api {
  _ApiHistorial(this.historial);
  final List<Map<String, dynamic>> historial;

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    if (action == 'adminHistorialAjustes') {
      return {'exito': true, 'desdeAnio': 2024, 'historial': historial};
    }
    return {'exito': true};
  }
}

Map<String, dynamic> _h(String clave, Object? antes, Object? despues) => {
  'clave': clave,
  'fecha': '2026-12-17T12:00:00Z',
  'por': 'Victor',
  'antes': antes,
  'despues': despues,
};

Future<void> _abrir(WidgetTester t, List<Map<String, dynamic>> historial, {Size tamano = const Size(400, 900), double dpr = 1}) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = Size(tamano.width * dpr, tamano.height * dpr);
  t.view.devicePixelRatio = dpr;
  addTearDown(t.view.reset);
  final s = Sesion(_ApiHistorial(historial))
    ..esAdmin = true
    ..adminToken = 'x';
  await t.pumpWidget(
    MaterialApp(
      theme: construirTema(Brightness.light),
      home: HistorialAjustesScreen(sesion: s),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  testWidgets('una clave desconocida se humaniza y no muestra guiones bajos ni paréntesis', (t) async {
    await _abrir(t, [
      _h(
        'miClave_rara',
        {'dato_raro': 1},
        {
          'otro_dato': true,
          'lista': ['uno_dos', 'tres'],
        },
      ),
    ]);
    expect(find.text('Mi clave rara'), findsOneWidget);
    expect(find.textContaining('Ahora otro dato: sí; lista: uno dos, tres.'), findsOneWidget);
    expect(find.textContaining('Antes dato raro: 1.'), findsOneWidget);
    final textos = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').where((x) => x.isNotEmpty);
    for (final x in textos) {
      expect(x.contains('_'), isFalse, reason: 'No debe mostrarse un guion bajo: $x');
      expect(x.contains('('), isFalse, reason: 'No debe mostrarse un paréntesis: $x');
      expect(x.contains(')'), isFalse, reason: 'No debe mostrarse un paréntesis: $x');
    }
  });

  testWidgets('la búsqueda sigue encontrando por título y por detalle', (t) async {
    await _abrir(t, [
      _h('cuotaVenceDia', 15, 10),
      _h(
        'pago_coaches',
        {
          'activa': true,
          'liga': {'modo': 'porcentaje', 'porcentaje': 25, 'monto': 0},
        },
        {
          'activa': true,
          'liga': {'modo': 'porcentaje', 'porcentaje': 30, 'monto': 0},
        },
      ),
    ]);
    final buscador = find.descendant(of: find.byType(CampoBusqueda), matching: find.byType(TextField));
    await t.enterText(buscador, 'vence el día 10');
    await t.pumpAndSettle();
    expect(find.text('Fecha límite de pago de la cuota'), findsOneWidget);
    expect(find.text('Pago al equipo técnico'), findsNothing);

    await t.enterText(buscador, 'Pago al equipo');
    await t.pumpAndSettle();
    expect(find.text('Pago al equipo técnico'), findsOneWidget);
    expect(find.text('Fecha límite de pago de la cuota'), findsNothing);
  });

  testWidgets('todas las claves del servidor tienen título y frase legible', (t) async {
    final historial = [
      _h(
        'equipo',
        {
          'nombre': 'Quindes',
          'min_clases': 2,
          'min_puntos': 0,
          'logica': 'O',
          'ventana_meses': 1,
          'periodo_unidad': 'mes',
          'meses_consecutivos_ascenso': 3,
          'meses_gracia_demotion': 1,
          'gracia_unidad': 'mes',
          'dividir_puntos_mitad': false,
          'califica_fondos_viaje': false,
          'puntos_fuente': 'tareas',
          'orden': 1,
          'requisitos': <String, dynamic>{},
        },
        {
          'nombre': 'Quindes',
          'min_clases': 3,
          'min_puntos': 5,
          'logica': 'Y',
          'ventana_meses': 2,
          'periodo_unidad': 'semana',
          'meses_consecutivos_ascenso': 4,
          'meses_gracia_demotion': 2,
          'gracia_unidad': 'semana',
          'dividir_puntos_mitad': true,
          'califica_fondos_viaje': true,
          'puntos_fuente': 'todos',
          'orden': 2,
          'requisitos': {'cursoNombre': 'Seguridad'},
        },
      ),
      _h('corte', {'modo': 'revisar', 'dia': 1, 'avisoDias': 7, 'autoAprobar': true}, {'modo': 'auto', 'dia': 5, 'avisoDias': 3}),
      _h('puntos', {'aTiempo': 1, 'tarde': 0.5, 'tardeCuenta': true}, {'aTiempo': 2, 'tarde': 1, 'tardeCuenta': false, 'desde': '2026-12-20'}),
      _h('tiposCuentan', null, ['Entrenamiento', 'Externa']),
      _h('tardeCuentaClase', true, false),
      _h('queCuentaEquipos', <String, dynamic>{}, {
        'Quindes': {'tiposCuentan': null, 'tardeCuentaClase': false},
      }),
      _h('racha', {'cada': 3, 'puntos': 2}, {'cada': 4, 'puntos': 3, 'desde': '2026-12-18'}),
      _h('toleranciaMin', 15, 10),
      _h('rectificacionDias', 7, 5),
      _h('eventosMinPersonas', 5, 3),
      _h('inactividadDias', 30, 20),
      _h('cuotaVenceDia', 15, 10),
      _h('cuotaGraciaDias', 0, 3),
      _h('cuotaRecargo', 0, 10),
      _h('cuotaRecargoTipo', 'fijo', 'porcentaje'),
      _h('cuotaRecargoModo', 'unico', 'mensual'),
      _h('recompensaPago', {'activa': true, 'puntos': 1, 'claseGratis': false, 'saldo': 0}, {'activa': true, 'puntos': 2, 'claseGratis': true, 'saldo': 1.5}),
      _h('cobroEquipos', <String, dynamic>{}, {
        'Quindes': {'modo': 'mes', 'precioMensual': 10, 'precioClase': 5},
      }),
      _h(
        'repartoViaje',
        [
          {'min': 90, 'pct': 50},
        ],
        [
          {'min': 90, 'pct': 40},
          {'min': 35, 'pct': 60},
        ],
      ),
      _h(
        'estados',
        {
          'Lesionadx': {'congela': true, 'exentaCuota': true, 'aprobacion': true},
        },
        {
          'Lesionadx': {'congela': false, 'exentaCuota': true, 'aprobacion': true},
        },
      ),
      _h('reservaClasesVisibles', 6, 8),
      _h('reservaCierraHoras', 2, 4),
      _h('cuponCancelarMin', 60, 120),
      _h('cuponBienvenida', true, false),
      _h('cuponVuelve', true, false),
      _h('sinAprobarHoras', 2, 3),
      _h('rankingVisible', true, false),
      _h('deudaModo', 'asistire', 'bloqueo'),
      _h('graciaClases', {'Quindes': 1}, {'Quindes': 2, 'Mirlxs': 0}),
      _h('atencionMedica', <String>[], ['IESS', 'Hospital']),
      _h('segurosPrivados', ['Saludsa'], ['Saludsa', 'BMI']),
      _h('telefonosSalud', {'IESS': '911'}, {'IESS': '102'}),
      _h('tiposEventoExtra', <String>[], ['Cultural']),
      _h(
        'personalPuntos',
        [
          {'desde': '2026-01-01', 'hasta': null},
        ],
        [
          {'desde': '2026-01-01', 'hasta': '2026-12-17'},
        ],
      ),
      _h('personalFondos', <Map<String, dynamic>>[], [
        {'desde': '2026-12-17', 'hasta': null},
      ]),
      _h(
        'personalPremios',
        [
          {'desde': '2026-01-01', 'hasta': null},
        ],
        [
          {'desde': '2026-01-01', 'hasta': '2026-12-17'},
        ],
      ),
      _h('personalPagaCuota', true, false),
      _h('periodosSinCobro', <dynamic>[], [
        {
          'tipo': 'mes',
          'meses': ['2026-12'],
          'equipos': <String>[],
        },
      ]),
      _h('finanzasActiva', true, false),
      _h('coachActivo', true, false),
      _h('porEquipo', <String, dynamic>{}, {
        'Quindes': {'cuotaVenceDia': 10},
      }),
      _h('logo', null, {'destino': 'liga', 'url': 'x'}),
      _h('cuenta', null, {'nombre': 'Caja', 'saldo_inicial': 0}),
      _h('transparencia', false, true),
      _h('cierre_anual', null, 2026),
      _h('fondos_viaje_persona', {'nombre': 'Ana', 'recibe': true}, {'nombre': 'Ana', 'recibe': false}),
      _h('cuponDescuento', null, {'nombre': 'Ana', 'pct': 25}),
      _h('plan', null, {'nombre': 'Mensual', 'tipo': 'meses', 'cantidad': 3, 'precio': 30, 'vence_meses': 3, 'activo': true}),
      _h('curso', null, {
        'nombre': 'Seguridad',
        'tipo': 'curso',
        'precio': 20,
        'fechas': [
          {'fecha': '2026-12-20'},
          {'fecha': '2026-12-21'},
        ],
        'abierto': false,
      }),
      _h('recompensa', null, {
        'nombre': 'Racha',
        'activa': true,
        'equipo': null,
        'condicion': {'tipo': 'racha', 'valor': 5},
        'premio': {'puntos': 2},
      }),
      _h('revisionEquipo', {'de': 'Mirlxs', 'a': 'Quindes'}, {'decision': 'devolver'}),
      _h('personal_liga', {'nombre': 'Ana', 'personal': false}, {'nombre': 'Ana', 'personal': true}),
      _h(
        'pago_coaches',
        {
          'activa': true,
          'liga': {'modo': 'porcentaje', 'porcentaje': 25, 'monto': 0},
          'incluye': {'cuotas': true, 'clases': true},
          'tarde': 0.5,
        },
        {
          'activa': true,
          'liga': {'modo': 'porcentaje', 'porcentaje': 30, 'monto': 0},
          'incluye': {'cuotas': true, 'clases': false},
          'tarde': 0.5,
        },
      ),
      _h('miClave_rara', {'dato_raro': 1}, {'otro_dato': true}),
    ];
    await _abrir(t, historial, tamano: const Size(500, 22000));
    // Todos los títulos de las claves conocidas.
    for (final titulo in const [
      'Equipos',
      'Cuándo se aplican los cambios de equipo',
      'Puntos por asistencia',
      'Qué cuenta como clase',
      'Llegadas tarde para el equipo',
      'Qué cuenta como clase por equipo',
      'Racha de asistencia',
      'Tolerancia de llegada',
      'Días para revisar rectificaciones',
      'Mínimo de personas por evento',
      'Inactividad',
      'Fecha límite de pago de la cuota',
      'Días de gracia para pagar la cuota',
      'Recargo por pago atrasado',
      'Tipo de recargo',
      'Recargo por cada mes de atraso',
      'Recompensa por pagar a tiempo',
      'Cómo paga cada equipo',
      'Reparto de fondos de viaje',
      'Estados de las personas',
      'Clases visibles para reservar',
      'Cierre de reservas antes de cada clase',
      'Anticipación para recuperar el cupón',
      'Clase gratis de bienvenida',
      'Cupón al cancelar una reserva',
      'Cierre de reservas sin aprobar',
      'Ranking visible para todas las personas',
      'Aviso a quien debe la cuota',
      'Clases de gracia por equipo',
      'Opciones de atención médica',
      'Seguros privados',
      'Teléfonos de emergencia de salud',
      'Tipos de evento de la liga',
      'Puntos para el personal de liga',
      'Fondos de viaje para el personal de liga',
      'Premios para el personal de liga',
      'Cuota del personal de liga',
      'Descuentos o periodos sin cobro',
      'Finanzas de la liga',
      'Equipo técnico de la liga',
      'Reglas propias de cada equipo',
      'Logo',
      'Cuenta de Finanzas',
      'Transparencia de Finanzas',
      'Cierre anual de cuentas',
      'Fondos de viaje de una persona',
      'Cupón de descuento',
      'Plan de pagos',
      'Curso',
      'Recompensa',
      'Revisión de un cambio de equipo',
      'Personal de liga',
      'Pago al equipo técnico',
      'Mi clave rara',
    ]) {
      expect(find.text(titulo), findsOneWidget, reason: 'Falta el título: $titulo');
    }
    final listaTextos = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').where((x) => x.isNotEmpty).toList();
    for (final x in listaTextos) {
      expect(x.contains('_'), isFalse, reason: 'No debe mostrarse un guion bajo: $x');
      expect(x.contains('('), isFalse, reason: 'No debe mostrarse un paréntesis: $x');
      expect(x.contains(')'), isFalse, reason: 'No debe mostrarse un paréntesis: $x');
      expect(x.contains('Closure'), isFalse, reason: 'No debe mostrarse una función: $x');
    }
    expect(find.textContaining('Cambió "'), findsNothing);
  });
}
