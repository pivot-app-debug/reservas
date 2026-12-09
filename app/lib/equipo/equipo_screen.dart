import 'package:material_symbols_icons/symbols.dart';

import '../finanzas/tesoreria_repo.dart' show TesoreriaRepo, plata;
import '../core/atajos_color.dart';
import '../liga/perfil_liga.dart' show recordarPerfilLiga;
import '../liga/directorio_screen.dart' show FilasDirectorio;
import '../core/navegacion.dart';
import '../core/deporte.dart';

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/sincroniza.dart';

import '../core/fechas.dart';
import '../core/tema.dart';
import '../core/tour.dart';
import '../core/vidrio.dart';
import '../eventos/widgets_comunes.dart';
import '../ajustes/componentes.dart';
import '../ajustes/herramientas_liga.dart' show FuncionesLiga;
import '../coach/equipo_tecnico.dart' show EquipoTecnicoScreen;
import '../eventos/eventos_repo.dart';
import '../finanzas/tesoreria_screen.dart';
import '../pivots/categorias_screen.dart' show LogoEquipo, NuevoEquipoScreen, PersonalLigaScreen, VerEquipoScreen;
import '../core/encabezado_seccion.dart' show IconoRecuadro;
import '../pivots/ajustes_liga_screen.dart' show AjustesLigaScreen;
import '../pivots/archivadas_screen.dart' show ArchivadasScreen;
import '../pivots/pivots_screen.dart' show PivotsScreen;
import '../ajustes/datos_screens.dart' show EquipamientoScreen;
import '../core/iconos_marca.dart';
import '../liga/buscador_liga.dart';
import '../pivots/reglas_liga_screen.dart';
import 'buscador_equipo.dart';
import 'funciones_tecnicas.dart';
import 'avisos_liga.dart';
import 'cosas_para_llevar.dart';
import 'comunidad_screen.dart';
import 'inventario_screen.dart';
import 'emergencia_screen.dart';
import 'equipo_modelos.dart';
import 'equipo_repo.dart';
import 'persona_screen.dart';
import '../core/esqueleto.dart';
import '../core/movimiento.dart';

/// Pestaña Equipo (Victor, 2026-11-07; plan en el Claude Doc "Pivot app —
/// Equipo, Tareas, Ajustes y Mi Liga"): favoritos en una fila de avatares y,
/// debajo, un solo selector para el equipo que se está viendo, con accesos a
/// Sin actividad, Equipo técnico, Pivots y Personal de liga (Victor,
/// 2026-12-09: antes cada grupo era una sección del acordeón y, en un equipo
/// grande, había que scrollear de más para llegar a las de abajo). El listado
/// es el de siempre, con tu fila primero, un dato relevante por persona que
/// rota con fundido, buscador inteligente y, para admins, emergencia
/// (marcadx hoy) y archivar (en Sin actividad).
class EquipoScreen extends StatefulWidget {
  const EquipoScreen({super.key, required this.repo});
  final EquipoRepo repo;

  @override
  State<EquipoScreen> createState() => _EquipoScreenState();
}

/// Pestañas de Liga (Victor, 2026-11-22): Comunidad (la gente), Redes,
/// Inventario y, para quien gestiona finanzas, Finanzas.
enum PestanaLiga { comunidad, redes, inventario, finanzas, miLiga }

class _EquipoScreenState extends State<EquipoScreen> with TickerProviderStateMixin {
  EquipoRepo get repo => widget.repo;

  bool get _pivot => repo.sesion.esAdmin && repo.sesion.adminToken != null;
  AvisosLiga get _avisos => AvisosLiga.de(repo.sesion);

  /// Liga sin pestañas (Victor, 2026-11-26): Equipos es la pantalla y arriba
  /// van los íconos de Comunicación, Inventario, Finanzas y Ajustes, cada uno
  /// solo con acceso. Cada uno abre su subsección.
  List<PestanaLiga> _atajos() => [
    PestanaLiga.redes,
    PestanaLiga.inventario,
    if (repo.sesion.tieneArea('finanzas') && FuncionesLiga.finanzas(repo.sesion)) PestanaLiga.finanzas,
    if (_pivot) PestanaLiga.miLiga,
  ];

  static String _nombreLiga(PestanaLiga x) => switch (x) {
    PestanaLiga.comunidad => 'Equipos',
    PestanaLiga.redes => 'Comunidad',
    PestanaLiga.inventario => 'Inventario',
    PestanaLiga.finanzas => 'Finanzas',
    PestanaLiga.miLiga => 'Ajustes de la liga',
  };

  static IconData _iconoLiga(PestanaLiga x) => switch (x) {
    PestanaLiga.comunidad => Symbols.groups_rounded,
    PestanaLiga.redes => Symbols.forum_rounded,
    PestanaLiga.inventario => Symbols.inventory_2_rounded,
    PestanaLiga.finanzas => Symbols.account_balance_wallet_rounded,
    PestanaLiga.miLiga => Icons.settings_rounded,
  };

  // Lo que hay adentro de cada atajo, para verlo sin entrar.
  int? _enlaces;
  num? _totalCuentas;

  Future<void> _cargarAtajos() async {
    final s = repo.sesion;
    final c = ComunidadRepo.de(s);
    c.cargar().then((_) {
      if (mounted) setState(() => _enlaces = c.enlaces.length);
    }, onError: (_) {});
    if (_atajos().contains(PestanaLiga.finanzas)) {
      TesoreriaRepo(s).accion('resumen').then((r) {
        if (mounted) setState(() => _totalCuentas = (r['total'] as num?) ?? 0);
      }, onError: (_) {});
    }
  }

  /// Sin Finanzas (no Pivots de finanzas), Inventario ocupa su tarjeta y sale
  /// de la barra (Victor, 2026-11-27).
  bool get _conFinanzas => _atajos().contains(PestanaLiga.finanzas);

  // Comunicación, Finanzas, Inventario y Reglas de la liga en una grilla de
  // 2 × 2 (Victor, 2026-12-04): antes Inventario iba en la barra y Reglas en Mi perfil.
  List<AtajoColor> _atajosColor() => [
    for (final x in _atajos().where((x) => x == PestanaLiga.redes || x == PestanaLiga.finanzas || x == PestanaLiga.inventario))
      AtajoColor(
        icono: _iconoLiga(x),
        seccion: switch (x) {
          PestanaLiga.redes => 'redes',
          PestanaLiga.inventario => 'mantenimiento',
          PestanaLiga.finanzas => 'reservas',
          _ => 'organizacion',
        },
        titulo: x == PestanaLiga.miLiga ? 'Ajustes' : _nombreLiga(x),
        punto: x == PestanaLiga.inventario && _avisos.inventario,
        detalle: switch (x) {
          PestanaLiga.redes =>
            _enlaces == null ? null : (_enlaces == 0 ? 'Grupos y redes de la liga' : (_enlaces == 1 ? '1 grupo o red' : '$_enlaces grupos y redes')),
          PestanaLiga.finanzas => _totalCuentas == null ? null : '${plata(_totalCuentas!)} en cuentas',
          PestanaLiga.inventario => 'Equipamiento de la liga',
          _ => 'Reglas, cuotas y equipos',
        },
        alTocar: () => _abrirAtajo(x),
      ),
    AtajoColor(
      icono: Icons.rule_rounded,
      seccion: 'organizacion',
      titulo: 'Reglas',
      detalle: 'Cuota, puntos, equipos y premios',
      alTocar: () => SubAjustes.abrir(context, ReglasLigaScreen(sesion: repo.sesion)),
    ),
    // Equipos y puntos salió: crear un equipo va en el FAB y sus reglas en Reglas (Victor, 2026-12-06).
  ];

