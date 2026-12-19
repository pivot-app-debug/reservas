import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config_liga.dart';
import '../core/api.dart';
import '../core/cola_offline.dart';
import '../core/fechas.dart';
import '../core/periodos_sin_cobro.dart';
import '../reservas/reservas_repo.dart' show ReservasRepo, TipoReserva;
import '../sesion/sesion.dart';
import 'anticipada.dart';
import 'modelos.dart';
import 'tipos_evento.dart';

/// Modo de edición de un evento recurrente (mismos 3 de la web,
/// `_evAdminEditarEvento()`): solo este, un período o desde este en adelante.
enum AlcanceEdicion { individual, periodo, desdeAqui }

/// Persona del equipo sin respuesta para un evento (solo admins).
class SinRespuesta {
  const SinRespuesta(this.persona);
  final Persona persona;
}

/// Datos de la sección Eventos. Carga por rango (inicio: 30 días atrás y 120
/// adelante) y amplía el rango cuando el calendario pide otro mes.
/// Persona del equipo en la lista de "Tomar asistencia".
class MiembroRoster {
  const MiembroRoster({required this.persona, required this.inactivo});
  final Persona persona;
  final bool inactivo;
}

class EventosRepo extends ChangeNotifier {
  EventosRepo(this.sesion) {
    actual = this;
  }

  /// El de la app (hay uno solo): para abrir Ajustes desde otras pantallas.
  static EventosRepo? actual;

  final Sesion sesion;
  Api get _api => sesion.api;
  late final AnticipadaRepo anticipada = AnticipadaRepo(sesion);

  /// Cambios hechos sin señal, para subir al volver la conexión.
  late final ColaOffline cola = () {
    final c = ColaOffline(_api)..addListener(_alSubirCola);
    // Escrituras de Progreso y fiestas sin señal (2026-12-04).
    _api.encolarSinRed = (accion, params, clave) => c.encolar(accion, params, clave: clave);
    return c;
  }();
  int _subidasVistas = 0;

  /// Mostrando datos guardados en el teléfono (no hubo conexión al cargar).
  bool sinConexion = false;

  /// Al subir la cola: se recargan los eventos para ver lo del servidor.
  void _alSubirCola() {
    if (cola.subidas != _subidasVistas) {
      _subidasVistas = cola.subidas;
      if (!cola.sinConexion) unawaited(cargar(forzar: true));
    }
    notifyListeners();
  }

  static const _prefCache = 'eventos.cache';

  List<Evento> eventos = [];
  List<Cumple> cumples = [];
  List<Temporada> temporadas = [];
  bool cargando = false;
  String? error;
  DateTime? _cargadoEn;
  DateTime? _desde;
  DateTime? _hasta;
  List<Lugar>? _lugares;

  static const diasAtras = 30;
  static const diasAdelante = 120;

  DateTime? get desdeCargado => _desde;

  /// Aniversarios propios de entrada al equipo dentro del rango cargado
  /// (web: `_evComputarAniversariosIngreso()`; no el año de ingreso).
  List<Cumple> get aniversarios {
    final ingreso = Fechas.desdeIso(sesion.datos['fechaIngreso']);
    final d = _desde, h = _hasta;
    if (ingreso == null || d == null || h == null) return const [];
    return [
      for (var y = d.year; y <= h.year; y++)
        if (y > ingreso.year && !DateTime(y, ingreso.month, ingreso.day).isBefore(d) && !DateTime(y, ingreso.month, ingreso.day).isAfter(h))
          Cumple(
            nombre: sesion.nombreMostrar,
            fecha: DateTime(y, ingreso.month, ingreso.day),
            edad: null,
            fotoPerfil: sesion.fotoPerfil,
            aniosEquipo: y - ingreso.year,
          ),
    ];
  }

  DateTime? get hastaCargado => _hasta;

