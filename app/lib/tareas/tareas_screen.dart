import 'package:flutter/material.dart';

import '../ajustes/componentes.dart';
import '../core/api.dart' show ApiException;
import '../core/banner_ayuda.dart';
import '../core/encabezado_seccion.dart';
import '../core/esqueleto.dart';
import '../core/fechas.dart';
import '../core/movimiento.dart';
import '../core/sincroniza.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../equipo/equipo_repo.dart';
import '../eventos/widgets_comunes.dart' show AvatarPersona, TextoDeslizante;
import '../pivots/editores_liga.dart' show abrirSubseccion;
import 'crear_tarea_screen.dart';
import 'tarea_screen.dart';
import 'tareas_archivadas_screen.dart';
import 'tareas_modelos.dart';
import 'tareas_repo.dart';
import 'tareas_widgets.dart';

export 'tareas_widgets.dart' show HeroOpcional, PillPuntos, PilaAvatares, IconosAreas;

/// Pestaña Tareas (nativa, 2026-11-08). Mismo lenguaje que Ajustes: grupos
/// en tarjeta, íconos con el degradado del área.
///
/// Rediseño del 2026-12-09 (Victor): selector «Estás viendo» con las vistas
/// Disponibles, Mis tareas, Sugeridas, Sin cupos, Baúl, Recurrentes y
/// Archivadas (ya no hay «Todas»). Cada vista es una lista de tarjetas
/// iguales, sin acordeón y sin título de sección, con el buscador y los
/// filtros en la barra superior.
class TareasScreen extends StatefulWidget {
  const TareasScreen({super.key, required this.repo, this.embebida = false});

  /// Dentro de una pestaña de Actividad: sin barra propia.
  final bool embebida;
  final TareasRepo repo;

  @override
  State<TareasScreen> createState() => _TareasScreenState();
}

class _TareasScreenState extends State<TareasScreen> {
  TareasRepo get repo => widget.repo;

  /// Tarea que se está tomando desde la lista (Victor, 2026-11-22).
  String? _tomando;

  /// Vista elegida en el selector «Estás viendo» (Victor, 2026-12-09).
  _VistaTareas _vista = _VistaTareas.disponibles;

  /// Tarjeta «Estás viendo», para saber cuándo pasó debajo de la barra y para
  /// volver a ella desde el selector chico (Victor, 2026-12-09: mismo patrón
  /// que Liga y Reglas).
  final _kSelector = GlobalKey();
  final _scroll = ScrollController();
  bool _selectorFijo = false;
  bool _selectorAbierto = false;
  bool _revisionSelectorPendiente = false;

  // Buscador y filtros de la barra superior (Victor, 2026-12-09).
  final _buscar = TextEditingController();
  final _focoBusqueda = FocusNode();
  bool _buscando = false;
  String _q = '';
  final Set<String> _areasFiltro = {};
  final Set<String> _personasFiltro = {};
  DateTime? _mes;
  DateTimeRange? _rango;

  /// Recurrentes y archivadas se piden al abrir, para que el selector ya
  /// tenga sus contadores y la lista aparezca completa (Victor, 2026-11-17 y
  /// 2026-12-09).
  List<Recurrente> _recurrentes = const [];
  bool _errorRecurrentes = false;
  List<Map<String, dynamic>> _archivadas = const [];
  bool _extrasListos = false;

  @override
  void initState() {
    super.initState();
    repo.cargar(forzar: repo.cargado);
    EquipoRepo.de(repo.sesion).cargar(); // clases del mes para la meta
    _cargarExtras();
    _scroll.addListener(_alScrollear);
  }

  @override
  void dispose() {
    _scroll.removeListener(_alScrollear);
    _scroll.dispose();
    _buscar.dispose();
    _focoBusqueda.dispose();
    super.dispose();
  }

  Future<void> _cargarExtras() async {
    if (repo.esAdmin) {
      // Las dos se piden a la vez, para no sumar dos esperas antes de la
      // lista (Victor, 2026-11-17).
      final recurrentes = _pedirRecurrentes();
      final archivadas = _pedirArchivadas();
      final r = await recurrentes;
      final a = await archivadas;
      _recurrentes = r ?? const [];
      _errorRecurrentes = r == null;
      _archivadas = a ?? const [];
    }
    if (mounted) setState(() => _extrasListos = true);
  }