  void _abrirAtajo(PestanaLiga x) {
    final s = repo.sesion;
    _focoBusqueda.unfocus();
    SubAjustes.abrir(context, switch (x) {
      PestanaLiga.redes => ComunidadScreen(repo: ComunidadRepo.de(s)),
      PestanaLiga.inventario => InventarioScreen(sesion: s),
      PestanaLiga.finanzas => TesoreriaScreen(sesion: s),
      PestanaLiga.miLiga => AjustesLigaScreen(sesion: s, pestana: true),
      PestanaLiga.comunidad => const SizedBox.shrink(),
    }).then((_) {
      if (mounted) _cargarAtajos();
    });
  }

  final _busqueda = TextEditingController();
  final _focoBusqueda = FocusNode();

  /// «Más sobre la liga» abierto o cerrado. Es el único acordeón que queda:
  /// los equipos y los grupos se eligen en el selector (Victor, 2026-12-09).
  String? _abierto;

  /// Vista elegida en el selector: un equipo de la liga o uno de los grupos
  /// de siempre. null = todavía no eligió, va la suya (Victor, 2026-12-09).
  String? _vista;

  /// Claves de los grupos que no son equipos (Victor, 2026-12-09).
  static const _vInactivxs = '__sin_actividad';
  static const _vCoaches = '__equipo_tecnico';
  static const _vPivots = '__pivots';
  static const _vPersonal = '__personal';

  /// Tarjeta «Estás viendo», para saber cuándo pasó debajo de la barra y para
  /// volver a ella desde el selector chico (Victor, 2026-12-09).
  GlobalKey _kSelector = GlobalKey();
  final _scroll = ScrollController();
  bool _selectorFijo = false;
  bool _selectorAbierto = false;
  bool _revisionSelectorPendiente = false;

  /// Si la última vista armada es la lista (y no los resultados de buscar).
  /// Al volver a la lista se renueva la clave del selector: la anterior se
  /// queda desvaneciéndose y no puede haber dos claves globales iguales
  /// (Victor, 2026-12-09).
  bool _enLista = false;

  /// Clave del desplegable «Más sobre la liga».
  static const _kLiga = '__liga';

  /// Reloj común de las filas: todas cambian de dato a la vez.
  final _tick = ValueNotifier<int>(0);
  Timer? _reloj;
  bool _scrolleando = false;

