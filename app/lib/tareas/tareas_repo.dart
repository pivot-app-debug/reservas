import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/api.dart';
import '../equipo/equipo_repo.dart';
import '../sesion/sesion.dart';
import 'tareas_modelos.dart';

/// Datos de la pestaña Tareas (getTareasApp) y sus acciones.
class TareasRepo extends ChangeNotifier {
  TareasRepo._(this.sesion) : _usuario = sesion.nombre;
  final String? _usuario;
  final Sesion sesion;

  static TareasRepo? _instancia;
  static TareasRepo de(Sesion s) {
    if (_instancia == null || !identical(_instancia!.sesion, s) || _instancia!._usuario != s.nombre) _instancia = TareasRepo._(s);
    return _instancia!;
  }

  Api get _api => sesion.api;

  /// Herramientas de Pivot de Tareas: solo con el área de tareas (QA-035,
  /// 2026-12-11: un Pivot solo de Finanzas veía Crear tarea y el servidor lo
  /// rechazaba al final).
  bool get esAdmin => sesion.tieneArea('tareas');
  String get yo => sesion.nombre ?? '';

  List<MiTarea> mias = [];

  /// Mis tareas aprobadas del último año (para el timeline).
  List<MiTarea> terminadas = [];
  List<Tarea> tablero = [];
  List<Tarea> baul = [];
  int limite = 3;
  int iniciadas = 0;
  double puntosMes = 0;
  ({String nombre, int minPuntos, int minClases})? meta;

  bool cargado = false;
  String? error;
  bool _cargando = false;
  bool get cargando => _cargando;

  Future<void> cargar({bool forzar = false}) async {
    if (_cargando || (cargado && !forzar)) return;
    _cargando = true;
    error = null;
    notifyListeners();
    try {
      final r = await _api.get('getTareasApp');
      List<Map<String, dynamic>> lista(String k) => [
        for (final x in (r[k] as List? ?? const []))
          if (x is Map<String, dynamic>) x,
      ];
      mias = lista('misTareas').map(MiTarea.new).toList()..sort(_porVencimiento);
      terminadas = lista('terminadas').map(MiTarea.new).toList();
      tablero = lista('tablero').map(Tarea.new).toList();
      baul = lista('baul').map(Tarea.new).toList();
      limite = (r['limite'] as num?)?.toInt() ?? 3;
      iniciadas = (r['iniciadas'] as num?)?.toInt() ?? 0;
      puntosMes = (r['puntosMes'] as num?)?.toDouble() ?? 0;
      final m = r['meta'];
      meta = m is Map ? (nombre: '${m['nombre']}', minPuntos: (m['minPuntos'] as num?)?.toInt() ?? 0, minClases: (m['minClases'] as num?)?.toInt() ?? 0) : null;
      cargado = true;
    } catch (e) {
      error = e is ApiException ? e.message : 'No se pudieron cargar las tareas. Revisa tu conexión.';
    } finally {
      _cargando = false;
      notifyListeners();
    }
  }

  /// Lo que vence antes primero; lo que está en revisión al final.
  static int _porVencimiento(MiTarea a, MiTarea b) {
    if (a.enRevision != b.enRevision) return a.enRevision ? 1 : -1;
    final x = a.vence, y = b.vence;
    if (x == null || y == null) return x == null ? (y == null ? 0 : 1) : -1;
    return x.compareTo(y);
  }

  bool get enLimite => iniciadas >= limite;

  /// Ids de las tareas que ya completé y me aprobaron (A2, 2026-12-13).
  Set<String> get idsTerminadas => {for (final m in terminadas) m.tarea.id};

  /// Tareas que puedo tomar: con cupo, que no sean mías y que no haya hecho
  /// ya. El servidor también las excluye (`tomarTarea`, `getTareasApp`), pero
  /// el filtro queda acá para que no se ofrezcan ni con una respuesta vieja
  /// en caché (A2, 2026-12-13).
  static List<Tarea> tareasParaTomar(List<Tarea> tablero, String yo, {Set<String> yaHechas = const {}}) => [
    for (final t in tablero)
      if (t.libres > 0 && !t.tiene(yo) && !yaHechas.contains(t.id)) t,
  ];

  /// Tareas con cupo que no son mías.
  List<Tarea> get disponibles => tareasParaTomar(tablero, yo, yaHechas: idsTerminadas);

  /// Sin cupos y de otras personas.
  List<Tarea> get completas => [
    for (final t in tablero)
      if (t.libres == 0 && !t.tiene(yo)) t,
  ];

  /// Clases de este mes (asistencias reales), desde Equipo.
  int get clasesMes => EquipoRepo.de(sesion).persona(yo)?.asistenciasPeriodo ?? 0;

  /// La categoría pide clases O puntos (lógica "O" de la configuración):
  /// con cualquiera de los dos ya se cumple (Victor, 2026-11-12).
  bool get cumpleMeta {
    final m = meta;
    if (m == null) return true;
    return (m.minClases > 0 && clasesMes >= m.minClases) || (m.minPuntos > 0 && puntosMes >= m.minPuntos);
  }

