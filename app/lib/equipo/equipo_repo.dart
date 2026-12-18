import 'dart:async';
import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show BuildContext, precacheImage;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api.dart';
import '../core/fechas.dart';
import '../sesion/sesion.dart';
import 'equipo_modelos.dart';

/// Datos de Equipo (getEquipo + favoritos), compartidos por la pestaña
/// Equipo y por el detalle de un evento (tocar un avatar abre la ficha).
/// Nombre visible de un rol. 'Coach' se guarda así en la base pero se muestra
/// como Entrenadorx (Victor, 2026-11-26).
/// Nombre visible de un rol (Victor, 2026-11-28: el rol se llama Coach).
String nombreRol(String r) => r;

/// Estado de la cuota de un mes y la guía para elegir bien en "No paga un mes"
/// (Victor, 2026-12-17). `estado`: 'pagado' | 'no_paga' | 'en_revision' | ''.
/// `guia`: '' (sin datos) | 'no_asistio' | 'gracia' | 'debe'.
class MesCuota {
  const MesCuota({this.estado = '', this.guia = ''});
  final String estado;
  final String guia;
}

class EquipoRepo extends ChangeNotifier {
  EquipoRepo._(this.sesion) : _usuario = sesion.nombre;
  final Sesion sesion;
  final String? _usuario;

  static EquipoRepo? _instancia;
  static EquipoRepo de(Sesion s) {
    // Otra persona en el mismo navegador: nada de lo de la anterior queda en memoria.
    if (_instancia == null || !identical(_instancia!.sesion, s) || _instancia!._usuario != s.nombre) _instancia = EquipoRepo._(s);
    return _instancia!;
  }

  static const _prefFavoritos = 'equipo.favoritos';

  List<Integrante>? personas;
  Set<String> favoritos = {};
  String? error;
  bool _cargando = false;
  bool get cargando => _cargando;

  // ─── Filtro por rol (web `_eqFiltroRoles`) ─────────────────────────────
  // El período de las stats ya no filtra la home: se elige por persona en su
  // ficha (`enMes`, Victor 2026-11-07).

  /// Roles elegidos; filtran la lista sin ir al servidor.
  final Set<String> filtroRoles = {};

  /// Catálogo de roles de la liga (editable por Pivots, Victor 2026-11-12).
  /// Hasta que llega del servidor, los de roller derby.
  List<String> roles = const ['Jammer', 'Pivot', 'Blocker', 'Bench', 'Coach', 'SO', 'NSO'];

  /// Cuántas personas tienen cada rol.
  Map<String, int> rolesEnUso = const {};

  /// Para filtrar Equipo: solo el catálogo. Quien no tiene rol simplemente
  /// no lleva etiqueta (Victor, 2026-11-13: sin "No definido").
  List<String> get rolesCatalogo => roles;