  Future<List<Recurrente>?> _pedirRecurrentes() async {
    try {
      return await repo.recurrentes();
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>?> _pedirArchivadas() async {
    try {
      return await repo.archivadas();
    } catch (_) {
      return null;
    }
  }

  Future<void> _refrescar() async {
    await repo.cargar(forzar: true);
    if (!repo.esAdmin) return;
    final recurrentes = _pedirRecurrentes();
    final archivadas = _pedirArchivadas();
    final r = await recurrentes;
    final a = await archivadas;
    if (!mounted) return;
    setState(() {
      if (r != null) {
        _recurrentes = r;
        _errorRecurrentes = false;
      } else {
        _errorRecurrentes = true;
      }
      if (a != null) _archivadas = a;
    });
  }

  /// Vuelve a pedir las recurrentes si su carga falló (Victor, 2026-12-09).
  Future<void> _reintentarRecurrentes() async {
    final r = await _pedirRecurrentes();
    if (!mounted) return;
    setState(() {
      if (r != null) {
        _recurrentes = r;
        _errorRecurrentes = false;
      } else {
        _errorRecurrentes = true;
      }
    });
  }

  /// "Toma esta tarea" desde la lista (Victor, 2026-11-22).
  Future<void> _tomar(Tarea t) async {
    if (_tomando != null) return;
    setState(() => _tomando = t.id);
    final m = ScaffoldMessenger.of(context);
    try {
      await repo.tomar(t);
      m.showSnackBar(const SnackBar(content: Text('Tarea tomada')));
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo completar. Revisa tu conexión.')));
    } finally {
      if (mounted) setState(() => _tomando = null);
    }
  }

  void _abrir(Tarea t, {MiTarea? mia}) => SubAjustes.abrir(context, TareaScreen(repo: repo, tarea: t, mia: mia));

  Future<void> _nueva() async {
    await CrearTareaScreen.abrir(context, repo: repo, modo: repo.esAdmin ? ModoTarea.crear : ModoTarea.proponer);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: widget.embebida ? null : _barra(context),
      // Sin botón flotante: «Crear tarea» vive al final del selector
      // (Victor, 2026-12-09: mismo patrón que Liga).
      body: ListenableBuilder(
        listenable: repo,
        builder: (context, _) {
          // Un solo cambio, de la carga a la lista (Victor, 2026-11-17: se
          // veía rota un momento al cruzarse dos listas).
          final listo = repo.cargado && _extrasListos;
          return AnimatedSwitcher(
            duration: Movimiento.medio,
            child: listo
                ? _listo(context)
                : (repo.error == null
                      ? const Esqueleto(key: ValueKey('carga'), forma: FormaEsqueleto.tarjetas)
                      : _Error(key: const ValueKey('error'), texto: repo.error!, alReintentar: () => repo.cargar(forzar: true))),
          );
        },
      ),
    );
  }

  /// Barra superior (Victor, 2026-12-09): donde estaba el título «Tareas» van
  /// el buscador y los filtros. La lupa abre el campo, como en el Calendario.
  PreferredSizeWidget _barra(BuildContext context) {
    final p = context.pivot;
    return AppBar(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      flexibleSpace: const Vidrio(child: SizedBox.expand()),
      leading: _buscando
          ? IconButton(tooltip: 'Cerrar búsqueda', icon: const Icon(Icons.arrow_back_rounded), onPressed: _cerrarBusqueda)
          : null,
      titleSpacing: _buscando ? 0 : null,
      title: _buscando ? _campoBusqueda(context) : null,
      actions: [
        if (!_buscando) ...[
          IconButton(
            tooltip: _q.trim().isEmpty ? 'Buscar' : 'Buscar («${_q.trim()}»)',
            icon: Badge(
              isLabelVisible: _q.trim().isNotEmpty,
              smallSize: 8,
              backgroundColor: p.marca,
              child: const Icon(Icons.search_rounded),
            ),
            onPressed: _abrirBusqueda,
          ),
          _botonFiltros(context),
          const SizedBox(width: 4),
        ] else
          _botonFiltros(context),
      ],
    );
  }

  Widget _campoBusqueda(BuildContext context) => TextField(
    controller: _buscar,
    focusNode: _focoBusqueda,
    textInputAction: TextInputAction.search,
    onTapOutside: (_) => _focoBusqueda.unfocus(),
    onChanged: (v) {
      setState(() => _q = v);
      WidgetsBinding.instance.addPostFrameCallback((_) => _alScrollear());
    },
    decoration: InputDecoration(
      hintText: 'Buscar por título, notas, área o persona',
      isDense: true,
      suffixIcon: _q.isEmpty
          ? null
          : IconButton(
              tooltip: 'Borrar búsqueda',
              icon: const Icon(Icons.close_rounded),
              onPressed: () {
                _buscar.clear();
                setState(() => _q = '');
              },
            ),
    ),
  );

  /// Punto cuando hay algún filtro activo (Victor, 2026-12-09).
  Widget _botonFiltros(BuildContext context) {
    final p = context.pivot;
    return IconButton(
      tooltip: _hayFiltros ? 'Filtros (activos)' : 'Filtros',
      icon: Badge(
        isLabelVisible: _hayFiltros,
        smallSize: 8,
        backgroundColor: p.marca,
        child: const Icon(Icons.tune_rounded),
      ),
      onPressed: _abrirFiltros,
    );
  }

  void _abrirBusqueda() {
    setState(() => _buscando = true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focoBusqueda.requestFocus());
  }

  void _cerrarBusqueda() {
    FocusScope.of(context).unfocus();
    setState(() => _buscando = false);
  }

  /// La pantalla con el selector y la vista elegida (Victor, 2026-12-09): el
  /// selector grande va en la lista y, al scrollear, queda el chico con
  /// «Cambiar», como en Liga.
  Widget _listo(BuildContext context) {
    final opciones = _opcionesVista();
    final vista = _vistaActual(opciones);
    final elegida = opciones.firstWhere((o) => o.clave == vista);
    return KeyedSubtree(
      key: const ValueKey('lista'),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Sincroniza(onRefresh: _refrescar, child: _lista(context, opciones, vista)),
          // Selector chico pegado arriba al scrollear, con «Cambiar»
          // (Victor, 2026-12-09: mismo patrón que Liga). Se esconde mientras
          // la lista está abierta, para no taparla.
          Positioned(
            top: altoBarra(context) + 8,
            left: 16,
            right: 16,
            child: IgnorePointer(
              ignoring: !_selectorFijo || _selectorAbierto,
              child: AnimatedSlide(
                offset: _selectorFijo && !_selectorAbierto ? Offset.zero : const Offset(0, -0.35),
                duration: Movimiento.corto,
                curve: Movimiento.curva,
                child: AnimatedOpacity(
                  opacity: _selectorFijo && !_selectorAbierto ? 1 : 0,
                  duration: Movimiento.corto,
                  child: _selectorChico(context.pivot, elegida),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _lista(BuildContext context, List<_OpcionVistaTarea> opciones, _VistaTareas vista) {
    // El selector chico aparece cuando la tarjeta «Estás viendo» pasa debajo
    // de la barra (Victor, 2026-12-09).
    WidgetsBinding.instance.addPostFrameCallback((_) => _alScrollear());
    return ListView(
      controller: _scroll,
      // Sin botón flotante, abajo solo queda el aire de la barra (Victor,
      // 2026-12-09: antes eran 96 px para el FAB).
      padding: EdgeInsets.fromLTRB(16, 8 + altoBarra(context), 16, 16 + MediaQuery.paddingOf(context).bottom),
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 8),
          child: KeyedSubtree(key: _kSelector, child: _selectorVista(context, opciones, vista)),
        ),
        // Sin barra propia (dentro de una pestaña) el buscador va en la lista
        // (Victor, 2026-12-09).
        if (widget.embebida) _barraEmbebida(context),
        // Cómo funcionan las tareas: la misma tarjeta informativa en todas
        // las vistas (Victor, 2026-12-09).
        _ayudaTareas(),
        // Las tarjetas de la vista cambian con un fundido, sin acordeón
        // (Victor, 2026-12-09).
        AnimatedSwitcher(
          duration: Movimiento.corto,
          transitionBuilder: Movimiento.fundido,
          layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
          child: KeyedSubtree(
            key: ValueKey('vista-${vista.name}'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _contenidoVista(vista)),
          ),
        ),
      ],
    );
  }

  Widget _barraEmbebida(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(child: _campoBusqueda(context)),
        const SizedBox(width: 8),
        _botonFiltros(context),
      ],
    ),
  );

  /// La tarjeta informativa de siempre (Victor, 2026-11-20).
  Widget _ayudaTareas() => BannerAyuda(
    clave: 'ayuda.tareas',
    titulo: '¿Cómo funcionan las tareas?',
    texto: 'Son cosas que el equipo necesita y que suman puntos a quien las hace.',
    pasos: [
      (Icons.front_hand_outlined, 'Toma una tarea disponible y termínala antes de que venza. Cada tarea dice cuántos puntos da.'),
      (Icons.verified_outlined, 'Cuando la marcas como hecha, un Pivot la revisa: si está bien, la aprueba y recibes los puntos.'),
      (
        Icons.add_task_rounded,
        repo.esAdmin
            ? 'Puedes crear una tarea para el equipo cuando quieras: eliges los puntos, los cupos y el plazo.'
            : 'Puedes proponer una tarea cuando quieras: un Pivot la revisa, le pone los puntos y la publica.',
      ),
    ],
  );

  // ─── Contadores y filtros (Victor, 2026-12-09) ──────────────────────────

  /// Primer día de hace 3 meses (Victor, 2026-12-09): Baúl y Archivadas se
  /// cuentan y se muestran solo con lo de ese período.
  DateTime get _hace3Meses {
    final h = Fechas.hoy();
    return DateTime(h.year, h.month - 3, h.day);
  }

  static DateTime? _dia(Object? iso) {
    final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }

  /// Baúl con lo que venció en los últimos 3 meses (Victor, 2026-12-09).
  List<Tarea> get _baulReciente {
    final desde = _hace3Meses;
    return [
      for (final t in repo.baul)
        if (t.vence != null && !t.vence!.isBefore(desde)) t,
    ];
  }

  /// Archivadas de los últimos 3 meses (Victor, 2026-12-09).
  List<Map<String, dynamic>> get _archivadasRecientes {
    final desde = _hace3Meses;
    final l = <Map<String, dynamic>>[];
    for (final x in _archivadas) {
      final d = _dia(x['fechaArchivado']);
      if (d != null && !d.isBefore(desde)) l.add(x);
    }
    return l;
  }

  /// «+1000» cuando pasa de mil (Victor, 2026-12-09).
  String _textoCuenta(int n, {bool tope = false}) => tope && n > 1000 ? '+1000' : '$n';

  List<_OpcionVistaTarea> _opcionesVista() => [
    (clave: _VistaTareas.disponibles, titulo: 'Disponibles', icono: Icons.front_hand_outlined, cuenta: _textoCuenta(repo.disponibles.length)),
    (clave: _VistaTareas.mias, titulo: 'Mis tareas', icono: Icons.assignment_ind_outlined, cuenta: _textoCuenta(repo.mias.length)),
    (clave: _VistaTareas.sugeridas, titulo: 'Sugeridas', icono: Icons.auto_awesome_outlined, cuenta: _textoCuenta(repo.sugeridas.length)),
    (clave: _VistaTareas.sinCupos, titulo: 'Sin cupos', icono: Icons.group_off_outlined, cuenta: _textoCuenta(repo.completas.length)),
    (clave: _VistaTareas.baul, titulo: 'Baúl', icono: Icons.inventory_2_outlined, cuenta: _textoCuenta(_baulReciente.length, tope: true)),
    // Recurrentes y Archivadas solo para Pivots, como hasta ahora (Victor,
    // 2026-12-09).
    if (repo.esAdmin) (clave: _VistaTareas.recurrentes, titulo: 'Recurrentes', icono: Icons.repeat_rounded, cuenta: _textoCuenta(_recurrentes.length)),
    if (repo.esAdmin) (clave: _VistaTareas.archivadas, titulo: 'Archivadas', icono: Icons.archive_outlined, cuenta: _textoCuenta(_archivadasRecientes.length, tope: true)),
  ];

  _VistaTareas _vistaActual(List<_OpcionVistaTarea> opciones) => opciones.any((o) => o.clave == _vista) ? _vista : _VistaTareas.disponibles;

  bool get _hayFiltros => _areasFiltro.isNotEmpty || _personasFiltro.isNotEmpty || _mes != null || _rango != null;
  bool get _hayBusquedaOFiltros => _hayFiltros || _q.trim().isNotEmpty;

  String get _textoQuitar => _q.trim().isEmpty ? 'Quitar filtros' : (_hayFiltros ? 'Quitar búsqueda y filtros' : 'Quitar búsqueda');

  bool _pasaFecha(DateTime? d) {
    if (_mes == null && _rango == null) return true;
    if (d == null) return false;
    final dia = DateTime(d.year, d.month, d.day);
    final m = _mes;
    if (m != null && (dia.year != m.year || dia.month != m.month)) return false;
    final r = _rango;
    if (r != null) {
      final desde = DateTime(r.start.year, r.start.month, r.start.day);
      final hasta = DateTime(r.end.year, r.end.month, r.end.day);
      if (dia.isBefore(desde) || dia.isAfter(hasta)) return false;
    }
    return true;
  }

  /// Busca por título, notas, área y persona, y aplica área, fechas y persona
  /// (Victor, 2026-12-09). [conFecha] se apaga en Recurrentes, que no tienen
  /// fecha.
  bool _pasaCampos({
    required List<String> areas,
    required List<(String, String)> personas,
    required DateTime? fecha,
    String texto = '',
    bool conFecha = true,
  }) {
    if (_areasFiltro.isNotEmpty && !areas.any(_areasFiltro.contains)) return false;
    if (_personasFiltro.isNotEmpty && !personas.any((x) => _personasFiltro.contains(x.$1))) return false;
    if (conFecha && !_pasaFecha(fecha)) return false;
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return true;
    final todo = [
      texto,
      ...areas,
      for (final x in personas) ...[x.$1, x.$2],
    ].join(' ').toLowerCase();
    return todo.contains(q);
  }

  bool _pasaTarea(Tarea t, {DateTime? fecha}) => _pasaCampos(
    areas: t.areas,
    personas: [for (final x in t.personas) (x.username, x.nombreMostrar)],
    fecha: fecha ?? t.vence,
    texto: '${t.titulo} ${t.notas}',
  );

  static List<PersonaTarea> _personasArchivada(Map<String, dynamic> t) => [
    for (final x in (t['personas'] as List? ?? const []))
      if (x is Map) PersonaTarea(Map<String, dynamic>.from(x)),
  ];

  /// Áreas y personas de la vista actual: son las opciones de los filtros y
  /// cambian con la vista (Victor, 2026-12-09).
  ({List<String> areas, Map<String, String> personas}) _opcionesFiltro(_VistaTareas vista) {
    final areas = <String>{};
    final personas = <String, String>{};
    void ver(List<String> a, List<PersonaTarea> ps) {
      areas.addAll(a);
      for (final x in ps) {
        personas[x.username] = x.nombreMostrar;
      }
    }

    switch (vista) {
      case _VistaTareas.disponibles:
        for (final t in repo.disponibles) {
          ver(t.areas, t.personas);
        }
      case _VistaTareas.mias:
        for (final m in repo.mias) {
          ver(m.tarea.areas, m.tarea.personas);
        }
      case _VistaTareas.sugeridas:
        for (final t in repo.sugeridas) {
          ver(t.areas, t.personas);
        }
      case _VistaTareas.sinCupos:
        for (final t in repo.completas) {
          ver(t.areas, t.personas);
        }
      case _VistaTareas.baul:
        for (final t in _baulReciente) {
          ver(t.areas, t.personas);
        }
      case _VistaTareas.recurrentes:
        for (final r in _recurrentes) {
          areas.addAll(r.areas);
          for (final u in r.personasFijas) {
            personas[u] = u;
          }
        }
      case _VistaTareas.archivadas:
        for (final x in _archivadasRecientes) {
          ver(AreaTarea.separar('${x['area'] ?? ''}'), _personasArchivada(x));
        }
    }
    final ordenadas = areas.toList()..sort((a, b) => AreaTarea.lista.indexOf(AreaTarea.de(a)).compareTo(AreaTarea.lista.indexOf(AreaTarea.de(b))));
    final gente = personas.entries.toList()..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    return (areas: ordenadas, personas: {for (final x in gente) x.key: x.value});
  }

  /// Hoja de filtros (Victor, 2026-12-09): área, fechas (mes y año, o rango) y
  /// persona. Se aplican al instante sobre la vista que se está viendo.
  Future<void> _abrirFiltros() async {
    FocusScope.of(context).unfocus();
    final vista = _vistaActual(_opcionesVista());
    final op = _opcionesFiltro(vista);
    await showModalBottomSheet<void>(
      useRootNavigator: true,
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (hoja) => StatefulBuilder(
        builder: (hoja, refrescar) {
          final p = hoja.pivot;
          void cambiar(VoidCallback cambio) {
            setState(cambio);
            refrescar(() {});
          }

          Widget titulo(String texto, IconData icono) => Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 8),
            child: Row(
              children: [
                Icon(icono, size: 20, color: p.textoSecundario),
                const SizedBox(width: 8),
                Text(texto, style: TextStyle(fontWeight: FontWeight.w700, color: p.texto)),
              ],
            ),
          );

          return HojaBase(
            titulo: 'Filtros',
            ayuda: 'Se aplican a lo que estás viendo.',
            accion: ('Listo', () => Navigator.pop(hoja)),
            secundaria: _hayFiltros ? ('Quitar filtros', () => cambiar(_limpiarFiltros)) : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                titulo('Área', Icons.category_outlined),
                if (op.areas.isEmpty)
                  Text('No hay áreas en esta vista.', style: TextStyle(color: p.textoSecundario))
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final a in op.areas)
                        FilterChip(
                          avatar: Icon(AreaTarea.de(a).icono, size: 18),
                          label: Text(a),
                          selected: _areasFiltro.contains(a),
                          showCheckmark: false,
                          onSelected: (si) => cambiar(() => si ? _areasFiltro.add(a) : _areasFiltro.remove(a)),
                        ),
                    ],
                  ),
                titulo('Fechas', Icons.date_range_rounded),
                if (vista == _VistaTareas.recurrentes)
                  Text('Las recurrentes no tienen fecha.', style: TextStyle(color: p.textoSecundario))
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        avatar: const Icon(Icons.calendar_month_rounded, size: 18),
                        label: Text(_mes == null ? 'Mes y año' : Fechas.mesAnio(_mes!)),
                        selected: _mes != null,
                        showCheckmark: false,
                        onSelected: (_) async {
                          await _elegirMes();
                          refrescar(() {});
                        },
                        onDeleted: _mes == null ? null : () => cambiar(() => _mes = null),
                      ),
                      FilterChip(
                        avatar: const Icon(Icons.date_range_rounded, size: 18),
                        label: Text(_textoRango),
                        selected: _rango != null,
                        showCheckmark: false,
                        onSelected: (_) async {
                          await _elegirRango();
                          refrescar(() {});
                        },
                        onDeleted: _rango == null ? null : () => cambiar(() => _rango = null),
                      ),
                    ],
                  ),
                titulo('Persona', Icons.person_outline_rounded),
                if (op.personas.isEmpty)
                  Text('Nadie tiene tareas en esta vista.', style: TextStyle(color: p.textoSecundario))
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final x in op.personas.entries)
                        FilterChip(
                          label: Text(x.value),
                          selected: _personasFiltro.contains(x.key),
                          showCheckmark: false,
                          onSelected: (si) => cambiar(() => si ? _personasFiltro.add(x.key) : _personasFiltro.remove(x.key)),
                        ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Mes y año: el mismo selector de la tesorería (Victor, 2026-12-05).
  Future<void> _elegirMes() async {
    var anio = _mes?.year ?? Fechas.hoy().year;
    final elegido = await showDialog<DateTime>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: Row(
            children: [
              IconButton(tooltip: 'Año anterior', onPressed: () => set(() => anio--), icon: const Icon(Icons.chevron_left_rounded)),
              Expanded(child: Text('$anio', textAlign: TextAlign.center)),
              IconButton(tooltip: 'Año siguiente', onPressed: () => set(() => anio++), icon: const Icon(Icons.chevron_right_rounded)),
            ],
          ),
          content: SizedBox(
            width: 300,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var m = 1; m <= 12; m++)
                  ChoiceChip(
                    label: Text(Fechas.mes(DateTime(anio, m)).substring(0, 3)),
                    selected: _mes?.year == anio && _mes?.month == m,
                    onSelected: (_) => Navigator.pop(d, DateTime(anio, m)),
                  ),
              ],
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar'))],
        ),
      ),
    );
    if (elegido == null || !mounted) return;
    setState(() {
      _mes = elegido;
      _rango = null;
    });
  }

  /// Texto del filtro de rango: "9 de diciembre" o "9 de diciembre – 20 de
  /// enero" (Victor, 2026-12-09).
  String get _textoRango {
    final r = _rango;
    if (r == null) return 'Rango de fechas';
    final a = DateTime(r.start.year, r.start.month, r.start.day);
    final b = DateTime(r.end.year, r.end.month, r.end.day);
    return a == b ? Fechas.corta(a) : '${Fechas.corta(a)} – ${Fechas.corta(b)}';
  }

  /// Rango de fechas, como en Tareas archivadas (Victor, 2026-11-18).
  Future<void> _elegirRango() async {
    final hoy = Fechas.hoy();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(hoy.year + 3, 12, 31),
      initialDateRange: _rango,
      helpText: 'Elige un rango de fechas',
      saveText: 'Aplicar',
    );
    if (r == null || !mounted) return;
    setState(() {
      _rango = DateTimeRange(start: r.start, end: r.end);
      _mes = null;
    });
  }

  /// Borra los filtros sin tocar la búsqueda (Victor, 2026-12-09).
  void _limpiarFiltros() {
    _areasFiltro.clear();
    _personasFiltro.clear();
    _mes = null;
    _rango = null;
  }

  /// Borra búsqueda y filtros y cierra el campo de búsqueda (Victor,
  /// 2026-12-09).
  void _limpiarTodo() {
    _buscar.clear();
    FocusScope.of(context).unfocus();
    setState(() {
      _q = '';
      _limpiarFiltros();
      _buscando = false;
    });
  }

  // ─── Cada vista: una lista de tarjetas iguales (Victor, 2026-12-09) ─────

  String _detalleTarea(Tarea t) {
    if (t.enBaul) return 'Venció · se puede rescatar';
    final vence = textoVence(t.vence);
    if (t.libres == 0) return 'Sin cupos · $vence';
    return '${t.libres == 1 ? '1 cupo libre' : '${t.libres} cupos libres'} · $vence';
  }

  String _detalleMia(MiTarea m) {
    if (m.enRevision) return 'En revisión';
    if (m.notaRechazo.isNotEmpty) return 'Con cambios pedidos · ${textoVence(m.vence)}';
    return textoVence(m.vence);
  }

  String _detalleRecurrente(Recurrente r) {
    final cupos = r.cupos == 1 ? '1 cupo' : '${r.cupos} cupos';
    final fijas = r.personasFijas.isEmpty
        ? ''
        : ' · ${r.personasFijas.length == 1 ? '1 persona fija' : '${r.personasFijas.length} personas fijas'}';
    return '${r.pausada ? 'Pausada · ' : ''}${r.frecuencia} · $cupos$fijas';
  }

  List<Widget> _contenidoVista(_VistaTareas vista) => switch (vista) {
    _VistaTareas.disponibles => _vistaDisponibles(),
    _VistaTareas.mias => _vistaMias(),
    _VistaTareas.sugeridas => _vistaSugeridas(),
    _VistaTareas.sinCupos => _vistaSinCupos(),
    _VistaTareas.baul => _vistaBaul(),
    _VistaTareas.recurrentes => _vistaRecurrentes(),
    _VistaTareas.archivadas => _vistaArchivadas(),
  };

  List<Widget> _vistaDisponibles() {
    final l = repo.disponibles.where(_pasaTarea).toList();
    return _armar(
      total: l.length,
      tarjetas: [
        if (l.isEmpty)
          if (_hayBusquedaOFiltros)
            _sinResultados(icono: Icons.front_hand_outlined)
          else
            _SinTareas(esPivot: repo.esAdmin, alCrear: _nueva)
        else
          for (final t in l)
            TarjetaTareaLista(
              areas: t.areas,
              titulo: t.titulo,
              puntos: t.puntos,
              detalle: _detalleTarea(t),
              personas: t.personas,
              alTocar: () => _abrir(t),
              alTomar: _tomando != null || repo.enLimite || t.tiene(repo.yo) || t.libres == 0 ? null : () => _tomar(t),
            ),
      ],
    );
  }

  List<Widget> _vistaMias() {
    final l = repo.mias.where((m) => _pasaTarea(m.tarea, fecha: m.vence)).toList();
    return _armar(
      total: l.length,
      tarjetas: [
        if (l.isEmpty)
          if (_hayBusquedaOFiltros)
            _sinResultados(icono: Icons.assignment_ind_outlined)
          else
            const _VacioVista(
              icono: Icons.assignment_ind_outlined,
              titulo: 'No tienes tareas por ahora',
              texto: 'Cuando tomes una tarea de Disponibles, va a aparecer aquí.',
            )
        else
          for (final m in l)
            TarjetaTareaLista(
              areas: m.tarea.areas,
              titulo: m.tarea.titulo,
              puntos: m.tarea.puntos,
              detalle: _detalleMia(m),
              vencida: !m.enRevision && (m.dias ?? 0) < 0,
              personas: m.tarea.personas,
              alTocar: () => _abrir(m.tarea, mia: m),
            ),
      ],
    );
  }

  List<Widget> _vistaSugeridas() {
    final l = repo.sugeridas.where(_pasaTarea).toList();
    final meta = repo.meta;
    return _armar(
      total: l.length,
      nota: meta != null && repo.faltan > 0 ? 'Te faltan ${textoPuntos(repo.faltan)} este mes para ${meta.nombre}.' : null,
      tarjetas: [
        if (l.isEmpty)
          if (_hayBusquedaOFiltros)
            _sinResultados(icono: Icons.auto_awesome_outlined)
          else
            const _VacioVista(
              icono: Icons.auto_awesome_outlined,
              titulo: 'No hay sugeridas para ti',
              texto: 'Aparecen cuando te faltan puntos para la meta del mes y hay tareas que te ayudan a llegar.',
            )
        else
          for (final t in l)
            TarjetaTareaLista(
              areas: t.areas,
              titulo: t.titulo,
              puntos: t.puntos,
              detalle: _detalleTarea(t),
              personas: t.personas,
              alTocar: () => _abrir(t),
            ),
      ],
    );
  }

  List<Widget> _vistaSinCupos() {
    final l = repo.completas.where(_pasaTarea).toList();
    return _armar(
      total: l.length,
      tarjetas: [
        if (l.isEmpty)
          if (_hayBusquedaOFiltros)
            _sinResultados(icono: Icons.group_off_outlined)
          else
            const _VacioVista(
              icono: Icons.group_off_outlined,
              titulo: 'No hay tareas sin cupos',
              texto: 'Aquí aparecen las tareas que ya tomaron otras personas.',
            )
        else
          for (final t in l)
            TarjetaTareaLista(
              areas: t.areas,
              titulo: t.titulo,
              puntos: t.puntos,
              detalle: _detalleTarea(t),
              personas: t.personas,
              alTocar: () => _abrir(t),
            ),
      ],
    );
  }

  List<Widget> _vistaBaul() {
    final l = _baulReciente.where(_pasaTarea).toList();
    return _armar(
      total: l.length,
      nota: 'Tareas que vencieron sin terminarse. Al rescatar una tienes el mismo plazo que tenía, contado desde hoy. '
          'Solo se muestran las de los últimos 3 meses.',
      tarjetas: [
        if (l.isEmpty)
          if (_hayBusquedaOFiltros)
            _sinResultados(icono: Icons.inventory_2_outlined)
          else
            const _VacioVista(
              icono: Icons.inventory_2_outlined,
              titulo: 'El baúl está vacío',
              texto: 'Aquí caen las tareas que vencieron sin terminarse, para rescatarlas.',
            )
        else
          for (final t in l)
            TarjetaTareaLista(
              areas: t.areas,
              titulo: t.titulo,
              puntos: t.puntos,
              detalle: _detalleTarea(t),
              personas: t.personas,
              alTocar: () => _abrir(t),
            ),
      ],
    );
  }

  List<Widget> _vistaRecurrentes() {
    final l = _recurrentes
        .where(
          (r) => _pasaCampos(
            areas: r.areas,
            personas: [for (final u in r.personasFijas) (u, u)],
            fecha: null,
            texto: '${r.titulo} ${r.notas}',
            conFecha: false,
          ),
        )
        .toList();
    return _armar(
      total: l.length,
      tarjetas: [
        if (l.isEmpty)
          if (_errorRecurrentes)
            _VacioVista(
              icono: Icons.repeat_rounded,
              titulo: 'No se pudieron cargar las recurrentes',
              texto: 'Revisa tu conexión y vuelve a intentarlo.',
              accion: ('Reintentar', _reintentarRecurrentes),
            )
          else if (_hayBusquedaOFiltros)
            _sinResultados(icono: Icons.repeat_rounded)
          else
            const _VacioVista(
              icono: Icons.repeat_rounded,
              titulo: 'No hay tareas recurrentes',
              texto: 'Las tareas que se repiten solas todos los meses aparecen aquí.',
            )
        else
          for (final r in l)
            TarjetaTareaLista(
              areas: r.areas,
              titulo: r.titulo,
              puntos: r.puntos,
              detalle: _detalleRecurrente(r),
              // La recurrente es la plantilla: todavía no hay personas
              // asignadas (Victor, 2026-12-09).
              personas: null,
              alTocar: () => _opcionesRecurrente(r),
            ),
      ],
    );
  }

  List<Widget> _vistaArchivadas() {
    final l = _archivadasRecientes
        .where(
          (x) => _pasaCampos(
            areas: AreaTarea.separar('${x['area'] ?? ''}'),
            personas: [for (final y in _personasArchivada(x)) (y.username, y.nombreMostrar)],
            fecha: _dia(x['fechaArchivado']),
            texto: '${x['titulo'] ?? ''} ${x['notas'] ?? ''}',
          ),
        )
        .toList();
    return _armar(
      total: l.length,
      nota: _archivadas.isEmpty ? null : 'Solo se muestran las archivadas de los últimos 3 meses.',
      tarjetas: [
        if (l.isEmpty)
          if (_hayBusquedaOFiltros)
            _sinResultados(icono: Icons.archive_outlined)
          else
            const _VacioVista(
              icono: Icons.archive_outlined,
              titulo: 'No hay tareas archivadas',
              texto: 'Cuando se terminen o archiven tareas, vas a verlas aquí.',
            )
        else
          for (final x in l)
            _tarjetaArchivada(x),
        // La lista completa (con buscador y la opción de borrar) sigue en su
        // pantalla, como antes con «Ver todas» (Victor, 2026-12-09).
        if (_archivadas.isNotEmpty) _verTodasArchivadas(),
      ],
    );
  }

  Widget _tarjetaArchivada(Map<String, dynamic> x) {
    final d = _dia(x['fechaArchivado']);
    return TarjetaTareaLista(
      areas: AreaTarea.separar('${x['area'] ?? ''}'),
      titulo: '${x['titulo'] ?? ''}',
      puntos: (x['puntos'] as num?)?.toInt() ?? 0,
      detalle: d == null ? 'Archivada' : 'Archivada el ${Fechas.corta(d)}',
      personas: _personasArchivada(x),
    );
  }

  Widget _verTodasArchivadas() => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: _abrirArchivadas,
      icon: const Icon(Icons.inventory_2_rounded),
      label: Text('Ver todas las archivadas (${_archivadas.length})'),
    ),
  );

  /// Abre la pantalla completa de archivadas (con buscador y la opción de
  /// borrar) y, al volver, actualiza el contador por si se borró algo
  /// (Victor, 2026-12-09).
  Future<void> _abrirArchivadas() async {
    await SubAjustes.abrir<void>(context, TareasArchivadasScreen(repo: repo));
    if (!mounted) return;
    try {
      final a = await repo.archivadas();
      if (mounted) setState(() => _archivadas = a);
    } catch (_) {}
  }

  /// Encabezado de una vista (Victor, 2026-12-09): cuántas hay cuando hay
  /// búsqueda o filtros, una nota explicativa y las tarjetas.
  List<Widget> _armar({required List<Widget> tarjetas, required int total, String? nota}) => [
    if (total > 0 && _hayBusquedaOFiltros) _resumen(total),
    if (nota != null) _nota(nota),
    ...tarjetas,
  ];

  Widget _resumen(int n) {
    final p = context.pivot;
    return Row(
      children: [
        Expanded(child: Text(n == 1 ? '1 tarea' : '$n tareas', style: TextStyle(fontSize: 13, color: p.textoSecundario))),
        TextButton(onPressed: _limpiarTodo, child: Text(_textoQuitar)),
      ],
    );
  }

  Widget _nota(String texto) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(left: 4, right: 4, bottom: 10),
      child: Text(texto, style: TextStyle(fontSize: 12.5, height: 1.35, color: p.textoSecundario)),
    );
  }

  Widget _sinResultados({required IconData icono}) => _VacioVista(
    icono: icono,
    titulo: 'No hay tareas que coincidan',
    texto: 'Prueba con otra búsqueda o quita los filtros.',
    accion: (_textoQuitar, _limpiarTodo),
  );

  // ─── Recurrentes: las mismas opciones que su carrusel ──────────────────
  // La vista Recurrentes ahora es una lista de tarjetas (Victor,
  // 2026-12-09). Las opciones se repiten aquí porque su carrusel vive en
  // recurrentes_screen.dart, que no se toca en este rediseño.

  Future<void> _opcionesRecurrente(Recurrente r) async {
    final v = await showModalBottomSheet<String>(
      useRootNavigator: true,
      context: context,
      showDragHandle: true,
      builder: (c) => HojaBase(
        titulo: r.titulo,
        ayuda: '${r.area} · ${textoPuntos(r.puntos)} · ${r.cupos == 1 ? '1 cupo' : '${r.cupos} cupos'}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(leading: const Icon(Icons.edit_rounded), title: const Text('Editar'), onTap: () => Navigator.pop(c, 'editar')),
            ListTile(
              leading: const Icon(Icons.person_pin_outlined),
              title: const Text('Personas fijas'),
              subtitle: Text(
                r.personasFijas.isEmpty
                    ? 'Nadie: cada vez la toma quien quiera'
                    : '${r.personasFijas.length} de ${r.cupos} ${r.cupos == 1 ? 'cupo' : 'cupos'} se asignan solos',
              ),
              onTap: () => Navigator.pop(c, 'fijas'),
            ),
            ListTile(
              leading: CirculoPausa(icono: r.pausada ? Icons.play_arrow_rounded : Icons.pause_rounded),
              title: Text(r.pausada ? 'Reanudar' : 'Pausar'),
              subtitle: r.pausada ? null : const Text('Deja de crearse hasta que la reanudes.'),
              onTap: () => Navigator.pop(c, r.pausada ? 'activa' : 'pausada'),
            ),
            ListTile(
              leading: Icon(Icons.stop_circle_outlined, color: context.pivot.marcaTexto),
              title: Text('Terminar', style: TextStyle(color: context.pivot.marcaTexto)),
              subtitle: const Text('La tarea se dará por terminada y no volverá a aparecer'),
              onTap: () => Navigator.pop(c, 'terminada'),
            ),
          ],
        ),
      ),
    );
    if (v == null || !mounted) return;
    if (v == 'editar') return _editarRecurrente(r);
    if (v == 'fijas') return _fijasRecurrente(r);
    if (v == 'terminada') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('¿Terminar la recurrente?'),
          content: const Text('Deja de crearse. Si la que está en curso no la tomó nadie, también se quita.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Terminar')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    await _hacerRecurrente(() => repo.estadoPlantilla(r.id, v), switch (v) {
      'activa' => 'Recurrente reanudada',
      'pausada' => 'Recurrente pausada',
      _ => 'Recurrente terminada',
    });
  }

  Future<void> _hacerRecurrente(Future<void> Function() accion, String ok) async {
    final hecho = await guardarConAviso(context, accion, ok: ok);
    if (!hecho || !mounted) return;
    try {
      final l = await repo.recurrentes();
      if (mounted) {
        setState(() {
          _recurrentes = l;
          _errorRecurrentes = false;
        });
      }
    } catch (_) {}
  }

  Future<void> _editarRecurrente(Recurrente r) async {
    final titulo = await editarTexto(
      context,
      titulo: 'Título',
      valor: r.titulo,
      maxLength: maxTituloTarea,
      validar: (v) => v.length < 3 ? 'Escribe al menos 3 caracteres.' : (v.length > maxTituloTarea ? 'Usa hasta $maxTituloTarea caracteres.' : null),
    );
    if (titulo == null || !mounted) return;
    final notas = await editarTexto(context, titulo: 'Detalles', valor: r.notas, lineas: 6, maxLength: 1000);
    if (notas == null || !mounted) return;
    final area = await elegirOpciones(
      context,
      titulo: 'Áreas',
      ayuda: 'Puedes elegir una o varias.',
      multi: true,
      opciones: [for (final a in AreaTarea.lista) a.nombre],
      valor: r.area,
    );
    if (area == null || !mounted) return;
    final puntos = await editarTexto(
      context,
      titulo: 'Puntos',
      valor: '${r.puntos}',
      teclado: TextInputType.number,
      maxLength: 3,
      validar: (v) => int.tryParse(v) == null ? 'Escribe un número.' : null,
    );
    if (puntos == null || !mounted) return;
    final cupos = await editarTexto(
      context,
      titulo: 'Cupos',
      valor: '${r.cupos}',
      teclado: TextInputType.number,
      maxLength: 2,
      validar: (v) => (int.tryParse(v) ?? 0) < 1 ? 'Al menos 1.' : null,
    );
    if (cupos == null || !mounted) return;
    await _hacerRecurrente(
      () => repo.editarPlantilla(r, titulo: titulo, notas: notas, area: area.isEmpty ? r.area : area, puntos: int.parse(puntos), cupos: int.parse(cupos)),
      'Cambios guardados en esta y las siguientes',
    );
  }

  Future<void> _fijasRecurrente(Recurrente r) async {
    final eq = EquipoRepo.de(repo.sesion);
    if (eq.personas == null) await eq.cargar();
    if (!mounted) return;
    final gente = [...?eq.personas]..sort((a, b) => a.nombreMostrar.toLowerCase().compareTo(b.nombreMostrar.toLowerCase()));
    final elegidas = <String>{...r.personasFijas};
    final ok = await abrirSubseccion(
      context,
      titulo: 'Personas fijas',
      contenido: (set) => [
        Text(
          'Se asignan solas cada vez que aparece "${r.titulo}". Hasta ${r.cupos == 1 ? '1 persona' : '${r.cupos} personas'} (los cupos). Si alguien se archiva o borra su cuenta, sale de aquí y su cupo queda libre.',
          style: TextStyle(color: context.pivot.textoSecundario),
        ),
        const SizedBox(height: 8),
        for (final x in gente)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            secondary: AvatarPersona(nombre: x.nombreMostrar, foto: x.foto, tamano: 36),
            title: Text(x.nombreMostrar),
            value: elegidas.contains(x.username),
            onChanged: !elegidas.contains(x.username) && elegidas.length >= r.cupos
                ? null
                : (v) => set(() => v == true ? elegidas.add(x.username) : elegidas.remove(x.username)),
          ),
      ],
    );
    if (ok != true || !mounted) return;
    await _hacerRecurrente(() => repo.fijarPersonas(r, elegidas.toList()), elegidas.isEmpty ? 'Ya no hay personas fijas' : 'Personas fijas guardadas');
  }

  // ─── Selector «Estás viendo» ────────────────────────────────────────────

  /// La tarjeta «Estás viendo» con la lista de vistas y «Crear tarea» al
  /// final (Victor, 2026-12-09: reemplaza las pestañas y el FAB).
  Widget _selectorVista(BuildContext context, List<_OpcionVistaTarea> opciones, _VistaTareas vista) {
    final p = context.pivot;
    final elegida = opciones.firstWhere((o) => o.clave == vista);
    return Material(
      color: p.suave,
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _selectorAbierto = !_selectorAbierto),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              child: Row(
                children: [
                  Icon(elegida.icono, size: 30, color: p.sobreSuave),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ESTÁS VIENDO',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: p.sobreSuave.withValues(alpha: 0.78)),
                        ),
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                elegida.titulo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.sobreSuave),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _pildoraCuenta(elegida.cuenta, p),
                          ],
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _selectorAbierto ? 0.5 : 0,
                    duration: Movimiento.medio,
                    child: Icon(Icons.expand_more_rounded, color: p.sobreSuave),
                  ),
                ],
              ),
            ),
          ),
          Plegable(
            abierto: _selectorAbierto,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final o in opciones) _opcionVista(o, elegido: o.clave == vista),
                  // «Crear tarea» al final del selector, como «Crear nuevo
                  // equipo» en Liga (Victor, 2026-12-09: antes era un FAB).
                  // Quien no es Pivot propone, igual que antes.
                  BotonCrear(texto: repo.esAdmin ? 'Crear tarea' : 'Proponer tarea', alTocar: _nuevaDesdeSelector),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Una opción del selector, con su ícono, cuántos hay y un check si es la
  /// que se está viendo (Victor, 2026-12-09).
  Widget _opcionVista(_OpcionVistaTarea o, {required bool elegido}) {
    final p = context.pivot;
    return InkWell(
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 2),
      onTap: () => _elegirVista(o.clave),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: elegido ? p.tarjeta.withValues(alpha: 0.7) : Colors.transparent,
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 2),
        ),
        child: Row(
          children: [
            Icon(o.icono, size: 22, color: p.sobreSuave),
            const SizedBox(width: 12),
            Expanded(child: Text(o.titulo, style: TextStyle(fontWeight: FontWeight.w700, color: p.sobreSuave))),
            const SizedBox(width: 8),
            _pildoraCuenta(o.cuenta, p),
            const SizedBox(width: 6),
            if (elegido) Icon(Icons.check_rounded, size: 20, color: p.marcaTexto) else const SizedBox(width: 20),
          ],
        ),
      ),
    );
  }

  /// Pastilla con cuántos hay en la vista (Victor, 2026-12-09).
  Widget _pildoraCuenta(String cuenta, PivotPaleta p) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
    decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.chip)),
    child: Text(cuenta, maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.sobreSuave)),
  );

  /// Selector chico y fijo mientras se scrollea, con «Cambiar» para volver
  /// arriba y abrir la lista (Victor, 2026-12-09: mismo patrón que Liga).
  Widget _selectorChico(PivotPaleta p, _OpcionVistaTarea elegida) => Material(
    color: p.suave,
    elevation: 2,
    borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: _abrirSelectorArriba,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        child: Row(
          children: [
            Icon(elegida.icono, size: 22, color: p.sobreSuave),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                elegida.titulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.sobreSuave),
              ),
            ),
            _pildoraCuenta(elegida.cuenta, p),
            const SizedBox(width: 10),
            Text('Cambiar', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.marcaTexto)),
            const SizedBox(width: 2),
            Icon(Icons.keyboard_arrow_up_rounded, size: 18, color: p.marcaTexto),
          ],
        ),
      ),
    ),
  );

  /// Elige una vista y cierra la lista (Victor, 2026-12-09).
  void _elegirVista(_VistaTareas clave) {
    setState(() {
      _vista = clave;
      _selectorAbierto = false;
      _selectorFijo = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _alScrollear());
  }

  /// «Crear tarea» desde el selector (Victor, 2026-12-09: reemplaza al FAB).
  Future<void> _nuevaDesdeSelector() async {
    setState(() => _selectorAbierto = false);
    await _nueva();
  }

  /// Muestra el selector chico cuando la tarjeta «Estás viendo» termina de
  /// pasar debajo de la barra (Victor, 2026-12-09). Se revisa después del
  /// frame: durante el scroll la posición todavía es la del frame anterior.
  void _alScrollear() {
    if (!mounted || _revisionSelectorPendiente) return;
    _revisionSelectorPendiente = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revisionSelectorPendiente = false;
      if (mounted) _revisarSelectorFijo();
    });
  }

  void _revisarSelectorFijo() {
    var fijo = false;
    final c = _kSelector.currentContext;
    if (c != null && c.mounted) {
      final b = c.findRenderObject();
      if (b is RenderBox && b.attached) {
        final arriba = altoBarra(context) - 4;
        fijo = b.localToGlobal(Offset.zero).dy + b.size.height < arriba;
      }
    }
    if (fijo != _selectorFijo) setState(() => _selectorFijo = fijo);
  }

  /// Vuelve a la tarjeta grande y abre la lista (Victor, 2026-12-09).
  Future<void> _abrirSelectorArriba() async {
    setState(() => _selectorAbierto = true);
    final c = _kSelector.currentContext;
    if (c == null || !c.mounted || !_scroll.hasClients) return;
    final b = c.findRenderObject();
    if (b is! RenderBox || !b.attached) return;
    final pos = _scroll.position;
    final destino = (pos.pixels + b.localToGlobal(Offset.zero).dy - altoBarra(context) - 8).clamp(0.0, pos.maxScrollExtent).toDouble();
    await _scroll.animateTo(destino, duration: Movimiento.medio, curve: Movimiento.curva);
  }
}