  /// Puntos que faltan este mes para la meta (0 si ya cumple o no hay meta).
  int get faltan {
    final m = meta;
    if (m == null || cumpleMeta) return 0;
    final f = m.minPuntos - puntosMes;
    return f > 0 ? f.ceil() : 0;
  }

  /// "Sugeridas para ti": si faltan puntos, primero las que alcanzan solas
  /// y después las de más puntos; hasta 3.
  List<Tarea> get sugeridas {
    if (faltan == 0) return const [];
    final l = disponibles.where((t) => t.puntos > 0).toList()
      ..sort((a, b) {
        final aa = a.puntos >= faltan, bb = b.puntos >= faltan;
        if (aa != bb) return aa ? -1 : 1;
        return aa ? a.puntos.compareTo(b.puntos) : b.puntos.compareTo(a.puntos);
      });
    final s = l.take(3).toList();
    // Si serían todas las disponibles, no aportan nada: se ocultan.
    return s.length == disponibles.length ? const [] : s;
  }

  // ─── Acciones de cada persona ───────────────────────────────────────────

  Future<void> _accion(String accion, Map<String, Object?> params, {String error = 'No se pudo completar.'}) async {
    final r = await _api.post(accion, params);
    if (r['exito'] == false) throw ApiException('${r['error'] ?? error}');
    await cargar(forzar: true);
  }

  Future<void> tomar(Tarea t) => _accion('tomarTarea', {'idTarea': t.id});
  Future<void> soltar(Tarea t) => _accion('soltarTarea', {'idTarea': t.id});
  Future<void> rescatar(Tarea t) => _accion('rescatarTarea', {'idTarea': t.id});
  // Se manda también el id de la tarea: si por algún motivo falta el de la
  // asignación, el servidor la busca (Victor, 2026-12-09).
  Future<void> enviar(MiTarea m) => _accion('enviarRevisionTarea', {'idAsignacion': m.idAsignacion, 'idTarea': m.tarea.id});

  /// Pivot finaliza directamente una tarea del tablero (sin ser quien la tiene).
  Future<bool> finalizarDirecto(String idAsignacion) async {
    try {
      await _accion('adminValidarTarea', {..._admin, 'idAsignacion': idAsignacion, 'accion': 'aprobar'}, error: 'No se pudo finalizar la tarea.');
      return true;
    } on ApiException {
      return false;
    }
  }

  Future<void> proponer({required String titulo, required String notas, required String area, required DateTime vence}) =>
      _accion('crearTareaPropia', {'titulo': titulo, 'notas': notas, 'area': area, 'fechaVencimiento': _iso(vence)});

  // ─── Admins ─────────────────────────────────────────────────────────────

  Map<String, Object?> get _admin => {'adminToken': sesion.adminToken};

  /// Crea una tarea única (o recurrente, sin fecha: vence a fin de cada mes).
  Future<void> crear({
    required String titulo,
    required String notas,
    required String area,
    required int puntos,
    required int cupos,
    DateTime? vence,
    bool recurrente = false,
    List<String> asignarA = const [],
    String unidad = 'mes',
    int cadaN = 1,
    DateTime? inicio,
    int? venceEnDias,
  }) {
    final datos = {
      'titulo': titulo,
      'notas': notas,
      'area': area,
      'puntos': puntos,
      'maxAsignados': cupos,
      'creadoPor': yo,
      if (!recurrente) 'fechaVencimiento': vence == null ? null : _iso(vence),
      if (!recurrente && asignarA.isNotEmpty) 'asignarA': asignarA,
      if (recurrente) ...{'unidad': unidad, 'cadaN': cadaN, 'inicio': inicio == null ? null : _iso(inicio), 'venceEnDias': venceEnDias},
    };
    return _accion(recurrente ? 'adminCrearTareaRecurrente' : 'adminCrearTarea', {
      ..._admin,
      'datosJson': jsonEncode(datos),
    }, error: 'No se pudo crear la tarea.');
  }

  /// Edita una tarea; si es recurrente y `siguientes`, también la plantilla.
  Future<void> editar(
    Tarea t, {
    required String titulo,
    required String notas,
    required String area,
    required int puntos,
    required int cupos,
    DateTime? vence,
    bool siguientes = false,
  }) async {
    final datos = {'titulo': titulo, 'notas': notas, 'area': area, 'puntos': puntos, 'maxAsignados': cupos};
    if (siguientes && t.idPlantilla != null) {
      await _accion('adminEditarTareaRecurrente', {..._admin, 'idPlantilla': t.idPlantilla, 'datosJson': jsonEncode(datos)});
      // La fecha es propia de cada período: solo cambia en la de este mes.
      if (vence != null && vence != t.vence) {
        await _accion('adminEditarTarea', {
          ..._admin,
          'idTarea': t.id,
          'datosJson': jsonEncode({'fechaVencimiento': _iso(vence)}),
        });
      }
      return;
    }
    await _accion('adminEditarTarea', {
      ..._admin,
      'idTarea': t.id,
      'datosJson': jsonEncode({...datos, if (vence != null) 'fechaVencimiento': _iso(vence)}),
    });
  }

