import '../core/config_liga.dart';
import '../core/plan_pro.dart';
import '../ajustes/herramientas_liga.dart' show FuncionesLiga;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'social/ruletas_pendientes.dart';
import 'social/social_vista.dart' show estadosSociales, versionSocial;

import 'package:material_symbols_icons/symbols.dart';

import '../core/sincroniza.dart';

import 'package:flutter/rendering.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/banner_ayuda.dart';
import '../core/campo_busqueda.dart';
import '../core/encabezado_seccion.dart';
import '../core/barra_superior.dart';
import '../core/flotante.dart';
import '../core/filtros.dart';
import '../core/hoja_vidrio.dart';
import '../core/fechas.dart';
import '../core/reloj.dart';
import '../core/navegacion.dart';
import '../core/fondo_pivot.dart';
import '../core/tema.dart';
import '../core/tour.dart';
import '../reservas/gestionar_reserva.dart';
import '../reservas/reserva_screen.dart';
import '../reservas/reservas_repo.dart';
import 'calendario_panel.dart';
import 'crear_evento_screen.dart';
import 'social/crear_social_screen.dart';
import 'social/social_plantillas.dart';
import 'deco_fiesta.dart';
import 'tarjeta_cumple.dart';
import 'detalle_screen.dart';
import 'eventos_repo.dart';
import 'modelos.dart';
import 'rectificacion.dart';
import 'tomar_asistencia_screen.dart';
import 'widgets_comunes.dart';
import '../ajustes/componentes.dart';
import '../tareas/tarea_screen.dart';
import '../tareas/tareas_modelos.dart';
import '../tareas/tareas_repo.dart';
import '../tareas/tareas_screen.dart' hide PilaAvatares;
import '../pivots/bandeja_repo.dart';
import '../core/esqueleto.dart';
import '../cursos/cursos_screen.dart';
import '../actividad/actividad_screen.dart';
import '../ajustes/pagos_screen.dart';
import '../push/avisos_obligatorios.dart';
import 'tipos_evento.dart';
import '../core/movimiento.dart';
import '../core/grupo_conectado.dart';
import '../core/dialogo.dart';
import '../core/tabs_flotantes.dart';
import '../core/tarjeta_viva.dart';
import '../core/vidrio.dart' show AltoCabecera;
import '../core/espacio_barra.dart';
import '../core/toast.dart';

/// Timeline de Eventos (maqueta aprobada + pedido 2026-11-06):
/// - Barra: "Noviembre ⌄" despliega el calendario del mes hacia abajo (como
///   Google Calendar; tocar un día lleva a ese punto del timeline), buscador
///   con filtros, "Hoy" y asistencia anticipada.
/// - Botón "+" (admins): nuevo evento.
/// - Fecha a la izquierda, línea con un punto por evento, marca de "ahora",
///   separadores por semana.
/// Aviso de "ir a hoy" que llega desde la barra inferior (volver a tocar
/// Eventos estando en Eventos, como el ícono con la fecha de Google Calendar).
class SenalHoy extends ChangeNotifier {
  void disparar() => notifyListeners();

  /// Dónde quedó hoy respecto de lo que se ve (opción A, Victor
  /// 2026-11-16): 0 si hoy se ve, -1 si quedó arriba, 1 si quedó abajo. El
  /// ícono del Calendario de la barra de abajo pasa a una flecha hacia hoy.
  final lejos = ValueNotifier<int>(0);

  /// Día que se ve arriba en el timeline (Victor, 2026-11-22: el ícono muestra
  /// su número en vez de una flecha).
  final dia = ValueNotifier<DateTime?>(null);

  @override
  void dispose() {
    lejos.dispose();
    dia.dispose();
    super.dispose();
  }
}

class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key, required this.repo, this.irAHoy});
  final EventosRepo repo;
  final SenalHoy? irAHoy;

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _Item {
  _Item.evento(this.evento) : cumple = null, temporada = null, mia = null, grupo = null, diaGrupo = null;
  _Item.cumple(this.cumple) : evento = null, temporada = null, mia = null, grupo = null, diaGrupo = null;
  _Item.temporada(this.temporada) : evento = null, cumple = null, mia = null, grupo = null, diaGrupo = null;
  // Calendario + tareas (Victor, 2026-11-12): mis tareas en su fecha y las
  // tomadas por otras personas agrupadas por día.
  _Item.mia(this.mia) : evento = null, cumple = null, temporada = null, grupo = null, diaGrupo = null;
  _Item.grupo(this.grupo, this.diaGrupo) : evento = null, cumple = null, temporada = null, mia = null;
  final Temporada? temporada;
  final Evento? evento;
  final Cumple? cumple;
  final MiTarea? mia;
  final List<Tarea>? grupo;
  final DateTime? diaGrupo;
  bool get esTarea => mia != null || grupo != null;
  DateTime get fecha => evento?.fecha ?? cumple?.fecha ?? mia?.vence ?? diaGrupo ?? temporada!.desde;

  /// Hora para ordenar dentro del día: las tareas vencen al final del día.
  String get hora => evento?.horaInicio ?? (esTarea ? '23:59' : '00:00');
}

/// Qué muestra la línea de tiempo.
enum _Vista { todo, eventos, tareas }

/// Una fila del timeline: fecha (solo en la primera del día), punto y contenido.
class _Fila {
  _Fila({required this.dia, this.mostrarFecha = false, this.item, this.ahora = false, this.semana, this.vacioHoy = false, this.fin = false});
  final DateTime dia;

  /// Tarjeta del final: hasta aquí llegan los eventos cargados.
  final bool fin;
  final bool mostrarFecha;
  final _Item? item;
  final bool ahora;
  final DateTime? semana; // separador de semana (lunes)
  final bool vacioHoy;
}

class _TimelineScreenState extends State<TimelineScreen> with TickerProviderStateMixin {
  final _scroll = ItemScrollController();
  final _posiciones = ItemPositionsListener.create();
  final _textoBusqueda = TextEditingController();
  final _focoBusqueda = FocusNode();