  @override
  void initState() {
    super.initState();
    repo.cargar(forzar: repo.personas != null); // al abrir, siempre al día
    _cargarAtajos();
    _cargarTiers();
    // Perfil de la liga sin responder: se recuerda de vez en cuando (2026-12-05).
    if (_pivot) {
      // Para que Comunidad abra con todo ya cargado (Victor, 2026-12-07).
      FilasDirectorio.precargar(repo.sesion);
      // Personal de liga: el desplegable se abre con el enlace ya puesto.
      PersonalLigaScreen.precargar(repo.sesion);
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) recordarPerfilLiga(context, repo.sesion);
      });
    }
    Navegacion.pestanaActual.addListener(_tour);
    _scroll.addListener(_alScrollear);
    _reloj = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_scrolleando && mounted) _tick.value++;
    });
  }

  @override
  void dispose() {
    Navegacion.pestanaActual.removeListener(_tour);
    _reloj?.cancel();
    _scroll.removeListener(_alScrollear);
    _scroll.dispose();
    _tick.dispose();
    _busqueda.dispose();
    _focoBusqueda.dispose();
    super.dispose();
  }

  void _abrir(Integrante p) {
    _focoBusqueda.unfocus(); // al volver no se reabre el teclado
    _avisos.verPersona(p);
    PersonaScreen.abrir(context, repo, p.username);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return PopScope(
      // Atrás con texto en el buscador: primero lo borra.
      canPop: _busqueda.text.isEmpty,
      onPopInvokedWithResult: (hizo, _) {
        if (!hizo) setState(_busqueda.clear);
      },
      child: Scaffold(
        // Barra de vidrio: la lista pasa por detrás (Victor, 2026-11-13).
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          flexibleSpace: const Vidrio(child: SizedBox.expand()),
          // Liga, opción B del mockup (Victor, 2026-11-27): el buscador con
          // filtros va en la barra y los atajos en tarjetas debajo.
          toolbarHeight: 64,
          titleSpacing: 12,
          title: KeyedSubtree(key: ClavesTour.ligaBuscador, child: _buscador(p)),
          // Inventario y Ajustes se abren menos: íconos al lado del buscador
          // (Victor, 2026-11-27).
          // Mismos íconos (y trazo) que el resto de la app (QA 2026-11-27).
          // Ajustes de la liga pasó a «Más sobre la liga» (Victor, 2026-12-05).
          actions: const [SizedBox(width: 4)],
        ),
        // Crear un equipo con un FAB; salió Equipos y puntos (Victor, 2026-12-06).
        floatingActionButton: _pivot
            ? FloatingActionButton.extended(
                heroTag: 'crearEquipo',
                onPressed: () async {
                  await SubAjustes.abrir(context, NuevoEquipoScreen(sesion: repo.sesion));
                  _cargarTiers();
                  repo.cargar(forzar: true);
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('Crear un equipo'),
              )
            : null,
        body: _comunidad(context, p),
      ),
    );
  }

  Widget _comunidad(BuildContext context, PivotPaleta p) => ListenableBuilder(
    listenable: Listenable.merge([repo, _avisos, ComunidadRepo.de(repo.sesion)]),
    builder: (context, _) {
      final personas = repo.personas;
      final enLista = personas != null && _busqueda.text.trim().isEmpty;
      // Al volver de los resultados, la lista se arma de nuevo: clave nueva
      // para el selector mientras la anterior se desvanece (Victor, 2026-12-09).
      if (enLista && !_enLista) {
        _kSelector = GlobalKey();
        _selectorFijo = false;
      }
      _enLista = enLista;
      // Equipos y grupos de una vez, para el selector y para su lista
      // (Victor, 2026-12-09). Con el buscador abierto no hay selector.
      List<_OpcionVista> opciones = const [];
      Map<String, List<Integrante>> porVista = const {};
      String? vista;
      if (personas != null && enLista) {
        opciones = _opcionesVista(personas);
        porVista = {for (final o in opciones) o.clave: _personasDeVista(o.clave, personas)};
        vista = _claveVista(personas, opciones);
      }
      final elegida = vista == null ? null : opciones.firstWhere((o) => o.clave == vista);
      final Widget cuerpo;
      if (personas == null) {
        cuerpo = repo.error != null
            ? Center(
                key: const ValueKey('error'),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(repo.error!),
                    const SizedBox(height: 12),
                    OutlinedButton(onPressed: () => repo.cargar(forzar: true), child: const Text('Reintentar')),
                  ],
                ),
              )
            : const Esqueleto(forma: FormaEsqueleto.lista, key: ValueKey('cargando'));
      } else if (!enLista) {
        cuerpo = Builder(key: const ValueKey('resultados'), builder: (c) => _resultados(c, p, personas));
      } else {
        cuerpo = Builder(key: const ValueKey('lista'), builder: (c) => _lista(c, p, personas, opciones, porVista, vista!));
      }
      // El buscador queda fijo debajo de la barra; la lista empieza debajo de él.
      final mq = MediaQuery.of(context);
      final arriba = altoBarra(context);
      return Stack(
        children: [
          MediaQuery(
            data: mq.copyWith(padding: mq.padding.copyWith(top: arriba)),
            child: AnimatedSwitcher(duration: Movimiento.medio, child: cuerpo),
          ),
          Positioned(
            top: arriba,
            left: 0,
            right: 0,
            child: AnimatedOpacity(
              opacity: repo.cargando && personas != null ? 1 : 0,
              duration: Movimiento.corto,
              child: const LinearProgressIndicator(minHeight: 2),
            ),
          ),
          // Selector chico pegado arriba al scrollear, con «Cambiar»
          // (Victor, 2026-12-09: mismo patrón que Reglas de la liga). Se
          // esconde mientras la lista está abierta, para no taparla.
          if (elegida != null)
            Positioned(
              top: arriba + 8,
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
                    child: _selectorChico(p, elegida),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );

  /// Buscar y filtrar en la barra de Liga.
  /// Tour de Liga la primera vez que se ve (Victor, 2026-11-28), con el
  /// equipamiento explicado según cada persona.
  void _tour() {
    if (Navegacion.pestanaActual.value != 'Liga') return;
    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted || Navegacion.pestanaActual.value != 'Liga' || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
      final s = repo.sesion;
      final usaPropio = '${s.datos['necesitaPatines'] ?? ''}' != 'Sí';
      final equipamiento = usaPropio
          ? 'Usas tu propio equipamiento: si se te rompió algo o te falta para entrenar, aquí pides equipamiento de emergencia.'
          : 'Aquí cambias tus tallas o pides lo que necesitas del equipamiento de la liga.';
      Tour.mostrarSiCorresponde(
        context,
        preferencia: 'tour_liga_v1',
        pasos: [
          PasoTour(
            clave: ClavesTour.ligaBuscador,
            titulo: 'Busca en la liga',
            texto:
                'Por nombre, rol (${Deporte.ejemploRolBusqueda}), equipo o pronombres; un mes ("abril") o "cumpleaños"; "whatsapp" o "grupos"; o una sección ("inventario", "tareas").',
          ),
          PasoTour(
            clave: ClavesTour.ligaAtajos,
            titulo: 'Más sobre la liga',
            texto: 'Reglas, grupos y redes, inventario${_conFinanzas ? ', finanzas' : ''}${_pivot ? ' y los ajustes de la liga' : ''}. $equipamiento',
          ),
        ],
      );
    });
  }

  Widget _buscador(PivotPaleta p) => SizedBox(
    height: 48,
    child: TextField(
      controller: _busqueda,
      focusNode: _focoBusqueda,
      // Sin foco automático (bug 2026-11-27: al volver de una sección se abría el buscador).
      textInputAction: TextInputAction.search,
      onTapOutside: (_) => _focoBusqueda.unfocus(),
      onChanged: (_) {
        // Con el buscador abierto no hay selector; al borrarlo, se revisa de
        // nuevo si la tarjeta quedó arriba (Victor, 2026-12-09).
        setState(() {
          _selectorFijo = false;
          if (_busqueda.text.trim().isNotEmpty) _selectorAbierto = false;
        });
        if (_busqueda.text.trim().isEmpty) WidgetsBinding.instance.addPostFrameCallback((_) => _alScrollear());
      },
      decoration: InputDecoration(
        hintText: 'Buscar en la liga',
        isDense: true,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_busqueda.text.isNotEmpty)
              IconButton(tooltip: 'Borrar texto', icon: const Icon(Icons.close_rounded), onPressed: () => setState(_busqueda.clear)),
            IconButton(
              tooltip: 'Filtros',
              onPressed: _abrirFiltros,
              icon: Badge(isLabelVisible: repo.hayFiltros, smallSize: 8, child: const Icon(Icons.tune_rounded)),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _envolverScroll(Widget hijo) => NotificationListener<ScrollNotification>(
    onNotification: (n) {
      if (n is ScrollStartNotification) _scrolleando = true;
      if (n is ScrollEndNotification) _scrolleando = false;
      return false;
    },
    child: Sincroniza(edgeOffset: MediaQuery.paddingOf(context).top, onRefresh: () => repo.cargar(forzar: true), child: hijo),
  );

  Widget _lista(
    BuildContext context,
    PivotPaleta p,
    List<Integrante> personas,
    List<_OpcionVista> opciones,
    Map<String, List<Integrante>> porVista,
    String vista,
  ) {
    final hoy = Fechas.hoy();
    final favoritos = personas.where((x) => repo.favoritos.contains(x.username)).toList();
    final abiertaLiga = _abierto == _kLiga;
    final grupo = porVista[vista] ?? const <Integrante>[];

    // La tarjeta «Estás viendo» cambia de alto con el contenido: se revisa
    // después de cada armado para que el selector chico aparezca cuando toca
    // (Victor, 2026-12-09).
    WidgetsBinding.instance.addPostFrameCallback((_) => _alScrollear());

    final Widget contenido;
    if (grupo.isEmpty) {
      contenido = KeyedSubtree(
        key: ValueKey('vista-$vista'),
        child: repo.hayFiltros ? _nadieCoincide(p) : _vacio(p, _nombreVacio(vista)),
      );
    } else {
      contenido = Column(
        key: ValueKey('vista-$vista'),
        children: [
          for (final x in grupo) vista == _vCoaches ? _filaCoach(context, p, x) : _fila(context, x, hoy),
          // Personal de liga se sigue gestionando adentro de la lista, como
          // hasta ahora (Victor, 2026-12-09).
          if (vista == _vPersonal && _pivot)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: PersonalLigaScreen(sesion: repo.sesion, embebido: true, conMiembros: true),
            ),
        ],
      );
    }

    return _envolverScroll(
      CustomScrollView(
        key: const ValueKey('lista'),
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).top)),
          // «Más sobre la liga» se queda igual: un desplegable más de la
          // lista, cerrado por defecto (Victor, 2026-12-05).
          if (!repo.hayFiltros)
            SliverMainAxisGroup(
              slivers: [
                _seccion(p, _kLiga, 0, abierta: abiertaLiga),
                SliverToBoxAdapter(
                  child: _Plegable(
                    abierto: abiertaLiga,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: ListenableBuilder(
                        listenable: _avisos,
                        builder: (context, _) => KeyedSubtree(
                          key: ClavesTour.ligaAtajos,
                          child: KeyedSubtree(
                            key: ClavesTour.ligaAjustes,
                            child: GrillaAtajos(atajos: _atajosColor()),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          // Tu equipamiento pasó a Mi perfil, arriba de todo (Victor, 2026-12-06).
          if (repo.hayFiltros) SliverToBoxAdapter(child: _filtrosActivos(p)),
          // Cosas para llevar hoy o mañana, para Pivots (Victor, 2026-11-22).
          if (!repo.hayFiltros && _pivot && EventosRepo.actual != null)
            SliverToBoxAdapter(
              child: AvisoCosasParaLlevar(eventos: EventosRepo.actual!, equipo: repo),
            ),
          if (favoritos.isNotEmpty && !repo.hayFiltros) ...[
            _encabezado(p, 'Favoritos', favoritos.length),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 96,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final f in favoritos)
                      InkWell(
                        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                        onTap: () => _abrir(f),
                        child: SizedBox(
                          width: 76,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _AvatarEstado(p: f, tamano: 52, hero: false),
                              const SizedBox(height: 6),
                              // Nombre largo: se desliza con fundido en los bordes (Victor, 2026-11-07).
                              TextoDeslizante(
                                texto: f.nombreMostrar,
                                estilo: TextStyle(fontSize: 12, color: p.texto),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
          // Un solo selector para los equipos y los grupos de siempre
          // (Victor, 2026-12-09): dice qué se está viendo y al tocarlo abre
          // la lista para elegir otro.
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: KeyedSubtree(key: _kSelector, child: _selectorVista(p, opciones, porVista, vista)),
            ),
          ),
          SliverToBoxAdapter(
            child: AnimatedSwitcher(
              duration: Movimiento.medio,
              transitionBuilder: Movimiento.fundido,
              layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
              child: contenido,
            ),
          ),
          // Espacio para que el botón flotante no tape la última sección (Victor, 2026-12-07).
          SliverToBoxAdapter(child: SizedBox(height: 160 + MediaQuery.paddingOf(context).bottom)),
        ],
      ),
    );
  }

  /// Nadie con los filtros puestos (Victor, 2026-12-09).
  Widget _nadieCoincide(PivotPaleta p) => Padding(
    padding: const EdgeInsets.all(32),
    child: Text('Nadie coincide con estos filtros.', textAlign: TextAlign.center, style: TextStyle(color: p.textoSecundario)),
  );

  /// Un desplegable sin nadie (Victor, 2026-12-08): tarjeta centrada con
  /// ícono en recuadro, igual que Cursos cuando no hay cursos.
  Widget _vacio(PivotPaleta p, String g) {
    if (g == 'Personal' && _pivot) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [PersonalLigaScreen(sesion: repo.sesion, embebido: true)],
        ),
      );
    }
    final (icono, seccion, titulo, texto) = switch (g) {
      'Personal' => (
        Icons.badge_outlined,
        'organizacion',
        'Todavía no hay personal de liga',
        'Quien acompaña a la liga sin jugar ni pagar cuota aparecerá aquí.',
      ),
      'Coaches' => (
        Icons.sports_rounded,
        'entrenamientos',
        'Todavía no hay equipo técnico',
        _pivot
            ? 'Quien entrena o hace bench lo pide desde Progreso y lo apruebas aquí.'
            : 'Quienes forman parte del equipo técnico aparecerán aquí.',
      ),
      'Pivots' => (
        Icons.admin_panel_settings_outlined,
        'organizacion',
        'Todavía no hay Pivots',
        'Las personas encargadas de administrar la liga aparecerán aquí.',
      ),
      _ => (
        Icons.groups_outlined,
        'organizacion',
        'Todavía no hay nadie en $g',
        _pivot
            ? 'Quien cumple sus requisitos pasa a $g en el próximo cambio de equipo.'
            : 'Cuando alguien se sume a $g aparecerá aquí.',
      ),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.grande)),
        child: Column(
          children: [
            IconoRecuadro(icono: icono, seccion: seccion),
            const SizedBox(height: 12),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: p.texto),
            ),
            const SizedBox(height: 4),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(height: 1.4, color: p.textoSecundario),
            ),
          ],
        ),
      ),
    );
  }

  bool _seEntra(String titulo) {
    // Personal de liga se gestiona directo adentro del desplegable (Victor, 2026-12-08).
    if (titulo == 'Personal') return false;
    // Sin actividad lleva a Personas archivadas, solo para Pivots (QA 2026-11-26).
    if (titulo == 'Inactivxs') return _pivot;
    if (titulo == 'Coaches') return FuncionesLiga.usaCoach(repo.sesion) || _pivot;
    return true;
  }

  String _label(String grupo) => switch (grupo) {
    _kLiga => 'Más sobre la liga',
    'Inactivxs' => 'Sin actividad',
    'Coaches' => 'Equipo técnico',
    'Personal' => 'Personal de liga',
    _ => grupo,
  };

  void _entrar(String titulo) {
    final s = repo.sesion;
    _focoBusqueda.unfocus();
    // Equipo técnico se gestiona aquí, en su subsección (Victor, 2026-12-06).
    if (titulo == 'Coaches') {
      SubAjustes.abrir(context, EquipoTecnicoScreen(sesion: s));
    } else if (titulo == 'Inactivxs') {
      // Solo Pivots pueden ver personas archivadas
      if (!s.esAdmin) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Solo Pivots pueden ver personas archivadas.')));
        return;
      }
      Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => ArchivadasScreen(repo: repo)));
    } else if (titulo == 'Pivots') {
      SubAjustes.abrir(context, PivotsScreen(sesion: s));
    } else {
      SubAjustes.abrir(context, VerEquipoScreen(sesion: s, nombre: titulo));
    }
  }

  // ─── Selector de equipo y grupos (Victor, 2026-12-09) ─────────────────
  //
  // Un solo desplegable reemplaza las secciones Quindes/Mirlxs del acordeón:
  // la tarjeta dice qué equipo se está viendo y, al abrirla, deja elegir
  // equipo o ir a Sin actividad, Equipo técnico, Pivots y Personal de liga.
  // Así se llega a todo sin scrollear la lista de personas.

  /// Los equipos de la liga, en el orden que ya trae el servidor, más las
  /// categorías que aparezcan en las personas (por si los equipos todavía no
  /// llegaron). No hay otra fuente: `repo.personas` y `_tiers`.
  List<String> _equiposLiga(List<Integrante> personas) {
    final vistos = <String>{};
    final res = <String>[];
    for (final t in _tiers.keys) {
      if (t.trim().isNotEmpty && vistos.add(t)) res.add(t);
    }
    for (final x in personas) {
      final c = x.categoria.trim();
      if (c.isNotEmpty && vistos.add(c)) res.add(c);
    }
    return res;
  }

  /// Opciones del selector: primero los equipos y después Sin actividad,
  /// Equipo técnico, Pivots y Personal de liga (Victor, 2026-12-09).
  List<_OpcionVista> _opcionesVista(List<Integrante> personas) {
    // Sin actividad se muestra si hay alguien, como la sección de antes
    // (Victor, 2026-12-07). El equipo técnico solo si la liga usa Coach o
    // quien mira es Pivot (Victor, 2026-12-09).
    final hayInactivxs = personas.any((x) => x.grupo == 'Inactivxs' && repo.pasaRoles(x));
    return [
      for (final e in _equiposLiga(personas))
        (clave: e, titulo: e, logo: '${_tiers[e]?['logo'] ?? ''}', icono: _iconoTitulo(e), equipo: true),
      if (hayInactivxs) (clave: _vInactivxs, titulo: _tituloVista(_vInactivxs), logo: '', icono: _iconoTitulo(_vInactivxs), equipo: false),
      if (FuncionesLiga.coach(repo.sesion) || _pivot)
        (clave: _vCoaches, titulo: _tituloVista(_vCoaches), logo: '', icono: _iconoTitulo(_vCoaches), equipo: false),
      (clave: _vPivots, titulo: _tituloVista(_vPivots), logo: '', icono: _iconoTitulo(_vPivots), equipo: false),
      (clave: _vPersonal, titulo: _tituloVista(_vPersonal), logo: '', icono: _iconoTitulo(_vPersonal), equipo: false),
    ];
  }

  /// Quiénes se ven en cada opción, con los filtros de roles puestos y tu
  /// fila primero, igual que las secciones de antes (Victor, 2026-12-09).
  List<Integrante> _personasDeVista(String vista, List<Integrante> personas) {
    bool coincide(Integrante x) => switch (vista) {
      _vInactivxs => x.grupo == 'Inactivxs',
      _vCoaches => x.esCoach,
      _vPivots => x.esAdminMiembro,
      _vPersonal => x.personalLiga,
      // Equipo: quien está activx en esa categoría. Antes se agrupaba solo
      // por Quindes/Mirlxs; con más equipos, cada unx va al suyo.
      _ => !x.inactivx && x.categoria == vista,
    };
    return personas.where((x) => coincide(x) && repo.pasaRoles(x)).toList()
      ..sort((a, b) {
        if (repo.esYo(a) != repo.esYo(b)) return repo.esYo(a) ? -1 : 1;
        return BuscadorEquipo.normalizar(a.nombreMostrar).compareTo(BuscadorEquipo.normalizar(b.nombreMostrar));
      });
  }

  /// La vista que se está mostrando: la elegida si sigue existiendo; si no,
  /// tu grupo (o el primer equipo) (Victor, 2026-12-09).
  String _claveVista(List<Integrante> personas, List<_OpcionVista> opciones) {
    bool esta(String? clave) => clave != null && opciones.any((o) => o.clave == clave);
    if (esta(_vista)) return _vista!;
    final yo = personas.where(repo.esYo).firstOrNull;
    // Tu grupo primero, como el acordeón de antes: tu equipo o, si estás sin
    // actividad, esa sección. Se usa la categoría real (no `grupo`, que
    // junta todos los equipos que no son Quindes en Mirlxs).
    final mio = yo == null ? null : (yo.inactivx ? _vInactivxs : yo.categoria);
    if (esta(mio)) return mio!;
    final equipo = yo?.categoria;
    if (esta(equipo)) return equipo!;
    final equipos = [for (final o in opciones) if (o.equipo) o.clave];
    return equipos.isNotEmpty ? equipos.first : opciones.first.clave;
  }

  /// Nombre visible de una vista (Victor, 2026-12-09).
  String _tituloVista(String vista) => switch (vista) {
    _vInactivxs => 'Sin actividad',
    _vCoaches => 'Equipo técnico',
    _vPivots => 'Pivots',
    _vPersonal => 'Personal de liga',
    _ => vista,
  };

  /// El nombre que espera `_vacio` para los grupos que no son equipos
  /// (Victor, 2026-12-09).
  String _nombreVacio(String vista) => switch (vista) {
    _vInactivxs => 'Inactivxs',
    _vCoaches => 'Coaches',
    _vPivots => 'Pivots',
    _vPersonal => 'Personal',
    _ => vista,
  };

  /// Ícono o logo de una opción del selector (Victor, 2026-12-09).
  Widget _logoOIcono(PivotPaleta p, _OpcionVista o, double tamano) {
    if (o.logo.isNotEmpty) return LogoEquipo(nombre: o.titulo, url: o.logo, tamano: tamano);
    return Icon(o.icono, size: tamano, color: p.sobreSuave);
  }

  /// La tarjeta «Estás viendo» con su lista de equipos y grupos
  /// (Victor, 2026-12-09).
  Widget _selectorVista(PivotPaleta p, List<_OpcionVista> opciones, Map<String, List<Integrante>> porVista, String vista) {
    final elegida = opciones.firstWhere((o) => o.clave == vista);
    final n = porVista[vista]?.length ?? 0;
    final accion = _accionVista(vista);
    final equipos = [for (final o in opciones) if (o.equipo) o];
    final grupos = [for (final o in opciones) if (!o.equipo) o];
    Widget opcion(_OpcionVista o) => _opcionVista(o, elegido: o.clave == vista, cantidad: porVista[o.clave]?.length ?? 0);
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
                  _logoOIcono(p, elegida, 36),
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
                  if (accion != null)
                    IconButton(
                      tooltip: _tooltipAccion(vista),
                      visualDensity: VisualDensity.compact,
                      onPressed: accion,
                      icon: Icon(Icons.settings, color: p.sobreSuave),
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
                  for (final o in equipos) opcion(o),
                  if (equipos.isNotEmpty && grupos.isNotEmpty) const Divider(height: 1),
                  for (final o in grupos) opcion(o),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Una opción del selector, con su logo (o ícono), cuántas personas tiene y
  /// un check si es la que se está viendo (Victor, 2026-12-09).
  Widget _opcionVista(_OpcionVista o, {required bool elegido, required int cantidad}) {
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
            _logoOIcono(p, o, 30),
            const SizedBox(width: 10),
            Expanded(child: Text(o.titulo, style: TextStyle(fontWeight: FontWeight.w700, color: p.sobreSuave))),
            if (cantidad > 0)
              Text('$cantidad', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.sobreSuave.withValues(alpha: 0.72))),
            const SizedBox(width: 6),
            if (elegido) Icon(Icons.check_rounded, size: 20, color: p.marcaTexto) else const SizedBox(width: 20),
          ],
        ),
      ),
    );
  }

  /// Selector chico y fijo mientras se scrollea, con «Cambiar» para volver
  /// arriba y abrir la lista (Victor, 2026-12-09: mismo patrón que Reglas).
  Widget _selectorChico(PivotPaleta p, _OpcionVista elegida) => Material(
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
            _logoOIcono(p, elegida, 28),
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

  /// Elige una vista y cierra la lista. Personal de liga baja hasta el final,
  /// como cuando se abría su sección (Victor, 2026-12-09).
  void _elegirVista(String clave) {
    setState(() {
      _vista = clave;
      _selectorAbierto = false;
    });
    if (clave == _vPersonal) {
      // Espera a que la vista termine de entrar y baja hasta el final, para
      // que el botón flotante no tape el párrafo (Victor, 2026-12-09).
      Future<void>.delayed(Movimiento.largo, () {
        if (!mounted || !_scroll.hasClients) return;
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: Movimiento.medio, curve: Movimiento.curva);
      });
    }
  }

  /// Acción del engranaje de la tarjeta, si esa vista tiene una pantalla de
  /// gestión (Victor, 2026-12-09). Personal se gestiona adentro.
  VoidCallback? _accionVista(String vista) {
    if (vista == _vPersonal) return null;
    if (vista == _vInactivxs) return _pivot ? () => _entrar('Inactivxs') : null;
    if (vista == _vCoaches) return FuncionesLiga.usaCoach(repo.sesion) || _pivot ? () => _entrar('Coaches') : null;
    if (vista == _vPivots) return () => _entrar('Pivots');
    return () => _entrar(vista);
  }

  String _tooltipAccion(String vista) => switch (vista) {
    _vInactivxs => 'Personas archivadas',
    _vCoaches => 'Gestionar equipo técnico',
    _vPivots => 'Gestionar Pivots',
    _ => 'Abrir ${_tituloVista(vista)}',
  };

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
    if (c != null && c.mounted && _busqueda.text.trim().isEmpty) {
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

  /// Coach en la lista: solo lo básico y su ficha, sin estadísticas.
  Widget _filaCoach(BuildContext context, PivotPaleta p, Integrante x) => ListTile(
    key: ValueKey('coach-${x.username}'),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    leading: AvatarPersona(nombre: x.nombreMostrar, foto: x.foto, tamano: 44),
    // Con sus funciones técnicas en pills (Victor, 2026-12-03).
    title: Row(
      children: [
        Flexible(
          child: Text(
            x.nombreMostrar,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w600, color: p.texto),
          ),
        ),
        const SizedBox(width: 6),
        PillsFunciones(funciones: x.funcionesTecnicas, siempre: true),
      ],
    ),
    subtitle: Text(x.grupo, style: TextStyle(color: p.textoSecundario)),
    trailing: Icon(Icons.chevron_right_rounded, color: p.textoSecundario),
    onTap: () => _abrir(x),
  );

  /// Equipos de la liga con sus requisitos, para la tarjeta de arriba de cada uno.
  Map<String, Map<String, dynamic>> _tiers = {};

  Future<void> _cargarTiers() async {
    try {
      final r = await repo.sesion.api.get('getEquipoPublico');
      if (!mounted) return;
      setState(
        () => _tiers = {
          for (final t in (r['tiers'] as List? ?? const []))
            if (t is Map<String, dynamic>) '${t['nombre']}': t,
        },
      );
    } catch (_) {}
  }

  /// Encabezado del acordeón: tarjeta con nombre, cantidad y flecha.
  /// Tocar la abierta no hace nada (siempre queda una abierta).
  Widget _seccion(PivotPaleta p, String titulo, int n, {required bool abierta}) {
    const dur = Duration(milliseconds: 300);
    return SliverPersistentHeader(
      pinned: true,
      delegate: _Encabezado(
        Container(
          color: p.fondo,
          padding: const EdgeInsets.fromLTRB(12, 5, 12, 5),
          child: AnimatedContainer(
            duration: dur,
            curve: Curves.easeInOutCubic,
            decoration: BoxDecoration(
              color: abierta ? p.tarjeta : p.fondo,
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              border: Border.all(color: abierta ? p.tarjeta : p.suave),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                // Abierta: tocar de nuevo lleva al equipo o a los ajustes de
                // coaches (Victor, 2026-11-22).
                onTap: () {
                  if (!abierta) {
                    setState(() => _abierto = titulo);
                  } else if (titulo == _kLiga) {
                    // Abierto: el título lleva a Ajustes de la liga (Pivots) o lo cierra.
                    if (_pivot) {
                      _abrirAtajo(PestanaLiga.miLiga);
                    } else {
                      setState(() => _abierto = null);
                    }
                  } else if (_seEntra(titulo)) {
                    _entrar(titulo);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      // Logo del equipo junto al título, si tiene (Victor, 2026-12-06).
                      if ('${_tiers[titulo]?['logo'] ?? ''}'.isNotEmpty) ...[
                        LogoEquipo(nombre: titulo, url: _tiers[titulo]!['logo'] as String?, tamano: 26),
                        const SizedBox(width: 10),
                      ] else ...[
                        // Un ícono por título cuando no hay logo (Victor, 2026-12-06).
                        Icon(_iconoTitulo(titulo), size: 22, color: abierta ? p.marcaTexto : p.textoSecundario),
                        const SizedBox(width: 10),
                      ],
                      AnimatedDefaultTextStyle(
                        duration: dur,
                        style: Theme.of(context).textTheme.titleMedium!
                            .copyWith(fontSize: 16, fontWeight: FontWeight.w800, color: abierta ? p.texto : p.textoSecundario),
                        child: Text(_label(titulo)),
                      ),
                      if (titulo != _kLiga) ...[const SizedBox(width: 8)],
                      if (titulo != _kLiga)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                          decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                          child: Text(
                            '$n',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.sobreSuave),
                          ),
                        ),
                      const Spacer(),
                      // Abierta y se puede entrar: flecha hacia el costado.
                      AnimatedSwitcher(
                        duration: dur,
                        transitionBuilder: (c, a) => FadeTransition(
                          opacity: a,
                          child: RotationTransition(turns: Tween(begin: 0.75, end: 1.0).animate(a), child: c),
                        ),
                        // Abierta: ícono de la acción (gestionar, archivadas o ver).
                        child: Icon(
                          abierta && (_seEntra(titulo) || (titulo == _kLiga && _pivot))
                              ? _iconoEntrar(titulo)
                              : (abierta ? Icons.expand_less_rounded : Icons.expand_more_rounded),
                          key: ValueKey('${abierta && (_seEntra(titulo) || (titulo == _kLiga && _pivot))}-$abierta'),
                          color: abierta && (_seEntra(titulo) || (titulo == _kLiga && _pivot)) ? p.marcaTexto : p.textoSecundario,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        alto: 58,
      ),
    );
  }

  /// Ícono junto al título de cada sección (Victor, 2026-12-06).
  IconData _iconoTitulo(String titulo) => switch (titulo) {
    _kLiga => Symbols.info_rounded,
    _vInactivxs || 'Inactivxs' => Symbols.bedtime_rounded,
    _vCoaches || 'Coaches' => Symbols.badge_rounded,
    _vPivots || 'Pivots' => Symbols.shield_person_rounded,
    // Credencial: quien trabaja para la liga (Victor, 2026-12-07).
    _vPersonal || 'Personal' => Symbols.id_card_rounded,
    _ => Symbols.groups_rounded,
  };

  /// Ícono para entrar a cada sección, en lugar del filtro (Victor, 2026-12-05).
  // Una tuerca igual al resto de la app (Victor, 2026-12-08).
  IconData _iconoEntrar(String titulo) => Icons.settings;

  Widget _encabezado(PivotPaleta p, String titulo, int n) {
    final contenido = Container(
      color: p.fondo,
      padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
      child: Row(
        children: [
          Text(
            titulo,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.4, color: p.textoSecundario),
          ),
          const SizedBox(width: 6),
          Text('$n', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
        ],
      ),
    );
    return SliverPersistentHeader(pinned: true, delegate: _Encabezado(contenido));
  }

  Widget _fila(BuildContext context, Integrante x, DateTime hoy, {List<String>? motivos, String? whatsapp}) {
    final datos = datosRelevantes(x, hoy);
    return _FilaIntegrante(
      key: ValueKey('fila-${x.username}'),
      p: x,
      yo: repo.esYo(x),
      datos: datos,
      motivos: motivos,
      tick: _tick,
      alTocar: () => _abrir(x),
      // Emergencia solo para quien fue marcadx hoy a tiempo o tarde (Victor, 2026-11-07).
      emergencia: !kIsWeb && repo.esAdmin && x.presenteHoy && !repo.esYo(x) ? () => EmergenciaScreen.abrir(context, repo, x) : null,
      archivar: repo.esAdmin && x.inactivx && !repo.esYo(x) ? () => _archivar(x) : null,
      whatsapp: whatsapp == null ? null : () => abrirEnlace(context, whatsapp),
    );
  }

  /// Fila de filtros activos, cada uno con su ✕ (web: badge del botón Filtros).
  Widget _filtrosActivos(PivotPaleta p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [for (final r in repo.filtroRoles) InputChip(label: Text(nombreRol(r)), onDeleted: () => repo.alternarRol(r), onPressed: _abrirFiltros)],
      ),
    );
  }

  void _abrirFiltros() {
    _focoBusqueda.unfocus();
    showModalBottomSheet<void>(
      useRootNavigator: true,
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _HojaFiltros(repo: repo),
    );
  }

  /// Archivar desde la lista de Inactivxs (el servidor lo impide con reservas
  /// activas o cuotas pendientes y explica por qué).
  Future<void> _archivar(Integrante x) async {
    final m = ScaffoldMessenger.of(context);
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('¿Archivar a ${x.nombreMostrar}?'),
        content: const Text(
          'Deja de aparecer en Liga. Su historial se conserva y, si vuelve a ingresar, sale de archivo y queda activx. No se puede archivar si tiene reservas activas o cuotas pendientes.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Archivar')),
        ],
      ),
    );
    if (si != true) return;
    m.showSnackBar(SnackBar(content: Text('${x.nombreMostrar} quedó archivadx')));
    try {
      await repo.archivar(x);
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  /// Abre la sección que eligió en el buscador.
  void _abrirAcceso(AccesoLiga a) {
    final s = repo.sesion;
    _focoBusqueda.unfocus();
    void pantalla(String p) => Navegacion.pantalla.value = p;
    switch (a) {
      case AccesoLiga.comunicacion:
        _abrirAtajo(PestanaLiga.redes);
      case AccesoLiga.inventario || AccesoLiga.emergencia:
        _abrirAtajo(PestanaLiga.inventario);
      case AccesoLiga.tuEquipamiento:
        SubAjustes.abrir(context, EquipamientoScreen(sesion: s, conPedido: false));
      case AccesoLiga.finanzas:
        _abrirAtajo(PestanaLiga.finanzas);
      case AccesoLiga.ajustesLiga:
        _abrirAtajo(PestanaLiga.miLiga);
      case AccesoLiga.pivots:
        SubAjustes.abrir(context, PivotsScreen(sesion: s));
      case AccesoLiga.archivadas:
        Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => ArchivadasScreen(repo: repo)));
      case AccesoLiga.misPagos:
        pantalla('pagos');
      case AccesoLiga.tareas:
        pantalla('tareas');
      case AccesoLiga.cursos:
        pantalla('cursos');
      case AccesoLiga.progreso:
        pantalla('progreso');
      case AccesoLiga.reglasLiga:
        SubAjustes.abrir(context, ReglasLigaScreen(sesion: s));
      case AccesoLiga.reglamento:
        pantalla('reglamento');
      case AccesoLiga.ajustes:
        Navegacion.ir.value = Pestana.perfil;
    }
  }

  static IconData _iconoAcceso(AccesoLiga a) => switch (a) {
    AccesoLiga.comunicacion => Symbols.forum_rounded,
    AccesoLiga.inventario => Icons.inventory_2_outlined,
    AccesoLiga.tuEquipamiento => Icons.straighten_rounded,
    AccesoLiga.emergencia => Icons.build_circle_outlined,
    AccesoLiga.finanzas => Symbols.account_balance_wallet_rounded,
    AccesoLiga.misPagos => Icons.receipt_long_outlined,
    AccesoLiga.tareas => Icons.task_alt_rounded,
    AccesoLiga.cursos => Icons.school_outlined,
    AccesoLiga.progreso => Icons.trending_up_rounded,
    AccesoLiga.reglasLiga => Icons.rule_rounded,
    AccesoLiga.reglamento => Icons.menu_book_outlined,
    AccesoLiga.ajustes => Icons.settings_outlined,
    AccesoLiga.ajustesLiga => Icons.tune_rounded,
    AccesoLiga.pivots => Icons.admin_panel_settings_outlined,
    AccesoLiga.archivadas => Icons.archive_outlined,
  };

  /// Encabezado de cada grupo de resultados.
  Widget _tituloGrupo(PivotPaleta p, String t, int n) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
    child: Row(
      children: [
        Text(t.toUpperCase(), style: PivotEstilos.tituloSeccion(p)),
        const SizedBox(width: 6),
        Text('$n', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
      ],
    ),
  );

  Widget _resumen(PivotPaleta p, String resumen, List<ResultadoBusqueda> res) {
    final visibles = res.take(5).toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            resumen,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.texto),
          ),
          if (visibles.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                for (final (j, r) in visibles.indexed)
                  Transform.translate(
                    offset: Offset(-8.0 * j, 0),
                    child: AvatarPersona(nombre: r.persona.nombreMostrar, foto: r.persona.foto, tamano: 30, borde: p.fondo),
                  ),
                if (res.length > visibles.length)
                  Transform.translate(
                    offset: Offset(-8.0 * visibles.length + 4, 0),
                    child: Text(
                      '+${res.length - visibles.length}',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textoSecundario),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Resultados agrupados (Victor, 2026-12-03): Cumpleaños, Personas,
  /// Canales y Accesos, cada grupo con su encabezado.
  Widget _resultados(BuildContext context, PivotPaleta p, List<Integrante> personas) {
    final hoy = Fechas.hoy();
    final s = repo.sesion;
    final comunidad = ComunidadRepo.de(s);
    final res = BuscadorLiga.buscar(
      _busqueda.text,
      personas,
      canales: [for (final e in comunidad.enlaces) CanalLiga(red: e.red, nombre: e.nombre, url: e.url)],
      permisos: PermisosBuscador(finanzas: _conFinanzas, pivot: _pivot),
      favoritos: repo.favoritos,
      yo: s.nombre,
      hoy: hoy,
    );
    if (res.vacio) {
      return ListView(
        key: const ValueKey('sin-resultados'),
        // La barra de vidrio está encima del cuerpo: el texto empieza debajo de ella (QA 2026-11-18).
        padding: EdgeInsets.fromLTRB(32, 32 + MediaQuery.paddingOf(context).top, 32, 32),
        children: [
          Icon(Icons.search_off_rounded, size: 40, color: p.textoSecundario),
          const SizedBox(height: 12),
          Text(
            'No hay resultados para "${_busqueda.text.trim()}".',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.texto),
          ),
          const SizedBox(height: 8),
          Text(
            'Prueba con un nombre, un rol (${Deporte.ejemploRolBusqueda}), un mes ("diciembre"), "cumpleaños", "whatsapp", "grupos" o una sección como "inventario" o "tareas".',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: p.textoSecundario),
          ),
        ],
      );
    }
    final hijos = <Widget>[
      if (res.resumen != null) _resumen(p, res.resumen!, [...res.cumpleanos, ...res.personas]),
      if (res.cumpleanos.isNotEmpty) ...[
        _tituloGrupo(p, 'Cumpleaños', res.cumpleanos.length),
        for (final r in res.cumpleanos) _fila(context, r.persona, hoy, motivos: r.motivos),
      ],
      if (res.personas.isNotEmpty) ...[
        _tituloGrupo(p, res.conWhatsapp ? 'Personas con WhatsApp' : 'Personas', res.personas.length),
        for (final r in res.personas) _fila(context, r.persona, hoy, motivos: r.motivos, whatsapp: res.conWhatsapp ? BuscadorLiga.whatsapp(r.persona) : null),
      ],
      if (res.canales.isNotEmpty) ...[
        _tituloGrupo(p, 'Canales', res.canales.length),
        for (final c in res.canales)
          ListTile(
            key: ValueKey('canal-${c.url}'),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: Icon((EnlaceComunidad.redes[c.red] ?? EnlaceComunidad.redes['otro']!).$2, color: p.marcaTexto),
            title: Text(
              c.nombre,
              style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
            ),
            subtitle: Text((EnlaceComunidad.redes[c.red] ?? EnlaceComunidad.redes['otro']!).$1, style: TextStyle(color: p.textoSecundario)),
            trailing: Text(
              c.red == 'whatsapp' ? 'Unirse' : 'Abrir',
              style: TextStyle(fontWeight: FontWeight.w700, color: p.marcaTexto),
            ),
            onTap: () {
              _focoBusqueda.unfocus();
              abrirEnlace(context, c.url);
            },
          ),
      ],
      if (res.accesos.isNotEmpty) ...[
        _tituloGrupo(p, 'Accesos', res.accesos.length),
        for (final a in res.accesos)
          ListTile(
            key: ValueKey('acceso-${a.name}'),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: Icon(_iconoAcceso(a), color: p.marcaTexto),
            title: Text(
              BuscadorLiga.titulos[a]!.$1,
              style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
            ),
            subtitle: Text(BuscadorLiga.titulos[a]!.$2, style: TextStyle(color: p.textoSecundario)),
            trailing: Icon(Icons.chevron_right_rounded, color: p.textoSecundario),
            onTap: () => _abrirAcceso(a),
          ),
      ],
    ];
    return _envolverScroll(
      ListView(
        key: const ValueKey('resultados'),
        padding: EdgeInsets.only(top: 4 + MediaQuery.paddingOf(context).top, bottom: 32),
        children: hijos,
      ),
    );
  }
}