  Future<void> asignar(Tarea t, List<String> usernames) =>
      _accion('adminEditarAsignacionesTarea', {..._admin, 'idTarea': t.id, 'nombresJson': jsonEncode(usernames)});

  /// Archivar (Victor, 18-12-2026): con [decisiones] el Pivot dice quién la
  /// terminó ('terminada') y quién no ('no'); se aprueba o queda con 0 puntos.
  Future<void> archivar(Tarea t, {Map<String, String>? decisiones}) =>
      _accion('adminArchivarTarea', {..._admin, 'idTarea': t.id, if (decisiones != null) 'decisiones': jsonEncode(decisiones)});

  /// En una archivada: cambia si la persona la terminó o no (Victor, 18-12-2026).
  Future<void> decidirArchivada(String idAsignacion, bool terminada) =>
      _accion('adminDecidirArchivada', {..._admin, 'idAsignacion': idAsignacion, 'terminada': terminada}, error: 'No se pudo guardar.');
  Future<void> eliminar(Tarea t) => _accion('adminEliminarTarea', {..._admin, 'idTarea': t.id});

  Future<void> validar(PersonaTarea p, {required bool aprobar, String nota = ''}) => _accion('adminValidarTarea', {
    ..._admin,
    'idAsignacion': p.idAsignacion,
    'accion': aprobar ? 'aprobar' : 'rechazar',
    if (nota.isNotEmpty) 'notaRechazo': nota,
  });

  /// Quita la aprobación de una tarea ya aprobada: vuelve a revisión y se le
  /// restan esos puntos (corrige un error del Pivot; web "Desvalidar").
  Future<void> quitarAprobacion(PersonaTarea p) => _accion('adminDesvalidarTarea', {..._admin, 'idAsignacion': p.idAsignacion});

  /// Borra una tarea archivada como si nunca hubiera existido: se quitan
  /// los puntos que dio (Victor, 2026-11-15: último recurso).
  Future<void> eliminarArchivada(Object idTarea) => _accion('adminEliminarTareaArchivada', {..._admin, 'idTarea': idTarea});

  /// Edita una tarea archivada (Victor, 2026-12-17). El servidor compensa los
  /// puntos ya acreditados si cambian los puntos; el título, las notas y el
  /// área no tocan puntos. No cambia la fecha ni el estado de la tarea.
  Future<void> editarArchivada(Object idTarea, {required String titulo, required String notas, required String area, required int puntos}) =>
      _accion('adminEditarTarea', {
        ..._admin,
        'idTarea': idTarea,
        'datosJson': jsonEncode({'titulo': titulo, 'notas': notas, 'area': area, 'puntos': puntos}),
      }, error: 'No se pudo editar la tarea.');

  /// Cambia quiénes hicieron una tarea archivada (Victor, 2026-12-17). El
  /// servidor resta lo acreditado a quien sale y lo suma a quien entra; la
  /// tarea sigue archivada.
  Future<void> personasArchivada(Object idTarea, List<String> nombres) =>
      _accion('adminPersonasArchivada', {..._admin, 'idTarea': idTarea, 'nombresJson': jsonEncode(nombres)}, error: 'No se pudieron cambiar las personas.');

  /// Tareas archivadas con quién las hizo.
  Future<List<Map<String, dynamic>>> archivadas() async {
    final l = await _api.getLista('getTareasArchivadas', _admin);
    return [
      for (final x in l)
        if (x is Map) Map<String, dynamic>.from(x),
    ];
  }

  Future<List<Recurrente>> recurrentes() async {
    final r = await _api.get('adminGetTareasRecurrentes', _admin);
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudieron cargar.'}');
    return [
      for (final x in (r['plantillas'] as List? ?? const []))
        if (x is Map<String, dynamic>) Recurrente(x),
    ];
  }

  Future<void> editarPlantilla(Recurrente p, {required String titulo, required String notas, required String area, required int puntos, required int cupos}) =>
      _accion('adminEditarTareaRecurrente', {
        ..._admin,
        'idPlantilla': p.id,
        'datosJson': jsonEncode({'titulo': titulo, 'notas': notas, 'area': area, 'puntos': puntos, 'maxAsignados': cupos}),
      });

  /// Personas fijas de una recurrente (Victor, 2026-11-26).
  Future<void> fijarPersonas(Recurrente p, List<String> personas) => _accion('adminEditarTareaRecurrente', {
    ..._admin,
    'idPlantilla': p.id,
    'datosJson': jsonEncode({'personasFijas': personas}),
  });

  /// 'activa' | 'pausada' | 'terminada'.
  Future<void> estadoPlantilla(String idPlantilla, String estado) =>
      _accion('adminEstadoTareaRecurrente', {..._admin, 'idPlantilla': idPlantilla, 'estado': estado});

  static String _iso(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}