  late final TareasRepo _tareas = TareasRepo.de(repo.sesion);
  late final BandejaRepo _bandeja = BandejaRepo.de(repo.sesion);
  _Vista _vista = _Vista.todo;
  void _alCambiarTareas() {
    if (!mounted) return;
    // La pestaña Tareas carga al abrirse (en pleno armado): se espera al
    // cuadro siguiente para no redibujar en medio.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _claveFilas = null);
      });
      return;
    }
    setState(() => _claveFilas = null);
  }

  bool _buscando = false;

  /// Sección de la barra de arriba (Victor, 2026-12-11): 0 Calendario,
  /// 1 Novedades, 2 Tareas. Son pestañas: cambian en el lugar.
  int _seccion = 0;
  final _kTareasPestana = GlobalKey<TareasScreenState>();
  bool _buscandoTareas = false;
  final _visitadas = <int>{0};
  bool _adelante = true;

  /// Desde un aviso, Novedades abre lo que pidió (pagos, cursos…).
  PestanaActividad _inicialActividad = PestanaActividad.notificaciones;
  int _vezActividad = 0;
  String _consulta = '';
  // Varios a la vez (Victor, 2026-11-12); vacío = todos.
  Set<String> _filtroLugar = {};
  Set<String> _filtroTipo = {};
  Set<String> _filtroArea = {}; // área de tarea
  DateTime? _diaArriba; // primer día visible: los filtros no mueven el timeline
  Object? _firmaFiltros;
  DateTime _mesVisible = Fechas.hoy();
  // Título de la barra ("Noviembre"): se actualiza solo, sin reconstruir la
  // pantalla (antes cada cambio de mes al scrollear o deslizar redibujaba
  // todo el timeline y daba tirones).
  final _tituloMes = ValueNotifier<DateTime>(Fechas.hoy());
  bool _calAbierto = false;
  bool _calMontado = false;
  DateTime _mesPanel = Fechas.hoy();
  final _panel = GlobalKey<PanelCalendarioState>();
  late final AnimationController _calCtrl = AnimationController(vsync: this, duration: Movimiento.largo);
  DateTime? _diaSel;
  static const _altoPanelEstimado = 400.0;

  // Ancla del timeline: al llegar datos nuevos (por ejemplo, un mes anterior
  // pedido desde el calendario) se agregan filas ARRIBA y la lista saltaría.
  // Se guarda qué fila estaba arriba y se vuelve a ella sin animación.
  Object? _firmaDatos;
  bool _desplazandoProgramado = false;
  void _alPasarMinuto() {
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
      return;
    }
    setState(() {});
  }

  List<_Fila> _filas = const [];
  int? _claveFilas;
  bool _saltoInicialHecho = false;

  static const _anchoFecha = 52.0;
  static const _anchoRiel = 28.0;

  // Tour guiado de primera vez (como el de la web, `_EV_TOUR_PASOS_*`).
  final _kMes = GlobalKey(debugLabel: 'tour-mes');
  final _kMas = GlobalKey(debugLabel: 'tour-mas');
  final _kTarjeta = GlobalKey(debugLabel: 'tour-tarjeta');
  final _kLista = GlobalKey(debugLabel: 'tour-lista');
  final _kBandeja = GlobalKey(debugLabel: 'tour-bandeja');
  final _kTareas = GlobalKey(debugLabel: 'tour-tareas');
  final _kFiltros = GlobalKey(debugLabel: 'tour-filtros');
  final _kBuscar = GlobalKey(debugLabel: 'tour-buscar');

  String? _idTarjetaTour;

  EventosRepo get repo => widget.repo;

  @override
  void initState() {
    super.initState();
    repo.cargar();
    // Al cambiar el plan, el calendario se vuelve a armar (Victor, 19-12-2026).
    ConfigLiga.de(repo.sesion).addListener(_alCambiarPlan);
    // Ruletas del amigo secreto por girar: punto en Novedades (Victor, 2026-12-05).
    repo.addListener(_revisarRuletas);
    RuletasPendientes.ids.addListener(_alCambiarRuletas);
    RuletasPendientes.preguntas.addListener(_alCambiarRuletas);
    RuletasPendientes.respuestas.addListener(_alCambiarRuletas);
    RuletasPendientes.faltas.addListener(_alCambiarRuletas);
    // El número de la tarjeta de una fiesta suma a lxs invitadxs cuando llega
    // el estado de la fiesta (Victor, 2026-12-13).
    versionSocial.addListener(_alCambiarRuletas);
    WidgetsBinding.instance.addPostFrameCallback((_) => _abrirEntrenamientosPedidos());
    // Pivots: deja guardada la lista del equipo para tomar asistencia sin señal.
    if (repo.sesion.esAdmin || repo.sesion.esCoach) unawaited(repo.roster().then((_) {}, onError: (_) {}));

    _posiciones.itemPositions.addListener(_alDesplazar);
    widget.irAHoy?.addListener(_irAHoy);
    _cargarFiltros();
    // Al cambiar cada minuto (y al volver a la app): mueve la línea de
    // "ahora", el resaltado de "En curso" y habilita "Tomar asistencia".
    RelojMinuto.instancia.addListener(_alPasarMinuto);
    _tareas.addListener(_alCambiarTareas);
    _tareas.cargar(forzar: _tareas.cargado);
    _bandeja.addListener(_alPasarMinuto);
    // Después del primer cuadro: cargar avisa a otros widgets ya montados.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _bandeja.cargar(forzar: true);
      _bandeja.cargarMia();
    });
    _cargarCursos();
    // Notificación que abre Actividad en una pestaña (Victor, 2026-11-22).
    Navegacion.actividad.addListener(_abrirDesdeAviso);
    WidgetsBinding.instance.addPostFrameCallback((_) => _abrirDesdeAviso());
    // Tocar «Calendario» estando ya en el Calendario (Victor, 2026-12-17).
    Navegacion.arriba.addListener(_volverInicio);
  }

  void _abrirDesdeAviso() {
    final que = Navegacion.actividad.value;
    if (que == null || !mounted) return;
    Navegacion.actividad.value = null;
    // Si ya había una subsección abierta en el Calendario, se vuelve al inicio.
    Navigator.of(context).popUntil((r) => r.isFirst);
    _abrirActividad(switch (que) {
      'tareas' => PestanaActividad.tareas,
      'cursos' => PestanaActividad.clases,
      'pagos' => PestanaActividad.pagos,
      _ => PestanaActividad.notificaciones,
    });
  }

  /// Tocar «Calendario» estando ya en el Calendario (Victor, 2026-12-17):
  /// desde Novedades o Tareas vuelve a la píldora Calendario; si ya se está en
  /// ella, va a hoy (como antes). El pop de una subsección abierta lo hace la
  /// barra de abajo antes de mandar esta señal.
  void _volverInicio() {
    if (Navegacion.arriba.value.$1 != 'Calendario' || !mounted) return;
    if (_seccion != 0) {
      _irASeccion(0);
    } else {
      _irAHoy();
    }
  }

  // ─── Búsqueda y filtros guardados (pedido 2026-11-06: siempre) ─────────

  static const _kTexto = 'eventos.busqueda', _kLugar = 'eventos.filtroLugar', _kTipo = 'eventos.filtroTipo';
  static const _kVista = 'eventos.filtroVista', _kArea = 'eventos.filtroArea';

  Future<void> _cargarFiltros() async {
    try {
      final pr = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _consulta = pr.getString(_kTexto) ?? '';
        _textoBusqueda.text = _consulta;
        Set<String> leer(String k) {
          try {
            return (pr.getStringList(k) ?? const []).toSet();
          } catch (_) {
            final v = pr.getString(k); // formato anterior: un solo valor
            return v == null ? {} : {v};
          }
        }

        _filtroLugar = leer(_kLugar);
        _filtroTipo = leer(_kTipo);
        _filtroArea = leer(_kArea);
        _vista = _Vista.values.firstWhere((v) => v.name == pr.getString(_kVista), orElse: () => _Vista.todo);
        _claveFilas = null;
      });
    } catch (_) {}
  }

  Future<void> _guardarFiltros() async {
    try {
      final pr = await SharedPreferences.getInstance();
      _consulta.trim().isEmpty ? await pr.remove(_kTexto) : await pr.setString(_kTexto, _consulta);
      Future<void> guardar(String k, Set<String> v) async => v.isEmpty ? await pr.remove(k) : await pr.setStringList(k, v.toList());
      await guardar(_kLugar, _filtroLugar);
      await guardar(_kTipo, _filtroTipo);
      await guardar(_kArea, _filtroArea);
      _vista == _Vista.todo ? await pr.remove(_kVista) : await pr.setString(_kVista, _vista.name);
    } catch (_) {}
  }

  void _cambiarFiltros(VoidCallback cambio) {
    setState(() {
      cambio();
      _claveFilas = null;
    });
    _guardarFiltros();
  }

  void _irAHoy() {
    final hoy = Fechas.hoy();
    if (_calMontado) {
      setState(() => _diaSel = hoy);
      _panel.currentState?.irAMes(hoy);
    }
    _irA(hoy);
  }

  void _alCambiarPlan() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    ConfigLiga.de(repo.sesion).removeListener(_alCambiarPlan);
    repo.removeListener(_revisarRuletas);
    RuletasPendientes.ids.removeListener(_alCambiarRuletas);
    RuletasPendientes.preguntas.removeListener(_alCambiarRuletas);
    RuletasPendientes.respuestas.removeListener(_alCambiarRuletas);
    RuletasPendientes.faltas.removeListener(_alCambiarRuletas);
    versionSocial.removeListener(_alCambiarRuletas);
    _posiciones.itemPositions.removeListener(_alDesplazar);
    widget.irAHoy?.removeListener(_irAHoy);
    RelojMinuto.instancia.removeListener(_alPasarMinuto);
    Navegacion.actividad.removeListener(_abrirDesdeAviso);
    Navegacion.arriba.removeListener(_volverInicio);
    _tareas.removeListener(_alCambiarTareas);
    _bandeja.removeListener(_alPasarMinuto);
    _calCtrl.dispose();
    _tituloMes.dispose();
    _textoBusqueda.dispose();
    _focoBusqueda.dispose();
    super.dispose();
  }

  // Solo un scroll hecho con el dedo mueve el mes del calendario (bug real:
  // al tocar "jul", el timeline llegaba al final de lo cargado, quedaba
  // mostrando junio y el panel "volvía" a junio un segundo después).
  bool _scrollDelUsuario = false;

  /// Si la persona ya movió el timeline con el dedo desde que se abrió.
  bool _yaDesplazo = false;

  /// Al abrir, el timeline va a hoy (bug, Victor 2026-11-16: abría en el mes
  /// anterior). Se insiste hasta que la lista esté lista y se repite si la
  /// barra de arriba cambia de alto o llegan datos nuevos, mientras nadie la
  /// haya movido.
  void _saltoAHoy([int intento = 0]) {
    if (!mounted || _yaDesplazo) return;
    if (!_scroll.isAttached || _filas.isEmpty) {
      if (intento < 30) WidgetsBinding.instance.addPostFrameCallback((_) => _saltoAHoy(intento + 1));
      return;
    }
    _irA(Fechas.hoy(), animado: false);
  }

  void _alDesplazar() {
    // La fila de arriba cuenta solo si se ve de verdad (no un borde de la
    // anterior que asoma): si no, al ir al día 1 el título quedaba en el mes previo.
    final pos = _posiciones.itemPositions.value.where((p) => p.itemTrailingEdge > _bajoCabecera + 0.06).toList();
    if (pos.isEmpty || _filas.isEmpty) return;
    pos.sort((a, b) => a.index.compareTo(b.index));
    final i = pos.first.index.clamp(0, _filas.length - 1);
    final d = _filas[i].dia;
    if (_scrollDelUsuario || _diaArriba == null) _diaArriba = d;
    _avisarLejosDeHoy(pos);
    final senal = widget.irAHoy;
    if (senal != null && senal.dia.value != d) {
      Future.microtask(() {
        if (mounted) senal.dia.value = d;
      });
    }
    if (d.month != _mesVisible.month || d.year != _mesVisible.year) {
      _mesVisible = d;
      if (!_calAbierto) _tituloMes.value = d;
      // Con el calendario abierto, el mes del panel acompaña al timeline.
      if (_calAbierto && _scrollDelUsuario && !_desplazandoProgramado && !_colapsandoPorScroll) _panel.currentState?.irAMes(d);
    }
  }

  /// Avisa a la barra de abajo si hoy dejó de verse y hacia dónde quedó.
  void _avisarLejosDeHoy(List<ItemPosition> pos) {
    final senal = widget.irAHoy;
    if (senal == null) return;
    final hoy = _diaConDescanso(Fechas.hoy());
    final dias = [for (final p in pos.where((p) => p.itemLeadingEdge < 1)) _filas[p.index.clamp(0, _filas.length - 1)].dia];
    if (dias.isEmpty) return;
    final dir = dias.any((d) => d == hoy) ? 0 : (dias.every((d) => d.isAfter(hoy)) ? -1 : 1);
    if (dir == senal.lejos.value) return;
    // Fuera del cuadro en curso: las posiciones cambian durante el layout.
    Future.microtask(() {
      if (mounted) senal.lejos.value = dir;
    });
  }

  // ─── Filtros ────────────────────────────────────────────────────────────

  bool _coincideTexto(_Item it) {
    final q = _consulta.trim().toLowerCase();
    if (q.isEmpty) return true;
    final ev = it.evento;
    if (it.esTarea) {
      final t = it.mia?.tarea.titulo ?? it.grupo!.map((x) => x.titulo).join(' ');
      return q.split(RegExp(r'\s+')).every((palabra) => 'tarea $t'.toLowerCase().contains(palabra));
    }
    final texto = ev != null
        ? '${ev.tipo} ${ev.lugar} ${ev.descripcion} ${textoEstadoEvento(ev)} ${Fechas.encabezado(ev.fecha)} ${Fechas.mes(ev.fecha)}'
        : it.cumple != null
        ? (it.cumple!.esAniversario
              ? 'aniversario en el equipo ${Fechas.mes(it.cumple!.fecha)}'
              : 'cumpleaños ${it.cumple!.nombre} ${Fechas.mes(it.cumple!.fecha)}')
        : 'descanso temporada ${it.temporada!.nombre} ${Fechas.mes(it.temporada!.desde)} ${Fechas.mes(it.temporada!.hasta)}';
    return q.split(RegExp(r'\s+')).every((palabra) => texto.toLowerCase().contains(palabra));
  }

  bool _pasaFiltros(_Item it) {
    if (!_coincideTexto(it)) return false;
    // Con filtros solo de eventos se ocultan las tareas, y al revés (el
    // área ya se aplicó al armar las tareas).
    final deEventos = _filtroLugar.isNotEmpty || _filtroTipo.isNotEmpty;
    if (it.esTarea) return !deEventos || _filtroArea.isNotEmpty;
    if (_filtroArea.isNotEmpty && !deEventos) return false;
    final ev = it.evento;
    if (_filtroLugar.isNotEmpty && !_filtroLugar.contains(ev?.lugar)) return false;
    if (_filtroTipo.isNotEmpty) {
      if (it.cumple != null) return _filtroTipo.contains('Cumpleaños');
      if (it.temporada != null) return _filtroTipo.contains('Descanso');
      if (!_filtroTipo.contains(ev?.tipo)) return false;
    }
    return true;
  }

  bool get _hayFiltros => _consulta.trim().isNotEmpty || _cantidadFiltros > 0;

  /// Filtros del botón de filtros (la lupa es solo para el texto).
  int get _cantidadFiltros =>
      (_vista != _Vista.todo ? 1 : 0) + (_filtroLugar.isNotEmpty ? 1 : 0) + (_filtroTipo.isNotEmpty ? 1 : 0) + (_filtroArea.isNotEmpty ? 1 : 0);

  /// "Eventos · Pista" para el aviso de la búsqueda.
  String get _resumenFiltros =>
      [if (_vista == _Vista.eventos) 'Eventos', if (_vista == _Vista.tareas) 'Tareas', ..._filtroTipo, ..._filtroLugar, ..._filtroArea].join(' · ');

  void _quitarFiltros() {
    _vista = _Vista.todo;
    _filtroLugar = {};
    _filtroTipo = {};
    _filtroArea = {};
  }

  List<_Item> _todos() => [
    if (_vista != _Vista.tareas) ...[
      for (final e in repo.eventos) _Item.evento(e),
      for (final c in repo.cumples) _Item.cumple(c),
      for (final a in repo.aniversarios) _Item.cumple(a),
      for (final t in repo.temporadas) _Item.temporada(t),
    ],
    // Tareas es Pro: sin Pro no salen en el calendario (Victor, 19-12-2026).
    if (_vista != _Vista.eventos && esPro(repo.sesion)) ..._itemsTareas(),
  ];

  /// Mis tareas en su fecha (las atrasadas van arriba, fuera de la lista) y
  /// las tomadas por otras personas, agrupadas por día de vencimiento.
  List<_Item> _itemsTareas() {
    final items = <_Item>[];
    for (final m in [..._tareas.mias, ..._tareas.terminadas]) {
      if (m.vence == null || _atrasada(m)) continue;
      if (_filtroArea.isNotEmpty && !_filtroArea.contains(m.tarea.area)) continue;
      items.add(_Item.mia(m));
    }
    final porDia = <DateTime, List<Tarea>>{};
    for (final t in _tareas.tablero) {
      final v = t.vence;
      if (v == null || t.personas.isEmpty || t.tiene(_tareas.yo)) continue;
      if (_filtroArea.isNotEmpty && !_filtroArea.contains(t.area)) continue;
      porDia.putIfAbsent(Fechas.soloDia(v), () => []).add(t);
    }
    porDia.forEach((d, l) => items.add(_Item.grupo(l, d)));
    return items;
  }

  static bool _atrasada(MiTarea m) => !m.enRevision && !m.terminada && (m.dias ?? 0) < 0;

  /// Opciones de los filtros: solo las que existen en lo que ya coincide con
  /// el texto buscado (y con el otro filtro), igual que la web.
  List<String> _opcionesLugar() {
    final s = <String>{};
    for (final it in _todos()) {
      final ev = it.evento;
      if (ev == null || !_coincideTexto(it)) continue;
      if (_filtroTipo.isNotEmpty && !_filtroTipo.contains(ev.tipo)) continue;
      if (ev.lugar.isNotEmpty) s.add(ev.lugar);
    }
    return s.toList()..sort();
  }

  List<String> _opcionesTipo() {
    final s = <String>{};
    var hayCumples = false, hayDescanso = false;
    for (final it in _todos()) {
      if (!_coincideTexto(it)) continue;
      final ev = it.evento;
      if (ev == null) {
        if (it.cumple != null) hayCumples = true;
        if (it.temporada != null) hayDescanso = true;
        continue;
      }
      if (_filtroLugar.isNotEmpty && !_filtroLugar.contains(ev.lugar)) continue;
      s.add(ev.tipo);
    }
    return [...(s.toList()..sort()), if (hayCumples && _filtroLugar.isEmpty) 'Cumpleaños', if (hayDescanso && _filtroLugar.isEmpty) 'Descanso'];
  }

  // ─── Filas ──────────────────────────────────────────────────────────────

  /// Si un día cae dentro de una temporada de descanso, el inicio de esa
  /// temporada: la línea de "hoy" no debe sobrepasarlo (Victor, 2026-12-15).
  DateTime? _inicioDescansoActivo(DateTime dia) {
    final d = Fechas.soloDia(dia);
    for (final t in repo.temporadas) {
      final desde = Fechas.soloDia(t.desde);
      final hasta = Fechas.soloDia(t.hasta);
      if (!d.isBefore(desde) && !d.isAfter(hasta)) return desde;
    }
    return null;
  }

  /// Fecha a mostrar en la línea de tiempo: los días de descanso se apoyan en
  /// el inicio de la temporada (Victor, 2026-12-15).
  DateTime _diaConDescanso(DateTime dia) => _inicioDescansoActivo(dia) ?? Fechas.soloDia(dia);

  List<_Fila> _armarFilas() {
    final hoy = Fechas.hoy();
    final descansoActivo = _inicioDescansoActivo(hoy);
    // Con la temporada en curso, el presente se queda en su inicio: la línea
    // de "hoy" se ubica antes de la temporada, como si todavía no pasara
    // (Victor, 2026-12-15).
    final diaAhora = descansoActivo ?? hoy;
    final porDia = <DateTime, List<_Item>>{};
    for (final it in _todos()) {
      if (!_pasaFiltros(it)) continue;
      porDia.putIfAbsent(Fechas.soloDia(it.fecha), () => []).add(it);
    }
    if (!_hayFiltros) porDia.putIfAbsent(diaAhora, () => []);
    final dias = porDia.keys.toList()..sort();
    final filas = <_Fila>[];
    DateTime? lunesPrevio;
    final ahora = Fechas.hora(Fechas.ahoraEcuador());
    for (final dia in dias) {
      final lunes = Fechas.lunesDe(dia);
      if (lunesPrevio != null && lunes != lunesPrevio) filas.add(_Fila(dia: dia, semana: lunes));
      lunesPrevio = lunes;
      final items = porDia[dia]!..sort((a, b) => a.hora.compareTo(b.hora));
      final esDiaAhora = dia == diaAhora && !_hayFiltros;
      var primera = true;
      var ahoraPuesto = !esDiaAhora;
      for (final it in items) {
        // En temporada de descanso, la línea de hoy va antes de la tarjeta de
        // la temporada para no pasarla (Victor, 2026-12-15).
        if (descansoActivo != null && !ahoraPuesto && it.temporada != null) {
          filas.add(_Fila(dia: dia, mostrarFecha: primera, ahora: true));
          primera = false;
          ahoraPuesto = true;
        }
        if (!ahoraPuesto && it.hora.compareTo(ahora) > 0) {
          filas.add(_Fila(dia: dia, mostrarFecha: primera, ahora: true));
          primera = false;
          ahoraPuesto = true;
        }
        filas.add(_Fila(dia: dia, mostrarFecha: primera, item: it));
        primera = false;
      }
      if (!ahoraPuesto) {
        final sinMas = items.every((i) => i.esTarea || i.evento == null || i.evento!.yaEmpezo);
        filas.add(_Fila(dia: dia, mostrarFecha: primera, ahora: true, vacioHoy: sinMas));
      }
    }
    // Al final, si hay eventos que se repiten (los entrenamientos se generan
    // solos), una tarjeta que dice que los nuevos aparecen solos (Victor,
    // 2026-12-11 noche).
    if (!_hayFiltros && dias.isNotEmpty && repo.eventos.any((e) => e.tipo == 'Entrenamiento')) filas.add(_Fila(dia: dias.last, fin: true));
    return filas;
  }

  int _indiceDeDia(DateTime dia) {
    final d = _diaConDescanso(dia);
    for (var i = 0; i < _filas.length; i++) {
      if (_filas[i].semana == null && !_filas[i].dia.isBefore(d)) return i;
    }
    return _filas.isEmpty ? 0 : _filas.length - 1;
  }

  /// Alto de la barra de vidrio de arriba (el timeline pasa por detrás) y
  /// del área visible: para alinear el día justo debajo de la barra.
  double _altoCabecera = 0, _altoVista = 1;
  double get _bajoCabecera => _altoVista <= 0 ? 0 : (_altoCabecera / _altoVista).clamp(0, 0.5);

  /// La lista agrega el espacio de la barra solo antes de la primera fila:
  /// para cualquier otra, el día se alinea justo debajo de la barra.
  double _alineacion(int i) => i == 0 ? 0.02 : _bajoCabecera + 0.02;

  void _irA(DateTime dia, {bool animado = true}) {
    _diaArriba = _diaConDescanso(dia);
    // Ir a otro día (calendario, búsqueda) cuenta como moverlo: ya no se vuelve solo a hoy.
    if (_diaArriba != _diaConDescanso(Fechas.hoy())) _yaDesplazo = true;
    if (!_scroll.isAttached || _filas.isEmpty) return;
    final i = _indiceDeDia(dia);
    if (animado) {
      _desplazandoProgramado = true;
      _scroll
          .scrollTo(index: i, duration: const Duration(milliseconds: 500), curve: Curves.easeInOutCubic, alignment: _alineacion(i))
          .whenComplete(() => _desplazandoProgramado = false);
    } else {
      _scroll.jumpTo(index: i, alignment: _alineacion(i));
    }
  }

  void _alternarCalendario() => _calAbierto ? _cerrarCalendario() : _abrirCalendario();

  // `_calAbierto` NO se cambia con setState: nada del build depende de él
  // (la flecha y el título siguen al controlador / al ValueNotifier), así el
  // arrastre nunca reconstruye la pantalla a mitad de camino.
  void _abrirCalendario() {
    _calAbierto = true;
    _mesPanel = _mesVisible;
    _tituloMes.value = _mesPanel;
    if (!_calMontado) setState(() => _calMontado = true);
    _remedirPanel();
    _calCtrl.animateTo(1, curve: Movimiento.curva);
  }

  void _cerrarCalendario() {
    if (!_calMontado) return;
    _calAbierto = false;
    // Al cerrar queda el mes que se estaba viendo en el calendario (como Google Calendar).
    _mesVisible = _mesPanel;
    _tituloMes.value = _mesPanel;
    _calCtrl.animateBack(0, curve: Movimiento.curva).whenComplete(() {
      if (mounted && !_calAbierto) setState(() => _calMontado = false);
    });
  }

  Widget _panelCalendario(BuildContext context) {
    // Extensión de la barra: el calendario desplegado es de vidrio, así que se
    // ve el contenido de abajo desenfocado y no un bloque sólido
    // (Victor, 2026-12-10).
    // Estilo expresivo (2026-12-10): el calendario va en una tarjeta redondeada
    // de vidrio, separada de los bordes, como en el mockup.
    return PanelCalendario(
      key: _panel,
      repo: repo,
      mesInicial: _mesPanel,
      alCambiarMes: (m) {
        _mesPanel = m;
        if (_calAbierto) _tituloMes.value = m;
      },
      alElegirDia: _elegirDia,
      alMesElegido: _mesElegido,
      alArrastrar: _arrastrar,
      alSoltar: _soltar,
      diaSeleccionado: _diaSel,
    );
  }

  /// La tarjeta de vidrio del calendario, del alto que toque según cuánto
  /// está abierto (Victor, 2026-12-11): al cerrarla con el dedo no se corta
  /// desde arriba, se achica como una pill cada vez menos alta y lo de
  /// adentro se desvanece, siguiendo al dedo.
  Widget _tarjetaCalendario(BuildContext context, double v, Widget contenido) {
    final p = context.pivot;
    final alto = _altoMedido ?? _altoPanelEstimado;
    // Sin sombra (Victor, 2026-12-11 tarde).
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, _margenPanelArriba, 12, 0),
      child: DecoratedBox(
        decoration: const BoxDecoration(),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(PivotRadios.grande),
          // Sin desenfoque: detrás va la copia del fondo (no hay nada que ver).
          child: ColoredBox(
            color: Colors.transparent,
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: PivotExpresivo.tarjetaVidrio(p)),
              child: SizedBox(
                height: (alto * v).clamp(0.0, alto),
                width: double.infinity,
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: Opacity(
                    opacity: const Interval(0.3, 1, curve: Curves.easeOut).transform(v.clamp(0.0, 1.0)),
                    child: Transform.scale(scaleY: 0.9 + 0.1 * v, alignment: Alignment.topCenter, child: contenido),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _margenPanelArriba = 4.0;

  /// Aire entre el calendario y la primera tarjeta de abajo.
  static const _aireBajoPanel = 14.0;

  /// Alto real del panel: se mide después de dibujarlo (no se puede leer en
  /// medio de un build); hasta entonces se usa uno estimado.
  double? _altoMedido;
  void _remedirPanel() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final h = _panel.currentContext?.size?.height;
      if (mounted && h != null && h > 100) _altoMedido = h;
    });
  }

  /// Cuánto baja el timeline con el calendario abierto: la tarjeta, su margen
  /// y el aire de abajo (antes no contaba el margen y lo tapaba).
  double get _altoPanel => (_altoMedido ?? _altoPanelEstimado) + _margenPanelArriba + _aireBajoPanel;

  /// Arrastre vertical (sobre el panel o sobre el nombre del mes): el
  /// calendario sigue al dedo, como en Google Calendar.
  void _arrastrar(double dy) {
    if (_buscando) return;
    if (!_calMontado) {
      if (dy <= 0) return;
      _mesPanel = _mesVisible;
      setState(() => _calMontado = true);
      _remedirPanel();
    }
    _calCtrl.value = (_calCtrl.value + dy / _altoPanel).clamp(0.0, 1.0);
  }

  void _soltar(double velocidad) {
    if (!_calMontado) return;
    final abrir = velocidad.abs() > 300 ? velocidad > 0 : _calCtrl.value > 0.5;
    if (abrir) {
      _abrirCalendario();
    } else {
      _cerrarCalendario();
    }
  }

  /// Tocar un día: el panel queda abierto y el timeline va a esa fecha.
  Future<void> _elegirDia(DateTime dia) async {
    setState(() => _diaSel = dia);
    await repo.asegurarMes(dia);
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _irA(dia));
  }

  /// Deslizar a otro mes en el panel lleva el timeline a ese mes (a hoy si
  /// es el mes actual, si no al día 1).
  Future<void> _mesElegido(DateTime mes) async {
    final hoy = Fechas.hoy();
    final destino = (mes.year == hoy.year && mes.month == hoy.month) ? hoy : DateTime(mes.year, mes.month, 1);
    await repo.asegurarMes(destino);
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _irA(destino));
  }

  /// Identidad estable de una fila entre cargas.
  String _claveFila(_Fila f) =>
      '${Fechas.iso(f.dia)}|${f.semana != null ? 's' : ''}|${f.ahora ? 'a' : ''}|${f.item?.evento?.id ?? (f.item?.cumple == null ? null : '${f.item!.cumple!.nombre}${f.item!.cumple!.esAniversario ? '-aniv' : ''}') ?? f.item?.temporada?.id ?? ''}';

  void _mantenerAncla(List<_Fila> antes, List<_Fila> despues) {
    if (_desplazandoProgramado || !_scroll.isAttached || antes.isEmpty) return;
    final vis = _posiciones.itemPositions.value.where((p) => p.itemTrailingEdge > 0).toList()..sort((a, b) => a.index.compareTo(b.index));
    if (vis.isEmpty || vis.first.index >= antes.length) return;
    final clave = _claveFila(antes[vis.first.index]);
    final nuevo = despues.indexWhere((f) => _claveFila(f) == clave);
    if (nuevo < 0 || nuevo == vis.first.index) return;
    final borde = vis.first.itemLeadingEdge;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.isAttached) _scroll.jumpTo(index: nuevo, alignment: borde);
    });
  }

  void _limpiarFiltros() {
    _consulta = '';
    _textoBusqueda.clear();
    _quitarFiltros();
  }

  // ─── Construcción ───────────────────────────────────────────────────────

  void _revisarRuletas() => RuletasPendientes.revisar(repo);

  void _alCambiarRuletas() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final antes = _filas;
        // Las filas solo se recalculan si cambió algo que las afecta.
        final ahora = Fechas.ahoraEcuador();
        final claveFilas = Object.hash(
          identityHashCode(repo.eventos),
          identityHashCode(repo.cumples),
          repo.eventos.length,
          Object.hash(identityHashCode(_tareas.mias), identityHashCode(_tareas.tablero), _vista),
          _consulta,
          Object.hashAll(_filtroLugar),
          Object.hashAll(_filtroTipo),
          Object.hashAll(_filtroArea),
          ahora.day,
          ahora.hour,
          ahora.minute,
        );
        if (claveFilas != _claveFilas) {
          _filas = _armarFilas();
          _claveFilas = claveFilas;
          // La tarjeta que señala el tour: el primer evento de hoy en adelante.
          final hoy = Fechas.hoy();
          _idTarjetaTour = _filas.where((f) => f.item?.evento != null && !f.dia.isBefore(hoy)).map((f) => f.item!.evento!.id).firstOrNull;
        }
        // Filtrar o quitar filtros no mueve el timeline (bug, Victor
        // 2026-11-12: quitaba el filtro y aparecía en octubre).
        final firmaFiltros = Object.hash(_vista, Object.hashAll(_filtroLugar), Object.hashAll(_filtroTipo), Object.hashAll(_filtroArea));
        if (_firmaFiltros != null && firmaFiltros != _firmaFiltros && _saltoInicialHecho) {
          final dia = _diaArriba ?? Fechas.hoy();
          WidgetsBinding.instance.addPostFrameCallback((_) => _irA(dia, animado: false));
        }
        _firmaFiltros = firmaFiltros;
        final firma = Object.hash(identityHashCode(repo.eventos), identityHashCode(repo.cumples));
        if (_firmaDatos != null && firma != _firmaDatos && _saltoInicialHecho) {
          if (_yaDesplazo) {
            _mantenerAncla(antes, _filas);
          } else {
            WidgetsBinding.instance.addPostFrameCallback((_) => _saltoAHoy());
          }
        }
        _firmaDatos = firma;
        if (!_saltoInicialHecho && repo.eventos.isNotEmpty) {
          _saltoInicialHecho = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _saltoAHoy();
            // Por si la barra o la lista terminan de acomodarse después.
            Future.delayed(const Duration(milliseconds: 350), _saltoAHoy);
            Future.delayed(const Duration(milliseconds: 900), _tourSiCorresponde);
          });
        }
        final panel = _calMontado ? RepaintBoundary(child: _panelCalendario(context)) : null;
        return PopScope(
          // Atrás (botón o gesto) primero cierra el buscador o el calendario;
          // recién sin nada abierto sale de la app.
          canPop: !_buscando && !_buscandoTareas && !_calMontado && _seccion == 0,
          onPopInvokedWithResult: (hecho, _) {
            if (hecho) return;
            if (_buscandoTareas) {
              setState(() => _buscandoTareas = false);
            } else if (_seccion != 0) {
              _irASeccion(0);
            } else if (_buscando) {
              _cerrarBusqueda();
            } else {
              _cerrarCalendario();
            }
          },
          child: Scaffold(
            // En Tareas el botón para crear va dentro del tablero, encima de
            // los encabezados fijos de abajo (Victor, 2026-12-11 noche).
            floatingActionButton: _seccion == 2
                ? null
                : _seccion != 0 || _acciones.isEmpty || _buscando
                ? null
                // Con una sola opción, el botón dice cuál es (Victor, 2026-11-17).
                : _acciones.length == 1
                ? FloatingActionButton.extended(key: _kMas, onPressed: _abrirAcciones, icon: Icon(_acciones.first.icono), label: Text(_acciones.first.texto))
                : FloatingActionButton(key: _kMas, tooltip: 'Crear', onPressed: _abrirAcciones, child: const Icon(Symbols.add_rounded)),
            // Barra de vidrio (Victor, 2026-11-13): el timeline pasa por detrás
            // de la barra desenfocado; el calendario es sólido y baja debajo.
            body: LayoutBuilder(
              builder: (context, caja) {
                _altoVista = caja.maxHeight;
                // Con el calendario abierto la barra queda sólida; el cambio es
                // con fundido (Victor, 2026-11-14: antes pasaba de golpe).
                // Estilo expresivo (2026-12-10): sin franja; los controles flotan
                // en pills de vidrio y el contenido se desvanece arriba.
                // Mismos márgenes que la barra común (`BarraPivot`): la barra
                // no queda más arriba ni más abajo al cambiar de sección
                // (Victor, 2026-12-16).
                final cabecera = VeloArriba(
                  margenAbajo: margenVerticalBarra,
                  child: SizedBox(
                    child: SafeArea(
                      bottom: false,
                      child: _Medida(
                        alMedir: (alto) {
                          // Alineado al píxel del teléfono (Victor, 2026-12-12):
                          // lo que reservan Novedades y Tareas se pinta con la
                          // copia del fondo (`FondoCopia`) y, con una fracción,
                          // la copia y la cabecera se encontraban en un borde y
                          // asomaba una línea de 1 px.
                          final total = _alPixel(context, alto + MediaQuery.paddingOf(context).top);
                          if ((total - _altoCabecera).abs() > 0.5) {
                            setState(() => _altoCabecera = total);
                            if (_saltoInicialHecho && !_buscando) WidgetsBinding.instance.addPostFrameCallback((_) => _saltoAHoy());
                          }
                        },
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Solo fundido (Victor, 2026-11-27: con SizeTransition las dos
                            // barras se encogían a la vez y la cabecera daba un salto).
                            AnimatedSwitcher(
                              duration: Movimiento.corto,
                              layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
                              transitionBuilder: (c, a) => FadeTransition(opacity: a, child: c),
                              child: _buscandoTareas ? _barraBusquedaTareas(context) : (_buscando ? _barraBusqueda(context) : _barraNormal(context)),
                            ),
                            AnimatedSize(
                              duration: Movimiento.medio,
                              curve: Movimiento.curva,
                              alignment: Alignment.topCenter,
                              child: _buscando || _seccion != 0 ? const SizedBox(width: double.infinity) : _cabeceraTareas(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
                final secciones = AltoCabecera(
                  alto: _altoCabecera,
                  child: Stack(
                    children: [
                      if (_visitadas.contains(1)) Positioned.fill(child: _capa(1, _novedades())),
                      if (_visitadas.contains(2))
                        Positioned.fill(
                          // Tareas es Pro (Victor, 19-12-2026).
                          child: _capa(
                            2,
                            esPro(repo.sesion)
                                ? TareasScreen(key: _kTareasPestana, repo: _tareas, embebida: true)
                                : PantallaPro(funcion: FuncionPro.tareas, sesion: repo.sesion),
                          ),
                        ),
                    ],
                  ),
                );
                // Deslizar a los lados cambia de pestaña siguiendo al dedo
                // (Victor, 2026-12-15): Calendario, Novedades y Tareas.
                return Stack(
                  children: [
                    Positioned.fill(
                      child: ZonaArrastrePestanas(
                        indice: _seccion,
                        cantidad: 3,
                        activo: !_buscando && !_calMontado,
                        alElegir: _irASeccion,
                        child: Stack(
                          children: [
                            // Calendario sobre el timeline. Para que abrir/cerrar (también
                            // con el dedo) sea fluido, nada cambia de tamaño mientras se
                            // mueve: el panel baja desde la barra y el timeline se corre
                            // hacia abajo con transformaciones (solo se repinta, no se
                            // vuelve a medir cada fila en cada cuadro).
                            Positioned.fill(
                              child: _capa(
                                0,
                                ClipRect(
                                  child: AnimatedBuilder(
                                    // El panel se arma una sola vez por build: en cada cuadro
                                    // solo cambian las transformaciones (instancia idéntica =
                                    // Flutter no lo reconstruye).
                                    animation: _calCtrl,
                                    builder: (context, hijo) {
                                      final alto = _altoPanel;
                                      final v = _calCtrl.value;
                                      return Stack(
                                        children: [
                                          Positioned.fill(
                                            child: Transform.translate(
                                              offset: Offset(0, alto * v),
                                              // Con el calendario abierto, lo que estaba detrás de la
                                              // barra no asoma debajo del calendario. Se desvanece al
                                              // ritmo del calendario en vez de desaparecer de golpe
                                              // (Victor, 2026-12-11 tarde).
                                              child: v <= 0 ? hijo! : _desvanecerArriba(context, v, hijo!),
                                            ),
                                          ),
                                          // Detrás del calendario no se ve nada (Victor, 2026-12-11
                                          // noche): una copia del fondo tapa desde arriba hasta el
                                          // final de la tarjeta y se desvanece en el aire de abajo.
                                          if (panel != null && v > 0)
                                            Positioned(
                                              left: 0,
                                              right: 0,
                                              top: 0,
                                              height: _altoCabecera + _margenPanelArriba + (_altoMedido ?? _altoPanelEstimado) * v + _aireBajoPanel,
                                              child: Opacity(
                                                opacity: (v * 4).clamp(0.0, 1.0),
                                                child: FondoCopia(
                                                  solido: _altoCabecera + _margenPanelArriba + (_altoMedido ?? _altoPanelEstimado) * v,
                                                  fundido: _aireBajoPanel,
                                                ),
                                              ),
                                            ),
                                          if (panel != null) Positioned(left: 0, right: 0, top: _altoCabecera, child: _tarjetaCalendario(context, v, panel)),
                                        ],
                                      );
                                    },
                                    // Con el calendario abierto, arrastrar el timeline mueve
                                    // todo junto (acordeón) en vez de desplazarlo por dentro.
                                    // Una capa transparente encima del timeline se queda con los
                                    // arrastres verticales (gana antes que la lista) y deja
                                    // pasar los toques a las tarjetas. Así la lista nunca
                                    // cambia de física (bug real 1.0.15: al cambiarla, después
                                    // no se podía volver hacia arriba y saltaba el "tirar para
                                    // actualizar").
                                    child: Stack(
                                      children: [
                                        RepaintBoundary(
                                          child: AnimatedSwitcher(duration: Movimiento.medio, child: _cuerpo(context)),
                                        ),
                                        if (_calMontado)
                                          Positioned.fill(
                                            child: GestureDetector(
                                              behavior: HitTestBehavior.translucent,
                                              onVerticalDragUpdate: (d) => _arrastrar(d.delta.dy),
                                              onVerticalDragEnd: (d) => _soltar(d.primaryVelocity ?? 0),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned.fill(child: secciones),
                          ],
                        ),
                      ),
                    ),
                    Positioned(left: 0, right: 0, top: 0, child: cabecera),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _barraNormal(BuildContext context) {
    final p = context.pivot;
    return Padding(
      key: const ValueKey('normal'),
      padding: const EdgeInsets.fromLTRB(margenLateralBarra, margenVerticalBarra, margenLateralBarra, margenVerticalBarra),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Con un mes largo («Septiembre 2027») se achica en vez de cortarse.
          // Las confirmaciones cortas salen aquí, en la pill de la barra
          // (Victor, 2026-12-16); con la búsqueda abierta siguen por el toast.
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AvisoEnBarra(enBusqueda: _buscando || _buscandoTareas, hijo: _tabsSecciones(context)),
            ),
          ),
          const SizedBox(width: 8),
          // El punto sigue hasta la barra de abajo (Victor, 2026-11-22).
          // También si hay una ruleta del amigo secreto por girar (Victor, 2026-12-05).
          Builder(
            builder: (context) {
              final hay = (_bandeja.esPivot && _bandeja.total > 0) || _cursos.nuevos || _tareas.disponibles.isNotEmpty || RuletasPendientes.hayAlgo;
              if (Navegacion.puntoCalendario.value != hay) {
                WidgetsBinding.instance.addPostFrameCallback((_) => Navegacion.puntoCalendario.value = hay);
              }
              return const SizedBox.shrink();
            },
          ),
          // Filtros y Buscar son del Calendario o de Tareas. En Novedades no
          // hay pill: entre Tareas y Novedades aparece y desaparece deslizando
          // el ancho, como el filtro de Liga (Victor, 2026-12-17). Entre
          // Calendario y Tareas el contenido del pill se cambia con fundido.
          AnimatedSize(
            key: const ValueKey('pills-filtro-barra'),
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            child: _seccion == 1
                ? const SizedBox.shrink(key: ValueKey('sin'))
                : AnimatedSwitcher(
                    duration: Movimiento.medio,
                    transitionBuilder: (c, a) => FadeTransition(
                      opacity: a,
                      child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(a), child: c),
                    ),
                    child: _seccion == 2
                        ? PillFlotante(
                            key: const ValueKey('tareas'),
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Builder(
                              builder: (context) {
                                final t = _kTareasPestana.currentState;
                                final q = t?.consulta.trim() ?? '';
                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    BotonFiltros(
                                      activos: t?.hayFiltros ?? false,
                                      alTocar: () async {
                                        await _kTareasPestana.currentState?.abrirFiltros();
                                        if (mounted) setState(() {});
                                      },
                                    ),
                                    IconoFlotante(
                                      tooltip: q.isEmpty ? 'Buscar tareas' : 'Buscar tareas ("$q")',
                                      icono: Badge(
                                        isLabelVisible: q.isNotEmpty,
                                        smallSize: 9,
                                        backgroundColor: p.marca,
                                        child: const Icon(Symbols.search_rounded),
                                      ),
                                      alTocar: () => setState(() => _buscandoTareas = true),
                                    ),
                                  ],
                                );
                              },
                            ),
                          )
                        : PillFlotante(
                            key: const ValueKey('con'),
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                BotonFiltros(
                                  key: _kFiltros,
                                  activos: _cantidadFiltros > 0,
                                  alTocar: () {
                                    _cerrarCalendario();
                                    _abrirFiltros();
                                  },
                                ),
                                IconoFlotante(
                                  key: _kBuscar,
                                  tooltip: _consulta.trim().isEmpty ? 'Buscar' : 'Buscar ("${_consulta.trim()}")',
                                  icono: Badge(
                                    isLabelVisible: _consulta.trim().isNotEmpty,
                                    smallSize: 9,
                                    backgroundColor: p.marca,
                                    child: const Icon(Symbols.search_rounded),
                                  ),
                                  alTocar: () {
                                    _cerrarCalendario();
                                    setState(() => _buscando = true);
                                    WidgetsBinding.instance.addPostFrameCallback((_) => _focoBusqueda.requestFocus());
                                  },
                                ),
                              ],
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  /// Buscar en la pestaña Tareas (Victor, 2026-12-11 tarde): el mismo campo
  /// flotante del Calendario, sobre las tareas que se ven.
  Widget _barraBusquedaTareas(BuildContext context) {
    final t = _kTareasPestana.currentState;
    return Padding(
      key: const ValueKey('busqueda-tareas'),
      padding: const EdgeInsets.fromLTRB(margenLateralBarra, margenVerticalBarra, margenLateralBarra, margenVerticalBarra),
      // Sin botón de cerrar al lado: la × del buscador hace las dos cosas
      // (Victor, 2026-12-11).
      child: t == null
          ? const SizedBox.shrink()
          : CampoBusquedaBarra(
              controller: t.controladorBusqueda,
              hint: 'Buscar en tareas',
              onChanged: (v) => setState(() => t.buscar(v)),
              onLimpiar: () => setState(() => t.buscar('')),
              onCerrar: () {
                FocusScope.of(context).unfocus();
                setState(() => _buscandoTareas = false);
              },
            ),
    );
  }

  void _cerrarBusqueda() {
    FocusScope.of(context).unfocus();
    setState(() => _buscando = false);
    WidgetsBinding.instance.addPostFrameCallback((_) => _irA(Fechas.hoy(), animado: false));
  }

  /// Una sola ×: con texto borra y, vacía, cierra la búsqueda (la búsqueda
  /// queda guardada). Si hay filtros activos se respetan, y debajo se avisa con
  /// "Con filtros: … · Quitar" (Victor, 2026-12-11).
  Widget _barraBusqueda(BuildContext context) {
    final p = context.pivot;
    return Padding(
      key: const ValueKey('busqueda'),
      padding: const EdgeInsets.fromLTRB(margenLateralBarra, margenVerticalBarra, margenLateralBarra, margenVerticalBarra),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CampoBusquedaBarra(
            controller: _textoBusqueda,
            focusNode: _focoBusqueda,
            hint: 'Buscar en calendario',
            onChanged: (v) => _cambiarFiltros(() => _consulta = v),
            onCerrar: _cerrarBusqueda,
          ),
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: _cantidadFiltros == 0
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 0, 0),
                    child: Row(
                      children: [
                        Icon(Symbols.tune_rounded, size: 16, color: p.textoSecundario),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Con filtros: $_resumenFiltros',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13.5, color: p.textoSecundario),
                          ),
                        ),
                        TextButton(onPressed: () => _cambiarFiltros(_quitarFiltros), child: const Text('Quitar filtros')),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// Hoja de filtros (todo en un lugar, Victor 2026-11-12): qué mostrar,
  /// tipo y lugar de evento (solo opciones que existen en lo que coincide
  /// con la búsqueda y el otro filtro) y área de tarea. Se aplican al
  /// instante.
  Future<void> _abrirFiltros() async {
    FocusScope.of(context).unfocus();
    await abrirHoja<void>(
      context,
      builder: (hoja) => StatefulBuilder(
        builder: (hoja, refrescar) {
          void elegir(VoidCallback cambio) {
            _cambiarFiltros(cambio);
            refrescar(() {});
          }

          // Una fila que se desliza de lado, con varios elegibles a la vez
          // (Victor, 2026-11-12): la hoja no crece con muchos tipos o lugares.
          Widget grupo(String texto, Set<String> valor, List<String> opciones) {
            final todas = {...opciones, ...valor}.toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TituloFiltro(texto),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: SizedBox(
                    height: 40,
                    // Se desvanece en los bordes en vez de cortarse (Victor, 2026-12-09).
                    // Sin sangria: el AnimatedSize de arriba recorta en su borde.
                    child: BordesDifuminados(
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final (i, o) in [null, ...todas].indexed)
                            Padding(
                              padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
                              child: ChipFiltro(
                                texto: o == null ? 'Todos' : etiquetaTipoEvento(o),
                                elegido: o == null ? valor.isEmpty : valor.contains(o),
                                alTocar: (_) => elegir(() {
                                  if (o == null) {
                                    valor.clear();
                                  } else if (!valor.remove(o)) {
                                    valor.add(o);
                                  }
                                }),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          }

          final areas = <String>{for (final m in _tareas.mias) m.tarea.area, for (final t in _tareas.tablero) t.area}.toList()..sort();
          return HojaFiltros(
            hayFiltros: _cantidadFiltros > 0,
            alQuitar: () => elegir(_quitarFiltros),
            alListo: () => Navigator.of(hoja).pop(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const TituloFiltro('Mostrar'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: GrupoConectado<_Vista>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: _Vista.todo, label: Text('Todo')),
                      ButtonSegment(value: _Vista.eventos, label: Text('Eventos')),
                      ButtonSegment(value: _Vista.tareas, label: Text('Tareas')),
                    ],
                    selected: {_vista},
                    onSelectionChanged: (s) => elegir(() {
                      _vista = s.first;
                      if (_vista == _Vista.tareas) {
                        _filtroLugar = {};
                        _filtroTipo = {};
                      }
                      if (_vista == _Vista.eventos) _filtroArea = {};
                    }),
                  ),
                ),
                AnimatedSize(
                  duration: Movimiento.medio,
                  curve: Movimiento.curva,
                  alignment: Alignment.topCenter,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_vista != _Vista.tareas) ...[grupo('Tipo de evento', _filtroTipo, _opcionesTipo()), grupo('Lugar', _filtroLugar, _opcionesLugar())],
                      if (_vista != _Vista.eventos && areas.isNotEmpty) grupo('Área de tarea', _filtroArea, areas),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Sin eventos, cumpleaños, temporadas ni tareas en el Calendario (Victor,
  /// 2026-12-15): se muestra la tarjeta para crear en vez de la fecha vacía.
  /// Solo cuenta en la pestaña Calendario; Novedades y Tareas tienen las suyas.
  bool get _calendarioVacio =>
      _seccion == 0 &&
      !_hayFiltros &&
      repo.eventos.isEmpty &&
      repo.cumples.isEmpty &&
      repo.aniversarios.isEmpty &&
      repo.temporadas.isEmpty &&
      _itemsTareas().isEmpty &&
      !_tareas.mias.any(_atrasada);

  Widget _calendarioSinEventos(BuildContext context) {
    final puedeEvento = repo.sesion.esAdmin;
    final puedeFiesta = !puedeEvento && repo.sesion.puedeCrearSocial;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4 + _altoCabecera, 16, aireAbajo(context)),
      children: [
        TarjetaCrear(
          icono: Symbols.event_rounded,
          titulo: 'Está un poco vacío…',
          texto: 'Aquí aparecen los eventos de la liga: entrenamientos, partidos y fiestas.',
          boton: puedeEvento
              ? 'Crear un evento'
              : puedeFiesta
              ? 'Crear una fiesta'
              : null,
          alTocar: puedeEvento || puedeFiesta ? _crearEvento : null,
          seccion: 'eventos',
        ),
      ],
    );
  }

  Widget _cuerpo(BuildContext context) {
    final p = context.pivot;
    if (repo.cargando && repo.eventos.isEmpty) return const Esqueleto(forma: FormaEsqueleto.tarjetas);
    if (repo.error != null && repo.eventos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(repo.error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              OutlinedButton(onPressed: () => repo.cargar(forzar: true), child: const Text('Reintentar')),
            ],
          ),
        ),
      );
    }
    if (_calendarioVacio) return _calendarioSinEventos(context);
    if (_filas.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _hayFiltros
                    ? 'No hay resultados con esos filtros'
                    : _vista == _Vista.tareas
                    ? 'No hay tareas aún registradas'
                    : _vista == _Vista.eventos
                    ? 'No hay eventos aún registrados'
                    : 'No hay nada aún registrado',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textoSecundario),
              ),
              const SizedBox(height: 12),
              // Con texto y filtros: buscar lo mismo sin filtros.
              if (_consulta.trim().isNotEmpty && _cantidadFiltros > 0)
                FilledButton.tonal(onPressed: () => _cambiarFiltros(_quitarFiltros), child: const Text('Buscar en todo'))
              else if (_cantidadFiltros > 0)
                OutlinedButton(onPressed: () => _cambiarFiltros(_quitarFiltros), child: const Text('Quitar filtros'))
              else
                OutlinedButton(onPressed: () => _cambiarFiltros(_limpiarFiltros), child: const Text('Quitar búsqueda')),
            ],
          ),
        ),
      );
    }
    // Con el calendario abierto el timeline NO se desplaza por dentro: el
    // arrastre mueve todo junto (calendario + timeline pegado debajo), como
    // un acordeón, igual que Google Calendar. Cerrado, scrollea normal.
    final lista = NotificationListener<ScrollNotification>(
      onNotification: _alScrollearTimeline,
      child: Sincroniza(
        key: _kLista,
        edgeOffset: _altoCabecera,
        onRefresh: () => Future.wait([repo.cargar(forzar: true), _bandeja.cargar(forzar: true), _bandeja.cargarMia(), _cargarCursos()]),
        child: ScrollablePositionedList.builder(
          itemScrollController: _scroll,
          itemPositionsListener: _posiciones,
          // Al volver a aparecer (después de un filtro sin resultados) sigue en el mismo día.
          initialScrollIndex: _filas.isEmpty ? 0 : _indiceDeDia(_diaArriba ?? Fechas.hoy()),
          initialAlignment: _alineacion(_filas.isEmpty ? 0 : _indiceDeDia(_diaArriba ?? Fechas.hoy())),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(8, 4 + _altoCabecera, 16, aireAbajo(context) + (_calMontado ? _altoPanel : 0)),
          itemCount: _filas.length,
          itemBuilder: (context, i) => _fila(context, _filas[i]),
        ),
      ),
    );
    return lista;
  }

  /// Con el calendario abierto, scrollear el timeline lo va cerrando junto
  /// con el dedo; al soltar termina de cerrarse o vuelve a abrirse.
  final bool _colapsandoPorScroll = false;
  bool _alScrollearTimeline(ScrollNotification n) {
    if (n is ScrollStartNotification) _scrollDelUsuario = n.dragDetails != null;
    if (_scrollDelUsuario) _yaDesplazo = true;
    if (n is ScrollEndNotification) _scrollDelUsuario = false;
    return false;
  }

  Widget _fila(BuildContext context, _Fila f) {
    final p = context.pivot;
    if (f.fin) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(8, 8, 0, 8),
        child: BannerAyuda(
          titulo: 'Hasta aquí llegan los eventos',
          texto: 'Los nuevos aparecen solos con el tiempo: los entrenamientos y los eventos que se repiten se agregan cada semana.',
        ),
      );
    }
    final esHoy = f.dia == Fechas.hoy();
    final Widget contenido;
    Widget? punto;
    if (f.semana != null) {
      contenido = Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          Fechas.rangoSemana(f.semana!),
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.textoSecundario),
        ),
      );
    } else if (f.ahora) {
      contenido = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _lineaAhora(p),
          if (f.vacioHoy)
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: Text('Sin más eventos hoy', style: TextStyle(fontSize: 14, color: p.textoSecundario)),
            ),
        ],
      );
    } else {
      punto = _punto(p, f.item!);
      contenido = f.item!.mia != null
          ? _TarjetaMiTarea(
              mia: f.item!.mia!,
              alAbrir: () => _abrirTarea(f.item!.mia!.tarea, mia: f.item!.mia!.terminada ? null : f.item!.mia),
            )
          : f.item!.grupo != null
          ? _GrupoTareas(tareas: f.item!.grupo!, alAbrir: (t) => _abrirTarea(t))
          : f.item!.temporada != null
          ? _TarjetaDescanso(temporada: f.item!.temporada!, repo: repo)
          : f.item!.cumple != null
          ? TarjetaCumple(cumple: f.item!.cumple!)
          : f.item!.evento!.id == _idTarjetaTour
          ? KeyedSubtree(
              key: _kTarjeta,
              child: _TarjetaEvento(evento: f.item!.evento!, repo: repo, alAbrir: () => _abrirDetalle(f.item!.evento!)),
            )
          : _TarjetaEvento(evento: f.item!.evento!, repo: repo, alAbrir: () => _abrirDetalle(f.item!.evento!));
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: _anchoFecha, child: f.mostrarFecha ? _columnaFecha(p, f.dia, esHoy) : null),
          SizedBox(
            width: _anchoRiel,
            child: Stack(
              children: [
                Positioned(left: 13, top: 0, bottom: 0, child: Container(width: 2, color: p.lineaTimeline)),
                if (punto != null) Positioned(left: 7, top: 18, child: punto),
              ],
            ),
          ),
          Expanded(
            child: Padding(padding: const EdgeInsets.only(top: 4, bottom: 14), child: contenido),
          ),
        ],
      ),
    );
  }

  bool get _esAdmin => repo.sesion.esAdmin && repo.sesion.adminToken != null;

  void _abrirTarea(Tarea t, {MiTarea? mia}) => SubAjustes.abrir(context, TareaScreen(repo: _tareas, tarea: t, mia: mia));

  void _abrirTablero() => _irASeccion(2);

  /// Cambia de pestaña (Calendario, Novedades o Tareas) en el lugar.
  void _irASeccion(int i) {
    if (i == _seccion) return;
    _cerrarCalendario();
    FocusScope.of(context).unfocus();
    setState(() {
      _adelante = i > _seccion;
      _seccion = i;
      _visitadas.add(i);
      if (_buscando && i != 0) _buscando = false;
      if (i != 2) _buscandoTareas = false;
    });
    if (i == 1) unawaited(_cargarCursos());
  }

  /// La bandeja abre Novedades: notificaciones, tareas, clases y fiestas.
  Future<void> _abrirActividad([PestanaActividad inicial = PestanaActividad.notificaciones]) async {
    if (inicial == PestanaActividad.tareas) return _irASeccion(2);
    if (inicial != PestanaActividad.notificaciones) {
      setState(() {
        _inicialActividad = inicial;
        _vezActividad++;
      });
    }
    _irASeccion(1);
  }

  Widget _novedades() => KeyedSubtree(
    key: ValueKey('novedades-$_vezActividad'),
    child: ActividadScreen(
      embebida: true,
      eventos: repo,
      bandeja: _bandeja,
      tareas: _tareas,
      verClases: _esAdmin || repo.sesion.esCoach || _cursos.hay,
      // Pagos solo si paga cuota o tiene pagos con el equipo (Victor, 2026-11-20).
      verPagos: PagosScreen.tieneAlgo(repo.cuota),
      cursosNuevos: _cursos.nuevos,
      inicial: _inicialActividad,
      alCrearSocial: _alCrearSocial,
      alCrearEvento: _alCrearEvento,
      alVerTareas: () => _irASeccion(2),
      alVerCursos: () {
        unawaited(marcarCursosVistos(_cursos.ids));
        setState(() => _cursos = EstadoCursos(_cursos.ids, false));
      },
    ),
  );

  /// Una capa de sección: la elegida entra con fundido y un leve
  /// deslizamiento después de que la otra se fue (sin dos a la vez).
  Widget _capa(int i, Widget hijo) {
    final activa = _seccion == i;
    return IgnorePointer(
      ignoring: !activa,
      child: AnimatedOpacity(
        opacity: activa ? 1 : 0,
        duration: Movimiento.largo,
        curve: activa ? const Interval(0.35, 1, curve: Curves.easeOut) : const Interval(0, 0.35, curve: Curves.easeIn),
        child: AnimatedSlide(
          offset: activa ? Offset.zero : Offset(_adelante == (i < _seccion) ? -0.04 : 0.04, 0),
          duration: Movimiento.largo,
          curve: Movimiento.curva,
          // Las animaciones de la sección oculta quedan quietas.
          child: TickerMode(enabled: activa, child: hijo),
        ),
      ),
    );
  }

  /// Pestañas Calendario, Novedades y Tareas (como la barra de abajo). En la
  /// del Calendario se lee el mes; tocarla abre el calendario del mes.
  Widget _tabsSecciones(BuildContext context) {
    final p = context.pivot;
    final t = Theme.of(context).textTheme;
    final mes = ValueListenableBuilder<DateTime>(
      valueListenable: _tituloMes,
      builder: (context, mesTitulo, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSwitcher(
            duration: Movimiento.medio,
            transitionBuilder: (c, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, 0.25), end: Offset.zero).animate(a),
                child: c,
              ),
            ),
            layoutBuilder: (actual, previos) => Stack(alignment: Alignment.centerLeft, children: [...previos, ?actual]),
            child: Text(
              mesTitulo.year == Fechas.hoy().year ? Fechas.mesNombre(mesTitulo) : Fechas.mesAnio(mesTitulo),
              key: ValueKey('${mesTitulo.year}-${mesTitulo.month}'),
              style: t.titleMedium?.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700, color: PivotExpresivo.sobreActivo(p)),
            ),
          ),
          const SizedBox(width: 2),
          // La flecha gira siguiendo al calendario (también con el dedo).
          RotationTransition(
            turns: Tween(begin: 0.0, end: 0.5).animate(_calCtrl),
            child: Icon(Symbols.keyboard_arrow_down_rounded, size: 20, color: PivotExpresivo.sobreActivo(p)),
          ),
        ],
      ),
    );
    final hayNovedades = (_bandeja.esPivot && _bandeja.total > 0) || _bandeja.hayNovedades || _cursos.nuevos || RuletasPendientes.hayAlgo;
    return GestureDetector(
      onVerticalDragUpdate: _seccion == 0 ? (d) => _arrastrar(d.delta.dy) : null,
      onVerticalDragEnd: _seccion == 0 ? (d) => _soltar(d.primaryVelocity ?? 0) : null,
      child: TabsFlotantes(
        indice: _seccion,
        alElegir: _irASeccion,
        alTocarElegida: _seccion == 0 ? _alternarCalendario : null,
        tabs: [
          TabFlotante(clave: _kMes, icono: Symbols.calendar_month_rounded, texto: 'Calendario', etiqueta: mes),
          TabFlotante(
            clave: _kBandeja,
            icono: Symbols.inbox,
            texto: 'Novedades',
            insignia: (ic) => Badge(
              isLabelVisible: hayNovedades,
              smallSize: 9,
              backgroundColor: p.marca,
              label: _bandeja.esPivot && _bandeja.total > 0 ? Text('${_bandeja.total}') : null,
              child: ic,
            ),
          ),
          TabFlotante(
            clave: _kTareas,
            icono: Symbols.checklist,
            texto: 'Tareas',
            insignia: (ic) =>
                Badge(isLabelVisible: _tareas.disponibles.isNotEmpty, backgroundColor: p.marca, label: Text('${_tareas.disponibles.length}'), child: ic),
          ),
        ],
      ),
    );
  }

  /// Bajo la barra: las tareas atrasadas (fijas, en rojo) y el acceso a las
  /// que están para tomar. Qué se muestra se elige en el botón de filtros.
  Widget _cabeceraTareas(BuildContext context) {
    final p = context.pivot;
    final atrasadas = _vista == _Vista.eventos || !esPro(repo.sesion) ? const <MiTarea>[] : _tareas.mias.where(_atrasada).toList();
    final libres = _tareas.disponibles;
    final maxPts = libres.fold<int>(0, (a, t) => t.puntos > a ? t.puntos : a);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSize(
          duration: Movimiento.medio,
          curve: Movimiento.curva,
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Notificaciones apagadas: aviso fijo (Victor, 2026-11-18).
              BannerAvisos(api: repo.sesion.api),
              for (final m in atrasadas.take(2))
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: Material(
                    color: p.suave,
                    borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                      onTap: () => _abrirTarea(m.tarea, mia: m),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        child: Row(
                          children: [
                            Icon(Symbols.warning_amber_rounded, size: 20, color: p.marcaTexto),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${m.tarea.titulo} · ${textoVence(m.vence)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.sobreSuave),
                              ),
                            ),
                            Icon(Symbols.chevron_right_rounded, color: p.sobreSuave),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (atrasadas.length > 2)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 16, 0),
                  child: Text('y ${atrasadas.length - 2} atrasadas más', style: TextStyle(fontSize: 12.5, color: p.marcaTexto)),
                ),
              if (_vista != _Vista.eventos && esPro(repo.sesion) && libres.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 2),
                  child: _vista == _Vista.tareas
                      ? _FranjaParaTomar(tareas: libres, alAbrir: (t) => _abrirTarea(t), alVerTodas: _abrirTablero)
                      : Material(
                          color: p.tarjeta,
                          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                            onTap: _abrirTablero,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              child: Row(
                                children: [
                                  Icon(Symbols.add_task_rounded, size: 20, color: p.marcaTexto),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Para tomar · ${libres.length == 1 ? '1 tarea' : '${libres.length} tareas'}${maxPts > 0 ? ' · hasta +$maxPts' : ''}',
                                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: p.texto),
                                    ),
                                  ),
                                  Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
                                ],
                              ),
                            ),
                          ),
                        ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  void _reservar(TipoReserva t) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReservaScreen(repo: repo, tipo: t),
      ),
    );
  }

  Future<void> _tourSiCorresponde() async {
    if (!mounted || _buscando || _calMontado || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    // El texto del "+" nombra lo que tiene el menú de esta persona.
    // Frase natural según el menú: "Toca aquí para reservar tus clases o crear eventos."
    const verbos = {
      'Reserva por clase': 'reservar tus clases',
      'Reserva por mes': 'pagar tu mensualidad',
      'Asistencia anticipada': 'marcar tu asistencia a varios entrenamientos de una vez',
    };
    final nombres = [for (final a in _acciones) verbos[a.texto] ?? a.texto.toLowerCase()];
    final lista = nombres.length <= 1 ? nombres.join() : '${nombres.sublist(0, nombres.length - 1).join(', ')} o ${nombres.last}';
    final crea = repo.sesion.esAdmin || repo.sesion.puedeCrearSocial;
    await Tour.mostrarSiCorresponde(
      context,
      // v3 (Victor, 2026-11-20): la casita, Filtros y Buscar; los eventos se
      // crean en la casita. Se muestra de nuevo a todxs una vez.
      // v4 (Victor, 2026-11-26): barra nueva con Entrenamiento y Liga; los
      // pasos dependen de las funciones activas de la liga y tus accesos.
      // v5 (Victor, 2026-12-11): Calendario, Novedades y Tareas son pestañas.
      preferencia: 'tour.calendario.v5',
      pasos: [
        PasoTour(
          clave: _kBandeja,
          titulo: 'Novedades',
          texto: crea
              ? 'Una pestaña con lo que viene (eventos, cumpleaños y fiestas), tus tareas, los cursos nuevos y tus notificaciones, y entras a tus Pagos. Aquí también creas eventos. Si tiene un punto rojo, hay novedades.'
              : 'Una pestaña con lo que viene (eventos, cumpleaños y fiestas), tus tareas, los cursos nuevos y tus notificaciones, y entras a tus Pagos. Si tiene un punto rojo, hay novedades.',
        ),
        PasoTour(clave: _kTareas, titulo: 'Tareas', texto: 'La pestaña de las tareas de la liga. El número dice cuántas hay para tomar.'),
        PasoTour(
          clave: _kFiltros,
          titulo: 'Filtra',
          texto: 'Elige qué ver en el calendario: eventos o tareas, el tipo de evento, el lugar o el área. Con filtros activos, el ícono muestra cuántos.',
        ),
        PasoTour(clave: _kBuscar, titulo: 'Busca', texto: 'Encuentra eventos, tareas, cumpleaños o lugares escribiendo una palabra.'),
        if (_acciones.isNotEmpty)
          PasoTour(clave: _kMas, titulo: 'Reserva o paga', texto: 'Toca aquí para $lista. Tus pagos y recibos están en Novedades, en Pagos.'),
        PasoTour(
          clave: _kMes,
          titulo: 'Navega por mes',
          texto: 'En la pestaña Calendario, toca el mes o desliza hacia abajo para abrir el calendario y saltar a cualquier fecha.',
        ),
        PasoTour(clave: _kTarjeta, titulo: 'Detalle del evento', texto: 'Toca un evento para ver quiénes van, responder si vas y ver cómo llegar.'),
        PasoTour(
          clave: ClavesTour.navegacion,
          ajuste: ClavesTour.primeraPestana,
          titulo: 'Vuelve a hoy',
          texto: 'El ícono de Calendario muestra la fecha de hoy. Tócalo de nuevo estando aquí para volver a hoy.',
        ),
        PasoTour(
          clave: ClavesTour.navegacion,
          ajuste: ClavesTour.pestana(1),
          titulo: 'Progreso',
          texto: [
            if (FuncionesLiga.usaCoach(repo.sesion)) 'Tus herramientas del equipo técnico: el próximo entrenamiento, los planes y lo que falta evaluar.',
            if (FuncionesLiga.coach(repo.sesion)) 'Tu progreso: habilidades, pruebas y notas del equipo técnico.',
            'Los cursos y clínicas que puedes tomar.',
          ].join(' '),
        ),
        PasoTour(
          clave: ClavesTour.navegacion,
          ajuste: ClavesTour.pestana(2),
          titulo: 'Liga',
          texto: () {
            final l = [
              'Comunidad',
              'Inventario',
              if (repo.sesion.tieneArea('finanzas') && FuncionesLiga.finanzas(repo.sesion)) 'Finanzas',
              if (_esAdmin) 'los Ajustes de la liga',
            ];
            return 'Los equipos y la gente de la liga. Arriba están ${l.sublist(0, l.length - 1).join(', ')} y ${l.last}.';
          }(),
        ),
        // Se resalta la parte de arriba de la línea de tiempo (toda la lista
        // no dejaría lugar para la tarjeta y el recorte no se notaría).
        PasoTour(
          clave: _kLista,
          ajuste: (r) => Rect.fromLTWH(r.left + 10, r.top + _altoCabecera + 8, r.width - 20, (r.height - _altoCabecera) * 0.45),
          titulo: 'Explora la línea de tiempo',
          texto: 'Desliza para ver lo pasado y lo próximo: eventos, tus tareas, cumpleaños y temporadas de descanso. Arriba eliges ver todo, solo eventos o solo tareas.',
        ),
      ],
    );
  }

  // ─── Botón "+": menú de acciones (pedido 2026-11-06, como la web) ───────

  /// Cursos que puedo ver y si hay uno nuevo (punto rojo en el botón).
  EstadoCursos _cursos = const EstadoCursos([], false);

  Future<void> _cargarCursos() async {
    final e = await estadoCursos(repo.sesion);
    if (mounted) setState(() => _cursos = e);
  }

  List<_Accion> get _acciones => [
    // Fase 3: reservas según el tipo de persona (`ReservasRepo.opciones`).
    for (final t in ReservasRepo(repo.sesion).opciones)
      t == TipoReserva.clase
          ? _Accion(Symbols.event_available_rounded, 'Reserva por clase', () => _reservar(t))
          : _Accion(Symbols.calendar_month_rounded, 'Reserva por mes', () => _reservar(t)),
    // Crear eventos vuelve al «+» para quien puede crearlos (QA 2026-11-27);
    // también sigue en Actividad → Eventos.
    if (repo.sesion.esAdmin) _Accion(Symbols.event_rounded, 'Crear un evento', _crearEvento),
    if (!repo.sesion.esAdmin && repo.sesion.puedeCrearSocial) _Accion(Symbols.celebration_rounded, 'Crear una fiesta', _crearEvento),
    // Social o fiesta (Victor, 2026-11-20): los Pivots lo crean en Nuevo evento →
    // Único; el resto, en ⋯ → "Crear un evento".

    // Las tareas se crean solo en Tareas (Victor, 2026-11-16).
    // Cursos ya no va aquí: tiene su botón arriba (Victor, 2026-11-17).

    // Asistencia anticipada pasó al detalle del evento (Victor, 2026-11-17).
  ];

  /// Con una sola acción, el "+" la abre directo; con más, despliega el menú
  /// con un velo sobre la pantalla (el botón gira a ×).
  Future<void> _abrirAcciones() async {
    final acciones = _acciones;
    _cerrarCalendario();
    if (acciones.length == 1) {
      acciones.first.alTocar();
      return;
    }
    final elegida = await showGeneralDialog<_Accion>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      // El velo y el desenfoque los pinta DialogoVidrio, animados (Victor, 2026-12-17).
      barrierColor: Colors.transparent,
      transitionDuration: Movimiento.largo,
      pageBuilder: (c, _, _) => DialogoVidrio(child: _MenuAcciones(acciones: acciones)),
      transitionBuilder: (c, a, _, hijo) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: hijo,
      ),
    );
    elegida?.alTocar();
  }

  /// Liga recién creada con «Armar los entrenamientos al terminar»: abre el
  /// asistente de entrenamientos una sola vez (2026-12-04).
  Future<void> _abrirEntrenamientosPedidos() async {
    if (!repo.sesion.esAdmin || !await CrearEventoScreen.tomarPedidoEntrenamientos() || !mounted) return;
    final r = await Navigator.of(context).push<Object>(
      MaterialPageRoute(
        builder: (_) => CrearEventoScreen(repo: repo, tipoInicial: 'Entrenamiento'),
      ),
    );
    if (r != null && mounted) await _alCrearEvento(r);
  }

  /// Resultado de Nuevo evento (se crea desde Actividad → Eventos).
  Future<void> _crearEvento() async {
    final nav = Navigator.of(context);
    if (repo.sesion.esAdmin) {
      final r = await nav.push<Object>(MaterialPageRoute(builder: (_) => CrearEventoScreen(repo: repo)));
      if (r != null && mounted) await _alCrearEvento(r);
      return;
    }
    final r = await nav.push<Object>(MaterialPageRoute(builder: (_) => CrearSocialScreen(sesion: repo.sesion)));
    if (r is Map && mounted) await _alCrearSocial(r);
  }

  Future<void> _alCrearEvento(Object? r) async {
    if (r == null || !mounted) return;
    if (r is Map) {
      // Temporada de descanso: la pantalla ya avisó; se lleva al inicio del período.
      final d = r['descanso'];
      if (d is DateTime) WidgetsBinding.instance.addPostFrameCallback((_) => _irA(d));
      if (r['curso'] == true) repo.cargar(forzar: true);
      // Social o fiesta desde "Nuevo evento".
      if (r['social'] != null) await _alCrearSocial(r);
      return;
    }
    Avisos(context).mostrar('Evento creado. Se avisó al equipo.');
    if (r is DateTime) {
      _cambiarFiltros(_limpiarFiltros);
      WidgetsBinding.instance.addPostFrameCallback((_) => _irA(r));
    }
  }

  /// Social o fiesta: lo crea cualquiera; queda por aprobar hasta que un Pivot lo apruebe.

  Future<void> _alCrearSocial(Map r) async {
    Avisos(context).mostrar('${r['mensaje'] ?? 'Evento creado.'}');
    await repo.cargar(forzar: true);
    final f = r['fecha'];
    if (f is DateTime && mounted) {
      _cambiarFiltros(_limpiarFiltros);
      WidgetsBinding.instance.addPostFrameCallback((_) => _irA(f));
    }
  }

  void _abrirDetalle(Evento ev) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetalleScreen(repo: repo, eventoId: ev.id),
      ),
    );
  }

  Widget _columnaFecha(PivotPaleta p, DateTime dia, bool esHoy) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        children: [
          Text(
            Fechas.diaCorto(dia),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5, color: esHoy ? p.marcaTexto : p.textoSecundario),
          ),
          const SizedBox(height: 2),
          esHoy
              ? Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: p.marca, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: Text(
                    '${dia.day}',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.sobreMarca),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${dia.day}',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: p.texto),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _lineaAhora(PivotPaleta p) {
    return Transform.translate(
      offset: const Offset(-22, 0),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: p.marca, shape: BoxShape.circle),
          ),
          Expanded(child: Container(height: 2, color: p.marca)),
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Text(
              Fechas.hora(Fechas.ahoraEcuador()),
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.marcaTexto),
            ),
          ),
        ],
      ),
    );
  }

  Widget _punto(PivotPaleta p, _Item it) {
    BoxDecoration deco(Color relleno, Color borde, double ancho) => BoxDecoration(
      color: relleno,
      shape: BoxShape.circle,
      border: Border.all(color: borde, width: ancho),
    );
    final ev = it.evento;
    if (it.esTarea) {
      // Las tareas llevan un punto cuadrado: se distinguen de un vistazo.
      final mia = it.mia != null;
      return Container(
        width: 12,
        height: 12,
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          color: mia ? p.marca : p.fondo,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: mia ? p.fondo : p.lineaTimeline, width: 2),
        ),
      );
    }
    final Decoration d;
    if (ev == null) {
      d = deco(p.fondo, p.lineaTimeline, 2.5);
    } else if (ev.cancelado || ev.miEstado == EstadoRsvp.noAsistire || ev.finalizado) {
      // Lo que ya pasó, gris (Victor, 2026-11-22).
      d = deco(p.apagadoPunto, p.fondo, 2);
    } else if (ev.miEstado != null) {
      d = deco(p.marca, p.fondo, 2);
    } else {
      d = deco(p.fondo, p.marca, 2.5);
    }
    return Container(width: 14, height: 14, decoration: d);
  }
}

