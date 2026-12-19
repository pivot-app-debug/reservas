import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../sesion/sesion.dart';
import 'api.dart';
import 'plan_pro.dart';
import 'tema.dart';

/// Vista previa de Pro (Victor, 19-12-2026). Sin Pro, Progreso, Contenidos,
/// Finanzas e Inventario se ven completos con datos de ejemplo y con blur: se
/// recorre todo, pero no se ve ningún dato real y nada se guarda. Cualquier
/// cambio responde que es de Pro.
class VistaPreviaPro extends StatefulWidget {
  const VistaPreviaPro({super.key, required this.sesion, required this.funcion, required this.construir});

  /// La sesión real (para saber quién mira y ofrecer la prueba).
  final Sesion sesion;
  final FuncionPro funcion;

  /// La pantalla real, armada con la sesión de ejemplo.
  final Widget Function(Sesion demo) construir;

  @override
  State<VistaPreviaPro> createState() => _VistaPreviaProState();
}

class _VistaPreviaProState extends State<VistaPreviaPro> {
  late final Sesion _demo = sesionDemo(widget.sesion);

  /// Se arma una sola vez: la pantalla de ejemplo guarda su propio estado.
  late final Widget _pantalla = widget.construir(_demo);

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Stack(
      children: [
        Positioned.fill(
          child: ImageFiltered(imageFilter: ImageFilter.blur(sigmaX: 3, sigmaY: 3), child: _pantalla),
        ),
        // Aviso fijo abajo, sobre la barra: qué es esto y cómo activarlo.
        Positioned(
          left: 16,
          right: 16,
          bottom: MediaQuery.paddingOf(context).bottom + 88,
          child: Material(
            color: p.tarjeta,
            elevation: 6,
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            child: InkWell(
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              onTap: () => abrirCandadoPro(context, widget.funcion, sesion: widget.sesion),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                child: Row(
                  children: [
                    Icon(widget.funcion.icono, color: p.marcaTexto),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Vista previa de ${widget.funcion.titulo}', style: const TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text('Datos de ejemplo. Toca para saber más.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                        ],
                      ),
                    ),
                    const EtiquetaPro(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Sesión de ejemplo: misma persona y permisos, con la API de ejemplo.
Sesion sesionDemo(Sesion real) {
  final s = Sesion(ApiDemo())
    ..nombre = real.nombre
    ..esAdmin = real.esAdmin
    ..adminToken = real.adminToken == null ? null : 'demo'
    ..coachEstado = real.esAdmin ? 'aprobado' : real.coachEstado
    ..datos = Map<String, dynamic>.of(real.datos);
  s.api.token = 'demo';
  return s;
}

/// API de ejemplo: lee datos inventados y no guarda nada.
class ApiDemo extends Api {
  static const _noSeGuarda = 'Es una vista previa: con Pro esto se guarda de verdad.';

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async => _leer(action, params);

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    final accion = '${params['accion'] ?? ''}';
    // Lecturas que van por post.
    if (action == 'adminTesoreria' && const {'resumen', 'saldos', 'movimientos', 'cierres'}.contains(accion)) return _leer(action, params);
    if (const {'estadisticasCoach', 'estadisticasCoachDetalle', 'cursosDePersona'}.contains(action)) return _leer(action, params);
    if (action == 'coachPruebas' && (accion.isEmpty || accion == 'listar')) return _leer(action, params);
    if (action == 'adminCoaches' && (accion.isEmpty || accion == 'listar')) return _leer(action, params);
    return {'exito': false, 'pro': true, 'error': _noSeGuarda};
  }

  @override
  Future<List<dynamic>> getLista(String action, [Map<String, Object?> params = const {}]) async => const [];

  @override
  Future<List<dynamic>> restGet(String ruta) async => const [];

  @override
  Future<Map<String, dynamic>> restPostDevolver(String ruta, Map<String, Object?> cuerpo) async => throw ApiException(_noSeGuarda);

  @override
  Future<void> restPost(String ruta, Map<String, Object?> cuerpo) async => throw ApiException(_noSeGuarda);

  @override
  Future<void> restPatch(String ruta, Map<String, Object?> cuerpo) async => throw ApiException(_noSeGuarda);

  @override
  Future<void> restDelete(String ruta) async => throw ApiException(_noSeGuarda);

  Map<String, dynamic> _leer(String action, Map<String, Object?> params) => switch (action) {
    'getConfigLiga' => {
      'exito': true,
      'plan': 'pro',
      'reglas': {'finanzasActiva': true, 'inventarioActivo': true, 'coachActivo': true, 'progresoActivo': true},
    },
    'getCoach' => _DatosDemo.coach,
    'getHabilidades' => _DatosDemo.habilidades,
    'getFichaDeportiva' => _DatosDemo.ficha,
    'coachPruebas' => _DatosDemo.pruebas,
    'adminCoaches' => {'exito': true, 'coaches': _DatosDemo.coach['coaches']},
    'getTiers' => {
      'exito': true,
      'tiers': [
        {'nombre': 'Equipo A', 'orden': 1},
        {'nombre': 'Equipo B', 'orden': 2},
      ],
    },
    'adminTesoreria' => switch ('${params['accion']}') {
      'resumen' => _DatosDemo.tesoreria,
      'saldos' => {'exito': true, 'personas': const []},
      _ => {'exito': true, 'movimientos': const []},
    },
    'getInventario' => _DatosDemo.inventario,
    _ => {'exito': true},
  };
}

/// Datos inventados para la vista previa. Ninguno es de una liga real.
class _DatosDemo {
  static const _personas = ['Alex', 'Bruma', 'Cometa', 'Duna', 'Eco', 'Faro', 'Gale', 'Hiedra'];
  static const _niveles = [
    {'clave': 'basica', 'nombre': 'Habilidades básicas'},
    {'clave': 'avanzada', 'nombre': 'Habilidades avanzadas'},
  ];
  static final _habilidades = [
    for (final (n, grupos) in const [
      ('basica', ['Postura', 'Frenadas', 'Caídas']),
      ('avanzada', ['Saltos', 'Bloqueos']),
    ])
      for (final g in grupos)
        for (var i = 1; i <= 3; i++) {'id': '$n-$g-$i', 'nombre': '$g $i', 'categoria': g, 'nivel': n, 'activa': true},
  ];

  static final coach = <String, dynamic>{
    'exito': true,
    'pendientes': const [],
    'sinFecha': const [],
    'equiposPlan': const ['Equipo A', 'Equipo B'],
    'deTodaLaLiga': true,
    'coaches': [
      {
        'username': 'demo-faro',
        'nombre': 'Faro',
        'foto': '',
        'equipos': const ['Equipo A'],
        'estado': 'aprobado',
      },
    ],
    'avisarNovedades': true,
    'sinAvisos': const [],
    'equipos': const [],
    'totalHabilidades': _habilidades.length,
    'habilidadesRecientes': _habilidades.take(5).toList(),
    'jugadorxs': [
      for (var i = 0; i < _personas.length; i++)
        {
          'username': 'demo-${_personas[i].toLowerCase()}',
          'nombre': _personas[i],
          'foto': '',
          'equipo': i.isEven ? 'Equipo A' : 'Equipo B',
          'estado': 'Activx',
          'pronombres': '',
          'asistencias30': 4 + i,
          'logradas': 2 + i,
          'ultimaEvaluacion': null,
          'nivel': i < 5 ? 'basica' : 'avanzada',
          'nivelAMano': false,
        },
    ],
    'habilidades': _habilidades,
    'niveles': _niveles,
    'planes': const [],
  };

  static final habilidades = <String, dynamic>{
    'exito': true,
    'niveles': _niveles,
    'habilidades': _habilidades,
    'subgruposOrden': const {},
    'rolesJugador': const [],
  };

  static final ficha = <String, dynamic>{
    'exito': true,
    'username': 'demo',
    'nombre': 'Alex',
    'asistencias30': 9,
    'habilidades': [
      for (var i = 0; i < _habilidades.length; i++)
        {..._habilidades[i], 'tipo': _habilidades[i]['nivel'], 'nivel': i % 3 == 0 ? 'logrado' : (i % 3 == 1 ? 'proceso' : null)},
    ],
    'nivel': 'basica',
    'niveles': _niveles,
    'logros': const [],
    'notas': const [],
    'puedeEditar': false,
  };

  static final pruebas = <String, dynamic>{
    'exito': true,
    'pruebas': [
      {'id': 'demo-1', 'nombre': 'Vueltas en 5 minutos', 'unidad': 'vueltas', 'marcas': const []},
      {'id': 'demo-2', 'nombre': 'Frenada en distancia', 'unidad': 'metros', 'marcas': const []},
    ],
  };

  static final tesoreria = <String, dynamic>{
    'exito': true,
    'cuentas': [
      {'id': 'demo-c1', 'nombre': 'Caja', 'tipo': 'efectivo', 'saldo': 180, 'activa': true},
      {'id': 'demo-c2', 'nombre': 'Banco', 'tipo': 'banco', 'saldo': 1240, 'activa': true},
    ],
    'total': 1420,
    'mes': {'ingresos': 560, 'egresos': 210},
    'saldos': {'personasDeben': 3, 'totalDeben': 75},
  };

  static final inventario = <String, dynamic>{
    'exito': true,
    'listas': [
      {
        'id': 'demo-l1',
        'nombre': 'Patines',
        'tipo': 'tallas',
        'seccion': 'equipamiento',
        'activa': true,
        'paraEntrenar': true,
        'stock': [
          {'variante': '38', 'cantidad': 3, 'libres': 2, 'enUso': 1},
          {'variante': '40', 'cantidad': 2, 'libres': 1, 'enUso': 1},
        ],
      },
      {
        'id': 'demo-l2',
        'nombre': 'Cascos',
        'tipo': 'tallas',
        'seccion': 'equipamiento',
        'activa': true,
        'paraEntrenar': true,
        'stock': [
          {'variante': 'M', 'cantidad': 4, 'libres': 3, 'enUso': 1},
        ],
      },
    ],
    'prestamos': const [],
    'reglaPrestamo': {'presta': 'si'},
  };
}
