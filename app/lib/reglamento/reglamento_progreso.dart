import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/fechas.dart';
import 'reglamento_datos.dart';

/// Avance del Reglamento como en Duolingo (Victor, 2026-12-09): una barra por
/// rol de la ficha que avanza con los capítulos leídos y con los aciertos de
/// «Ponte a prueba», logros al completar cada barra, recordatorios si el modo
/// está activo y un repaso periódico para refrescar.
///
/// Todo se guarda en SharedPreferences por persona y por rol: no hay tablas ni
/// columnas nuevas. Un solo texto JSON por persona:
///
/// ```json
/// {
///   "version": 1,
///   "modo": true,
///   "roles": {
///     "jammer": {
///       "leidos": ["2.2.2", "3.1"],
///       "pruebas": [{"seccion": "2.2.2", "acierto": true, "fecha": "2026-12-09"}],
///       "completadoEn": "2026-12-09",
///       "ultimoRepaso": null
///     }
///   }
/// }
/// ```

/// Capítulos que le tocan a un rol y cuántos aciertos llenan su parte de
/// pruebas. Se arma con el reglamento cargado, así nunca pide una sección que
/// no exista (Victor, 2026-12-09).
class PlanRol {
  const PlanRol(this.clave, this.nombre, this.secciones, this.metaAciertos);

  /// Clave con la que se guarda el avance («jammer», «general»…) (Victor, 2026-12-09).
  final String clave;

  /// Nombre que se muestra («Jammer», «Reglamento»…) (Victor, 2026-12-09).
  final String nombre;

  /// Números de regla que cuenta este rol, en el orden del documento (Victor, 2026-12-09).
  final List<String> secciones;

  /// Aciertos en escenarios de estos capítulos que completan la parte de
  /// pruebas de la barra (Victor, 2026-12-09).
  final int metaAciertos;

  bool get esGeneral => clave == 'general';

  /// ¿Este plan pide leer (o responder escenarios de) [seccion]? Un capítulo
  /// incluye sus subsecciones: 4.1 incluye 4.1.1 y 4.1.5B (Victor, 2026-12-09).
  bool cubre(String seccion) {
    for (final c in secciones) {
      if (_cubre(c, seccion)) return true;
    }
    return false;
  }
}

/// ¿[capitulo] incluye a [seccion]? 4.1 incluye 4.1.1 y 4.1.5B, pero 4.1 no
/// incluye 4.10 (Victor, 2026-12-09).
bool _cubre(String capitulo, String seccion) {
  if (capitulo.isEmpty || seccion.isEmpty) return false;
  if (seccion == capitulo) return true;
  if (seccion.startsWith('$capitulo.')) return true;
  if (!seccion.startsWith(capitulo)) return false;
  return RegExp(r'^[A-Za-z]+$').hasMatch(seccion.substring(capitulo.length));
}

/// Capítulos propios de cada rol (los del reglamento de pista plana). Si un
/// rol no está acá (el catálogo de la liga se puede editar), usa los capítulos
/// generales (Victor, 2026-12-09).
const _capitulosPorRol = <String, List<String>>{
  'jammer': [
    '2.2.1',
    '2.2.2',
    '2.2.4',
    '3.1',
    '3.2',
    '3.3',
    '3.4',
    '4.4.2',
    '4.4.3',
  ],
  'pivot': ['2.2.3', '2.2.6', '2.3', '2.4.1', '2.4.2', '4.2.1', '4.2.2'],
  'blocker': ['2.4.1', '2.4.2', '4.1.1', '4.1.2', '4.2.1', '4.2.2'],
  'bench': ['1.3', '1.3.1', '2.2.6', '4.4.1', '4.4.4', '4.5'],
  'coach': ['1.1', '1.3', '1.5', '2.3', '2.4.1', '2.4.2', '4.5', '5.3'],
  'so': ['4.1.1', '4.1.2', '4.1.3', '4.2.1', '4.2.3', '4.3', '4.5', '5.4'],
  'nso': ['1.4', '3.5', '4.5', '5.1', '5.2', '5.4'],
};