class _TarjetaEvento extends StatelessWidget {
  const _TarjetaEvento({required this.evento, required this.repo, required this.alAbrir});
  final Evento evento;
  final EventosRepo repo;
  final VoidCallback alAbrir;

  @override
  Widget build(BuildContext context) {
    final ev = evento;
    final fuerte = ev.socialFestivo && !ev.cancelado && ev.socialSorpresa == null && !ev.finalizado;
    if (!fuerte) return _construir(context);
    // Texto claro sobre el fondo festivo (o oscuro en Pascua).
    final (_, t, sec, _) = PivotPaleta.festivo(ev.socialIcono ?? '');
    final tema = Theme.of(context);
    return Theme(
      data: tema.copyWith(extensions: [context.pivot.sobreFestivo(t, sec)]),
      child: Builder(builder: _construir),
    );
  }

  Widget _construir(BuildContext context) {
    final p = context.pivot;
    final ev = evento;
    final apagado = ev.cancelado;
    // Solo hora y lugar: el día ya está en el encabezado del calendario
    // (Victor, 19-12-2026).
    final hora = ev.enCurso ? 'En curso · ${ev.rangoHorario}' : ev.rangoHorario;
    // Sin Pro no hay asistencia anticipada: no se pide respuesta (Victor, 19-12-2026).
    final pedirRespuesta = esPro(repo.sesion) && !apagado && ev.miEstado == null && repo.motivoSinRespuesta(ev) == null;
    // Después de empezar se muestran quienes asistieron de verdad (si ya se tomó asistencia).
    final reales = ev.yaEmpezo && ev.asistentes.isNotEmpty;
    // Mi asistencia real en eventos que ya terminaron y tienen la lista tomada.
    final yo = repo.sesion.nombre ?? '';
    final (String, IconData)? miReal = !apagado && ev.finalizado && ev.asistentes.isNotEmpty
        ? switch (ev.asistentes.where((a) => a.persona.username.toLowerCase() == yo.toLowerCase()).firstOrNull?.estado) {
            EstadoReal.aTiempo => ('Llegaste a horario', Symbols.check_circle_rounded),
            EstadoReal.tarde => ('Llegaste tarde', Symbols.schedule_rounded),
            null => ('No asististe', Symbols.cancel_rounded),
          }
        : null;
    final asisten = reales ? ev.asistentes.map((a) => a.persona).toList() : ev.con(EstadoRsvp.asistire).map((r) => r.persona).toList();
    // Fiesta por empezar: el número cuenta también a lxs invitadxs (+1)
    // confirmados, sin repetir a quien ya está en la lista de asistentes
    // (Victor, 2026-12-13). El estado de la fiesta ya se carga para el punto
    // de Novedades (`RuletasPendientes`), así que no hay un pedido de más.
    final sociales = estadosSociales[ev.id];
    final invitadxs = !reales && ev.tipo == kTipoSocial && !apagado && sociales != null
        ? sociales.invitadosQueSuman([
            for (final p in asisten) ...[p.username, p.nombreMostrar],
          ])
        : 0;
    final totalAsisten = asisten.length + invitadxs;
    final esAdmin = repo.sesion.esAdmin && repo.sesion.adminToken != null;
    // Coaches también toman asistencia de sus equipos (Victor, 2026-11-16).
    final tomarAsistencia = (esAdmin || repo.sesion.esCoach) && ev.sePuedeTomarAsistencia;
    // Reserva de esta clase (Mirlxs): estado y "Cancelar o reagendar", como la web.
    final filaReserva = repo.reservaDe(ev);
    final reserva = filaReserva == null ? null : ReservaActiva.desde(filaReserva);
    // Fiesta (Victor, 2026-11-21): fondo rojizo que se desvanece y un detalle
    // animado según la festividad (luces, fuegos artificiales, conejo…).
    final festiva = ev.socialFestivo && !apagado && ev.socialSorpresa == null;
    // Lo que ya pasó, apagado: solo el fondo (Victor, 2026-11-22).
    final pasado = ev.finalizado && !apagado;
    // Fiesta por venir o en curso: tan llamativa como el offseason.
    final fuerte = festiva && !pasado;
    final (degFestivo, sobreF, sobreFSec, bordeF) = PivotPaleta.festivo(ev.socialIcono ?? '');
    final material = Material(
      color: apagado ? p.apagadoFondo : (festiva ? Colors.transparent : (pasado ? p.recuerdoFondo : p.tarjeta)),
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
      clipBehavior: festiva ? Clip.antiAlias : Clip.none,
      child: Ink(
        decoration: festiva
            ? BoxDecoration(
                gradient: fuerte
                    ? degFestivo
                    : LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [p.apagadoEtiqueta, p.recuerdoFondo],
                        stops: const [0, 0.75],
                      ),
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                border: fuerte && ev.enCurso ? Border.all(color: bordeF, width: 2) : null,
              )
            : null,
        child: Stack(
          children: [
            if (festiva)
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoFiesta(clave: ev.socialIcono ?? '', animada: !ev.finalizado, fuerte: fuerte),
                ),
              ),
            InkWell(
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              onTap: alAbrir,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  if (ev.enCurso) ...[const _PuntoEnVivo(), const SizedBox(width: 6)],
                                  Expanded(
                                    child: Text.rich(
                                      TextSpan(
                                        children: [
                                          TextSpan(
                                            text: hora,
                                            style: TextStyle(fontWeight: FontWeight.w600, color: apagado ? p.apagado : p.marcaTexto),
                                          ),
                                          if (ev.lugar.isNotEmpty)
                                            TextSpan(
                                              text: ' · ${ev.lugar}',
                                              style: TextStyle(color: apagado ? p.apagado : p.textoSecundario),
                                            ),
                                        ],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  // Social o fiesta: ícono propio (regalo si es sorpresa), nunca para quien no debe enterarse.
                                  if (ev.socialFestivo) ...[
                                    // Quieto (Victor, 2026-11-22: sin íconos que se mueven).
                                    Icon(
                                      ev.socialSorpresa != null ? Symbols.card_giftcard_rounded : iconoSocial(ev.socialIcono),
                                      size: 18,
                                      color: apagado ? p.apagado : p.marcaTexto,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Flexible(
                                    child: Text(
                                      ev.titulo,
                                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: apagado ? p.apagado : p.texto),
                                    ),
                                  ),
                                  // Punto rojo si en la fiesta te falta algo (Victor, 2026-12-06).
                                  if (ev.tipo == kTipoSocial && RuletasPendientes.tieneAlgo(ev.id))
                                    Container(
                                      width: 9,
                                      height: 9,
                                      margin: const EdgeInsets.only(left: 6),
                                      decoration: BoxDecoration(color: p.marca, shape: BoxShape.circle),
                                    ),
                                ],
                              ),
                              // Social o fiesta: sorpresa o aprobación pendiente (solo quien puede verlo).
                              if (ev.socialSorpresa != null || (ev.socialEstado != null && ev.socialEstado != 'publicado')) ...[
                                const SizedBox(height: 4),
                                Etiqueta(
                                  texto: ev.socialEstado == 'por_aprobar'
                                      ? 'Por aprobar'
                                      : ev.socialEstado == 'rechazado'
                                      ? 'Necesita cambios'
                                      : ev.socialSorpresa!,
                                  icono: ev.socialEstado == 'publicado' || ev.socialEstado == null
                                      ? Symbols.visibility_off_rounded
                                      : Symbols.hourglass_top_rounded,
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (apagado)
                          // Roja y sin tachar el título (Victor, 2026-11-22).
                          Etiqueta(texto: textoEstadoEvento(ev), roja: true)
                        else if (ev.miEstado != null && !ev.finalizado)
                          Etiqueta(texto: textoMiEstado(ev.miEstado!), icono: iconoMiEstado(ev.miEstado!)),
                      ],
                    ),
                    // Evento pasado con asistencia tomada (Victor, 2026-11-12): lo que pasó de verdad.
                    // Va en su propia línea para no aplastar el título (2026-11-13).
                    // Sin botón de Pivot, la pill va aquí; con "Editar asistencia",
                    // justo debajo de ese botón (Victor, 2026-11-13).
                    if (!apagado && miReal != null && !tomarAsistencia) ...[
                      const SizedBox(height: 10),
                      PillAsistencia(repo: repo, ev: ev, texto: miReal.$1, icono: miReal.$2, completa: true),
                    ],
                    if (!apagado && asisten.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          PilaAvatares(personas: asisten),
                          Text(
                            reales
                                ? '$totalAsisten ${totalAsisten == 1 ? 'asistió' : 'asistieron'}'
                                : '$totalAsisten ${totalAsisten == 1 ? 'asistirá' : 'asistirán'}',
                            style: TextStyle(fontSize: 12, color: p.textoSecundario),
                          ),
                        ],
                      ),
                    ],
                    if (reserva != null && !apagado)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          children: [
                            EstadoReserva(estado: reserva.estado),
                            const Spacer(),
                            if (reserva.gestionable && !ev.yaEmpezo)
                              TextButton(
                                style: TextButton.styleFrom(visualDensity: VisualDensity.compact, foregroundColor: p.marcaTexto),
                                onPressed: () => gestionarReserva(context, repo, reserva),
                                child: const Text('Cancelar o reagendar'),
                              ),
                          ],
                        ),
                      ),
                    AnimatedSize(
                      duration: Movimiento.medio,
                      curve: Curves.easeOut,
                      child: pedirRespuesta
                          ? Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: FilledButton.tonal(
                                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48), backgroundColor: p.suave, foregroundColor: p.sobreSuave),
                                onPressed: alAbrir,
                                child: const Text('¿Vas a ir? Responde'),
                              ),
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                    if (tomarAsistencia)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: ev.enCurso
                            ? FilledButton.icon(
                                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                                onPressed: () => _abrirTomarAsistencia(context),
                                icon: const Icon(Symbols.how_to_reg_rounded, size: 20),
                                label: const Text('Tomar asistencia'),
                              )
                            : OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                                onPressed: () => _abrirTomarAsistencia(context),
                                icon: const Icon(Symbols.how_to_reg_rounded, size: 20),
                                label: Text(ev.asistentes.isEmpty ? 'Tomar asistencia' : 'Editar asistencia'),
                              ),
                      ),
                    // Plan del entrenamiento sin entrar al detalle (Victor, 2026-12-06):
                    // el equipo técnico lo arma; el resto lo consulta.
                    // Armar plan salió de las tarjetas del calendario (Victor, 2026-12-06).
                    if (!apagado && miReal != null && tomarAsistencia) ...[
                      const SizedBox(height: 10),
                      PillAsistencia(repo: repo, ev: ev, texto: miReal.$1, icono: miReal.$2, completa: true),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    // Reflejo vivo al hacer scroll (Victor, 2026-12-11), menos en fiestas y
    // eventos apagados, que tienen su propio fondo.
    final tarjeta = festiva || apagado ? material : TarjetaViva(radio: BorderRadius.circular(PivotRadios.tarjeta), child: material);
    // RepaintBoundary: el latido se repinta solo, sin arrastrar al resto de la lista.
    return ev.enCurso ? RepaintBoundary(child: _BrilloEnCurso(child: tarjeta)) : tarjeta;
  }

  void _abrirTomarAsistencia(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TomarAsistenciaScreen(repo: repo, eventoId: evento.id),
      ),
    );
  }
}

