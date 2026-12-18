import 'package:flutter/material.dart';

import '../ajustes/componentes.dart';
import '../core/api.dart' show ApiException;
import '../core/banner_ayuda.dart';
import '../core/campo_busqueda.dart';
import '../core/selector_personas.dart';
import '../core/filtros.dart';
import '../core/hoja_vidrio.dart';
import '../core/encabezado_seccion.dart';
import '../core/esqueleto.dart';
import '../core/fechas.dart';
import '../core/movimiento.dart';
import '../core/sincroniza.dart';
import '../core/secciones_fijas.dart';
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

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/toast.dart';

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
  State<TareasScreen> createState() => TareasScreenState();
}

/// Público para que el Calendario maneje la búsqueda y los filtros de la
/// pestaña Tareas desde su barra flotante (Victor, 2026-12-11 tarde).
class TareasScreenState extends State<TareasScreen> {
  TextEditingController get controladorBusqueda => _buscar;
  String get consulta => _q;
  bool get hayFiltros => _hayFiltros;
  Future<void> abrirFiltros() => _abrirFiltros();
  void buscar(String v) {
    setState(() => _q = v);
  }

  TareasRepo get repo => widget.repo;

  /// Tarea que se está tomando desde la lista (Victor, 2026-11-22).
  String? _tomando;

  /// Vista elegida en el selector «Estás viendo» (Victor, 2026-12-09).

  /// Tarjeta «Estás viendo», para saber cuándo pasó debajo de la barra y para
  /// volver a ella desde el selector chico (Victor, 2026-12-09: mismo patrón
  /// que Liga y Reglas).
  final _scroll = ScrollController();

