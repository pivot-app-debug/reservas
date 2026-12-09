import '../equipo/equipo_repo.dart';

import 'package:flutter/material.dart';

import '../core/api.dart' show ApiException;
import '../core/banner_ayuda.dart';
import '../core/encabezado_seccion.dart';

import '../core/sincroniza.dart';

import '../ajustes/componentes.dart';
import '../core/tema.dart';
import '../eventos/widgets_comunes.dart' show TextoDeslizante;
import 'crear_tarea_screen.dart';
import 'recurrentes_screen.dart';
import 'tareas_archivadas_screen.dart';
import 'tarea_screen.dart';
import 'tareas_modelos.dart';
import 'tareas_repo.dart';
import 'tareas_widgets.dart';
import '../core/vidrio.dart';
import '../core/esqueleto.dart';
import '../core/movimiento.dart';

export 'tareas_widgets.dart' show HeroOpcional, PillPuntos, PilaAvatares, IconosAreas;

/// Pestaña Tareas (nativa, 2026-11-08). Mismo lenguaje que Ajustes: grupos
/// en tarjeta, íconos con el degradado del área.
/// Orden: resumen del mes → Mis tareas (lo que vence antes arriba, lo vencido
/// en rojo) → Sugeridas para ti (si faltan puntos para la meta) →
/// Disponibles (con filtro por área) → Sin cupos → Baúl.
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
  String? _area; // filtro de Disponibles
  String? _tomando;

  /// Vista elegida en el selector «Estás viendo» (Victor, 2026-12-09): las
  /// secciones de siempre, una por vista, sin pestañas.
  _VistaTareas _vista = _VistaTareas.todas;

  /// Tarjeta «Estás viendo», para saber cuándo pasó debajo de la barra y para
  /// volver a ella desde el selector chico (Victor, 2026-12-09: mismo patrón
  /// que Liga y Reglas).
  final _kSelector = GlobalKey();
  final _scroll = ScrollController();
  bool _selectorFijo = false;
  bool _selectorAbierto = false;
  bool _revisionSelectorPendiente = false;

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

  // Recurrentes y archivadas se piden al abrir y la lista aparece con todo
  // junto, sin cosas que asoman después (Victor, 2026-11-17).
  Future<List<Recurrente>>? _recurrentes;
  bool _extrasListos = false;
  List<Map<String, dynamic>> _archivadas = const [];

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
    super.dispose();
  }

  Future<void> _cargarExtras() async {
    if (!repo.esAdmin) return setState(() => _extrasListos = true);
    final rec = repo.recurrentes();
    _recurrentes = rec;
    try {
      await Future.wait([rec.then((_) {}, onError: (_) {}), repo.archivadas().then((l) => _archivadas = l, onError: (_) => _archivadas = const [])]);
    } catch (_) {}
    if (mounted) setState(() => _extrasListos = true);
  }

  void _abrir(Tarea t, {MiTarea? mia}) => SubAjustes.abrir(context, TareaScreen(repo: repo, tarea: t, mia: mia));

  Future<void> _nueva() async {
    await CrearTareaScreen.abrir(context, repo: repo, modo: repo.esAdmin ? ModoTarea.crear : ModoTarea.proponer);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      extendBodyBehindAppBar: true,
      // Archivadas: ahora en un carrusel dentro de la lista (Victor, 2026-11-17).
      appBar: widget.embebida
          ? null
          : AppBar(
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              scrolledUnderElevation: 0,
              flexibleSpace: const Vidrio(child: SizedBox.expand()),
              title: Text('Tareas', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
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

  /// La pantalla con el selector y la vista elegida (Victor, 2026-12-09): el
  /// selector grande va en la lista y, al scrollear, queda el chico con
  /// «Cambiar», como en Liga.
  Widget _listo(BuildContext context) {
    final disponibles = _disponibles();
    final areas = _areasDisponibles();
    final sugeridas = repo.sugeridas;
    final opciones = _opcionesVista(disponibles, sugeridas);
    final vista = _vistaActual(opciones);
    final elegida = opciones.firstWhere((o) => o.clave == vista);
    return KeyedSubtree(
      key: const ValueKey('lista'),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Sincroniza(
            onRefresh: () => repo.cargar(forzar: true),
            child: _lista(context, opciones, vista, disponibles, areas, sugeridas),
          ),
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

  /// Las últimas 3 archivadas, deslizables, y al final "Ver todas".
  /// Archivadas colapsable, cerrada al entrar (Victor, 2026-11-20).
  bool _archivadasAbiertas = false;

  Widget _carruselArchivadas(BuildContext context) {
    final p = context.pivot;
    final l = _archivadas.take(3).toList();
    void verTodas() => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TareasArchivadasScreen(repo: repo)));
    Widget tarjeta({required Widget child, VoidCallback? alTocar}) => Container(
      width: 230,
      margin: const EdgeInsets.only(right: 10),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: alTocar,
          child: Padding(padding: const EdgeInsets.all(14), child: child),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(PivotRadios.chip),
            onTap: () => setState(() => _archivadasAbiertas = !_archivadasAbiertas),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: EncabezadoSeccion(titulo: 'Archivadas', icono: Icons.archive_outlined, cantidad: _archivadas.length),
                  ),
                  AnimatedRotation(
                    turns: _archivadasAbiertas ? 0.5 : 0,
                    duration: Movimiento.corto,
                    child: Icon(Icons.expand_more_rounded, color: p.textoSecundario),
                  ),
                ],
              ),
            ),
          ),
          if (_archivadasAbiertas)
            SizedBox(
              height: 124,
              child: ListView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                children: [
                  for (final x in l)
                    tarjeta(
                      alTocar: verTodas,
                      child: Builder(
                        builder: (context) {
                          final personas = [
                            for (final y in (x['personas'] as List? ?? const []))
                              if (y is Map) PersonaTarea(Map<String, dynamic>.from(y)),
                          ];
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  IconosAreas(areas: AreaTarea.separar('${x['area'] ?? ''}'), tamano: 22),
                                  const Spacer(),
                                  PillPuntos(puntos: (x['puntos'] as num?)?.toInt() ?? 0, completo: true),
                                ],
                              ),
                              const SizedBox(height: 10),
                              TextoDeslizante(
                                texto: '${x['titulo']}',
                                alineacion: TextAlign.start,
                                estilo: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                              ),
                              const Spacer(),
                              if (personas.isEmpty)
                                Text('Sin personas', style: TextStyle(fontSize: 13, color: p.textoSecundario))
                              else
                                PilaAvatares(personas: personas, tamano: 22),
                            ],
                          );
                        },
                      ),
                    ),
                  tarjeta(
                    alTocar: verTodas,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // Ícono en recuadro, como "No hay tareas disponibles" (Victor, 2026-11-22).
                        const IconoRecuadro(icono: Icons.inventory_2_rounded, tamano: 40),
                        const SizedBox(height: 8),
                        Text(
                          'Ver todas',
                          style: TextStyle(fontWeight: FontWeight.w700, color: p.marcaTexto),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// Las disponibles con el filtro de área puesto (Victor, 2026-12-09).
  List<Tarea> _disponibles() => repo.disponibles.where((x) => _area == null || x.areas.contains(_area)).toList();

  /// Áreas de las disponibles, en el orden de siempre (Victor, 2026-12-09).
  List<String> _areasDisponibles() => {for (final x in repo.disponibles) ...x.areas}.toList()
    ..sort((a, b) => AreaTarea.lista.indexOf(AreaTarea.de(a)).compareTo(AreaTarea.lista.indexOf(AreaTarea.de(b))));

  Widget _lista(
    BuildContext context,
    List<_OpcionVistaTarea> opciones,
    _VistaTareas vista,
    List<Tarea> disponibles,
    List<String> areas,
    List<Tarea> sugeridas,
  ) {
    final contenido = switch (vista) {
      _VistaTareas.todas => _contenidoTodas(disponibles, areas, sugeridas),
      _VistaTareas.disponibles => _seccionDisponibles(disponibles, areas),
      _VistaTareas.mias => _contenidoMias(),
      _VistaTareas.sugeridas => _seccionSugeridas(sugeridas),
      _VistaTareas.sinCupos => _seccionSinCupos(),
      _VistaTareas.baul => _contenidoBaul(),
      _VistaTareas.recurrentes => [_contenidoRecurrentes()],
      _VistaTareas.archivadas => [_contenidoArchivadas(context)],
    };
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
        ...contenido,
      ],
    );
  }

  /// La lista completa de siempre, con todas las secciones (Victor,
  /// 2026-12-09: es la vista «Todas»).
  List<Widget> _contenidoTodas(List<Tarea> disponibles, List<String> areas, List<Tarea> sugeridas) => [
    // Cómo funcionan las tareas (Victor, 2026-11-20).
    BannerAyuda(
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
    ),
    ..._seccionDisponibles(disponibles, areas),
    // Sin la tarjeta roja de puntos (Victor, 2026-11-13): se ve en Estadísticas.
    // Sin tareas propias, la sección no aparece (Victor, 2026-11-16).
    ..._seccionMias(),
    ..._seccionSugeridas(sugeridas),
    ..._seccionSinCupos(),
    ..._seccionBaul(),
    const SizedBox(height: 8),
    if (repo.esAdmin) RecurrentesScreen(repo: repo, inicial: _recurrentes),
    if (repo.esAdmin && _archivadas.isNotEmpty) _carruselArchivadas(context),
  ];

  /// Disponibles con sus chips de área (Victor, 2026-12-09).
  List<Widget> _seccionDisponibles(List<Tarea> disponibles, List<String> areas) => [
    // Disponibles primero, con su botón (Victor, 2026-11-20).
    // Títulos como en Novedades (Victor, 2026-11-22).
    EncabezadoSeccion(titulo: 'Disponibles', icono: Icons.front_hand_outlined, cantidad: disponibles.isEmpty ? null : disponibles.length),
    if (areas.length > 1)
      SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          // Las tarjetas llegan al borde de la pantalla al deslizar (Victor, 2026-11-16).
          clipBehavior: Clip.none,
          padding: const EdgeInsets.only(bottom: 8),
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(label: const Text('Todas'), selected: _area == null, onSelected: (_) => setState(() => _area = null)),
            ),
            for (final a in areas)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  avatar: Icon(AreaTarea.de(a).icono, size: 18),
                  label: Text(a),
                  selected: _area == a,
                  onSelected: (si) => setState(() => _area = si ? a : null),
                ),
              ),
          ],
        ),
      ),
    if (disponibles.isEmpty)
      _SinTareas(esPivot: repo.esAdmin, alCrear: _nueva)
    else
      GrupoAjustes(
        filas: [
          for (final x in disponibles)
            FilaTarea(
              tarea: x,
              alTocar: () => _abrir(x),
              alTomar: _tomando != null || repo.enLimite || x.tiene(repo.yo) || x.libres == 0 ? null : () => _tomar(x),
            ),
        ],
      ),
  ];

  /// Mis tareas, solo si hay (Victor, 2026-11-16).
  List<Widget> _seccionMias() => repo.mias.isEmpty
      ? const []
      : [
          EncabezadoSeccion(titulo: 'Mis tareas', icono: Icons.assignment_ind_outlined, cantidad: repo.mias.length),
          GrupoAjustes(
            filas: [
              for (final m in repo.mias)
                FilaTarea(
                  tarea: m.tarea,
                  mia: m,
                  alTocar: () => _abrir(m.tarea, mia: m),
                ),
            ],
          ),
        ];

  List<Widget> _seccionSugeridas(List<Tarea> sugeridas) => sugeridas.isEmpty
      ? const []
      : [
          EncabezadoSeccion(titulo: 'Sugeridas para ti', icono: Icons.auto_awesome_outlined, cantidad: sugeridas.length),
          GrupoAjustes(
            pie: 'Te faltan ${textoPuntos(repo.faltan)} este mes para ${repo.meta!.nombre}.',
            filas: [for (final x in sugeridas) FilaTarea(tarea: x, hero: false, alTocar: () => _abrir(x))],
          ),
        ];

  List<Widget> _seccionSinCupos() => repo.completas.isEmpty
      ? const []
      : [
          EncabezadoSeccion(titulo: 'Sin cupos', icono: Icons.group_off_outlined, cantidad: repo.completas.length),
          GrupoAjustes(
            filas: [for (final x in repo.completas) FilaTarea(tarea: x, alTocar: () => _abrir(x))],
          ),
        ];

  List<Widget> _seccionBaul() => repo.baul.isEmpty
      ? const []
      : [
          EncabezadoSeccion(titulo: 'Baúl', icono: Icons.inventory_2_outlined, cantidad: repo.baul.length),
          GrupoAjustes(
            pie: 'Tareas que vencieron sin terminarse. Al rescatar una tienes el mismo plazo que tenía, contado desde hoy.',
            filas: [for (final x in repo.baul) FilaTarea(tarea: x, alTocar: () => _abrir(x))],
          ),
        ];

  /// Una sola sección, cuando el selector eligió esa vista (Victor,
  /// 2026-12-09). Si no hay nada, una tarjeta lo dice sin inventar acciones.
  List<Widget> _contenidoMias() => repo.mias.isNotEmpty
      ? _seccionMias()
      : const [
          EncabezadoSeccion(titulo: 'Mis tareas', icono: Icons.assignment_ind_outlined),
          _VacioVista(
            icono: Icons.assignment_ind_outlined,
            titulo: 'No tienes tareas por ahora',
            texto: 'Cuando tomes una tarea de Disponibles, va a aparecer aquí.',
          ),
        ];

  List<Widget> _contenidoBaul() => repo.baul.isNotEmpty
      ? _seccionBaul()
      : const [
          EncabezadoSeccion(titulo: 'Baúl', icono: Icons.inventory_2_outlined),
          _VacioVista(
            icono: Icons.inventory_2_outlined,
            titulo: 'El baúl está vacío',
            texto: 'Aquí caen las tareas que vencieron sin terminarse, para rescatarlas.',
          ),
        ];

  /// Recurrentes solo para Pivots, como en la lista de siempre (Victor,
  /// 2026-12-09). El widget trae su título y su carrusel.
  Widget _contenidoRecurrentes() => FutureBuilder<List<Recurrente>>(
    future: _recurrentes,
    builder: (context, s) {
      final l = s.data ?? const <Recurrente>[];
      if (s.connectionState == ConnectionState.done && l.isEmpty) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const EncabezadoSeccion(titulo: 'Recurrentes', icono: Icons.repeat_rounded),
            _VacioVista(
              icono: Icons.repeat_rounded,
              titulo: s.hasError ? 'No se pudieron cargar las recurrentes' : 'No hay tareas recurrentes',
              texto: s.hasError ? 'Revisa tu conexión y vuelve a abrir Tareas.' : 'Las tareas que se repiten solas todos los meses aparecen aquí.',
            ),
          ],
        );
      }
      return RecurrentesScreen(repo: repo, inicial: _recurrentes);
    },
  );

  /// El carrusel de archivadas, abierto al entrar a su vista (Victor,
  /// 2026-12-09). Sin archivadas, una tarjeta lo dice.
  Widget _contenidoArchivadas(BuildContext context) => _archivadas.isNotEmpty
      ? _carruselArchivadas(context)
      : const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            EncabezadoSeccion(titulo: 'Archivadas', icono: Icons.archive_outlined),
            _VacioVista(
              icono: Icons.archive_outlined,
              titulo: 'No hay tareas archivadas',
              texto: 'Cuando se terminen o archiven tareas, vas a verlas aquí.',
            ),
          ],
        );

  /// Opciones del selector «Estás viendo», en el orden de la pantalla
  /// (Victor, 2026-12-09): Todas y las secciones que ya existían, con su
  /// nombre. Sugeridas y Sin cupos solo si hay; Recurrentes y Archivadas solo
  /// para Pivots.
  List<_OpcionVistaTarea> _opcionesVista(List<Tarea> disponibles, List<Tarea> sugeridas) => [
    (clave: _VistaTareas.todas, titulo: 'Todas', icono: Icons.dashboard_outlined, cantidad: null),
    (clave: _VistaTareas.disponibles, titulo: 'Disponibles', icono: Icons.front_hand_outlined, cantidad: disponibles.length),
    (clave: _VistaTareas.mias, titulo: 'Mis tareas', icono: Icons.assignment_ind_outlined, cantidad: repo.mias.length),
    if (sugeridas.isNotEmpty)
      (clave: _VistaTareas.sugeridas, titulo: 'Sugeridas para ti', icono: Icons.auto_awesome_outlined, cantidad: sugeridas.length),
    if (repo.completas.isNotEmpty)
      (clave: _VistaTareas.sinCupos, titulo: 'Sin cupos', icono: Icons.group_off_outlined, cantidad: repo.completas.length),
    (clave: _VistaTareas.baul, titulo: 'Baúl', icono: Icons.inventory_2_outlined, cantidad: repo.baul.length),
    if (repo.esAdmin) (clave: _VistaTareas.recurrentes, titulo: 'Recurrentes', icono: Icons.repeat_rounded, cantidad: null),
    if (repo.esAdmin) (clave: _VistaTareas.archivadas, titulo: 'Archivadas', icono: Icons.archive_outlined, cantidad: _archivadas.length),
  ];

  _VistaTareas _vistaActual(List<_OpcionVistaTarea> opciones) => opciones.any((o) => o.clave == _vista) ? _vista : _VistaTareas.todas;

  /// La tarjeta «Estás viendo» con la lista de vistas y «Crear tarea» al
  /// final (Victor, 2026-12-09: reemplaza las pestañas y el FAB).
  Widget _selectorVista(BuildContext context, List<_OpcionVistaTarea> opciones, _VistaTareas vista) {
    final p = context.pivot;
    final elegida = opciones.firstWhere((o) => o.clave == vista);
    final n = elegida.cantidad ?? 0;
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
                            if (n > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                                decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                                child: Text('$n', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.sobreSuave)),
                              ),
                            ],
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
            if ((o.cantidad ?? 0) > 0)
              Text('${o.cantidad}', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.sobreSuave.withValues(alpha: 0.72))),
            const SizedBox(width: 6),
            if (elegido) Icon(Icons.check_rounded, size: 20, color: p.marcaTexto) else const SizedBox(width: 20),
          ],
        ),
      ),
    );
  }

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
            Text('Cambiar', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.marcaTexto)),
            const SizedBox(width: 2),
            Icon(Icons.keyboard_arrow_up_rounded, size: 18, color: p.marcaTexto),
          ],
        ),
      ),
    ),
  );

  /// Elige una vista y cierra la lista (Victor, 2026-12-09). Archivadas se
  /// abre al entrar, para ver el carrusel sin un toque de más.
  void _elegirVista(_VistaTareas clave) {
    setState(() {
      _vista = clave;
      _selectorAbierto = false;
      _selectorFijo = false;
      if (clave == _VistaTareas.archivadas) _archivadasAbiertas = true;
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

/// Vistas del selector «Estás viendo» (Victor, 2026-12-09): las secciones que
/// ya tenía la pantalla de Tareas, sin pestañas.
enum _VistaTareas { todas, disponibles, mias, sugeridas, sinCupos, baul, recurrentes, archivadas }

/// Una opción del selector: la vista, su nombre, su ícono y cuántos hay.
typedef _OpcionVistaTarea = ({_VistaTareas clave, String titulo, IconData icono, int? cantidad});

/// Vista sin contenido (Victor, 2026-12-09): tarjeta con el ícono en recuadro,
/// como los vacíos del resto de la app.
class _VacioVista extends StatelessWidget {
  const _VacioVista({required this.icono, required this.titulo, required this.texto});
  final IconData icono;
  final String titulo, texto;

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