/// Capítulos generales: las secciones de segundo nivel de las reglas (las de
/// arriba solo agrupan, así no se cuenta dos veces el mismo capítulo) (Victor, 2026-12-09).
List<String> _capitulosGenerales(Reglamento r) {
  final nivel2 = [
    for (final s in r.seccionesDe('reglas'))
      if (s.num.isNotEmpty && s.nivel == 2) s.num,
  ];
  if (nivel2.isNotEmpty) return nivel2;
  final nivel1 = [
    for (final s in r.seccionesDe('reglas'))
      if (s.num.isNotEmpty && s.nivel <= 1) s.num,
  ];
  return nivel1.isNotEmpty
      ? nivel1
      : [
          for (final s in r.seccionesDe('reglas'))
            if (s.num.isNotEmpty) s.num,
        ];
}

/// Cuántos escenarios cubre una lista de capítulos (Victor, 2026-12-09).
int _escenariosDe(Reglamento r, List<String> capitulos) {
  var total = 0;
  for (final c in r.casos) {
    if (capitulos.any((cap) => _cubre(cap, c.seccion))) total++;
  }
  return total;
}

PlanRol? _armarPlan(
  String clave,
  String nombre,
  List<String> capitulos,
  Reglamento r,
) {
  final existen = [
    for (final c in capitulos)
      if (r.secciones['reglas:$c'] != null) c,
  ];
  if (existen.isEmpty) return null;
  // Un acierto cada dos escenarios del plan, entre 3 y 12: llegar al 100 no
  // depende de contestar cientos de veces lo mismo (Victor, 2026-12-09).
  final meta = (_escenariosDe(r, existen) / 2).round().clamp(3, 12);
  return PlanRol(clave, nombre, List.unmodifiable(existen), meta);
}

/// Las barras que ve una persona: una por rol de su ficha; si no tiene roles,
/// una sola barra general. Sin repetir roles (Victor, 2026-12-09).
List<PlanRol> planesPara(Reglamento r, List<String> roles) {
  final limpios = <String>[];
  for (final rol in roles) {
    final n = rol.trim();
    if (n.isEmpty) continue;
    if (limpios.any((x) => x.toLowerCase() == n.toLowerCase())) continue;
    limpios.add(n);
  }
  if (limpios.isEmpty) {
    final general = _armarPlan(
      'general',
      'Reglamento',
      _capitulosGenerales(r),
      r,
    );
    return [?general];
  }
  final planes = <PlanRol>[];
  for (final rol in limpios) {
    final clave = rol.toLowerCase();
    final capitulos = _capitulosPorRol[clave] ?? _capitulosGenerales(r);
    final plan = _armarPlan(clave, rol, capitulos, r);
    if (plan != null) planes.add(plan);
  }
  return planes;
}

/// Los escenarios del libro de casos que sirven para un plan (para el repaso) (Victor, 2026-12-09).
List<Caso> casosDelPlan(Reglamento r, PlanRol plan) => [
  for (final c in r.casos)
    if (plan.cubre(c.seccion)) c,
];

/// Una respuesta del modo «Ponte a prueba» (Victor, 2026-12-09).
class RespuestaPrueba {
  const RespuestaPrueba(this.seccion, this.acierto, this.fecha);
  final String seccion;
  final bool acierto;
  final DateTime fecha;

  Map<String, dynamic> aJson() => {
    'seccion': seccion,
    'acierto': acierto,
    'fecha': Fechas.iso(fecha),
  };

  static RespuestaPrueba? desdeJson(Object? m) {
    if (m is! Map) return null;
    final fecha = Fechas.desdeIso(m['fecha']);
    if (fecha == null) return null;
    return RespuestaPrueba(
      '${m['seccion'] ?? ''}',
      m['acierto'] == true,
      fecha,
    );
  }
}

/// Lo guardado de un rol (Victor, 2026-12-09).
class AvanceRol {
  AvanceRol({
    Set<String>? leidos,
    List<RespuestaPrueba>? pruebas,
    this.completadoEn,
    this.ultimoRepaso,
  }) : leidos = leidos ?? <String>{},
       pruebas = pruebas ?? <RespuestaPrueba>[];