/// Una opción del selector de Liga (Victor, 2026-12-09): un equipo de la
/// liga o uno de los grupos de siempre (Sin actividad, Equipo técnico,
/// Pivots, Personal de liga).
typedef _OpcionVista = ({String clave, String titulo, String logo, IconData icono, bool equipo});

class _Encabezado extends SliverPersistentHeaderDelegate {
  _Encabezado(this.hijo, {this.alto = 42});
  final Widget hijo;
  final double alto;

  @override
  double get minExtent => alto;
  @override
  double get maxExtent => alto;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => SizedBox.expand(child: hijo);

  @override
  bool shouldRebuild(_Encabezado old) => true;
}

/// Avatar con un anillo de estado (de viaje, lesionadx) y Hero hacia la ficha.
class _AvatarEstado extends StatelessWidget {
  const _AvatarEstado({required this.p, this.tamano = 48, this.hero = true});
  final Integrante p;
  final double tamano;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final pal = context.pivot;
    final anillo = p.deViaje || p.lesionadx;
    final avatar = Container(
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: anillo ? pal.marca : Colors.transparent, width: 2),
      ),
      child: AvatarPersona(nombre: p.nombreMostrar, foto: p.foto, tamano: tamano),
    );
    // Punto si se fue de viaje o se lesionó y no lo viste (Victor, 2026-11-22).
    final conPunto = Badge(isLabelVisible: AvisosLiga.actual?.nueva(p) ?? false, smallSize: 11, backgroundColor: pal.marca, child: avatar);
    return hero ? HeroAvatar(tag: 'avatar-${p.username}', child: conPunto) : conPunto;
  }
}