/// Borde nítido que respira despacio: el evento está pasando ahora.
/// Victor, 2026-11-14: el resplandor rojo difuminado parecía un "moretón";
/// ahora no hay sombra roja, solo el borde (y el punto en vivo late).
class _BrilloEnCurso extends StatefulWidget {
  const _BrilloEnCurso({required this.child});
  final Widget child;

  @override
  State<_BrilloEnCurso> createState() => _BrilloEnCursoState();
}

class _BrilloEnCursoState extends State<_BrilloEnCurso> with SingleTickerProviderStateMixin {
  late final AnimationController _latido = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat(reverse: true);

  @override
  void dispose() {
    _latido.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return AnimatedBuilder(
      animation: _latido,
      builder: (context, hijo) {
        final v = Curves.easeInOut.transform(_latido.value);
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            border: Border.all(color: p.marca.withValues(alpha: 0.55 + 0.35 * v), width: 1.5),
          ),
          child: hijo,
        );
      },
      child: widget.child,
    );
  }
}

/// Punto rojo "en vivo" que late junto a "En curso".
class _PuntoEnVivo extends StatefulWidget {
  const _PuntoEnVivo();

  @override
  State<_PuntoEnVivo> createState() => _PuntoEnVivoState();
}

class _PuntoEnVivoState extends State<_PuntoEnVivo> with SingleTickerProviderStateMixin {
  late final AnimationController _latido = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat(reverse: true);