  // Buscador y filtros de la barra superior (Victor, 2026-12-09).
  final _buscar = TextEditingController();
  final _focoBusqueda = FocusNode();
  bool _buscando = false;
  String _q = '';
  final Set<String> _areasFiltro = {};
  final Set<String> _personasFiltro = {};
  // Estado de cada persona en la tarea (Victor, 18-12-2026).
  final Set<String> _estadosFiltro = {};
  static const _estadosOpciones = {'aprobada': 'Aprobadas', 'rechazada': 'Rechazadas', 'no_terminada': 'Sin terminar'};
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
    // Después del primer cuadro: la carga avisa a otras pantallas que miran
    // el mismo repo (el Calendario), y no pueden redibujarse en pleno armado.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      repo.cargar(forzar: repo.cargado);
      EquipoRepo.de(repo.sesion).cargar(); // clases del mes para la meta
    });
    _cargarExtras();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _abierta.dispose();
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
    final m = Avisos(context);
    try {
      await repo.tomar(t);
      m.mostrar('Tarea tomada');
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo completar. Revisa tu conexión.', error: true);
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
      // El botón para crear va dentro del tablero, encima de los
      // encabezados fijos de abajo (Victor, 2026-12-11 noche).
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
    return BarraPivot(
      leading: _buscando ? IconButton(tooltip: 'Cerrar búsqueda', icon: const Icon(Symbols.arrow_back_rounded), onPressed: _cerrarBusqueda) : null,
      titleSpacing: _buscando ? 0 : null,
      title: _buscando ? _campoBusqueda(context) : null,
      actions: [
        if (!_buscando) ...[
          IconButton(
            tooltip: _q.trim().isEmpty ? 'Buscar' : 'Buscar: ${_q.trim()}',
            icon: Badge(isLabelVisible: _q.trim().isNotEmpty, smallSize: 8, backgroundColor: p.marca, child: const Icon(Symbols.search_rounded)),
            onPressed: _abrirBusqueda,
          ),
          _botonFiltros(context),
          const SizedBox(width: 4),
        ] else
          _botonFiltros(context),
      ],
    );
  }

  // Buscador compartido, con el alto único de la app (Victor, 2026-12-09).
  Widget _campoBusqueda(BuildContext context) => CampoBusqueda(
    controller: _buscar,
    focusNode: _focoBusqueda,
    hint: 'Buscar en tareas',
    autofocus: true,
    onChanged: (v) {
      setState(() => _q = v);
    },
    onLimpiar: () => setState(() => _q = ''),
  );

  /// Punto cuando hay algún filtro activo (Victor, 2026-12-09); mismo botón
  /// que el resto de la app (Victor, 2026-12-16).
  Widget _botonFiltros(BuildContext context) => BotonFiltros(activos: _hayFiltros, alTocar: _abrirFiltros);

  void _abrirBusqueda() {
    setState(() => _buscando = true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focoBusqueda.requestFocus());
  }

  void _cerrarBusqueda() {
    FocusScope.of(context).unfocus();
    setState(() => _buscando = false);
  }

  /// Tablero de tareas en una sola vista (Victor, 2026-12-11, opción A): sin
  /// «Estás viendo». Arriba tres números que llevan a su sección y debajo,
  /// en orden: Para tomar, Tus tareas, Sugeridas, En curso de otras
  /// personas, Terminadas hace poco y, plegadas, Baúl y Recurrentes. La lupa
  /// y los filtros (flotantes arriba) filtran todo lo que se ve.
  Widget _listo(BuildContext context) => KeyedSubtree(
    key: const ValueKey('lista'),
    child: Sincroniza(onRefresh: _refrescar, child: _lista(context)),
  );

  /// Sección abierta del tablero; arranca en la primera que tenga algo.
  final _abierta = ValueNotifier<String>('');
  bool _abiertaElegida = false;

  Widget _contenido(_VistaTareas v) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _contenidoVista(v));

  /// Botón para crear o proponer: flota encima de los encabezados de abajo.
  Widget _botonNueva() => FloatingActionButton.extended(
    heroTag: null,
    onPressed: _nueva,
    icon: const Icon(Symbols.add_task_rounded),
    label: Text(repo.esAdmin ? 'Crear tarea' : 'Proponer tarea'),
  );

  /// Sin los números de arriba (Victor, 2026-12-11 noche): cada parte es un
  /// desplegable, como en Progreso › Contenidos, y las vacías no se muestran.
  Widget _lista(BuildContext context) {
    final paraTomar = repo.disponibles.where(_pasaTarea).length;
    final mias = repo.mias.where((m) => _pasaTarea(m.tarea, fecha: m.vence)).length;
    final enCurso = repo.completas.where(_pasaTarea).length;
    final sugeridas = repo.sugeridas.where(_pasaTarea).length;
    final baul = _baulReciente.where(_pasaTarea).length;
    final secciones = <SeccionFija>[
      if (paraTomar > 0) SeccionFija(id: 'tomar', titulo: 'Para tomar', cantidad: paraTomar, hijo: _contenido(_VistaTareas.disponibles)),
      if (mias > 0) SeccionFija(id: 'mias', titulo: 'Tus tareas', cantidad: mias, hijo: _contenido(_VistaTareas.mias)),
      if (sugeridas > 0) SeccionFija(id: 'sugeridas', titulo: 'Sugeridas para ti', cantidad: sugeridas, hijo: _contenido(_VistaTareas.sugeridas)),
      if (enCurso > 0) SeccionFija(id: 'encurso', titulo: 'En curso con otras personas', cantidad: enCurso, hijo: _contenido(_VistaTareas.sinCupos)),
      // Como el resto, solo si tiene algo (Victor, 2026-12-11 noche).
      if (baul > 0)
        SeccionFija(
          id: 'baul',
          titulo: 'Baúl',
          cantidad: baul,
          info: (
            '¿Qué es el baúl?',
            'Las tareas que vencieron sin terminarse en los últimos 3 meses. Al rescatar una tienes el mismo plazo que tenía, contado desde hoy.',
          ),
          hijo: _contenido(_VistaTareas.baul),
        ),
      // Archivadas: todas a la vista al abrirla (Victor, notas del doc).
      if (repo.esAdmin && _archivadas.isNotEmpty)
        SeccionFija(id: 'archivadas', titulo: 'Archivadas', cantidad: _archivadas.length, hijo: _contenido(_VistaTareas.archivadas)),
      if (repo.esAdmin && _recurrentes.isNotEmpty)
        SeccionFija(
          id: 'recurrentes',
          titulo: 'Recurrentes',
          cantidad: _recurrentes.length,
          info: ('¿Qué son las recurrentes?', 'Tareas que se repiten solas todos los meses. Tócalas para editarlas, pausarlas o borrarlas.'),
          hijo: _contenido(_VistaTareas.recurrentes),
        ),
    ];
    // Abre la primera con algo la primera vez; si la abierta desaparece
    // (se vació), pasa a la primera que quede.
    final ids = secciones.map((x) => x.id).toSet();
    if (!_abiertaElegida || (_abierta.value.isNotEmpty && !ids.contains(_abierta.value))) {
      _abiertaElegida = true;
      final primera = secciones.isEmpty || const {'baul', 'archivadas', 'recurrentes'}.contains(secciones.first.id) ? '' : secciones.first.id;
      if (_abierta.value != primera) WidgetsBinding.instance.addPostFrameCallback((_) => _abierta.value = primera);
    }
    final hayAlgo = paraTomar + mias + sugeridas + enCurso > 0;
    return SeccionesFijas(
      controller: _scroll,
      abierta: _abierta,
      margenArriba: altoBarra(context),
      secciones: secciones,
      flotante: _botonNueva(),
      arriba: [
        _ayudaTareas(),
        if (_hayBusquedaOFiltros) _resumen(paraTomar + mias + enCurso + sugeridas),
        // Sin nada para tomar ni en curso: la invitación a crear o proponer.
        if (!hayAlgo) ..._contenidoVista(_VistaTareas.disponibles),
      ],
    );
  }

  /// La tarjeta informativa de siempre (Victor, 2026-11-20).
  Widget _ayudaTareas() => BannerAyuda(
    clave: 'ayuda.tareas',
    titulo: '¿Cómo funcionan las tareas?',
    texto: 'Son cosas que el equipo necesita y que suman puntos a quien las hace.',
    pasos: [
      (Symbols.front_hand_rounded, 'Toma una tarea disponible y termínala antes de que venza. Cada tarea dice cuántos puntos da.'),
      (Symbols.verified_rounded, 'Cuando la marcas como hecha, un Pivot la revisa: si está bien, la aprueba y recibes los puntos.'),
      (
        Symbols.add_task_rounded,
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

  bool get _hayFiltros => _areasFiltro.isNotEmpty || _personasFiltro.isNotEmpty || _estadosFiltro.isNotEmpty || _mes != null || _rango != null;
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
    List<(String, String)> estados = const [],
  }) {
    if (_areasFiltro.isNotEmpty && !areas.any(_areasFiltro.contains)) return false;
    // Con persona elegida, mira el estado de esa persona; si no, el de cualquiera.
    if (_estadosFiltro.isNotEmpty && !estados.any((e) => _estadosFiltro.contains(e.$2) && (_personasFiltro.isEmpty || _personasFiltro.contains(e.$1)))) {
      return false;
    }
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
    estados: [for (final x in t.personas) (x.username, x.estado)],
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
    // Filtros sobre todo el tablero: áreas y personas de todas las secciones.
    final op = (() {
      final areas = <String>{};
      final personas = <String, String>{};
      for (final v in _VistaTareas.values) {
        final o = _opcionesFiltro(v);
        areas.addAll(o.areas);
        personas.addAll(o.personas);
      }
      return (areas: (areas.toList()..sort()), personas: personas);
    })();
    await abrirHoja<void>(
      context,
      builder: (hoja) => StatefulBuilder(
        builder: (hoja, refrescar) {
          final p = hoja.pivot;
          void cambiar(VoidCallback cambio) {
            setState(cambio);
            refrescar(() {});
          }

          return HojaFiltros(
            hayFiltros: _hayFiltros,
            alQuitar: () => cambiar(_limpiarFiltros),
            alListo: () => Navigator.of(hoja).pop(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 2),
                  child: Text('Se aplican a lo que estás viendo.', style: TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario)),
                ),
                const TituloFiltro('Área'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: op.areas.isEmpty
                      ? Text('No hay áreas en esta vista.', style: TextStyle(color: p.textoSecundario))
                      : ChipsFiltro(
                          children: [
                            for (final a in op.areas)
                              ChipFiltro(
                                texto: a,
                                elegido: _areasFiltro.contains(a),
                                alTocar: (si) => cambiar(() => si ? _areasFiltro.add(a) : _areasFiltro.remove(a)),
                              ),
                          ],
                        ),
                ),
                const TituloFiltro('Fechas'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ChipsFiltro(
                    children: [
                      ChipFiltro(
                        texto: _mes == null ? 'Mes y año' : Fechas.mesAnio(_mes!),
                        elegido: _mes != null,
                        alTocar: (_) async {
                          await _elegirMes();
                          refrescar(() {});
                        },
                        alQuitar: _mes == null ? null : () => cambiar(() => _mes = null),
                      ),
                      ChipFiltro(
                        texto: _textoRango,
                        elegido: _rango != null,
                        alTocar: (_) async {
                          await _elegirRango();
                          refrescar(() {});
                        },
                        alQuitar: _rango == null ? null : () => cambiar(() => _rango = null),
                      ),
                    ],
                  ),
                ),
                const TituloFiltro('Persona'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: op.personas.isEmpty
                      ? Text('Nadie tiene tareas en esta vista.', style: TextStyle(color: p.textoSecundario))
                      // Con muchas personas, un selector con buscador para
                      // elegir una o varias (Victor, 2026-12-11 noche).
                      : op.personas.length > 8
                      ? ChipsFiltro(
                          children: [
                            ChipFiltro(
                              texto: _personasFiltro.isEmpty
                                  ? 'Elegir personas'
                                  : _personasFiltro.length == 1
                                  ? (op.personas[_personasFiltro.first] ?? '1 persona')
                                  : '${_personasFiltro.length} personas',
                              elegido: _personasFiltro.isNotEmpty,
                              alTocar: (_) async {
                                final r = await elegirVariasPersonas(hoja, opciones: op.personas, elegidas: _personasFiltro, titulo: 'Filtrar por persona');
                                if (r == null) return;
                                cambiar(() {
                                  _personasFiltro
                                    ..clear()
                                    ..addAll(r);
                                });
                              },
                              alQuitar: _personasFiltro.isEmpty ? null : () => cambiar(_personasFiltro.clear),
                            ),
                          ],
                        )
                      : ChipsFiltro(
                          children: [
                            for (final x in op.personas.entries)
                              ChipFiltro(
                                texto: x.value,
                                elegido: _personasFiltro.contains(x.key),
                                alTocar: (si) => cambiar(() => si ? _personasFiltro.add(x.key) : _personasFiltro.remove(x.key)),
                              ),
                          ],
                        ),
                ),
                const TituloFiltro('Estado'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ChipsFiltro(
                    children: [
                      for (final e in _estadosOpciones.entries)
                        ChipFiltro(
                          texto: e.value,
                          elegido: _estadosFiltro.contains(e.key),
                          alTocar: (si) => cambiar(() => si ? _estadosFiltro.add(e.key) : _estadosFiltro.remove(e.key)),
                        ),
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

  /// Mes y año: el mismo selector de la tesorería (Victor, 2026-12-05).
  Future<void> _elegirMes() async {
    var anio = _mes?.year ?? Fechas.hoy().year;
    final elegido = await mostrarDialogo<DateTime>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: Row(
            children: [
              IconButton(tooltip: 'Año anterior', onPressed: () => set(() => anio--), icon: const Icon(Symbols.chevron_left_rounded)),
              Expanded(child: Text('$anio', textAlign: TextAlign.center)),
              IconButton(tooltip: 'Año siguiente', onPressed: () => set(() => anio++), icon: const Icon(Symbols.chevron_right_rounded)),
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
    final r = await elegirRangoFechas(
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
    _estadosFiltro.clear();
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
    final fijas = r.personasFijas.isEmpty ? '' : ' · ${r.personasFijas.length == 1 ? '1 persona fija' : '${r.personasFijas.length} personas fijas'}';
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
          if (_hayBusquedaOFiltros) _sinResultados() else _SinTareas(esPivot: repo.esAdmin, alCrear: _nueva)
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
            _sinResultados()
          else
            const TarjetaCrear(
              icono: Symbols.assignment_ind_rounded,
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
            _sinResultados()
          else
            const TarjetaCrear(
              icono: Symbols.auto_awesome_rounded,
              titulo: 'No hay sugeridas para ti',
              texto: 'Aparecen cuando te faltan puntos para la meta del mes y hay tareas que te ayudan a llegar.',
            )
        else
          for (final t in l)
            TarjetaTareaLista(areas: t.areas, titulo: t.titulo, puntos: t.puntos, detalle: _detalleTarea(t), personas: t.personas, alTocar: () => _abrir(t)),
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
            _sinResultados()
          else
            const TarjetaCrear(
              icono: Symbols.group_off_rounded,
              titulo: 'No hay tareas sin cupos',
              texto: 'Aquí aparecen las tareas que ya tomaron otras personas.',
            )
        else
          for (final t in l)
            TarjetaTareaLista(areas: t.areas, titulo: t.titulo, puntos: t.puntos, detalle: _detalleTarea(t), personas: t.personas, alTocar: () => _abrir(t)),
      ],
    );
  }

  List<Widget> _vistaBaul() {
    final l = _baulReciente.where(_pasaTarea).toList();
    return _armar(
      total: l.length,
      notaBanner: const BannerAyuda(
        clave: 'tareas.baul',
        titulo: '¿Qué es el baúl?',
        texto:
            'Tareas que vencieron sin terminarse. Al rescatar una tienes el mismo plazo que tenía, contado desde hoy. '
            'Solo se muestran las de los últimos 3 meses.',
      ),
      tarjetas: [
        if (l.isEmpty)
          if (_hayBusquedaOFiltros)
            _sinResultados()
          else
            const TarjetaCrear(
              icono: Symbols.inventory_2_rounded,
              titulo: 'El baúl está vacío',
              texto: 'Aquí caen las tareas que vencieron sin terminarse, para rescatarlas.',
            )
        else
          for (final t in l)
            TarjetaTareaLista(areas: t.areas, titulo: t.titulo, puntos: t.puntos, detalle: _detalleTarea(t), personas: t.personas, alTocar: () => _abrir(t)),
      ],
    );
  }

  List<Widget> _vistaRecurrentes() {
    final l = _recurrentes
        .where(
          (r) =>
              _pasaCampos(areas: r.areas, personas: [for (final u in r.personasFijas) (u, u)], fecha: null, texto: '${r.titulo} ${r.notas}', conFecha: false),
        )
        .toList();
    return _armar(
      total: l.length,
      tarjetas: [
        if (l.isEmpty)
          if (_errorRecurrentes)
            _VacioVista(
              icono: Symbols.repeat_rounded,
              titulo: 'No se pudieron cargar las recurrentes',
              texto: 'Revisa tu conexión y vuelve a intentarlo.',
              accion: ('Reintentar', _reintentarRecurrentes),
            )
          else if (_hayBusquedaOFiltros)
            _sinResultados()
          else
            const TarjetaCrear(
              icono: Symbols.repeat_rounded,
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

  /// Orden de archivadas: la más reciente primero (Victor, 2026-12-15: solo
  /// se muestran las últimas 3 en el tablero).
  static int _porArchivado(Map<String, dynamic> a, Map<String, dynamic> b) {
    final fa = _dia(a['fechaArchivado']);
    final fb = _dia(b['fechaArchivado']);
    if (fa == null && fb == null) return 0;
    if (fa == null) return 1;
    if (fb == null) return -1;
    return fb.compareTo(fa);
  }

  List<Widget> _vistaArchivadas() {
    final l =
        _archivadas
            .where(
              (x) => _pasaCampos(
                areas: AreaTarea.separar('${x['area'] ?? ''}'),
                personas: [for (final y in _personasArchivada(x)) (y.username, y.nombreMostrar)],
                fecha: _dia(x['fechaArchivado']),
                texto: '${x['titulo'] ?? ''} ${x['notas'] ?? ''}',
                estados: [for (final y in _personasArchivada(x)) (y.username, y.estado)],
              ),
            )
            .toList()
          ..sort(_porArchivado);
    // Solo las últimas 3; la lista completa sigue en «Ver todas»
    // (Victor, 2026-12-15).
    final ultimas = l.take(3).toList();
    return _armar(
      total: l.length,
      nota: null,
      tarjetas: [
        if (l.isEmpty)
          if (_hayBusquedaOFiltros)
            _sinResultados()
          else
            const TarjetaCrear(
              icono: Symbols.archive_rounded,
              titulo: 'No hay tareas archivadas',
              texto: 'Cuando se terminen o archiven tareas, vas a verlas aquí.',
            )
        else
          for (final x in ultimas) _tarjetaArchivada(x),
        // La lista completa (con buscador, filtros y borrar) sigue en su
        // pantalla (Victor, 2026-12-15).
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
      // Igual que en Ver todas (Victor, 18-12-2026): la hoja deja editar,
      // cambiar personas y borrar.
      alTocar: () => AccionesArchivada(context, repo, recargar: _recargarArchivadas, alBorrar: (_) => _recargarArchivadas()).abrir(x),
    );
  }

  Widget _verTodasArchivadas() => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(onPressed: _abrirArchivadas, icon: const Icon(Symbols.view_list_rounded), label: const Text('Ver todas')),
  );

  /// Abre la pantalla completa de archivadas (con buscador y la opción de
  /// borrar) y, al volver, actualiza el contador por si se borró algo
  /// (Victor, 2026-12-09).
  Future<void> _recargarArchivadas() async {
    try {
      final a = await repo.archivadas();
      if (mounted) setState(() => _archivadas = a);
    } catch (_) {}
  }

  Future<void> _abrirArchivadas() async {
    await SubAjustes.abrir<void>(context, TareasArchivadasScreen(repo: repo));
    if (!mounted) return;
    try {
      final a = await repo.archivadas();
      if (mounted) setState(() => _archivadas = a);
    } catch (_) {}
  }

  /// Encabezado de una vista (Victor, 2026-12-09): cuántas hay cuando hay
  /// búsqueda o filtros, una nota explicativa y las tarjetas. [notaBanner] es
  /// una tarjeta informativa que reemplaza a la nota suelta (Victor, 2026-12-17).
  List<Widget> _armar({required List<Widget> tarjetas, required int total, String? nota, Widget? notaBanner}) => [
    if (total > 0 && _hayBusquedaOFiltros) _resumen(total),
    if (nota != null) _nota(nota),
    ?notaBanner,
    ...tarjetas,
  ];

  Widget _resumen(int n) {
    final p = context.pivot;
    return Row(
      children: [
        Expanded(
          child: Text(n == 1 ? '1 tarea' : '$n tareas', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
        ),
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

  Widget _sinResultados() {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Text(
            'No hay resultados con esos filtros',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textoSecundario),
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: _limpiarTodo, child: Text(_textoQuitar)),
        ],
      ),
    );
  }

  // ─── Recurrentes: las mismas opciones que su carrusel ──────────────────
  // La vista Recurrentes ahora es una lista de tarjetas (Victor,
  // 2026-12-09). Las opciones se repiten aquí porque su carrusel vive en
  // recurrentes_screen.dart, que no se toca en este rediseño.

  Future<void> _opcionesRecurrente(Recurrente r) async {
    final v = await abrirHoja<String>(
      context,
      builder: (c) => HojaBase(
        titulo: r.titulo,
        ayuda: '${r.area} · ${textoPuntos(r.puntos)} · ${r.cupos == 1 ? '1 cupo' : '${r.cupos} cupos'}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(leading: const Icon(Symbols.edit_rounded), title: const Text('Editar'), onTap: () => Navigator.pop(c, 'editar')),
            ListTile(
              leading: const Icon(Symbols.person_pin_rounded),
              title: const Text('Personas fijas'),
              subtitle: Text(
                r.personasFijas.isEmpty
                    ? 'Nadie: cada vez la toma quien quiera'
                    : '${r.personasFijas.length} de ${r.cupos} ${r.cupos == 1 ? 'cupo' : 'cupos'} se asignan solos',
              ),
              onTap: () => Navigator.pop(c, 'fijas'),
            ),
            ListTile(
              leading: CirculoPausa(icono: r.pausada ? Symbols.play_arrow_rounded : Symbols.pause_rounded),
              title: Text(r.pausada ? 'Reanudar' : 'Pausar'),
              subtitle: r.pausada ? null : const Text('Deja de crearse hasta que la reanudes.'),
              onTap: () => Navigator.pop(c, r.pausada ? 'activa' : 'pausada'),
            ),
            ListTile(
              leading: Icon(Symbols.stop_circle_rounded, color: context.pivot.marcaTexto),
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
      final ok = await mostrarDialogo<bool>(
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
}

/// Secciones del tablero de tareas (Victor, 2026-12-11; antes eran las vistas
/// del selector «Estás viendo»).
enum _VistaTareas { disponibles, mias, sugeridas, sinCupos, baul, recurrentes, archivadas }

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
          if (texto.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.4, color: p.textoSecundario),
            ),
          ],
          if (accion != null) ...[const SizedBox(height: 12), TextButton(onPressed: accion!.$2, child: Text(accion!.$1))],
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
    icono: Symbols.task_alt_rounded,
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
                child: Icon(m?.enRevision == true ? Symbols.hourglass_top_rounded : area.icono, size: 20, color: sobre),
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
                      if (tarea.recurrente) ...[Icon(Symbols.repeat_rounded, size: 14, color: p.textoSecundario), const SizedBox(width: 4)],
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
                          icon: const Icon(Symbols.add_task_rounded, size: 18),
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
            Icon(Symbols.cloud_off_rounded, size: 40, color: p.textoSecundario),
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