class _FilaIntegrante extends StatelessWidget {
  const _FilaIntegrante({
    super.key,
    required this.p,
    required this.yo,
    required this.datos,
    required this.tick,
    required this.alTocar,
    this.motivos,
    this.emergencia,
    this.archivar,
    this.whatsapp,
  });
  final Integrante p;
  final bool yo;
  final List<DatoFila> datos;
  final List<String>? motivos;
  final ValueNotifier<int> tick;
  final VoidCallback alTocar;
  final VoidCallback? emergencia;
  final VoidCallback? archivar;

  /// Botón para escribirle por WhatsApp (búsqueda «whatsapp»).
  final VoidCallback? whatsapp;

  @override
  Widget build(BuildContext context) {
    final pal = context.pivot;
    final reducir = MediaQuery.of(context).disableAnimations;
    return InkWell(
      onTap: alTocar,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            _AvatarEstado(p: p),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          p.nombreMostrar,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: pal.texto),
                        ),
                      ),
                      if (p.numero.isNotEmpty) Text('  #${p.numero}', style: TextStyle(fontSize: 13, color: pal.textoSecundario)),
                      // Solo Pivots: tiene las notificaciones apagadas (Victor, 2026-11-18).
                      if (p.avisosApagados && !yo) ...[
                        const SizedBox(width: 6),
                        Tooltip(
                          message: 'Notificaciones apagadas',
                          child: Icon(Icons.notifications_off_outlined, size: 16, color: pal.textoSecundario),
                        ),
                      ],
                      if (yo) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                          decoration: BoxDecoration(color: pal.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                          child: Text(
                            'Tú',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: pal.sobreSuave),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  // En la búsqueda: por qué aparece. En la lista: el dato que rota.
                  if (motivos != null)
                    Text(
                      motivos!.isEmpty ? (p.roles.isEmpty ? '@${p.username}' : p.roles.map(nombreRol).join(' · ')) : motivos!.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: pal.textoSecundario),
                    )
                  else
                    ValueListenableBuilder<int>(
                      valueListenable: tick,
                      builder: (context, n, _) {
                        final rota = datos.where((d) => !d.fijo).toList();
                        final DatoFila? dato = datos.isEmpty ? null : (datos.first.fijo || rota.length <= 1 || reducir ? datos.first : rota[n % rota.length]);
                        final linea = dato == null
                            ? Text(
                                p.roles.isEmpty ? '@${p.username}' : p.roles.map(nombreRol).join(' · '),
                                key: const ValueKey('base'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, color: pal.textoSecundario),
                              )
                            : Row(
                                key: ValueKey(dato.texto),
                                children: [
                                  Icon(dato.icono, size: 15, color: pal.marcaTexto),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      dato.texto,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: pal.marcaTexto),
                                    ),
                                  ),
                                ],
                              );
                        return AnimatedSwitcher(
                          duration: const Duration(milliseconds: 450),
                          switchInCurve: Curves.easeOut,
                          switchOutCurve: Curves.easeIn,
                          layoutBuilder: (actual, previos) => Stack(alignment: Alignment.centerLeft, children: [...previos, ?actual]),
                          child: linea,
                        );
                      },
                    ),
                ],
              ),
            ),
            if (emergencia != null)
              IconButton(
                tooltip: 'Emergencia',
                onPressed: emergencia,
                icon: Icon(Icons.emergency_outlined, color: pal.marcaTexto),
              ),
            if (whatsapp != null)
              IconButton(
                tooltip: 'Escribir por WhatsApp',
                onPressed: whatsapp,
                icon: Icon(IconosMarca.whatsapp, color: pal.marcaTexto),
              ),
            if (archivar != null)
              IconButton(
                tooltip: 'Archivar',
                onPressed: archivar,
                icon: Icon(Icons.archive_outlined, color: pal.textoSecundario),
              ),
          ],
        ),
      ),
    );
  }
}