  Future<void> cargarRoles() async {
    try {
      final r = await _api.get('getRolesEquipo', {});
      roles = [for (final x in (r['roles'] as List? ?? const [])) '$x'];
      rolesEnUso = {for (final e in ((r['enUso'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()};
      notifyListeners();
    } catch (_) {}
  }

  /// crear (nombre), renombrar (nombre → nuevo), borrar (nombre), ordenar (lista).
  /// Devuelve el error, o null si salió bien.
  Future<String?> cambiarRol(String accion, {String? nombre, String? nuevo, List<String>? lista}) async {
    try {
      final r = await _api.post('adminRolesEquipo', {'adminToken': sesion.adminToken, 'accion': accion, 'nombre': ?nombre, 'nuevo': ?nuevo, 'roles': ?lista});
      if (r['exito'] != true) return '${r['error'] ?? 'No se pudo guardar.'}';
      roles = [for (final x in (r['roles'] as List? ?? const [])) '$x'];
      notifyListeners();
      await cargar(forzar: true); // también trae el catálogo y los conteos
      return null;
    } catch (_) {
      return 'No se pudo guardar. Revisa tu conexión.';
    }
  }

  bool get hayFiltros => filtroRoles.isNotEmpty;

  bool pasaRoles(Integrante p) {
    if (filtroRoles.isEmpty) return true;
    return p.roles.any(filtroRoles.contains);
  }

  void alternarRol(String r) {
    filtroRoles.contains(r) ? filtroRoles.remove(r) : filtroRoles.add(r);
    notifyListeners();
  }

  void limpiarFiltros() {
    filtroRoles.clear();
    notifyListeners();
  }

  /// Stats de una persona en otro mes (la ficha). El mes actual sale de la
  /// lista ya cargada; los demás se piden una vez y quedan en memoria.
  final Map<String, Future<List<Integrante>>> _porMes = {};

  static Map<String, String> paramsMes(DateTime m) => {'mesDesde': '${m.month}', 'anioDesde': '${m.year}', 'mesHasta': '${m.month}', 'anioHasta': '${m.year}'};

  Future<Integrante?> enMes(String username, DateTime mes) {
    final hoy = Fechas.hoy();
    if (mes.year == hoy.year && mes.month == hoy.month) return Future.value(persona(username));
    final clave = '${mes.year}-${mes.month}';
    final f = _porMes[clave] ??= _api.get('getEquipo', {if (esAdmin) 'adminToken': sesion.adminToken, ...paramsMes(mes)}).then((r) {
      return [
        for (final m in (r['personas'] as List? ?? const []))
          if (m is Map<String, dynamic>) Integrante(m),
      ];
    });
    return f
        .then((l) {
          final u = username.toLowerCase();
          return l.where((x) => x.username.toLowerCase() == u).firstOrNull;
        })
        .catchError((Object e) {
          _porMes.remove(clave);
          throw e;
        });
  }

  bool get esAdmin => sesion.esAdmin && sesion.adminToken != null;
  Api get _api => sesion.api;

  Integrante? persona(String username) {
    final u = username.trim().toLowerCase();
    for (final p in personas ?? const <Integrante>[]) {
      if (p.username.toLowerCase() == u) return p;
    }
    return null;
  }

  bool esYo(Integrante p) => p.username.toLowerCase() == (sesion.nombre ?? '').toLowerCase();

  /// Equipos de la liga con sus requisitos y su logo (`getEquipoPublico`).
  /// Vive en el repo (Victor, 2026-12-10): así los logos se precargan junto con
  /// las fotos al iniciar sesión y el selector de Liga abre con los equipos ya
  /// puestos, sin pedirlos al entrar.
  Map<String, Map<String, dynamic>> tiers = {};

  /// Cuándo terminó la última carga buena de [personas] (Victor, 2026-12-10).
  DateTime? cargadoEn;

  /// Si lo cargado ya tiene un rato y conviene refrescarlo al abrir Liga
  /// (Victor, 2026-12-10): con datos frescos no se vuelve a pedir, así no se
  /// ve ninguna carga progresiva al entrar.
  bool get necesitaRefresco => cargadoEn == null || DateTime.now().difference(cargadoEn!) > const Duration(minutes: 2);

  /// Una sola carga a la vez: el inicio de sesión y Liga pueden pedirla a la
  /// vez y las dos esperan la misma respuesta (Victor, 2026-12-10).
  Future<void>? _enCurso;

  Future<void> cargar({bool forzar = false}) {
    if (personas != null && !forzar) return Future.value();
    return _enCurso ??= _cargarTodo().whenComplete(() => _enCurso = null);
  }

  Future<void> _cargarTodo() async {
    _cargando = true;
    if (personas != null) scheduleMicrotask(notifyListeners); // barra de carga al recargar
    _porMes.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      favoritos = (prefs.getStringList(_prefFavoritos) ?? const []).toSet();
      final rolesF = cargarRoles();
      final tiersF = cargarEquipos();
      final r = await _api.get('getEquipo', {if (esAdmin) 'adminToken': sesion.adminToken});
      await Future.wait([rolesF, tiersF]);
      personas = [
        for (final m in (r['personas'] as List? ?? const []))
          if (m is Map<String, dynamic>) Integrante(m),
      ];
      cargadoEn = DateTime.now();
      error = null;
    } catch (e) {
      error = 'No se pudo cargar el equipo. Revisa tu conexión.';
    } finally {
      _cargando = false;
      notifyListeners();
    }
  }

  /// Equipos y sus logos (Victor, 2026-12-10). Si falla no tumba la carga de
  /// personas: los equipos se siguen armando con las categorías de la lista.
  Future<void> cargarEquipos() async {
    try {
      final r = await _api.get('getEquipoPublico');
      tiers = {
        for (final t in (r['tiers'] as List? ?? const []))
          if (t is Map<String, dynamic>) '${t['nombre']}': t,
      };
    } catch (_) {}
  }

  /// Códigos de invitación de los equipos, solo para Pivots (Victor,
  /// 2026-12-17). Se piden con `getTiers` la primera vez que hacen falta y
  /// quedan en memoria durante la sesión.
  final Map<String, String> _codigosInvitacion = {};
  Future<void>? _codigosEnCurso;

  Future<void> cargarCodigosInvitacion({bool forzar = false}) {
    if (!esAdmin) return Future.value();
    if (!forzar && _codigosInvitacion.isNotEmpty) return Future.value();
    return _codigosEnCurso ??= () async {
      try {
        final r = await _api.get('getTiers', {'adminToken': sesion.adminToken});
        _codigosInvitacion
          ..clear()
          ..addAll({
            for (final t in (r['tiers'] as List? ?? const []))
              if (t is Map) '${t['nombre'] ?? ''}': '${t['codigo_invitacion'] ?? ''}',
          });
      } catch (_) {
        // La próxima vez que se pida se reintenta.
      } finally {
        _codigosEnCurso = null;
      }
    }();
  }

  /// Enlace para invitar a un equipo (Victor, 2026-12-17). Solo los Pivots lo
  /// tienen, con el código que trae `getTiers`. Null si falta el código o si
  /// quien mira no es Pivot.
  String? codigoInvitacionEquipo(String nombre) {
    if (!esAdmin) return null;
    final codigo = (_codigosInvitacion[nombre] ?? '').trim();
    return codigo.isEmpty ? null : codigo;
  }

  String? enlaceInvitacionEquipo(String nombre) {
    if (!esAdmin) return null;
    final codigo = (_codigosInvitacion[nombre] ?? '').trim();
    if (codigo.isEmpty) return null;
    return '${ApiConfig.webAppUrl}/inscripcion/?equipo=$codigo';
  }

  /// Deja en caché las fotos de las personas y los logos de los equipos para
  /// que no aparezcan en gris ni un instante al abrir Liga (Victor,
  /// 2026-12-10). Se llama al cargar el repo, en el inicio de sesión, nunca al
  /// entrar a Liga. Fotos y logos usan `cached_network_image` (guardado en el
  /// teléfono, se ven sin conexión: Victor, 2026-12-11).
  Future<void> precargarImagenes(BuildContext context) async {
    final fotos = <String>{
      for (final p in personas ?? const <Integrante>[])
        if (p.foto.trim().isNotEmpty) p.foto.trim(),
    };
    final logos = <String>{
      for (final t in tiers.values)
        if ('${t['logo'] ?? ''}'.trim().isNotEmpty) '${t['logo']}'.trim(),
    };
    if ((fotos.isEmpty && logos.isEmpty) || !context.mounted) return;
    await Future.wait([
      for (final u in fotos) precacheImage(CachedNetworkImageProvider(u), context, onError: (_, _) {}),
      for (final u in logos) precacheImage(CachedNetworkImageProvider(u), context, onError: (_, _) {}),
    ]);
  }

  Future<void> alternarFavorito(String username) async {
    favoritos.contains(username) ? favoritos.remove(username) : favoritos.add(username);
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefFavoritos, favoritos.toList());
  }

  /// Ficha de emergencia (solo admins; nunca se guarda).
  /// Solo pruebas: ficha de emergencia sin servidor.
  @visibleForTesting
  Map<String, dynamic>? fichaPrueba;

  Future<(String, Map<String, dynamic>)> fichaEmergencia(String username) async {
    if (fichaPrueba != null) return ('EC', fichaPrueba!);
    final r = await _api.post('adminFichaEmergencia', {'adminToken': sesion.adminToken, 'username': username});
    if (r['exito'] != true) throw ApiException('${r['error'] ?? 'No se pudo abrir la ficha.'}');
    return ('${r['paisEquipo'] ?? 'EC'}', Map<String, dynamic>.from(r['ficha'] as Map));
  }

  Future<List<Map<String, dynamic>>> desglose(String username, String concepto, {DateTime? mes}) async {
    final r = await _api.get('getDesglosePuntos', {'nombreUsuario': username, 'concepto': concepto, if (mes != null) ...paramsMes(mes)});
    return [
      for (final f in (r['filas'] as List? ?? const []))
        if (f is Map<String, dynamic>) f,
    ];
  }

  // ─── Admin ───────────────────────────────────────────────────────────

  Future<void> _admin(String action, Map<String, Object?> params) async {
    final r = await _api.post(action, {'adminToken': sesion.adminToken, ...params});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo guardar.'}');
    await cargar(forzar: true);
  }

  /// 'auto', 'quinde' o 'mirlxs' (web `_eqCambiarTier()`).
  Future<void> cambiarTier(Integrante p, String modo, {String? equipo}) =>
      _admin('adminSetTierModo', {'nombre': p.username, 'tierModo': modo, if (equipo != null && equipo.isNotEmpty) 'equipo': equipo});
  Future<void> cambiarPagaCuota(Integrante p, bool paga) => _admin('adminSetExentaCuota', {'nombre': p.username, 'valor': !paga});

  /// Recibe o no fondos de viaje (Victor, 2026-12-10).
  Future<void> cambiarFondosViaje(Integrante p, bool recibe) => _admin('adminFondosViajePersona', {'nombre': p.username, 'recibe': recibe});

  /// Cupón manual: 10, 15, 25, 50 o 100 % para su próximo pago (0 = quitar).
  Future<void> cuponDescuento(Integrante p, int pct) => _admin('adminCuponDescuento', {'nombre': p.username, 'pct': pct});
  Future<void> cambiarAdmin(Integrante p, bool admin) =>
      _admin(admin ? 'adminAgregarAdmin' : 'adminQuitarAdmin', {'email': p.email, if (admin) 'nombre': p.username});
  Future<void> cambiarEstado(Integrante p, String estado) => _admin('adminSetEstadoMiembro', {'nombre': p.username, 'estadoMiembro': estado});
  Future<void> cambiarPersonalLiga(Integrante p, bool si) => _admin('adminPersonalLiga', {'accion': 'cambiar', 'nombre': p.username, 'personal': si});

  /// Nombrar o quitar del equipo técnico desde la ficha (Victor, 2026-12-09):
  /// usa la misma acción que Liga › Equipo técnico.
  Future<void> cambiarTecnico(Integrante p, bool si) => _admin('adminCoaches', {
    'accion': si ? 'nombrar' : 'quitar',
    'username': p.username,
    'equipos': si && p.categoria.isNotEmpty ? '["${p.categoria}"]' : '[]',
  });

  /// Archivar responde al instante (QA Victor, 2026-12-04): sale de la lista
  /// antes de que conteste el servidor; si falla, vuelve.
  Future<void> archivar(Integrante p) async {
    final antes = personas;
    if (antes != null) {
      personas = antes.where((x) => x.username != p.username).toList();
      notifyListeners();
    }
    try {
      final r = await _api.post('adminEliminarUsuario', {'adminToken': sesion.adminToken, 'nombre': p.username});
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo archivar.'}');
      unawaited(cargar(forzar: true));
    } catch (e) {
      personas = antes;
      notifyListeners();
      rethrow;
    }
  }