/// Vistas del selector «Estás viendo» (Victor, 2026-12-09): una lista por
/// vista, sin pestañas y sin «Todas».
enum _VistaTareas { disponibles, mias, sugeridas, sinCupos, baul, recurrentes, archivadas }

/// Una opción del selector: la vista, su nombre, su ícono y cuántos hay, ya
/// formateado («+1000» cuando pasa de mil) (Victor, 2026-12-09).
typedef _OpcionVistaTarea = ({_VistaTareas clave, String titulo, IconData icono, String cuenta});

/// Vista sin contenido (Victor, 2026-12-09): tarjeta con el ícono en recuadro,
/// como los vacíos del resto de la app. [accion] aparece cuando el vacío es
/// por la búsqueda o los filtros.
class _VacioVista extends StatelessWidget {
  const _VacioVista({required this.icono, required this.titulo, required this.texto, this.accion});
  final IconData icono;
  final String titulo, texto;
  final (String, VoidCallback)? accion;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Container(
      margin: const EdgeInsets.only(top: 12, bottom: 8),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
      decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.grande)),
      child: Column(
        children: [
          IconoRecuadro(icono: icono),
          const SizedBox(height: 12),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: p.texto),
          ),
          const SizedBox(height: 4),
          Text(texto, textAlign: TextAlign.center, style: TextStyle(height: 1.4, color: p.textoSecundario)),
          if (accion != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: accion!.$2, child: Text(accion!.$1)),
          ],
        ],
      ),
    );
  }
}