/// Contenido de una sección del acordeón: se abre y cierra deslizando la
/// altura (desde arriba) con fundido; la que se cierra y la que se abre usan
/// la misma curva y duración, así el resto de la lista no da saltos.
class _Plegable extends StatefulWidget {
  const _Plegable({required this.abierto, required this.child});
  final bool abierto;
  final Widget child;

  @override
  State<_Plegable> createState() => _PlegableState();
}

class _PlegableState extends State<_Plegable> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 340), value: widget.abierto ? 1 : 0);
  late final _altura = CurvedAnimation(parent: _c, curve: Curves.easeInOutCubic);
  late final _opacidad = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.3, 1, curve: Curves.easeOut),
    reverseCurve: const Interval(0.5, 1, curve: Curves.easeIn),
  );

  @override
  void didUpdateWidget(_Plegable old) {
    super.didUpdateWidget(old);
    if (old.abierto == widget.abierto) return;
    if (MediaQuery.of(context).disableAnimations) {
      _c.value = widget.abierto ? 1 : 0;
    } else {
      widget.abierto ? _c.forward() : _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      // Cerrada del todo no se construye (ni rota su dato).
      builder: (context, hijo) => _c.isDismissed
          ? const SizedBox(width: double.infinity)
          : ClipRect(
              child: SizeTransition(
                sizeFactor: _altura,
                alignment: Alignment.topCenter,
                child: FadeTransition(opacity: _opacidad, child: hijo),
              ),
            ),
      child: widget.child,
    );
  }
}

/// Filtros de Equipo: período de los stats (mes o histórico) y roles.
class _HojaFiltros extends StatelessWidget {
  const _HojaFiltros({required this.repo});
  final EquipoRepo repo;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    Widget titulo(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      child: Text(
        t,
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.4, color: p.textoSecundario),
      ),
    );
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Text('Filtros', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  const Spacer(),
                  AnimatedOpacity(
                    opacity: repo.hayFiltros ? 1 : 0,
                    duration: Movimiento.corto,
                    child: TextButton(onPressed: repo.hayFiltros ? repo.limpiarFiltros : null, child: const Text('Limpiar')),
                  ),
                ],
              ),
            ),
            titulo('Roles'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final r in repo.rolesCatalogo)
                    FilterChip(label: Text(nombreRol(r)), selected: repo.filtroRoles.contains(r), onSelected: (_) => repo.alternarRol(r)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Listo'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