  /// Al cerrar sesión no queda nada de la cuenta anterior: ni en memoria ni
  /// en la copia guardada del teléfono (Victor, 19-12-2026: al entrar con
  /// otra cuenta se veían eventos de la liga anterior).
  Future<void> olvidar() async {
    eventos = [];
    cumples = [];
    temporadas = [];
    error = null;
    _cargadoEn = null;
    _desde = null;
    _hasta = null;
    _lugares = null;
    _queLlevar = null;
    _queLlevarEn = null;
    _cuota = null;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).remove(_prefCache);
    } catch (_) {}
  }

  Future<void> cargar({bool forzar = false}) async {
    if (cargando) return;
    if (!forzar && _cargadoEn != null && DateTime.now().difference(_cargadoEn!) < const Duration(minutes: 2)) return;
    final hoy = Fechas.hoy();
    final desde = _desde ?? hoy.subtract(const Duration(days: diasAtras));
    final hasta = _hasta ?? hoy.add(const Duration(days: diasAdelante));
    if (forzar) _cuota = null;
    _cargarCuota();
    cargarRectificaciones();
    await _traer(desde, hasta, reemplazar: true);
  }

  // ─── Qué llevar (Pivots): equipamiento reservado por evento ───────────

  Future<Map<String, Map<String, String>>>? _queLlevar;
  DateTime? _queLlevarEn;

  /// idEvento → (username en minúsculas → "Patines 38 · Protecciones").
  Future<Map<String, Map<String, String>>> queLlevar() {
    if (_queLlevar != null && _queLlevarEn != null && DateTime.now().difference(_queLlevarEn!) < const Duration(minutes: 2)) return _queLlevar!;
    _queLlevarEn = DateTime.now();
    return _queLlevar = _api
        .getLista('adminGetQueLlevar', {'adminToken': sesion.adminToken})
        .then((l) {
          final out = <String, Map<String, String>>{};
          for (final r in l.whereType<Map<String, dynamic>>()) {
            final pat = '${r['patines'] ?? ''}'.trim(), pro = '${r['protecciones'] ?? ''}'.trim();
            final txt = [if (pat.isNotEmpty && pat != 'No') 'Patines $pat', if (pro.isNotEmpty && pro != 'No') pro == 'Sí' ? 'Protecciones' : pro].join(' · ');
            if (txt.isEmpty) continue;
            (out['${r['idEvento']}'] ??= {})['${r['nombre']}'.toLowerCase()] = txt;
          }
          return out;
        })
        .catchError((_) {
          _queLlevar = null;
          return <String, Map<String, String>>{};
        });
  }

  // ─── Rectificaciones de asistencia (Victor, 2026-11-12) ────────────────

  /// Mi último pedido de revisión por evento: estadoSolicitado, decision
  /// (Pendiente, Aprobada, Rechazada o Descartada a los 7 días) y diasQuedan.
  Map<String, Map<String, dynamic>> rectificaciones = const {};
  int diasRectificacion = 7;

  Future<void> cargarRectificaciones() async {
    try {
      final r = await _api.get('getMisRectificaciones');
      final m = r['porEvento'];
      rectificaciones = m is Map ? {for (final e in m.entries) '${e.key}': Map<String, dynamic>.from(e.value as Map)} : const {};
      diasRectificacion = (r['dias'] as num?)?.toInt() ?? 7;
      notifyListeners();
    } catch (_) {}
  }

  /// Pide a los Pivots corregir mi asistencia: 'A tiempo', 'Tarde' o 'Sin registrar'.
  Future<void> pedirRectificacion(Evento ev, String estado) async {
    final r = await _api.post('solicitarRectificacionAsistencia', {'idEvento': ev.id, 'estadoSolicitado': estado});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo enviar.'}');
    await cargarRectificaciones();
  }

  // ─── ¿Puede responder "¿Vas a ir?"? (mismas reglas que la web) ─────────

  Cuota? _cuota;
  bool _cargandoCuota = false;

  @visibleForTesting
  set cuotaParaPruebas(Cuota c) => _cuota = c;

  /// Reservas, cuotas y créditos de la persona (null mientras carga).
  Cuota? get cuota => _cuota;

  /// Vuelve a pedir reservas y cuota (después de reservar, cancelar o reagendar).
  Future<void> recargarCuota() async {
    _cuota = null;
    await _cargarCuota();
    notifyListeners();
  }

  /// Reserva activa de esta clase (entrenamientos; web: `_evCardEventoHtml()`).
  /// Para cualquier persona: una Mirlxs que sube a Quindes conserva sus clases.
  Map<String, dynamic>? reservaDe(Evento ev) {
    if (ev.tipo != 'Entrenamiento') return null;
    for (final r in _cuota?.reservas ?? const <Map<String, dynamic>>[]) {
      if (r['fecha'] == ev.id && r['estado'] != 'Cancelada' && r['estado'] != 'Crédito usado') return r;
    }
    return null;
  }

  Future<void> _cargarCuota() async {
    if (_cuota != null || _cargandoCuota || !sesion.activa) return;
    _cargandoCuota = true;
    try {
      _cuota = await anticipada.cuota();
      notifyListeners();
    } catch (_) {
      // Sin datos de cuota: no se bloquea a nadie por error de red.
    } finally {
      _cargandoCuota = false;
    }
  }

  String get _modo {
    final c = (sesion.datos['categoria'] ?? '').toString().toLowerCase();
    return c.isEmpty ? 'mirlxs' : c;
  }

  /// Mirlxs con la cuota al día pueden marcar "Asistiré", pero ya no
  /// "No asistiré" en ese evento (web: `_evRsvpBarraHtml()`).
  bool sinNoAsistire(Evento ev) => _modo == 'mirlxs' && ev.miEstado == EstadoRsvp.asistire;

  /// null si puede responder; si no, el motivo para mostrar. Copia de
  /// `_evRsvpBarraHtml()` de la web (mismo orden de reglas).
  String? motivoSinRespuesta(Evento ev) {
    final ini = ev.inicioUtc;
    if (ev.cancelado) return 'Este evento fue cancelado.';
    if (ev.yaEmpezo) return 'El evento ya empezó; la asistencia la toma un Pivot.';
    if (ini != null && DateTime.now().toUtc().isAfter(ini.subtract(const Duration(minutes: 10)))) {
      return 'Faltan menos de 10 minutos: ya no se puede cambiar la respuesta.';
    }
    final d = sesion.datos;
    final c = _cuota;
    final exenta = d['exenta_cuota'] == true || d['exenta_cuota'] == 'true';
    // Sin excepción para Pivots (Victor, 2026-11-26): también pagan.
    if (_modo == 'mirlxs' &&
        ev.tipo == 'Entrenamiento' &&
        !exenta &&
        c != null &&
        ev.fecha.isAfter(Fechas.hoy()) &&
        // Con excepción aprobada o mes sin cobro también puede (Victor, 2026-12-10).
        !c.cubreMes(ev.fecha.month, ev.fecha.year)) {
      return 'Para responder necesitas tener pagado el mes de ${Fechas.mes(ev.fecha)}.';
    }
    // Solo si su equipo reserva por clase (Victor, 2026-12-10): con cuota mensual no hay reserva que hacer.
    if (ev.tipo == 'Entrenamiento' &&
        (d['necesitaPatines'] == 'Sí' || d['necesitaProtecciones'] == 'Sí') &&
        ReservasRepo(sesion).opciones.contains(TipoReserva.clase)) {
      return 'Como usas equipamiento del equipo, tu lugar en los entrenamientos se confirma con la reserva.';
    }
    // Fiestas y festividades no piden la cuota al día para marcar asistencia (Victor, 2026-11-20).
    final festivo = ev.tipo == kTipoSocial || ev.tipo == 'Evento social';
    if (_modo == 'mirlxs' && !festivo && c != null && !c.alDia) return 'Para responder necesitas tener tu cuota al día.';
    if (c != null && c.tieneReserva(ev.id)) return 'Ya tienes una reserva para este evento.';
    return null;
  }

  /// Garantiza que el mes de [dia] esté cargado (navegación por calendario).
  Future<void> asegurarMes(DateTime dia) => asegurarRango(DateTime(dia.year, dia.month, 1), DateTime(dia.year, dia.month + 1, 0));

  Future<void>? _enCurso;
  DateTime? _pendDesde, _pendHasta;

  /// Amplía lo cargado para cubrir [inicio]–[fin]. Si ya hay una carga en
  /// curso, el pedido se junta con los siguientes y se hace una sola carga
  /// al terminar (así deslizar varios meses seguidos no dispara N cargas).
  Future<void> asegurarRango(DateTime inicio, DateTime fin) async {
    if (_desde != null && _hasta != null && !inicio.isBefore(_desde!) && !fin.isAfter(_hasta!)) return;
    if (_enCurso != null) {
      _pendDesde = _pendDesde == null || inicio.isBefore(_pendDesde!) ? inicio : _pendDesde;
      _pendHasta = _pendHasta == null || fin.isAfter(_pendHasta!) ? fin : _pendHasta;
      await _enCurso;
      final d = _pendDesde, h = _pendHasta;
      if (d == null || h == null) return;
      _pendDesde = _pendHasta = null;
      return asegurarRango(d, h);
    }
    final desde = _desde == null || inicio.isBefore(_desde!) ? inicio : _desde!;
    final hasta = _hasta == null || fin.isAfter(_hasta!) ? fin : _hasta!;
    _enCurso = _traer(desde, hasta, reemplazar: true);
    try {
      await _enCurso;
    } finally {
      _enCurso = null;
    }
  }

  Future<void> _traer(DateTime desde, DateTime hasta, {required bool reemplazar}) async {
    cargando = true;
    error = null;
    // Si se llama mientras se arma la pantalla (initState del Calendario),
    // se avisa en el cuadro siguiente: avisar en medio del armado rompe.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => notifyListeners());
    } else {
      notifyListeners();
    }
    try {
      final d = Fechas.iso(desde), h = Fechas.iso(hasta);
      unawaited(cola.cargar());
      final resultados = await Future.wait([
        // adminToken: un Pivot ve los Social o fiesta por aprobar (el servidor filtra la sorpresa).
        _api.get('getEventosRango', {'desde': d, 'hasta': h, 'adminToken': ?sesion.adminToken}),
        _api.get('getCumpleañosRango', {'desde': d, 'hasta': h}).catchError((_) => <String, dynamic>{}),
        _api
            .restGet('temporadas_descanso?select=id,nombre,fecha_inicio,fecha_fin,reglas&fecha_fin=gte.$d&fecha_inicio=lte.$h&order=fecha_inicio.asc')
            .then((l) => <String, dynamic>{'temporadas': l})
            .catchError((_) => <String, dynamic>{}),
      ]);
      temporadas = [
        for (final t in (resultados[2]['temporadas'] as List? ?? const []))
          if (t is Map<String, dynamic>) ?Temporada.desdeFila(t),
      ];
      final yo = sesion.nombre ?? '';
      eventos = (resultados[0]['eventos'] as List? ?? const []).map((e) => Evento.desdeJson(e as Map<String, dynamic>, yo)).toList()
        ..sort((a, b) {
          final c = a.fecha.compareTo(b.fecha);
          return c != 0 ? c : a.horaInicio.compareTo(b.horaInicio);
        });
      cumples = (resultados[1]['cumpleanos'] as List? ?? const []).map((c) => Cumple.desdeJson(c as Map<String, dynamic>)).toList();
      sinConexion = false;
      cola.hayConexion();
      // Copia para abrir la app sin señal (eventos y cumpleaños públicos).
      // Las fiestas y sociales también, para que se vean sin conexión
      // (Victor, 2026-12-11 noche); de una fiesta sorpresa solo queda lo
      // que ya ve esta persona (el servidor esconde el nombre real).
      final paraCache = [
        for (final e in (resultados[0]['eventos'] as List? ?? const []))
          if (e is Map) ({...e}..removeWhere((k, _) => k == 'socialTitulo' && e['socialSorpresa'] != null)),
      ];
      unawaited(
        SharedPreferences.getInstance().then(
          (p) => p.setString(_prefCache, jsonEncode({'desde': d, 'hasta': h, 'eventos': paraCache, 'cumpleanos': resultados[1]['cumpleanos']})),
        ),
      );
      _aplicarCola();
      _desde = desde;
      _hasta = hasta;
      _cargadoEn = DateTime.now();
      // Asistencia anticipada: se aplica sola al cargar, igual que la web.
      anticipada.reconciliar(eventos).then((cambio) {
        if (cambio) notifyListeners();
      });
    } catch (e) {
      // Sin señal: se usa la última copia guardada, con los cambios pendientes.
      if (ColaOffline.esDeRed(e) && await _desdeCache(desde, hasta)) {
        sinConexion = true;
      } else {
        error = e is ApiException ? e.message : 'No se pudieron cargar los eventos. Revisa tu conexión.';
      }
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  Future<bool> _desdeCache(DateTime desde, DateTime hasta) async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_prefCache);
      if (raw == null) return false;
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final yo = sesion.nombre ?? '';
      eventos = (m['eventos'] as List? ?? const []).map((e) => Evento.desdeJson(e as Map<String, dynamic>, yo)).toList()
        ..sort((a, b) {
          final c = a.fecha.compareTo(b.fecha);
          return c != 0 ? c : a.horaInicio.compareTo(b.horaInicio);
        });
      cumples = (m['cumpleanos'] as List? ?? const []).map((c) => Cumple.desdeJson(c as Map<String, dynamic>)).toList();
      await cola.cargar();
      _aplicarCola();
      _desde = desde;
      _hasta = hasta;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Lo que está en la cola se ve aplicado aunque el servidor no lo sepa aún.
  void _aplicarCola() {
    for (final ev in eventos) {
      // Asistencia tomada sin señal (QA-022): se ve marcada aunque no haya subido.
      for (final r in cola.pendientesCon('real|${ev.id}|')) {
        final usuario = '${r['nombre'] ?? ''}';
        if (usuario.isEmpty) continue;
        final clave = usuario.trim().toUpperCase();
        ev.asistentes.removeWhere((a) => a.persona.username.trim().toUpperCase() == clave);
        final estado = EstadoReal.desde('${r['estado'] ?? ''}');
        if (estado != null) {
          ev.asistentes.add(
            AsistenciaReal(
              persona: Persona(username: usuario, nombreDerby: '${r['derby'] ?? ''}', fotoPerfil: '${r['foto'] ?? ''}'),
              estado: estado,
            ),
          );
        }
      }
      final r = cola.pendiente('rsvp|${ev.id}');
      if (r != null) {
        final e = EstadoRsvp.values.where((x) => x.valor == r['estado']).firstOrNull;
        if (e != null) {
          ev.miEstado = e;
          _reemplazarMiRsvp(ev, e);
        }
      }
    }
  }

  Evento? porId(String id) {
    for (final e in eventos) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Guarda la asistencia de forma optimista; si falla, revierte y lanza.
  /// Sin señal queda en la cola y se sube después: devuelve true.
  /// Clase de gracia de Quindes (misma regla que `_quindesGraciaAgotada()`
  /// de la web, bug del 2026-11-13: la app no la aplicaba). Sin el mes
  /// pagado, cada clase de gracia es 1 asistencia (a horario o tarde) en el
  /// mes (Victor, 2026-11-15). Se puede marcar Asistiré por adelantado solo
  /// en tantas clases como gracia quede; después hay que pagar. Estar
  /// Lesionadx o De viaje no exime: al venir, usa la gracia. null = puede.
  String? motivoSinAsistire(Evento ev) {
    // Los Pivots también pagan su cuota (Victor, 2026-11-26): sin excepción por ser Pivot.
    if (ev.tipo != 'Entrenamiento') return null;
    final d = sesion.datos;
    // Clases de gracia por equipo (Mi Liga → Cobros; por defecto Quindes 1).
    final n = ConfigLiga.de(sesion).graciaClases('${d['categoria'] ?? ''}');
    if (n == null) return null;
    // Mes sin cobro o clase gratis por un periodo sin cobro (Victor, 2026-11-20): marca Asistiré sin suscripción.
    if (PeriodoSinCobro.pctClase(ConfigLiga.de(sesion).periodosSinCobro, ev.fecha, equipo: '${d['categoria'] ?? ''}') == 0) return null;
    final c = _cuota;
    if (c == null) return null;
    if (d['exenta_cuota'] == true || d['exenta_cuota'] == 'true') return null;
    if (d['estado_miembro'] == 'Técnico') return null;
    // Excepción aprobada o mes sin cobro también cubren el mes (Victor, 2026-12-10).
    if (c.cubreMes(ev.fecha.month, ev.fecha.year)) return null;
    final yo = (sesion.nombre ?? '').trim().toUpperCase();
    final delMes = eventos.where((e) => e.id != ev.id && e.tipo == 'Entrenamiento' && e.fecha.year == ev.fecha.year && e.fecha.month == ev.fecha.month);
    final confirmadas = delMes.where((e) => e.asistentes.any((a) => a.persona.username.trim().toUpperCase() == yo)).length;
    final h = DateTime.now(), hoy = DateTime(h.year, h.month, h.day);
    final porVenir = delMes
        .where((e) => e.miEstado == EstadoRsvp.asistire && !e.fecha.isBefore(hoy) && !e.asistentes.any((a) => a.persona.username.trim().toUpperCase() == yo))
        .length;
    if (n > 0 && confirmadas + porVenir < n) return null;
    if (n == 0) return 'Para marcar Asistiré, paga primero tu cuota de ${Fechas.mes(ev.fecha)}.';
    // Explicado con palabras simples (Victor, 2026-12-05).
    return 'Ya usaste ${n == 1 ? 'la clase' : 'las $n clases'} de ${Fechas.mes(ev.fecha)} en ${n == 1 ? 'la que no se te pide' : 'las que no se te pide'} pagar. Desde ahora debes pagar tu cuota para marcar Asistiré.';
  }

  Future<bool> marcar(Evento ev, EstadoRsvp estado) async {
    final anterior = ev.miEstado;
    if (anterior == estado) return false;
    if (estado == EstadoRsvp.asistire) {
      await _cargarCuota(); // Asegura que la cuota esté cargada antes de validar clase de gracia (bug: Pechugas)
      final m = motivoSinAsistire(ev);
      if (m != null) throw CuotaPendiente(m, ev.fecha);
    }
    ev.miEstado = estado;
    _reemplazarMiRsvp(ev, estado);
    notifyListeners();
    final params = {'nombre': sesion.nombre, 'idEvento': ev.id, 'estado': estado.valor};
    final aviso = {'idEvento': ev.id, 'estadoNuevo': estado.valor, 'estadoAnterior': anterior?.valor ?? ''};
    try {
      final res = await _api.post('marcarAsistenciaUsuario', params);
      if (res['exito'] == false) throw ApiException((res['error'] ?? 'No se pudo guardar tu asistencia.').toString());
      _api.post('notificarCambioAsistencia', aviso).catchError((_) => <String, dynamic>{});
      cola.hayConexion();
      return false;
    } catch (e) {
      if (ColaOffline.esDeRed(e)) {
        await cola.encolar('marcarAsistenciaUsuario', params, clave: 'rsvp|${ev.id}', despues: {'accion': 'notificarCambioAsistencia', 'params': aviso});
        return true;
      }
      ev.miEstado = anterior;
      _reemplazarMiRsvp(ev, anterior);
      notifyListeners();
      rethrow;
    }
  }

  // ─── Solo admins ────────────────────────────────────────────────────────

  String get _adminToken {
    final t = sesion.adminToken;
    if (t == null) throw ApiException('Esta acción es solo para Pivots.');
    return t;
  }

  /// Miembros activos sin respuesta (mismo filtro que la web: ni 'Ausente'
  /// ni 30+ días sin una asistencia real).
  Future<List<Persona>> sinRespuesta(Evento ev) async {
    // En una fiesta lo ve todo el equipo (Victor, 2026-11-20); el resto, solo admins.
    final res = ev.tipo == kTipoSocial
        ? await _api.get('socialSinRespuesta', {'idEvento': ev.id, 'adminToken': ?sesion.adminToken})
        : await _api.get('adminBuscarPersonasParaEvento', {'adminToken': _adminToken, 'idEvento': ev.id});
    final respondieron = ev.rsvps.map((r) => r.persona.username.trim().toUpperCase()).toSet();
    final hoy = DateTime.now();
    final out = <Persona>[];
    for (final p in (res['personas'] as List? ?? const [])) {
      final m = p as Map<String, dynamic>;
      final nombre = (m['nombre'] ?? '').toString();
      if (respondieron.contains(nombre.trim().toUpperCase())) continue;
      if (m['estadoMiembro'] == 'Ausente') continue;
      final ultima = DateTime.tryParse((m['ultimaAsistencia'] ?? '').toString());
      if (ultima == null || hoy.difference(ultima).inDays >= ConfigLiga.diasInactividad) continue;
      out.add(Persona(username: nombre, nombreDerby: (m['nombreDerby'] ?? '').toString(), fotoPerfil: (m['fotoPerfil'] ?? '').toString()));
    }
    out.sort((a, b) => a.nombreMostrar.toLowerCase().compareTo(b.nombreMostrar.toLowerCase()));
    return out;
  }

  Future<List<Lugar>> lugares() async {
    if (_lugares != null) return _lugares!;
    final filas = await _api.restGet('venues?select=lugar,google_maps,tipo_icono&order=lugar.asc');
    final vistos = <String>{};
    _lugares = [
      for (final f in filas)
        if (vistos.add(((f as Map)['lugar'] ?? '').toString()) && (f['lugar'] ?? '').toString().isNotEmpty)
          Lugar(nombre: f['lugar'].toString(), mapsUrl: (f['google_maps'] ?? '').toString(), tipo: (f['tipo_icono'] ?? '').toString()),
    ];
    return _lugares!;
  }

  /// Edita lugar/horario/descripción. Mismo mecanismo que la web
  /// (`_evAdminEditarEvento()`): PATCH directo a `asistencias` (y a `venues`
  /// si es "desde este en adelante"), verificación del guardado y aviso al equipo.
  Future<void> editar(
    Evento ev, {
    String? lugar,
    String? horaInicio,
    String? horaFin,
    String? descripcion,
    required AlcanceEdicion alcance,
    DateTime? hasta,
  }) async {
    final token = _adminToken;
    final upd = <String, Object?>{};
    if (lugar != null) upd['donde'] = lugar;
    if (horaInicio != null) upd['inicia'] = horaInicio;
    if (horaFin != null) upd['termina'] = horaFin;
    if (descripcion != null) upd['info_adicional'] = descripcion;
    if (upd.isEmpty) return;
    Lugar? lugarNuevo;
    if (lugar != null) {
      for (final l in await lugares()) {
        if (l.nombre == lugar) lugarNuevo = l;
      }
      if (lugarNuevo != null) {
        upd['google_maps'] = lugarNuevo.mapsUrl.isEmpty ? null : lugarNuevo.mapsUrl;
        if (lugarNuevo.tipo.isNotEmpty) upd['tipo_evento'] = lugarNuevo.tipo;
      }
    }
    final id = Uri.encodeComponent(ev.id);
    if (alcance == AlcanceEdicion.individual) {
      await _api.restPatch('asistencias?id_evento=eq.$id', {...upd, 'es_excepcion': true});
    } else {
      final filas = await _api.restGet('asistencias?id_evento=eq.$id&select=id_regla&limit=1');
      final idRegla = filas.isEmpty ? null : (filas.first as Map)['id_regla'];
      if (idRegla == null) throw ApiException('Este evento no es recurrente: edítalo como "Solo este evento".');
      final regla = Uri.encodeComponent(idRegla.toString());
      final desde = Fechas.iso(ev.fecha);
      final filtro = alcance == AlcanceEdicion.periodo ? '&fecha=gte.$desde&fecha=lte.${Fechas.iso(hasta!)}' : '&fecha=gte.$desde';
      await _api.restPatch('asistencias?id_regla=eq.$regla$filtro', {...upd, 'es_excepcion': true});
      if (alcance == AlcanceEdicion.desdeAqui) {
        final patchLugar = <String, Object?>{};
        if (horaInicio != null) patchLugar['inicia'] = horaInicio;
        if (lugar != null) patchLugar['lugar'] = lugar;
        if (lugarNuevo != null) {
          patchLugar['google_maps'] = lugarNuevo.mapsUrl.isEmpty ? null : lugarNuevo.mapsUrl;
          if (lugarNuevo.tipo.isNotEmpty) patchLugar['tipo_icono'] = lugarNuevo.tipo;
        }
        if (patchLugar.isNotEmpty) await _api.restPatch('venues?id=eq.$regla', patchLugar);
      }
    }
    // Verificación: relee el evento y confirma que quedó guardado.
    final campos = upd.keys.where((k) => k != 'google_maps' && k != 'tipo_evento').toList();
    final fila = await _api.restGet('asistencias?id_evento=eq.$id&select=${campos.join(',')}&limit=1');
    if (fila.isEmpty) throw ApiException('No se encontró el evento tras guardar.');
    final guardado = fila.first as Map;
    for (final c in campos) {
      final esperado = upd[c]?.toString() ?? '';
      final real = guardado[c]?.toString() ?? '';
      final ok = (c == 'inicia' || c == 'termina') ? real.padRight(5).substring(0, 5) == esperado.padRight(5).substring(0, 5) : real == esperado;
      if (!ok) throw ApiException('Los cambios no se guardaron: el evento sigue con los valores anteriores.');
    }
    _api
        .get('pushEventoEditado', {
          'adminToken': token,
          'idEvento': ev.id,
          'antesLugar': ev.lugar,
          'antesHoraInicio': ev.horaInicio,
          'antesHoraFin': ev.horaFin,
        })
        .catchError((_) => <String, dynamic>{});
    await cargar(forzar: true);
  }

  // ─── Tomar asistencia (admins) ──────────────────────────────────────────

  List<MiembroRoster>? _roster;

  /// Equipo completo para tomar asistencia (`adminGetRosterEquipo`, igual
  /// que la web): activos e inactivos (30+ días sin asistencia real).
  Future<List<MiembroRoster>> roster({bool forzar = false}) async {
    if (_roster != null && !forzar) return _roster!;
    Map<String, dynamic> res;
    try {
      if (sesion.adminToken == null && sesion.esCoach) {
        // Coach sin ser Pivot: sus jugadorxs (Victor, 2026-11-16).
        final c = await _api.get('getCoach');
        if (c['exito'] == false) throw ApiException('${c['error']}');
        res = {
          'personas': [
            for (final p in (c['jugadorxs'] as List? ?? const []))
              if (p is Map) {'nombre': p['username'], 'nombreDerby': p['nombre'], 'fotoPerfil': p['foto']},
          ],
        };
      } else {
        res = await _api.get('adminGetRosterEquipo', {'adminToken': _adminToken});
      }
      // Copia para tomar asistencia sin señal (nombres y fotos).
      unawaited(SharedPreferences.getInstance().then((p) => p.setString('eventos.roster', jsonEncode(res))));
    } catch (e) {
      final raw = ColaOffline.esDeRed(e) ? (await SharedPreferences.getInstance()).getString('eventos.roster') : null;
      if (raw == null) {
        if (_roster != null) return _roster!;
        rethrow;
      }
      res = jsonDecode(raw) as Map<String, dynamic>;
    }
    return _roster = _armarRoster(res);
  }

  /// La copia guardada en el teléfono, para mostrar la lista al instante
  /// (sin señal o con señal lenta; Victor, 2026-11-16). Null si no hay.
  Future<List<MiembroRoster>?> rosterGuardado() async {
    if (_roster != null) return _roster;
    try {
      final raw = (await SharedPreferences.getInstance()).getString('eventos.roster');
      return raw == null ? null : _armarRoster(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  List<MiembroRoster> _armarRoster(Map<String, dynamic> res) {
    final hoy = DateTime.now();
    return [
      for (final p in (res['personas'] as List? ?? const []))
        if (p is Map<String, dynamic>)
          MiembroRoster(
            persona: Persona(
              username: (p['nombre'] ?? '').toString(),
              nombreDerby: (p['nombreDerby'] ?? '').toString(),
              fotoPerfil: (p['fotoPerfil'] ?? '').toString(),
            ),
            inactivo: () {
              final u = DateTime.tryParse((p['ultimaAsistencia'] ?? '').toString());
              return u != null && hoy.difference(u).inDays >= ConfigLiga.diasInactividad;
            }(),
          ),
    ]..sort((a, b) => a.persona.nombreMostrar.toLowerCase().compareTo(b.persona.nombreMostrar.toLowerCase()));
  }

  /// Marca (o quita, con null) la asistencia real de una persona. Se aplica al
  /// instante en la pantalla y se guarda en la cola del teléfono; la subida va
  /// aparte y se reintenta sin bloquear el toque (Victor, 2026-12-16).
  Future<void> marcarReal(Evento ev, Persona persona, EstadoReal? estado) async {
    final token = sesion.adminToken;
    if (token == null && !sesion.esCoach) throw ApiException('Esta acción es solo para Pivots.');
    final clave = persona.username.trim().toUpperCase();
    ev.asistentes.removeWhere((a) => a.persona.username.trim().toUpperCase() == clave);
    if (estado != null) ev.asistentes.add(AsistenciaReal(persona: persona, estado: estado));
    notifyListeners();
    // Coach sin ser Pivot: su propia acción, con su sesión (Victor, 2026-11-16).
    final accion = token == null && sesion.esCoach ? 'coachMarcarAsistencia' : 'adminMarcarAsistencia';
    // Se guarda de una vez en la cola (sobrevive a cerrar la app) y la subida
    // corre en segundo plano; si no hay red, queda pendiente y se reintenta.
    await cola.encolar(
      accion,
      {
        'adminToken': token,
        'idEvento': ev.id,
        'nombre': persona.username,
        'estado': estado?.valor ?? 'Ninguno',
        // Para mostrarla al volver sin señal (QA-022); el servidor no los lee.
        'derby': persona.nombreDerby,
        'foto': persona.fotoPerfil,
      },
      clave: 'real|${ev.id}|$clave',
      marcarSinConexion: false,
    );
    unawaited(cola.sincronizar());
  }

  // ─── Temporadas de descanso y lugares (admins) ──────────────────────────

  /// Crea o edita una temporada: el servidor elimina los eventos de esas
  /// fechas y avisa al equipo. Devuelve cuántos eventos se eliminaron.
  Future<int> guardarDescanso({
    String? id,
    required String nombre,
    required DateTime desde,
    required DateTime hasta,
    bool congela = false,
    bool reinicia = false,
    bool sinCuota = false,
    String? cuota,
    List<String>? conservar,
  }) async {
    final res = await _api.post('adminGuardarTemporadaDescanso', {
      'adminToken': _adminToken,
      'id': id ?? '',
      'nombre': nombre,
      'desde': Fechas.iso(desde),
      'hasta': Fechas.iso(hasta),
      'congela': congela,
      'reinicia': reinicia,
      'sinCuota': sinCuota,
      'cuota': ?cuota,
      if (conservar != null) 'conservar': jsonEncode(conservar),
    });
    if (res['exito'] != true) throw ApiException((res['error'] ?? 'No se pudo guardar la temporada.').toString());
    await cargar(forzar: true);
    return (res['eliminados'] as num?)?.toInt() ?? 0;
  }

  /// Eventos que una temporada de descanso eliminaría (sin fiestas), para
  /// mostrarlos antes de crearla (Victor, 2026-11-20).
  Future<List<Map<String, dynamic>>> eventosParaDescanso(DateTime desde, DateTime hasta, {String? id}) async {
    final res = await _api.post('adminGuardarTemporadaDescanso', {
      'adminToken': _adminToken,
      'id': id ?? '',
      'desde': Fechas.iso(desde),
      'hasta': Fechas.iso(hasta),
      'soloContar': true,
    });
    if (res['exito'] != true) throw ApiException((res['error'] ?? 'No se pudo revisar.').toString());
    return [for (final e in (res['eventos'] as List? ?? const [])) Map<String, dynamic>.from(e as Map)];
  }

  /// Borra una temporada: los eventos que había eliminado vuelven.
  Future<void> eliminarDescanso(Temporada t) async {
    final res = await _api.post('adminEliminarTemporadaDescanso', {'adminToken': _adminToken, 'id': t.id});
    if (res['exito'] != true) throw ApiException((res['error'] ?? 'No se pudo eliminar la temporada.').toString());
    await cargar(forzar: true);
  }

  /// Nuevo lugar (como `_evLugarGuardar()` de la web): queda sin horario
  /// hasta que se use para crear un evento.
  /// Sin tipo (Victor, 2026-11-20): un lugar sirve para cualquier evento. La
  /// ubicación es opcional y se puede agregar después.
  /// Corrige un lugar en todas partes (Victor, 2026-11-28): la lista de la
  /// liga (todas sus reglas) y los eventos de hoy en adelante que lo usan.
  Future<void> editarLugar({required String antes, required String nombre, required String mapa}) async {
    _adminToken;
    final viejo = Uri.encodeComponent(antes);
    final cambio = <String, Object?>{'google_maps': mapa.trim().isEmpty ? null : mapa.trim()};
    await _api.restPatch('venues?lugar=eq.$viejo', {...cambio, 'lugar': nombre.trim()});
    await _api.restPatch('asistencias?donde=eq.$viejo&fecha=gte.${Fechas.iso(Fechas.hoy())}', {...cambio, 'donde': nombre.trim()});
    _lugares = null;
    await cargar(forzar: true);
  }

  Future<Map<String, dynamic>> crearLugar({required String nombre, String mapsUrl = '', String? video}) async {
    _adminToken;
    final fila = await _api.restPostDevolver('venues', {
      'lugar': nombre.trim(),
      'google_maps': mapsUrl.trim().isEmpty ? null : mapsUrl.trim(),
      'video_instructivo': (video ?? '').trim().isEmpty ? null : video!.trim(),
      'tipo_icono': null,
      'requiere_reserva': false,
      'tipo': null,
    });
    _lugares = null;
    return fila;
  }

  /// Venues completos (para crear eventos: se copian nombre, mapa, etc.).
  Future<List<Map<String, dynamic>>> venues() async {
    final filas = await _api.restGet('venues?select=*&order=lugar.asc');
    return filas.whereType<Map<String, dynamic>>().where((f) => (f['lugar'] ?? '').toString().trim().isNotEmpty).toList();
  }

  /// Venue del último evento creado (el id del evento es `EV-<venue>-<AAAAMMDD>`):
  /// lo usa el evento Social para abrir su configuración al crearlo.
  String? ultimoVenueId;

  /// Id de evento de una fecha de ese venue (mismo formato que regenerar_ventana_asistencias).
  static String idEventoDe(String venueId, DateTime fecha) => 'EV-$venueId-${Fechas.iso(fecha).replaceAll('-', '')}';

  /// Crea un evento (único o recurrente). Mismo mecanismo que la web
  /// (`_evCrearGuardar()`): una fila NUEVA en `venues` con la identidad del
  /// lugar elegido + la recurrencia, después se regeneran las asistencias y
  /// se avisa al equipo. Devuelve la fecha del primer evento creado.
  Future<DateTime?> crear({
    required Map<String, dynamic> venue,
    required String tipoEvento,
    required String descripcion,
    required String tipoRecurrencia, // 'unico' | 'dias_semana' | 'cada_tantos'
    List<int> dias = const [],
    int? frecuencia,
    String? unidad,
    DateTime? fecha,
    required String horaInicio,
    String? horaFin,
  }) async {
    final token = _adminToken;
    final fila = <String, Object?>{
      'lugar': venue['lugar'],
      'google_maps': venue['google_maps'],
      'video_instructivo': venue['video_instructivo'],
      'tipo_icono': tipoEvento,
      'requiere_reserva': venue['requiere_reserva'] != false,
      'info_adicional': descripcion.trim().isEmpty ? null : descripcion.trim(),
      'tipo': tipoRecurrencia,
      'inicia': horaInicio,
      'finaliza': horaFin,
    };
    if (tipoRecurrencia == 'dias_semana') {
      fila['dias'] = ([...dias]..sort()).toString();
    } else {
      fila['fecha_referencia'] = Fechas.iso(fecha!);
      if (tipoRecurrencia == 'cada_tantos') {
        fila['frecuencia'] = frecuencia;
        fila['unidad'] = unidad;
      }
    }
    // Lugar recién creado sin horario: se completa esa misma fila en vez de
    // dejarla huérfana (mismo criterio que la web, `esVenuePlaceholderRecienCreado`).
    if (venue['tipo'] == null && venue['id'] != null) {
      await _api.restPatch('venues?id=eq.${Uri.encodeComponent(venue['id'].toString())}', fila);
      ultimoVenueId = venue['id'].toString();
    } else {
      final creada = await _api.restPostDevolver('venues', fila);
      ultimoVenueId = creada['id']?.toString();
    }
    try {
      await _api.get('adminRegenerarVentanaAsistencias', {'adminToken': token});
    } catch (_) {
      // El cron diario también regenera la ventana.
    }
    DateTime? primera;
    if (tipoRecurrencia == 'dias_semana') {
      final hoy = Fechas.hoy();
      for (var i = 0; i < 7 && primera == null; i++) {
        final c = hoy.add(Duration(days: i));
        if (dias.contains(c.weekday)) primera = c;
      }
    } else {
      primera = fecha;
    }
    if (primera != null) {
      _api
          .get('pushEventoCreado', {
            'adminToken': token,
            'tipo': tipoEvento,
            'fecha': Fechas.iso(primera),
            'hora': horaInicio,
            'lugar': venue['lugar'],
            // Con el id el aviso trae Asistiré y No asistiré y abre el evento (QA-013).
            if (ultimoVenueId != null) 'idEvento': idEventoDe(ultimoVenueId!, primera),
          })
          .catchError((_) => <String, dynamic>{});
    }
    _lugares = null;
    await cargar(forzar: true);
    return primera;
  }

  /// Cancela un evento: mismas acciones que la web (`_evCancelarEvento()`).
  /// [motivo] es opcional: clima, asistencia, entrenadores o fuerza_mayor
  /// (Victor, 2026-12-09).
  Future<void> cancelar(Evento ev, {String? motivo}) async {
    final token = _adminToken;
    final res = await _api.get('adminCancelarEvento', {'adminToken': token, 'idEvento': ev.id, if (motivo != null && motivo.isNotEmpty) 'motivo': motivo});
    if (res['exito'] == false) throw ApiException((res['error'] ?? 'No se pudo cancelar el evento.').toString());
    if (!ev.finalizado) {
      _api
          .get('pushEventoCancelado', {
            'adminToken': token,
            'idEvento': ev.id,
            'tipo': ev.tipo,
            'fecha': Fechas.iso(ev.fecha),
            'hora': ev.horaInicio,
            'lugar': ev.lugar,
          })
          .catchError((_) => <String, dynamic>{});
    }
    await cargar(forzar: true);
  }

  /// Reactiva (descancela) un evento: revierte es_excepcion y estado en
  /// las asistencias para que la gente pueda volver a responder.
  Future<void> reactivar(Evento ev) async {
    final token = _adminToken;
    final res = await _api.get('adminReactivarEvento', {'adminToken': token, 'idEvento': ev.id});
    if (res['exito'] == false) throw ApiException((res['error'] ?? 'No se pudo reactivar el evento.').toString());
    await cargar(forzar: true);
  }

  /// Quienes suelen venir ese día de la semana (3 de las últimas 4 semanas).
  /// Sin señal o con error, vacío: es solo una ayuda.
  Future<Set<String>> sugeridosAsistencia(Evento ev) async {
    try {
      final r = await _api.get('adminSugeridosAsistencia', {'adminToken': _adminToken, 'fecha': Fechas.iso(ev.fecha)});
      return {for (final u in (r['sugeridos'] as List? ?? const [])) '$u'.trim().toUpperCase()};
    } catch (_) {
      return {};
    }
  }

  /// Admins cambian o quitan (null) la respuesta de una persona (2026-11-12).
  Future<void> cambiarRespuesta(Evento ev, Persona persona, EstadoRsvp? estado) async {
    final res = await _api.post('adminCambiarRespuesta', {
      'adminToken': _adminToken,
      'idEvento': ev.id,
      'nombre': persona.username,
      'estado': estado?.valor ?? '',
    });
    if (res['exito'] == false) throw ApiException((res['error'] ?? 'No se pudo cambiar la respuesta.').toString());
    await cargar(forzar: true);
  }

  Future<void> eliminar(Evento ev) async {
    final res = await _api.get('adminBorrarEvento', {'adminToken': _adminToken, 'idEvento': ev.id});
    if (res['exito'] == false) throw ApiException((res['error'] ?? 'Este evento no pudo ser eliminado.').toString());
    eventos.removeWhere((e) => e.id == ev.id);
    notifyListeners();
  }

  void _reemplazarMiRsvp(Evento ev, EstadoRsvp? estado) {
    final yo = (sesion.nombre ?? '').trim().toLowerCase();
    ev.rsvps.removeWhere((r) => r.persona.username.trim().toLowerCase() == yo);
    if (estado != null) {
      ev.rsvps.add(
        Rsvp(
          persona: Persona(username: sesion.nombre ?? '', nombreDerby: sesion.nombreDerby, fotoPerfil: sesion.fotoPerfil),
          estado: estado,
        ),
      );
    }
  }
}

/// Quindes sin la cuota del mes y con la clase de gracia usada: la pantalla
/// ofrece pagar (web: `_evAbrirSheetCuotaPendiente`).
class CuotaPendiente implements Exception {
  CuotaPendiente(this.mensaje, this.mes);
  final String mensaje;
  final DateTime mes;
  @override
  String toString() => mensaje;
}