  /// Números de sección que la persona marcó como leídos (Victor, 2026-12-09).
  final Set<String> leidos;

  /// Respuestas de «Ponte a prueba» que caen en los capítulos de este rol (Victor, 2026-12-09).
  final List<RespuestaPrueba> pruebas;

  /// Día en que la barra llegó al 100 % (para la insignia y el repaso) (Victor, 2026-12-09).
  DateTime? completadoEn;

  /// Último repaso hecho después de completar la barra (Victor, 2026-12-09).
  DateTime? ultimoRepaso;

  Map<String, dynamic> aJson() => {
    'leidos': [...leidos]..sort(),
    'pruebas': [for (final p in pruebas) p.aJson()],
    if (completadoEn != null) 'completadoEn': Fechas.iso(completadoEn!),
    if (ultimoRepaso != null) 'ultimoRepaso': Fechas.iso(ultimoRepaso!),
  };
}

/// Todo el avance de una persona (lo que se guarda en un solo texto JSON) (Victor, 2026-12-09).
class AvanceReglamento {
  AvanceReglamento({this.modo = false, Map<String, AvanceRol>? roles})
    : roles = roles ?? <String, AvanceRol>{};

  /// Modo de recordatorios: lo activa la propia persona (opt-in) (Victor, 2026-12-09).
  bool modo;

  final Map<String, AvanceRol> roles;

  AvanceRol rol(String clave) => roles.putIfAbsent(clave, () => AvanceRol());

  static AvanceReglamento desdeJson(String texto) {
    try {
      final j = jsonDecode(texto);
      if (j is! Map) return AvanceReglamento();
      final roles = <String, AvanceRol>{};
      final guardados = j['roles'];
      if (guardados is Map) {
        for (final e in guardados.entries) {
          final m = e.value;
          if (m is! Map) continue;
          roles['${e.key}'] = AvanceRol(
            leidos: {for (final l in (m['leidos'] as List? ?? const [])) '$l'},
            pruebas: [
              for (final x in (m['pruebas'] as List? ?? const [])) ?RespuestaPrueba.desdeJson(x),
            ],
            completadoEn: Fechas.desdeIso(m['completadoEn']),
            ultimoRepaso: Fechas.desdeIso(m['ultimoRepaso']),
          );
        }
      }
      return AvanceReglamento(modo: j['modo'] == true, roles: roles);
    } catch (_) {
      return AvanceReglamento();
    }
  }

  Map<String, dynamic> aJson() => {
    'version': 1,
    'modo': modo,
    'roles': {for (final e in roles.entries) e.key: e.value.aJson()},
  };
}

/// Cómo va una barra. Mitad por lecturas y mitad por pruebas: se llega al
/// 100 % solo cuando están completas las dos (Victor, 2026-12-09).
class ProgresoRol {
  ProgresoRol({
    required this.plan,
    required this.seccionesLeidas,
    required this.aciertos,
    required this.intentos,
    this.completadoEn,
    this.ultimoRepaso,
  });

  final PlanRol plan;
  final Set<String> seccionesLeidas;
  final int aciertos;
  final int intentos;
  final DateTime? completadoEn;
  final DateTime? ultimoRepaso;

  late final List<String> _pendientes = [
    for (final c in plan.secciones)
      if (!_capituloLeido(c)) c,
  ];

  bool _capituloLeido(String capitulo) {
    for (final l in seccionesLeidas) {
      if (_cubre(capitulo, l)) return true;
    }
    return false;
  }

  int get totalCapitulos => plan.secciones.length;
  int get leidos => totalCapitulos - _pendientes.length;
  List<String> get capitulosPendientes => _pendientes;
  int get faltanCapitulos => _pendientes.length;
  int get faltanAciertos => max(0, plan.metaAciertos - aciertos);

  double get parteLecturas => totalCapitulos == 0 ? 0 : leidos / totalCapitulos;
  double get partePruebas =>
      plan.metaAciertos == 0 ? 1 : min(1, aciertos / plan.metaAciertos);