  @override
  void dispose() {
    _latido.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.35, end: 1.0).animate(_latido),
      child: Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: context.pivot.marca, shape: BoxShape.circle),
      ),
    );
  }
}

/// Temporada de descanso (como la card `ev-card-offseason` de la web). Los
/// admins la editan o la eliminan tocándola.
class _TarjetaDescanso extends StatelessWidget {
  const _TarjetaDescanso({required this.temporada, required this.repo});
  final Temporada temporada;
  final EventosRepo repo;

  Future<void> _acciones(BuildContext context) async {
    final accion = await abrirHoja<String>(
      context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Symbols.edit_rounded), title: const Text('Editar temporada'), onTap: () => Navigator.pop(c, 'editar')),
            ListTile(
              leading: Icon(Symbols.delete_outline_rounded, color: c.pivot.marcaTexto),
              title: Text('Eliminar temporada', style: TextStyle(color: c.pivot.marcaTexto)),
              subtitle: const Text('Los entrenamientos de esas fechas vuelven a aparecer.'),
              onTap: () => Navigator.pop(c, 'eliminar'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (accion == null || !context.mounted) return;
    final mensajero = Avisos(context);
    if (accion == 'editar') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CrearEventoScreen(repo: repo, temporada: temporada),
        ),
      );
      return;
    }
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Eliminar la temporada?'),
        content: Text('${temporada.nombre}: los entrenamientos de esas fechas vuelven a aparecer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await repo.eliminarDescanso(temporada);
      mensajero.mostrar('Temporada eliminada.');
    } catch (e) {
      mensajero.mostrar(e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final esAdmin = repo.sesion.esAdmin && repo.sesion.adminToken != null;
    // Cielo nocturno con estrellas (Victor, 2026-11-22). En curso: borde azul;
    // cuando termina, las estrellas quedan quietas.
    final hoy = Fechas.hoy();
    final paso = Fechas.soloDia(temporada.hasta).isBefore(hoy);
    final enCurso = !paso && !Fechas.soloDia(temporada.desde).isAfter(hoy);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: PivotPaleta.degradadoNoche,
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          border: enCurso ? Border.all(color: PivotPaleta.nocheBorde, width: 2) : null,
          boxShadow: enCurso ? [BoxShadow(color: PivotPaleta.nocheBorde.withValues(alpha: 0.45), blurRadius: 12)] : null,
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoFiesta(clave: 'offseason', animada: !paso),
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              onTap: esAdmin ? () => _acciones(context) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(color: PivotPaleta.sobreNoche.withValues(alpha: 0.12), shape: BoxShape.circle),
                      child: const Icon(Symbols.bedtime_rounded, color: PivotPaleta.estrella),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            temporada.nombre,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: PivotPaleta.sobreNoche),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Sin entrenamientos del ${Fechas.corta(temporada.desde)} al ${Fechas.corta(temporada.hasta)}',
                            style: const TextStyle(fontSize: 13, color: PivotPaleta.sobreNocheSecundario),
                          ),
                        ],
                      ),
                    ),
                    if (esAdmin) Icon(Symbols.more_vert_rounded, color: PivotPaleta.sobreNocheSecundario),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Accion {
  const _Accion(this.icono, this.texto, this.alTocar);
  final IconData icono;
  final String texto;
  final VoidCallback alTocar;
}