/// Disponibles vacía: invitación a crear (o proponer) una tarea.
class _SinTareas extends StatelessWidget {
  const _SinTareas({required this.esPivot, required this.alCrear});
  final bool esPivot;
  final VoidCallback alCrear;

  @override
  Widget build(BuildContext context) => TarjetaCrear(
    icono: Icons.task_alt_rounded,
    titulo: 'No hay tareas disponibles',
    texto: esPivot ? 'Crea una para que el equipo sume puntos ayudando.' : 'Propón una: un Pivot la revisa y la publica.',
    boton: esPivot ? 'Crear una tarea' : 'Proponer una tarea',
    alTocar: alCrear,
  );
}

/// Fila de una tarea: ícono del área, título, vencimiento o cupos, puntos.
/// Sigue siendo la fila de la bandeja de Novedades y el Calendario (Victor,
/// 2026-12-09: la lista de Tareas usa `TarjetaTareaLista`).
class FilaTarea extends StatelessWidget {
  const FilaTarea({super.key, required this.tarea, this.mia, this.alTocar, this.hero = true, this.alTomar});
  final Tarea tarea;

  /// Botón "Toma esta tarea" en la fila (Victor, 2026-11-22).
  final VoidCallback? alTomar;

  /// Vuela el ícono al detalle. Apagado donde la misma tarea puede repetirse (Sugeridas).
  final bool hero;
  final MiTarea? mia;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final area = tarea.areaInfo;
    final (degradado, sobre) = PivotPaleta.seccion(area.seccion, Theme.of(context).brightness);
    final m = mia;
    final vencida = m != null && !m.enRevision && (m.dias ?? 0) < 0;
    final String detalle;
    if (m != null) {
      detalle = m.enRevision ? 'En revisión' : (m.notaRechazo.isNotEmpty ? 'Con cambios pedidos · ${textoVence(m.vence)}' : textoVence(m.vence));
    } else if (tarea.enBaul) {
      detalle = 'Venció · se puede rescatar';
    } else if (tarea.libres == 0) {
      detalle = 'Sin cupos · ${textoVence(tarea.vence)}';
    } else {
      detalle = '${tarea.libres == 1 ? '1 cupo libre' : '${tarea.libres} cupos libres'} · ${textoVence(tarea.vence)}';
    }
    final personas = tarea.personas;
    final areas = tarea.areas;
    return InkWell(
      onTap: alTocar,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HeroOpcional(
              tag: hero ? 'tarea-${tarea.id}' : null,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(gradient: degradado, borderRadius: BorderRadius.circular(PivotRadios.chip + 2)),
                child: Icon(m?.enRevision == true ? Icons.hourglass_top_rounded : area.icono, size: 20, color: sobre),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Títulos largos se deslizan en bucle (Victor, QA 2026-11-18).
                      Expanded(
                        child: TextoDeslizante(
                          texto: tarea.titulo,
                          alineacion: TextAlign.start,
                          estilo: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: p.texto),
                        ),
                      ),
                      const SizedBox(width: 8),
                      PillPuntos(puntos: tarea.puntos, completo: true),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (tarea.recurrente) ...[Icon(Icons.repeat_rounded, size: 14, color: p.textoSecundario), const SizedBox(width: 4)],
                      Flexible(
                        child: Text(
                          detalle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: vencida ? p.marcaTexto : p.textoSecundario,
                            fontWeight: vencida ? FontWeight.w700 : FontWeight.normal,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (areas.length > 1 || personas.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        children: [
                          if (areas.length > 1) IconosAreas(areas: areas, tamano: 22),
                          const Spacer(),
                          if (personas.isNotEmpty) PilaAvatares(personas: personas),
                        ],
                      ),
                    ),
                  if (alTomar != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton.tonalIcon(
                          onPressed: alTomar,
                          icon: const Icon(Icons.add_task_rounded, size: 18),
                          label: const Text('Toma esta tarea'),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Error extends StatelessWidget {
  const _Error({super.key, required this.texto, required this.alReintentar});
  final String texto;
  final VoidCallback alReintentar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 40, color: p.textoSecundario),
            const SizedBox(height: 12),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.textoSecundario),
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(onPressed: alReintentar, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}