  int get porcentaje => ((parteLecturas + partePruebas) * 50).round();
  bool get completo => porcentaje >= 100;

  /// Días desde el último repaso (o desde que completó, si nunca repasó) (Victor, 2026-12-09).
  int diasSinRepaso(DateTime hoy) =>
      Fechas.diasEntre(ultimoRepaso ?? completadoEn ?? hoy, hoy);

  /// «2 de 9 capítulos · 3 de 12 aciertos», el detalle bajo la barra (Victor, 2026-12-09).
  String get detalle =>
      '$leidos de $totalCapitulos capítulos · $aciertos de ${plan.metaAciertos} aciertos';
}

/// Porcentaje total: el promedio de las barras que ve la persona (Victor, 2026-12-09).
int porcentajeTotal(List<ProgresoRol> progresos) {
  if (progresos.isEmpty) return 0;
  final suma = progresos.fold<int>(0, (a, b) => a + b.porcentaje);
  return (suma / progresos.length).round();
}

/// Cálculo de una barra a partir de lo guardado (sin tocar el teléfono: se
/// puede probar solo) (Victor, 2026-12-09).
abstract final class CalculoReglamento {
  static ProgresoRol calcular(PlanRol plan, AvanceRol? avance) {
    final leidas = avance?.leidos ?? const <String>{};
    final pruebas = avance?.pruebas ?? const <RespuestaPrueba>[];
    var aciertos = 0;
    var intentos = 0;
    for (final p in pruebas) {
      if (!plan.cubre(p.seccion)) continue;
      intentos++;
      if (p.acierto) aciertos++;
    }
    return ProgresoRol(
      plan: plan,
      seccionesLeidas: leidas,
      aciertos: aciertos,
      intentos: intentos,
      completadoEn: avance?.completadoEn,
      ultimoRepaso: avance?.ultimoRepaso,
    );
  }
}

/// Qué conviene hacer ahora (solo con el modo activo) (Victor, 2026-12-09).
enum PasoSiguienteTipo { leer, prueba, repasar }

class PasoSiguiente {
  const PasoSiguiente(
    this.tipo,
    this.progreso, {
    this.capitulo,
    this.repasoPendiente = false,
  });
  final PasoSiguienteTipo tipo;
  final ProgresoRol progreso;

  /// Capítulo por leer cuando [tipo] es [PasoSiguienteTipo.leer] (Victor, 2026-12-09).
  final String? capitulo;

  /// El repaso ya toca (pasaron dos semanas o más desde la última vez) (Victor, 2026-12-09).
  final bool repasoPendiente;
}

/// Primero lo que falta leer de la barra más atrasada, después la prueba y,
/// cuando todo está completo, el repaso periódico (Victor, 2026-12-09).
PasoSiguiente? siguientePaso(List<ProgresoRol> progresos, {DateTime? hoy}) {
  if (progresos.isEmpty) return null;
  final pendientes = [
    for (final x in progresos)
      if (x.capitulosPendientes.isNotEmpty) x,
  ]..sort((a, b) => a.porcentaje.compareTo(b.porcentaje));
  if (pendientes.isNotEmpty) {
    final x = pendientes.first;
    return PasoSiguiente(
      PasoSiguienteTipo.leer,
      x,
      capitulo: x.capitulosPendientes.first,
    );
  }
  final porProbar = [
    for (final x in progresos)
      if (!x.completo) x,
  ]..sort((a, b) => a.porcentaje.compareTo(b.porcentaje));
  if (porProbar.isNotEmpty) {
    return PasoSiguiente(PasoSiguienteTipo.prueba, porProbar.first);
  }

  final h = hoy ?? Fechas.hoy();
  final completos = [...progresos]
    ..sort((a, b) => b.diasSinRepaso(h).compareTo(a.diasSinRepaso(h)));
  final x = completos.first;
  return PasoSiguiente(
    PasoSiguienteTipo.repasar,
    x,
    repasoPendiente: x.diasSinRepaso(h) >= 14,
  );
}