/// Menú del "+": opciones con ícono y texto completo que suben escalonadas
/// desde el botón, que gira a ×.
class _MenuAcciones extends StatefulWidget {
  const _MenuAcciones({required this.acciones});
  final List<_Accion> acciones;

  @override
  State<_MenuAcciones> createState() => _MenuAccionesState();
}

class _MenuAccionesState extends State<_MenuAcciones> {
  @override
  Widget build(BuildContext context) {
    // La animación de la propia ruta: al abrir va hacia adelante y al cerrar
    // (tocar ×, el velo o atrás) se invierte sola, así el "+" también gira de vuelta.
    final Animation<double> ruta = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    final p = context.pivot;
    final n = widget.acciones.length;
    return SafeArea(
      child: Padding(
        // Mismo lugar que el FAB del Scaffold (16 px del borde, sobre la barra inferior).
        padding: const EdgeInsets.only(right: 16, bottom: 16 + 80),
        child: Align(
          alignment: Alignment.bottomRight,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < n; i++)
                Builder(
                  builder: (context) {
                    // La más cercana al botón aparece primero.
                    final inicio = (n - 1 - i) * 0.12;
                    final anim = CurvedAnimation(
                      parent: ruta,
                      curve: Interval(inicio, (inicio + 0.6).clamp(0, 1), curve: Movimiento.curva),
                    );
                    final ac = widget.acciones[i];
                    return FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(anim),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Material(
                            color: p.tarjeta,
                            elevation: 3,
                            shadowColor: p.velo,
                            borderRadius: BorderRadius.circular(PivotRadios.boton),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(PivotRadios.boton),
                              onTap: () => Navigator.of(context).pop(ac),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(ac.icono, color: p.marcaTexto),
                                    const SizedBox(width: 12),
                                    Text(
                                      ac.texto,
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: p.texto),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              FloatingActionButton(
                heroTag: null,
                tooltip: 'Cerrar',
                onPressed: () => Navigator.of(context).pop(),
                child: RotationTransition(
                  turns: Tween(begin: 0.0, end: 0.125).animate(CurvedAnimation(parent: ruta, curve: Movimiento.curva)),
                  child: const Icon(Symbols.add_rounded),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mi tarea en su fecha de vencimiento: más compacta que un evento, con el
/// ícono en degradado del área y los puntos.
class _TarjetaMiTarea extends StatelessWidget {
  const _TarjetaMiTarea({required this.mia, required this.alAbrir});
  final MiTarea mia;
  final VoidCallback alAbrir;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final t = mia.tarea;
    final (degradado, sobre) = PivotPaleta.seccion(t.areaInfo.seccion, Theme.of(context).brightness);
    // Terminada: apagada, como un evento pasado.
    final hecha = mia.terminada;
    return Opacity(
      opacity: hecha ? 0.6 : 1,
      child: Material(
        color: hecha ? p.apagadoFondo : p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        child: InkWell(
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          onTap: alAbrir,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                HeroOpcional(
                  tag: 'tarea-${t.id}',
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(gradient: degradado, borderRadius: BorderRadius.circular(PivotRadios.chip + 2)),
                    child: Icon(hecha ? Symbols.check_rounded : (mia.enRevision ? Symbols.hourglass_top_rounded : t.areaInfo.icono), size: 18, color: sobre),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hecha ? 'Tarea terminada' : 'Tu tarea',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: hecha ? p.textoSecundario : p.marcaTexto),
                      ),
                      Text(
                        t.titulo,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: p.texto),
                      ),
                      if (mia.enRevision || mia.notaRechazo.isNotEmpty)
                        Text(mia.enRevision ? 'En revisión' : 'Con cambios pedidos', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                PillPuntos(puntos: t.puntos),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tareas que tomaron otras personas y vencen ese día: una línea que se
/// despliega (así se ve que el equipo trabaja sin tapar los eventos).
class _GrupoTareas extends StatefulWidget {
  const _GrupoTareas({required this.tareas, required this.alAbrir});
  final List<Tarea> tareas;
  final ValueChanged<Tarea> alAbrir;

  @override
  State<_GrupoTareas> createState() => _GrupoTareasState();
}

class _GrupoTareasState extends State<_GrupoTareas> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final n = widget.tareas.length;
    return Material(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(PivotRadios.chip),
            onTap: () => setState(() => _abierto = !_abierto),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      n == 1 ? '1 tarea del equipo vence este día' : '$n tareas del equipo vencen este día',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.textoSecundario),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _abierto ? 0.25 : 0,
                    duration: Movimiento.corto,
                    child: Icon(Symbols.chevron_right_rounded, size: 20, color: p.textoSecundario),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: !_abierto
                ? const SizedBox(width: double.infinity)
                : Container(
                    margin: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                    child: Column(
                      children: [for (final t in widget.tareas) FilaTarea(tarea: t, hero: false, alTocar: () => widget.alAbrir(t))],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Franja deslizable con las tareas para tomar (vista Tareas). La última
/// tarjeta abre el tablero completo.
class _FranjaParaTomar extends StatelessWidget {
  const _FranjaParaTomar({required this.tareas, required this.alAbrir, required this.alVerTodas});
  final List<Tarea> tareas;
  final ValueChanged<Tarea> alAbrir;
  final VoidCallback alVerTodas;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final maxPts = tareas.fold<int>(0, (a, t) => t.puntos > a ? t.puntos : a);
    final orden = [...tareas]..sort((a, b) => b.puntos.compareTo(a.puntos));
    Widget tarjeta({required Widget child, required VoidCallback alTocar, Color? color}) => SizedBox(
      width: 150,
      child: Material(
        color: color ?? p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        child: InkWell(
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          onTap: alTocar,
          child: Padding(padding: const EdgeInsets.all(12), child: child),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Text(
            'Para tomar · ${tareas.length == 1 ? '1 tarea' : '${tareas.length} tareas'}${maxPts > 0 ? ' · hasta +$maxPts' : ''}',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.textoSecundario),
          ),
        ),
        SizedBox(
          height: 112,
          // Se desvanece en los bordes y llega al borde de la pantalla (Victor, 2026-12-09).
          child: BordesDifuminados(
            sangria: 16,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final t in orden.take(8)) ...[
                  tarjeta(
                    alTocar: () => alAbrir(t),
                    child: Builder(
                      builder: (context) {
                        final (degradado, sobre) = PivotPaleta.seccion(t.areaInfo.seccion, Theme.of(context).brightness);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(gradient: degradado, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                                  child: Icon(t.areaInfo.icono, size: 16, color: sobre),
                                ),
                                const Spacer(),
                                PillPuntos(puntos: t.puntos),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              t.titulo,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.texto),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                tarjeta(
                  alTocar: alVerTodas,
                  color: p.suave,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Symbols.view_list_rounded, color: p.sobreSuave),
                      const SizedBox(height: 6),
                      Text(
                        'Ver todas',
                        style: TextStyle(fontWeight: FontWeight.w700, color: p.sobreSuave),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Avisa el alto de su hijo después de cada layout (para la barra de vidrio).
class _Medida extends SingleChildRenderObjectWidget {
  const _Medida({required this.alMedir, super.child});
  final void Function(double alto) alMedir;
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMedida(alMedir);
  @override
  void updateRenderObject(BuildContext context, _RenderMedida r) => r.alMedir = alMedir;
}

class _RenderMedida extends RenderProxyBox {
  _RenderMedida(this.alMedir);
  void Function(double alto) alMedir;
  double? _ultimo;
  @override
  void performLayout() {
    super.performLayout();
    final alto = size.height;
    if (_ultimo != alto) {
      _ultimo = alto;
      WidgetsBinding.instance.addPostFrameCallback((_) => alMedir(alto));
    }
  }
}

/// Alinea una medida al píxel del teléfono (Victor, 2026-12-12): las secciones
/// embebidas reservan el alto de la cabecera y lo tapan con la copia del fondo;
/// con una fracción de píxel, la copia y la cabecera se encontraban en un borde
/// y asomaba una línea de 1 px. La misma medida la usa `SeccionesFijas`.
double _alPixel(BuildContext context, double v) {
  final dpr = MediaQuery.devicePixelRatioOf(context);
  return (v * dpr).roundToDouble() / dpr;
}

/// Lo que queda detrás de la cabecera mientras el calendario se abre: se
/// apaga con [v] (0 cerrado, 1 abierto) con un borde suave, sin corte.
Widget _desvanecerArriba(BuildContext context, double v, Widget hijo) {
  final opaco = context.pivot.fondo;
  final arriba = opaco.withValues(alpha: (1 - v).clamp(0.0, 1.0));
  return ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (r) {
      final state = context.findAncestorStateOfType<_TimelineScreenState>();
      final h = (state?._altoCabecera ?? 0) / (r.height <= 0 ? 1 : r.height);
      final borde = 28 / (r.height <= 0 ? 1 : r.height);
      return LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [arriba, arriba, opaco, opaco],
        stops: [0, h.clamp(0.0, 1.0), (h + borde).clamp(0.0, 1.0), 1],
      ).createShader(r);
    },
    child: hijo,
  );
}