  /// Pago de cuota registrado a mano (efectivo, De Una o banco).
  /// Clases para registrar un pago a mano (con si debe, está pagada o pendiente),
  /// precios de su equipo y su saldo (Victor, 2026-11-21).
  Future<Map<String, dynamic>> clasesParaPago(Integrante p) async {
    final r = await _api.get('adminClasesParaPago', {'adminToken': sesion.adminToken, 'nombre': p.username});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudieron cargar las clases.'}');
    return r;
  }

  /// Estado y guía de la cuota por mes ('AAAA-MM' → [MesCuota]), para
  /// "No paga un mes" (Victor, 2026-12-17).
  Future<Map<String, MesCuota>> mesesCuotaDetalle(Integrante p) async {
    final r = await _api.get('adminMesesCuota', {'adminToken': sesion.adminToken, 'nombre': p.username});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo cargar.'}');
    return {
      for (final x in (r['meses'] as List? ?? const []))
        if (x is Map) '${x['mes']}': MesCuota(estado: '${x['estado'] ?? ''}', guia: '${x['guia'] ?? ''}'),
    };
  }

  /// Estado de la cuota por mes ('AAAA-MM' → 'pagado' | 'no_paga' | 'en_revision' | '').
  Future<Map<String, String>> mesesCuota(Integrante p) async => {for (final e in (await mesesCuotaDetalle(p)).entries) e.key: e.value.estado};

  /// tipo: 'mensual' (mes), 'clase' (idEvento) o 'saldo' (todo queda a favor).
  Future<void> registrarPago(
    Integrante p, {
    required DateTime mes,
    required double monto,
    required String forma,
    String notas = '',
    String tipo = 'mensual',
    String? idEvento,
    bool anularPendiente = false,
  }) async {
    final r = await _api.post('adminRegistrarPago', {
      'adminToken': sesion.adminToken,
      'datosJson': jsonEncode({
        'nombre': p.username,
        'mes': mes.month,
        'anio': mes.year,
        'monto': monto,
        'formaPago': forma,
        'tipo': tipo,
        'idEvento': ?idEvento,
        'esManual': true,
        'fecha': Fechas.iso(Fechas.hoy()),
        if (notas.trim().isNotEmpty) 'notas': notas.trim(),
        if (anularPendiente) 'anularPendiente': true,
      }),
    });
    if (r['exito'] == false) {
      // Pagos dobles: la persona ya mandó ese pago y está pendiente.
      if (r['pendiente'] is Map) throw PagoPendiente('${r['error'] ?? ''}', '${(r['pendiente'] as Map)['id']}');
      throw ApiException('${r['error'] ?? 'No se pudo guardar.'}');
    }
    await cargar(forzar: true);
  }

  /// "No paga (mes)": excepción manual de ese mes, queda en su historial.
  Future<void> noPagaMes(Integrante p, DateTime mes, {String notas = ''}) => _admin('guardarExcepcionCuota', {
    'idMiembro': p.username,
    'mes': '${mes.year}-${mes.month.toString().padLeft(2, '0')}',
    'tipo': 'exenta',
    if (notas.trim().isNotEmpty) 'notas': notas.trim(),
  });

  Future<double> precioMensual() async {
    final r = await _api.get('getPreciosClases');
    return double.tryParse('${r['precioMensual'] ?? ''}') ?? 0;
  }

  /// Asistencia fuera de la liga (web `_eqRegistrarAsistExterna()`); recalcula puntos.
  /// Clase gratis de bienvenida: darla o quitarla (web "Cupones").
  /// No espera a recargar Equipo: la ficha ya muestra el cambio.
  Future<void> cambiarCupon(Integrante p, bool disponible) async {
    final r = await _api.post('adminToggleCupon', {'adminToken': sesion.adminToken, 'nombre': p.username, 'cuponDisponible': '$disponible'});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo guardar.'}');
    unawaited(cargar(forzar: true));
  }

  /// Asistencias externas de una persona, de la más nueva a la más vieja.
  Future<List<Map<String, dynamic>>> asistenciasExternas(Integrante p) async {
    final r = await _api.post('adminGetAsistenciasExternas', {'adminToken': sesion.adminToken, 'idJugadora': p.username});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudieron cargar.'}');
    return [for (final x in (r['asistencias'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
  }

  Future<void> eliminarAsistenciaExterna(String idEvento) => _admin('adminEliminarAsistenciaExterna', {'idEvento': idEvento});

  /// Personas archivadas por un Pivot (se pueden restaurar).
  Future<List<Map<String, dynamic>>> archivadas() async {
    final l = await _api.getLista('adminGetUsuarios', {'adminToken': sesion.adminToken});
    return [
      for (final x in l)
        if (x is Map && x['eliminado'] == true) Map<String, dynamic>.from(x),
    ]..sort((a, b) => '${a['nombreDerby']}'.toLowerCase().compareTo('${b['nombreDerby']}'.toLowerCase()));
  }

  Future<void> restaurar(String username) => _admin('adminRestaurarUsuario', {'nombre': username});

  /// Borra los datos de una persona archivada; quedan su nombre, pagos y asistencias.
  Future<void> borrarDatos(String username) => _admin('adminBorrarDatosPersona', {'nombre': username});

  Future<void> registrarAsistenciaExterna(Integrante p, DateTime fecha, String lugar) =>
      _admin('adminRegistrarAsistenciaExterna', {'idJugadora': p.username, 'fecha': Fechas.iso(fecha), 'lugar': lugar.trim()});

  /// Marca "De viaje" entre dos fechas (web `_eqGuardarViaje()`). Devuelve un aviso si lo hay.
  Future<String?> marcarViaje(Integrante p, DateTime desde, DateTime hasta) async {
    final r = await _api.post('adminActualizarEstadoViaje', {
      'adminToken': sesion.adminToken,
      'idJugadora': p.username,
      'viaje_desde': Fechas.iso(desde),
      'viaje_hasta': Fechas.iso(hasta),
    });
    if (r['exito'] != true) throw ApiException('${r['error'] ?? 'No se pudo guardar el viaje.'}');
    await cargar(forzar: true);
    return r['aviso'] as String?;
  }

  Future<void> cancelarViaje(Integrante p) => _admin('adminCancelarViaje', {'idJugadora': p.username});
}

/// Ya hay un pago de ese mes o clase mandado por la persona y sin revisar.
class PagoPendiente implements Exception {
  PagoPendiente(this.mensaje, this.idReserva);
  final String mensaje;
  final String idReserva;
}