/// Guarda y lee el avance del teléfono. Se usa uno solo para toda la app (Victor, 2026-12-09).
class ReglamentoProgresoServicio extends ChangeNotifier {
  ReglamentoProgresoServicio._();
  static final instancia = ReglamentoProgresoServicio._();

  static const _prefijo = 'reglamento.avance.';

  /// Tope de respuestas guardadas por rol (las más viejas se van solas) (Victor, 2026-12-09).
  static const _topePruebas = 600;

  AvanceReglamento? avance;
  String? _usuario;

  bool get cargado => avance != null;

  String _clave(String usuario) => '$_prefijo${usuario.trim().toLowerCase()}';

  Future<AvanceReglamento> cargar(String usuario) async {
    final u = usuario.trim().toLowerCase();
    if (avance != null && _usuario == u) return avance!;
    final prefs = await SharedPreferences.getInstance();
    final guardado = prefs.getString(_clave(u));
    avance = guardado == null
        ? AvanceReglamento()
        : AvanceReglamento.desdeJson(guardado);
    _usuario = u;
    notifyListeners();
    return avance!;
  }

  Future<void> _guardar() async {
    final a = avance;
    final u = _usuario;
    if (a == null || u == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave(u), jsonEncode(a.aJson()));
  }

  /// Activa o desactiva el modo de recordatorios. Devuelve cómo quedó (Victor, 2026-12-09).
  Future<bool> alternarModo(String usuario, {bool? activo}) async {
    final a = await cargar(usuario);
    a.modo = activo ?? !a.modo;
    notifyListeners();
    await _guardar();
    return a.modo;
  }

  /// Marca o desmarca un capítulo en las barras de [planes]. Devuelve los
  /// nombres de los roles que quedaron completos con este cambio (Victor, 2026-12-09).
  Future<List<String>> marcarLeido({
    required String usuario,
    required List<PlanRol> planes,
    required String seccion,
    required bool leido,
  }) async {
    final a = await cargar(usuario);
    final completados = <String>[];
    for (final plan in planes) {
      final rol = a.rol(plan.clave);
      leido ? rol.leidos.add(seccion) : rol.leidos.remove(seccion);
      _revisar(plan, rol, completados);
    }
    notifyListeners();
    await _guardar();
    return completados;
  }

  /// Suma una respuesta de «Ponte a prueba» a las barras de [planes] que
  /// cubren su capítulo. Devuelve los roles completados con esta respuesta (Victor, 2026-12-09).
  Future<List<String>> registrarRespuesta({
    required String usuario,
    required List<PlanRol> planes,
    required String seccion,
    required bool acierto,
  }) async {
    final a = await cargar(usuario);
    final completados = <String>[];
    for (final plan in planes) {
      if (!plan.cubre(seccion)) continue;
      final rol = a.rol(plan.clave);
      rol.pruebas.add(RespuestaPrueba(seccion, acierto, Fechas.hoy()));
      if (rol.pruebas.length > _topePruebas) {
        rol.pruebas.removeRange(0, rol.pruebas.length - _topePruebas);
      }
      _revisar(plan, rol, completados);
    }
    notifyListeners();
    await _guardar();
    return completados;
  }

  /// El repaso de una barra completa quedó hecho: corre la fecha del próximo (Victor, 2026-12-09).
  Future<void> marcarRepaso(String usuario, String claveRol) async {
    final a = await cargar(usuario);
    a.rol(claveRol).ultimoRepaso = Fechas.hoy();
    notifyListeners();
    await _guardar();
  }

  void _revisar(PlanRol plan, AvanceRol rol, List<String> completados) {
    final p = CalculoReglamento.calcular(plan, rol);
    if (p.completo) {
      if (rol.completadoEn == null) {
        rol.completadoEn = Fechas.hoy();
        completados.add(plan.nombre);
      }
    } else if (rol.completadoEn != null) {
      // Volvió a quedar debajo del 100 %: el logro se vuelve a ganar (Victor, 2026-12-09).
      rol.completadoEn = null;
    }
  }
}
