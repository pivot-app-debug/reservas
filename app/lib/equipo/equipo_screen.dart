import '../core/vista_previa_pro.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/plan_pro.dart';
import '../ajustes/bienvenida_pro.dart';

import '../finanzas/tesoreria_repo.dart' show TesoreriaRepo, plata;
import '../liga/perfil_liga.dart' show recordarPerfilLiga;
import '../liga/directorio_screen.dart' show DirectorioLigasScreen, FilasDirectorio;
import '../core/navegacion.dart';
import '../core/campo_busqueda.dart';

import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../pivots/invitar_equipo.dart';

import '../core/sincroniza.dart';

import '../core/fechas.dart';
import '../core/tabs_flotantes.dart';
import '../core/tema.dart';
import '../core/tour.dart';
import '../core/vidrio.dart';
import '../core/flotante.dart';
import '../core/filtros.dart';
import '../eventos/widgets_comunes.dart';
import '../ajustes/componentes.dart';
import '../ajustes/campos.dart' show elegirCiudad, elegirPais;
import '../ajustes/herramientas_liga.dart' show FuncionesLiga;
import '../coach/equipo_tecnico.dart' show EquipoTecnicoScreen, sumarAlEquipoTecnico;
import '../core/config_liga.dart';
import '../core/paises.dart';
import '../core/zonas_horarias.dart';
import '../eventos/eventos_repo.dart';
import '../finanzas/tesoreria_screen.dart';
import '../pivots/categorias_screen.dart' show LogoEquipo, abrirInvitarPersonal, NuevoEquipoScreen, PersonalLigaScreen, ReglasDeEquipo, VerEquipoScreen;
import '../core/encabezado_seccion.dart' show TarjetaCrear;
import '../pivots/ajustes_liga_screen.dart' show AjustesLigaScreen, elegirLogoDeLaLiga, elegirNombreDeLaLiga;
import '../pivots/archivadas_screen.dart' show ArchivadasScreen;
import '../pivots/buscador_liga.dart' show EntradaAjuste, buscarAjustes, entradasLiga;
import '../pivots/editores_liga.dart' show cambiarPaisLiga, elegirMonedaLiga, elegirZonaLiga, guardarLiga, textoMonedaLiga;
import '../pivots/pivots_screen.dart' show NombrarPivotAsistente, PivotInfo, PivotsRepo, PivotsScreen, areasPivot;
import '../pivots/salud_liga_screen.dart' show SaludLigaScreen;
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
import '../core/hoja_vidrio.dart';
import '../core/menu_acciones.dart';
import '../sesion/sesion.dart';
import '../core/dialogo.dart';
import '../core/toast.dart';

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

  /// Lo que Liga deja listo antes de entrar (Victor, 2026-12-10): personas,
  /// equipos con sus logos, Comunidad, finanzas, áreas de Pivots y el enlace
  /// de Personal de liga. Se llama al construir el inicio de sesión, del mismo
  /// modo que ya se hacía con `PersonalLigaScreen.precargar`. Al abrir Liga no
  /// se ve la carga progresiva: los esqueletos quedan solo para cuando de
  /// verdad no hay datos (por ejemplo, sin conexión).
  static Future<void> precargarLiga(Sesion s, {BuildContext? contexto}) async {
    // Ajustes de la liga (país, moneda, reglas): se cargan al iniciar sesión
    // (Victor, 2026-12-10).
    ConfigLiga.de(s);
    final repo = EquipoRepo.de(s);
    final carga = repo.cargar();
    // Lo demás corre en paralelo y no bloquea la lista de personas (Victor,
    // 2026-12-10).
    unawaited(PersonalLigaScreen.precargar(s));
    unawaited(_precargarAreas(s));
    unawaited(_precargarAtajos(s));
    // Inventario compartido con Mi perfil: se pide una sola vez para las dos
    // secciones (Victor, 2026-12-16).
    unawaited(LoQueTienesDeLaLiga.cargar(s));
    await carga;
    // Fotos y logos en caché antes de entrar a Liga (Victor, 2026-12-10).
    if (contexto != null && contexto.mounted) await repo.precargarImagenes(contexto);
  }

  /// Clave de la sesión para lo precargado (Victor, 2026-12-10): al cambiar de
  /// liga cambia la ficha y el token aunque la sesión sea el mismo objeto, así
  /// no se mezcla lo de una liga con lo de la otra.
  static String _claveSesion(Sesion s) => '${s.nombre ?? ''}|${s.adminToken ?? ''}';

  /// Enlaces de Comunidad y total de Finanzas para la vista Ajustes de la liga
  /// (Victor, 2026-12-10), una vez por sesión o de nuevo con [forzar].
  static Future<void> _precargarAtajos(Sesion s, {bool forzar = false}) async {
    final clave = _claveSesion(s);
    if (!forzar && _cacheAtajos?.clave == clave) return;
    final comunidad = ComunidadRepo.de(s);
    final conFinanzas = s.tieneArea('finanzas') && FuncionesLiga.finanzas(s);
    num? total;
    final resumen = conFinanzas
        ? () async {
            try {
              final r = await TesoreriaRepo(s).accion('resumen');
              total = (r['total'] as num?) ?? 0;
            } catch (_) {}
          }()
        : Future<void>.value();
    await Future.wait([comunidad.cargar(), resumen]);
    _cacheAtajos = (clave: clave, enlaces: comunidad.enlaces.length, total: total);
  }

  /// Áreas de cada Pivot para la vista Pivots y sus filtros (Victor,
  /// 2026-12-10), una vez por sesión.
  static Future<void> _precargarAreas(Sesion s) async {
    final clave = _claveSesion(s);
    if (_cacheAreas?.clave == clave) return;
    try {
      final (pivots, _) = await PivotsRepo(s).listar();
      _cacheAreas = (
        clave: clave,
        areas: {for (final p in pivots) p.username: p.areas},
        principales: {
          for (final p in pivots)
            if (p.principal) p.username,
        },
      );
    } catch (_) {}
  }

  static _CacheAtajos? _cacheAtajos;
  static _CacheAreas? _cacheAreas;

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

  // Lo que hay adentro de cada atajo, para verlo sin entrar.
  int? _enlaces;
  num? _totalCuentas;

  /// Inventario visible (Victor, 2026-12-15): para quien no es Pivot, solo si
  /// tiene algo del equipo o si la liga presta equipamiento.
  bool _inventarioVisible = true;

  Future<void> _cargarInventarioVisible({bool forzar = false}) async {
    final ver = await InventarioScreen.visiblePara(repo.sesion, forzar: forzar);
    if (mounted && ver != _inventarioVisible) setState(() => _inventarioVisible = ver);
  }

  Future<void> _cargarAtajos({bool forzar = false}) async {
    final s = repo.sesion;
    final clave = EquipoScreen._claveSesion(s);
    final cache = EquipoScreen._cacheAtajos;
    if (!forzar && cache != null && cache.clave == clave) {
      _enlaces = cache.enlaces;
      _totalCuentas = cache.total;
      return;
    }
    await EquipoScreen._precargarAtajos(s, forzar: forzar);
    if (!mounted) return;
    final nuevo = EquipoScreen._cacheAtajos;
    if (nuevo == null || nuevo.clave != clave) return;
    setState(() {
      _enlaces = nuevo.enlaces;
      _totalCuentas = nuevo.total;
    });
  }

  /// Sin Finanzas (no Pivots de finanzas), Inventario ocupa su tarjeta y sale
  /// de la barra (Victor, 2026-11-27).
  bool get _conFinanzas => _atajos().contains(PestanaLiga.finanzas);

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
      // Al volver se refresca lo que pudo cambiar allá adentro (Victor,
      // 2026-12-10: la primera carga ya viene precargada del inicio de sesión).
      if (mounted) {
        _cargarAtajos(forzar: true);
        _cargarInventarioVisible(forzar: true);
      }
    });
  }

  final _busqueda = TextEditingController();
  final _focoBusqueda = FocusNode();

  /// Vista elegida en el selector: un equipo de la liga o uno de los grupos
  /// de siempre. null = todavía no eligió, va la suya (Victor, 2026-12-09).
  String? _vista;

  /// Claves de los grupos que no son equipos (Victor, 2026-12-09).
  static const _vInactivxs = '__sin_actividad';
  static const _vCoaches = '__equipo_tecnico';
  static const _vPivots = '__pivots';
  static const _vPersonal = '__personal';
  static const _vAjustes = '__ajustes_liga';

  /// Filtros de las vistas que no son un equipo (Victor, 2026-12-09): áreas
  /// de Pivot y funciones del personal de liga. Los equipos siguen con los
  /// roles del repo.
  final Set<String> _filtroAreas = {};
  final Set<String> _filtroFunciones = {};
  Map<String, List<String>> _areasPorPivot = const {};
  Set<String> _pivotsPrincipales = const {};

  final _scroll = ScrollController();

  /// Estás viendo y el buscador son un solo campo en la barra (Victor,
  /// 2026-12-10, opción A): con la lupa el campo pasa a ser el buscador.
  bool _buscando = false;

  /// Reloj común de las filas: todas cambian de dato a la vez.
  final _tick = ValueNotifier<int>(0);
  Timer? _reloj;
  bool _scrolleando = false;

  @override
  void initState() {
    super.initState();
    // Todo lo de Liga se deja cargado al iniciar sesión (Victor, 2026-12-10):
    // al entrar solo se refresca si lo que hay ya tiene un rato, y mientras
    // tanto se sigue viendo lo que ya está, sin esqueletos.
    repo.cargar(forzar: repo.personas != null && repo.necesitaRefresco);
    _cargarAtajos();
    _cargarInventarioVisible();
    _cargarAreasPivots();
    // Tocar «Liga» estando ya en Liga: sube la lista al principio (Victor, 2026-12-17).
    Navegacion.arriba.addListener(_subir);
    // Perfil de la liga sin responder: se recuerda de vez en cuando (2026-12-05).
    if (_pivot) {
      // Personal de liga: el desplegable se abre con el enlace ya puesto.
      PersonalLigaScreen.precargar(repo.sesion);
      // Códigos de invitación de los equipos, para compartir sin esperar
      // (Victor, 2026-12-17).
      unawaited(repo.cargarCodigosInvitacion());
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) recordarPerfilLiga(context, repo.sesion);
      });
    }
    _reloj = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_scrolleando && mounted) _tick.value++;
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    Navegacion.arriba.removeListener(_subir);
    _scroll.dispose();
    _tick.dispose();
    _busqueda.dispose();
    _focoBusqueda.dispose();
    super.dispose();
  }

  /// Tocar «Liga» estando ya en Liga (Victor, 2026-12-17): sube la lista al
  /// principio, como Mi perfil.
  void _subir() {
    if (Navegacion.arriba.value.$1 == 'Liga' && _scroll.hasClients) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 400), curve: Movimiento.curva);
    }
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
      // Atrás con el buscador abierto: primero lo cierra.
      canPop: _busqueda.text.isEmpty && !_buscando,
      onPopInvokedWithResult: (hizo, _) {
        if (!hizo) _cerrarBusqueda();
      },
      child: Scaffold(
        // Barra de vidrio: la lista pasa por detrás (Victor, 2026-11-13).
        extendBodyBehindAppBar: true,
        // Sin AppBar (Victor, 2026-12-11): recortaba la sombra de los pills
        // y se veía una franja debajo.
        appBar: BarraPivot(
          // Liga, opción B del mockup (Victor, 2026-11-27): el buscador con
          // filtros va en la barra y los atajos en tarjetas debajo.
          // Sin alto propio (Victor, 2026-12-16): usa el de `BarraPivot`, el
          // mismo de las otras secciones.
          automaticallyImplyLeading: false,
          title: KeyedSubtree(
            key: ClavesTour.ligaBuscador,
            // Se arma de nuevo cuando llega la liga (Estás viendo necesita las personas).
            child: ListenableBuilder(listenable: repo, builder: (context, _) => _buscador(p)),
          ),
        ),
        // Crear un equipo (Victor, 2026-12-11: FAB sólido, solo Pivots).
        // Un solo FAB (Victor, 2026-12-17): invitar a lo que se está mirando y
        // crear un equipo.
        floatingActionButton: _pivot && _pestanaLiga == 0 && !_buscando && _busqueda.text.trim().isEmpty ? _fabLiga() : null,
        body: ZonaArrastrePestanas(
          indice: _pestanaLiga,
          cantidad: 2,
          activo: !_buscando && _busqueda.text.trim().isEmpty,
          alElegir: _irAPestanaLiga,
          child: Stack(
            children: [
              Positioned.fill(child: _capaLiga(0, _comunidad(context, p))),
              Positioned.fill(child: _capaLiga(1, _masSobreLaLiga(context))),
            ],
          ),
        ),
      ),
    );
  }

  Widget _comunidad(BuildContext context, PivotPaleta p) => ListenableBuilder(
    listenable: Listenable.merge([repo, _avisos, ComunidadRepo.de(repo.sesion), ConfigLiga.de(repo.sesion)]),
    builder: (context, _) {
      final personas = repo.personas;
      final enLista = personas != null && _busqueda.text.trim().isEmpty;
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
          // Sin la línea roja de carga (Victor, 2026-12-11): la liga está
          // precargada y, si falta, se ve el esqueleto.
        ],
      );
    },
  );

  /// Vista de la lista que corresponde ahora, para la barra (Victor,
  /// 2026-12-09). Con el buscador abierto no hay filtros.
  String? get _vistaActual {
    final personas = repo.personas;
    if (personas == null || _busqueda.text.trim().isNotEmpty) return null;
    final opciones = _opcionesVista(personas);
    return _claveVista(personas, opciones);
  }

  /// Un equipo (o una categoría): sus filtros son los roles de siempre
  /// (Victor, 2026-12-09).
  bool _esEquipo(String vista) => !const {_vInactivxs, _vCoaches, _vPivots, _vPersonal, _vAjustes}.contains(vista);

  /// Dónde tiene sentido el botón de filtros (Victor, 2026-12-09).
  bool _tieneFiltros(String vista) => _esEquipo(vista) || vista == _vPivots || vista == _vPersonal;

  bool _hayFiltrosVista(String vista) => switch (vista) {
    _vPivots => _filtroAreas.isNotEmpty,
    _vPersonal => _filtroFunciones.isNotEmpty,
    _ => _esEquipo(vista) ? repo.hayFiltros : false,
  };

  void _abrirBusqueda() {
    // Los resultados van en la primera pestaña.
    setState(() {
      _buscando = true;
      _pestanaLiga = 0;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focoBusqueda.requestFocus();
    });
  }

  void _cerrarBusqueda() {
    _focoBusqueda.unfocus();
    setState(() {
      _busqueda.clear();
      _buscando = false;
    });
  }

  /// Un solo campo en la barra (Victor, 2026-12-10, opción A): a la izquierda
  /// lo que estás viendo (al tocarlo se elige otro en una hoja), los filtros
  /// si esa vista los tiene y la lupa; con la lupa el campo se agranda y pasa
  /// a ser el buscador de toda la liga.
  Widget _buscador(PivotPaleta p) {
    final personas = repo.personas;
    final buscando = _buscando || _busqueda.text.trim().isNotEmpty;
    final Widget hijo;
    if (buscando || personas == null) {
      hijo = CampoBusqueda(
        key: const ValueKey('buscar'),
        controller: _busqueda,
        focusNode: _focoBusqueda,
        hint: 'Buscar en liga',
        onChanged: (_) => setState(() {}),
        // Una sola ×: borra el texto y, sin texto, cierra la búsqueda.
        onCerrar: personas == null ? null : _cerrarBusqueda,
      );
    } else {
      final opciones = _opcionesVista(personas);
      final vista = _claveVista(personas, opciones);
      final elegida = opciones.firstWhere((o) => o.clave == vista);
      final n = _personasDeVista(vista, personas).length;
      // Dos pestañas (Victor, 2026-12-11 noche): lo que estás viendo (el
      // equipo, con su hoja para cambiar) y Más sobre la liga. Los filtros
      // solo en la primera; la lupa queda en las dos.
      final enMas = _pestanaLiga == 1;
      hijo = Row(
        key: const ValueKey('vista'),
        children: [
          Expanded(
            child: TabsFlotantes(
              ancho: true,
              indice: _pestanaLiga,
              alElegir: _irAPestanaLiga,
              alTocarElegida: enMas ? null : () => _hojaVista(personas),
              tabs: [
                TabFlotante(
                  icono: Symbols.groups_rounded,
                  iconoWidget: _logoOIcono(p, elegida, 28),
                  texto: elegida.titulo,
                  etiqueta: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 120),
                        child: Text(elegida.titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      if (n > 0) ...[
                        const SizedBox(width: 6),
                        Container(
                          height: 24,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.chip)),
                          child: Text(
                            '$n',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: PivotExpresivo.sobreActivo(p)),
                          ),
                        ),
                      ],
                      Icon(Symbols.keyboard_arrow_down_rounded, size: 20, color: PivotExpresivo.sobreActivo(p)),
                    ],
                  ),
                ),
                const TabFlotante(icono: Symbols.stadium_rounded, texto: 'Más sobre la liga'),
              ],
            ),
          ),
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            child: !enMas && _tieneFiltros(vista)
                ? Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: PillFlotante(
                      alto: CampoBusqueda.alto,
                      circulo: true,
                      child: BotonFiltros(activos: _hayFiltrosVista(vista), alTocar: _abrirFiltros),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(width: 8),
          PillFlotante(
            alto: CampoBusqueda.alto,
            circulo: true,
            child: IconoFlotante(tooltip: 'Buscar en la liga', alTocar: _abrirBusqueda, icono: const Icon(Symbols.search_rounded)),
          ),
        ],
      );
    }
    return KeyedSubtree(
      key: ClavesTour.ligaAtajos,
      child: AnimatedSwitcher(
        duration: Movimiento.medio,
        switchInCurve: Movimiento.curva,
        switchOutCurve: Movimiento.curvaSalida,
        transitionBuilder: Movimiento.fundido,
        child: hijo,
      ),
    );
  }

  /// La hoja para elegir qué ver (Victor, 2026-12-10): los equipos, Crear
  /// nuevo equipo, los grupos y Ajustes de la liga, cada uno con su tuerca si
  /// tiene pantalla de gestión.
  Future<void> _hojaVista(List<Integrante> personas) async {
    final opciones = _opcionesVista(personas);
    final vista = _claveVista(personas, opciones);
    final equipos = [
      for (final o in opciones)
        if (o.equipo) o,
    ];
    final grupos = [
      for (final o in opciones)
        if (!o.equipo && o.clave != _vAjustes) o,
    ];
    Widget opcion(BuildContext h, _OpcionVista o) {
      final accion = _accionVista(o.clave);
      return Row(
        children: [
          Expanded(
            child: _opcionVista(
              o,
              elegido: o.clave == vista,
              cantidad: o.clave == _vAjustes ? 0 : _personasDeVista(o.clave, personas).length,
              alTocar: () {
                Navigator.of(h).pop();
                _elegirVista(o.clave);
              },
            ),
          ),
          if (accion != null)
            IconButton(
              tooltip: _tooltipAccion(o.clave),
              visualDensity: VisualDensity.compact,
              onPressed: () {
                Navigator.of(h).pop();
                accion();
              },
              icon: Icon(Symbols.settings_rounded, color: context.pivot.textoSecundario),
            )
          else
            const SizedBox(width: 40),
        ],
      );
    }

    await abrirHoja<void>(
      context,
      builder: (h) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Sin título (mockup «Hoja de abajo», 2026-12-11).
              for (final o in equipos) opcion(h, o),
              // Crear un equipo pasó al botón flotante de Liga (Victor, 2026-12-11).
              // Sin líneas divisorias ni Ajustes de la liga, que es la segunda
              // pestaña (Victor, 2026-12-11 noche).
              if (equipos.isNotEmpty && grupos.isNotEmpty) const SizedBox(height: 8),
              for (final o in grupos) opcion(h, o),
            ],
          ),
        ),
      ),
    );
  }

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
    final grupo = porVista[vista] ?? const <Integrante>[];
    final hayFiltros = _hayFiltrosVista(vista);

    final Widget contenido;
    if (vista == _vAjustes) {
      // Ajustes de la liga reemplaza a «Más sobre la liga» (Victor, 2026-12-09).
      contenido = KeyedSubtree(key: ValueKey('vista-$vista'), child: _ajustesLigaVista());
    } else {
      final Widget cuerpoVista;
      if (grupo.isEmpty) {
        cuerpoVista = hayFiltros ? _nadieCoincide(p, vista) : _vacio(_nombreVacio(vista));
      } else {
        // Las personas en una tarjeta, como en el mockup (estilo expresivo, 2026-12-10).
        cuerpoVista = Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: DecoratedBox(
                decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.grande)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(children: [for (final x in grupo) vista == _vCoaches ? _filaCoach(context, p, x) : _fila(context, x, hoy)]),
                ),
              ),
            ),
          ],
        );
      }
      contenido = KeyedSubtree(key: ValueKey('vista-$vista'), child: cuerpoVista);
    }

    return _envolverScroll(
      CustomScrollView(
        key: const ValueKey('lista'),
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).top)),
          // Sin tarjeta informativa en la portada de Liga (Victor, 2026-12-11 noche).
          // Tu equipamiento pasó a Mi perfil, arriba de todo (Victor, 2026-12-06).
          if (hayFiltros) SliverToBoxAdapter(child: _filtrosActivos(p, vista)),
          // Cosas para llevar hoy o mañana, para Pivots (Victor, 2026-11-22).
          if (!hayFiltros && _pivot && EventosRepo.actual != null)
            SliverToBoxAdapter(
              child: AvisoCosasParaLlevar(eventos: EventosRepo.actual!, equipo: repo),
            ),
          if (favoritos.isNotEmpty && !hayFiltros) ...[
            _encabezado(p, 'Favoritos', favoritos.length),
            SliverToBoxAdapter(
              child: SizedBox(
                height: 96,
                // Con fade en los bordes (Victor, 2026-12-09).
                child: BordesDifuminados(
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
            ),
          ],
          SliverToBoxAdapter(
            child: AnimatedSwitcher(
              duration: Movimiento.medio,
              transitionBuilder: Movimiento.fundido,
              layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
              child: contenido,
            ),
          ),
          // Sin botón flotante, abajo solo queda el aire de la barra (Victor,
          // 2026-12-09: antes eran 160 px para el FAB).
          SliverToBoxAdapter(child: SizedBox(height: (_pivot ? 88 : 16) + MediaQuery.paddingOf(context).bottom)),
        ],
      ),
    );
  }

  /// Ajustes de la liga (Victor, 2026-12-09): reemplaza a «Más sobre la liga».
  /// Las filas abren lo mismo que abrían los atajos de antes; los ajustes
  /// rápidos son los de Ajustes de la liga, solo para Pivots.
  Widget _ajustesLigaVista() {
    final s = repo.sesion;
    final c = ConfigLiga.de(s);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GrupoAjustes(
            filas: [
              FilaAjuste(
                icono: Symbols.forum_rounded,
                seccion: 'redes',
                titulo: 'Comunidad',
                valor: _enlaces == null
                    ? 'Grupos y redes de la liga'
                    : (_enlaces == 0 ? 'Grupos y redes de la liga' : (_enlaces == 1 ? '1 grupo o red' : '$_enlaces grupos y redes')),
                alTocar: () => _abrirAtajo(PestanaLiga.redes),
              ),
              // Se prenden y apagan en Funciones Pro (Victor, 19-12-2026).
              // Sin Pro, el Pivot las ve con candado (Victor, 19-12-2026).
              // Funciones Pro: la bienvenida para prender lo que la liga use
              // (Victor, 19-12-2026).
              if (esPro(s) && _pivot)
                FilaAjuste(
                  icono: Symbols.workspace_premium_rounded,
                  seccion: 'recaudacion',
                  titulo: 'Funciones Pro',
                  valor: textoVencePro(s),
                  alTocar: () => SubAjustes.abrir<void>(context, BienvenidaProScreen(sesion: s)),
                ),
              // Todo el mundo ve lo Pro con candado (Victor, 19-12-2026).
              if (!esPro(s)) ...[
                for (final (f, sec) in const [(FuncionPro.inventario, 'mantenimiento'), (FuncionPro.finanzas, 'reservas'), (FuncionPro.reglas, 'organizacion')])
                  FilaAjuste(
                    icono: f.icono,
                    seccion: sec,
                    titulo: f.titulo,
                    valor: 'Disponible en Pro',
                    derecha: const EtiquetaPro(),
                    // Finanzas e Inventario: vista previa con datos de ejemplo
                    // (Victor, 19-12-2026); Reglas, la hoja del candado.
                    alTocar: () => switch (f) {
                      FuncionPro.finanzas => SubAjustes.abrir<void>(
                        context,
                        VistaPreviaPro(
                          sesion: s,
                          funcion: f,
                          construir: (d) => TesoreriaScreen(sesion: d),
                        ),
                      ),
                      FuncionPro.inventario => SubAjustes.abrir<void>(
                        context,
                        VistaPreviaPro(
                          sesion: s,
                          funcion: f,
                          construir: (d) => InventarioScreen(sesion: d),
                        ),
                      ),
                      _ => abrirCandadoPro(context, f, sesion: s),
                    },
                  ),
              ],
              if (esPro(s) && (_inventarioVisible || _pivot))
                FilaAjuste(
                  icono: Symbols.inventory_2_rounded,
                  seccion: 'mantenimiento',
                  titulo: 'Inventario',
                  valor: FuncionesLiga.inventario(s) ? 'Equipamiento y préstamos de la liga' : 'Desactivado',
                  pendiente: _avisos.inventario,
                  alTocar: FuncionesLiga.inventario(s) ? () => _abrirAtajo(PestanaLiga.inventario) : null,
                ),
              if (esPro(s) && (_conFinanzas || _pivot))
                FilaAjuste(
                  icono: Symbols.account_balance_wallet_rounded,
                  seccion: 'reservas',
                  titulo: 'Finanzas',
                  valor: !FuncionesLiga.finanzas(s)
                      ? 'Desactivadas'
                      : (_totalCuentas == null ? 'Cuentas, cuotas y movimientos' : '${plata(_totalCuentas!)} en cuentas'),
                  alTocar: FuncionesLiga.finanzas(s) && _conFinanzas ? () => _abrirAtajo(PestanaLiga.finanzas) : null,
                ),
              if (esPro(s))
                FilaAjuste(
                  icono: Symbols.rule_rounded,
                  seccion: 'organizacion',
                  titulo: 'Reglas',
                  valor: 'Cuota, puntos, equipos y premios',
                  alTocar: () async {
                    await SubAjustes.abrir(context, ReglasLigaScreen(sesion: s));
                    if (mounted) _cargarInventarioVisible(forzar: true);
                  },
                ),
            ],
          ),
          if (_pivot) ...[
            const SizedBox(height: 12),
            GrupoAjustes(
              filas: [
                FilaAjuste(
                  icono: Symbols.health_and_safety_rounded,
                  seccion: 'salud',
                  titulo: 'Salud y seguros',
                  valor: '${c.atencionMedica.length} opciones de atención · ${c.segurosPrivados.length} seguros privados',
                  alTocar: () => SubAjustes.abrir<void>(context, SaludLigaScreen(config: c)),
                ),
                FilaAjuste(
                  icono: Symbols.image_rounded,
                  seccion: 'identidad',
                  titulo: 'Logo',
                  valor: _textoLogo(c),
                  derecha: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_logoLiga(c).url.isNotEmpty) LogoEquipo(nombre: 'Liga', url: _logoLiga(c).url, tamano: 30),
                      const SizedBox(width: 6),
                      Icon(Symbols.chevron_right_rounded, color: context.pivot.textoSecundario),
                    ],
                  ),
                  alTocar: () => _elegirLogo(c),
                ),
                FilaAjuste(
                  icono: Symbols.badge_rounded,
                  seccion: 'identidad',
                  titulo: 'Nombre de la liga',
                  valor: c.nombreLiga.isEmpty ? 'Sin definir' : c.nombreLiga,
                  alTocar: () => _elegirNombre(c),
                ),
              ],
            ),
            FilasDirectorio(sesion: s),
            GrupoAjustes(
              titulo: 'PAÍS Y REGIÓN',
              filas: [
                FilaAjuste(
                  icono: Symbols.flag_rounded,
                  seccion: 'identidad',
                  titulo: 'País',
                  valor: Paises.porCodigo(c.pais).nombre,
                  alTocar: () => _editarPais(c),
                ),
                FilaAjuste(
                  icono: Symbols.location_city_rounded,
                  seccion: 'identidad',
                  titulo: 'Ciudad',
                  valor: c.ciudad.isEmpty ? 'Sin definir' : c.ciudad,
                  alTocar: () => _editarCiudad(c),
                ),
                FilaAjuste(
                  icono: Symbols.schedule_rounded,
                  seccion: 'identidad',
                  titulo: 'Zona horaria',
                  valor: zonasHorarias[c.zonaHoraria] ?? c.zonaHoraria,
                  alTocar: () => elegirZonaLiga(context, c),
                ),
                FilaAjuste(
                  icono: Symbols.payments_rounded,
                  seccion: 'identidad',
                  titulo: 'Moneda',
                  valor: textoMonedaLiga(c),
                  alTocar: () => elegirMonedaLiga(context, c),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// El logo con el que se ve la liga y de quién es (Victor, 2026-12-12).
  ({String url, String equipo}) _logoLiga(ConfigLiga c) => logoDeLaLiga(propio: c.logo, elegido: c.logoEquipo, equipos: [for (final t in repo.tiers.values) t]);

  /// Fila Logo: qué logo se ve y de dónde sale (Victor, 2026-12-12).
  String _textoLogo(ConfigLiga c) {
    if (c.logo.trim().isNotEmpty) return 'Tu logo propio';
    final equipo = _logoLiga(c).equipo;
    return equipo.isEmpty ? 'Sin logo' : 'El logo de $equipo';
  }

  Future<void> _elegirLogo(ConfigLiga c) async {
    if (await elegirLogoDeLaLiga(context, repo.sesion, c, [for (final t in repo.tiers.values) t]) && mounted) setState(() {});
  }

  Future<void> _elegirNombre(ConfigLiga c) async {
    await elegirNombreDeLaLiga(context, repo.sesion, c, [for (final t in repo.tiers.values) t]);
    if (mounted) setState(() {});
  }

  Future<void> _editarPais(ConfigLiga c) async {
    final p = await elegirPais(context, paisEquipo: c.pais, actual: Paises.porCodigo(c.pais), titulo: 'País de la liga');
    if (p != null && p.codigo != c.pais && mounted) await cambiarPaisLiga(context, c, p.codigo);
  }

  Future<void> _editarCiudad(ConfigLiga c) async {
    final v = await elegirCiudad(context, pais: c.pais, actual: c.ciudad, titulo: 'Ciudad de la liga');
    if (v != null && v != c.ciudad && mounted) await guardarLiga(context, c, {'ciudad': v});
  }

  /// Filtros de la vista que se está viendo (Victor, 2026-12-09): roles en un
  /// equipo, áreas en Pivots y funciones en Personal de liga.
  List<(String, String)> _filtrosDeVista(String vista) {
    if (_esEquipo(vista)) return [for (final r in repo.filtroRoles) (r, nombreRol(r))];
    if (vista == _vPivots) return [for (final a in _filtroAreas) (a, areasPivot[a]?.$1 ?? a)];
    if (vista == _vPersonal) return [for (final f in _filtroFunciones) (f, nombreRol(f))];
    return const [];
  }

  void _alternarFiltroVista(String vista, String clave) {
    if (vista == _vPivots) {
      setState(() => _filtroAreas.contains(clave) ? _filtroAreas.remove(clave) : _filtroAreas.add(clave));
    } else if (vista == _vPersonal) {
      setState(() => _filtroFunciones.contains(clave) ? _filtroFunciones.remove(clave) : _filtroFunciones.add(clave));
    }
  }

  void _limpiarFiltroVista(String vista) {
    setState(() {
      if (vista == _vPivots) _filtroAreas.clear();
      if (vista == _vPersonal) _filtroFunciones.clear();
    });
  }

  /// Fila de filtros activos, cada uno con su âœ• (web: badge del botón Filtros).
  Widget _filtrosActivos(PivotPaleta p, String vista) {
    final filtros = _filtrosDeVista(vista);
    if (filtros.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: ChipsFiltro(
        children: [
          for (final (clave, etiqueta) in filtros)
            ChipFiltro(
              texto: etiqueta,
              elegido: true,
              alTocar: (_) => _abrirFiltros(),
              alQuitar: () {
                if (_esEquipo(vista)) {
                  repo.alternarRol(clave);
                  setState(() {});
                } else {
                  _alternarFiltroVista(vista, clave);
                }
              },
            ),
        ],
      ),
    );
  }

  void _abrirFiltros() {
    final vista = _vistaActual;
    if (vista == null || !_tieneFiltros(vista)) return;
    _focoBusqueda.unfocus();
    final (titulo, opciones, seleccionadas, alAlternar, alLimpiar) = switch (vista) {
      _vPivots => (
        'Áreas de Pivot',
        [for (final a in areasPivot.entries) (a.key, a.value.$1)],
        _filtroAreas,
        (String k) => _alternarFiltroVista(vista, k),
        () => _limpiarFiltroVista(vista),
      ),
      _vPersonal => (
        'Funciones',
        [
          for (final f in const ['Bench', 'Coach', 'NSO', 'SO']) (f, nombreRol(f)),
        ],
        _filtroFunciones,
        (String k) => _alternarFiltroVista(vista, k),
        () => _limpiarFiltroVista(vista),
      ),
      _ => (
        'Roles',
        [for (final r in repo.rolesCatalogo) (r, nombreRol(r))],
        repo.filtroRoles,
        (String k) {
          repo.alternarRol(k);
          setState(() {});
        },
        () {
          repo.limpiarFiltros();
          setState(() {});
        },
      ),
    };
    abrirHoja<void>(
      context,
      builder: (_) => _HojaFiltros(titulo: titulo, opciones: opciones, seleccionadas: seleccionadas, alAlternar: alAlternar, alLimpiar: alLimpiar),
    );
  }

  /// Nadie con los filtros puestos (Victor, 2026-12-09).
  Widget _nadieCoincide(PivotPaleta p, String vista) => Padding(
    padding: const EdgeInsets.all(32),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'No hay resultados con esos filtros',
          textAlign: TextAlign.center,
          style: TextStyle(color: p.textoSecundario),
        ),
        const SizedBox(height: 12),
        // Botón «Quitar filtros», como en el timeline (Victor, 2026-12-17).
        OutlinedButton(onPressed: () => _quitarFiltrosVista(vista), child: const Text('Quitar filtros')),
      ],
    ),
  );

  /// Saca todos los filtros de una vista (Victor, 2026-12-17).
  void _quitarFiltrosVista(String vista) {
    setState(() {
      if (vista == _vPivots) {
        _filtroAreas.clear();
      } else if (vista == _vPersonal) {
        _filtroFunciones.clear();
      } else if (_esEquipo(vista)) {
        repo.limpiarFiltros();
      }
    });
  }

  /// Un desplegable sin nadie (Victor, 2026-12-08): tarjeta centrada con
  /// ícono en recuadro, igual que Cursos cuando no hay cursos.
  Widget _vacio(String g) {
    final (icono, seccion, titulo, texto) = switch (g) {
      'Personal' => (
        Symbols.badge_rounded,
        'organizacion',
        'Todavía no hay personal de liga',
        // Texto completo y sin botones: se invita con el botón flotante
        // (Victor, 18-12-2026).
        _pivot
            ? 'Personas que acompañan a la liga sin jugar ni pagar cuota: oficiales y otras funciones. Entran con su enlace, eligen su función y pueden confirmar asistencia.'
            : 'Quien acompaña a la liga sin jugar ni pagar cuota aparecerá aquí.',
      ),
      'Coaches' => (
        Symbols.sports_rounded,
        'entrenamientos',
        'Todavía no hay equipo técnico',
        _pivot ? 'Quien entrena o hace bench lo pide desde Mi perfil y lo apruebas aquí.' : 'Quienes forman parte del equipo técnico aparecerán aquí.',
      ),
      'Pivots' => (
        Symbols.admin_panel_settings_rounded,
        'organizacion',
        'Todavía no hay Pivots',
        'Las personas encargadas de administrar la liga aparecerán aquí.',
      ),
      _ => (
        Symbols.groups_rounded,
        'organizacion',
        'Todavía no hay nadie en $g',
        _pivot ? 'Quien cumple sus requisitos pasa a $g en el próximo cambio de equipo.' : 'Cuando alguien se sume a $g aparecerá aquí.',
      ),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: TarjetaCrear(icono: icono, seccion: seccion, titulo: titulo, texto: texto),
    );
  }

  void _entrar(String titulo) {
    final s = repo.sesion;
    _focoBusqueda.unfocus();
    // Equipo técnico se gestiona aquí, en su subsección (Victor, 2026-12-06).
    if (titulo == 'Coaches') {
      SubAjustes.abrir(context, EquipoTecnicoScreen(sesion: s));
    } else if (titulo == 'Inactivxs') {
      // Solo Pivots pueden ver personas archivadas
      if (!s.esAdmin) {
        Avisos(context).mostrar('Solo Pivots pueden ver personas inactivas.');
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
  /// llegaron). No hay otra fuente: `repo.personas` y `repo.tiers`.
  List<String> _equiposLiga(List<Integrante> personas) {
    final vistos = <String>{};
    final res = <String>[];
    for (final t in repo.tiers.keys) {
      if (t.trim().isNotEmpty && vistos.add(t)) res.add(t);
    }
    for (final x in personas) {
      final c = x.categoria.trim();
      if (c.isNotEmpty && vistos.add(c)) res.add(c);
    }
    return res;
  }

  /// Opciones del selector: primero los equipos y después Sin actividad,
  /// Equipo técnico, Pivots, Personal de liga y Ajustes de la liga (Victor,
  /// 2026-12-09).
  List<_OpcionVista> _opcionesVista(List<Integrante> personas) {
    // Sin actividad se muestra si hay alguien, como la sección de antes
    // (Victor, 2026-12-07). El equipo técnico solo si la liga usa Coach o
    // quien mira es Pivot (Victor, 2026-12-09).
    final hayInactivxs = personas.any((x) => x.grupo == 'Inactivxs');
    return [
      for (final e in _equiposLiga(personas)) (clave: e, titulo: e, logo: '${repo.tiers[e]?['logo'] ?? ''}', icono: _iconoTitulo(e), equipo: true),
      if (hayInactivxs) (clave: _vInactivxs, titulo: _tituloVista(_vInactivxs), logo: '', icono: _iconoTitulo(_vInactivxs), equipo: false),
      if (FuncionesLiga.coach(repo.sesion) || _pivot)
        (clave: _vCoaches, titulo: _tituloVista(_vCoaches), logo: '', icono: _iconoTitulo(_vCoaches), equipo: false),
      (clave: _vPivots, titulo: _tituloVista(_vPivots), logo: '', icono: _iconoTitulo(_vPivots), equipo: false),
      (clave: _vPersonal, titulo: _tituloVista(_vPersonal), logo: '', icono: _iconoTitulo(_vPersonal), equipo: false),
      (clave: _vAjustes, titulo: _tituloVista(_vAjustes), logo: '', icono: Symbols.settings_rounded, equipo: false),
    ];
  }

  /// Quiénes se ven en cada opción, con el filtro de su vista y tu fila
  /// primero (Victor, 2026-12-09): roles en un equipo, áreas en Pivots y
  /// funciones en Personal de liga.
  List<Integrante> _personasDeVista(String vista, List<Integrante> personas) {
    bool coincide(Integrante x) => switch (vista) {
      _vInactivxs => x.grupo == 'Inactivxs',
      _vCoaches => x.esCoach,
      _vPivots => x.esAdminMiembro,
      _vPersonal => x.personalLiga,
      _vAjustes => false,
      // Equipo: quien está activx en esa categoría. Antes se agrupaba solo
      // por Quindes/Mirlxs; con más equipos, cada unx va al suyo.
      _ => !x.inactivx && x.categoria == vista,
    };
    bool pasa(Integrante x) => switch (vista) {
      _vPivots =>
        _filtroAreas.isEmpty ||
            _areasPorPivot.isEmpty ||
            _pivotsPrincipales.contains(x.username) ||
            (_areasPorPivot[x.username]?.any(_filtroAreas.contains) ?? false),
      _vPersonal => _filtroFunciones.isEmpty || x.roles.any(_filtroFunciones.contains),
      _vInactivxs || _vCoaches || _vAjustes => true,
      _ => repo.pasaRoles(x),
    };
    return personas.where((x) => coincide(x) && pasa(x)).toList()..sort((a, b) {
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
    final equipos = [
      for (final o in opciones)
        if (o.equipo) o.clave,
    ];
    return equipos.isNotEmpty ? equipos.first : opciones.first.clave;
  }

  /// Nombre visible de una vista (Victor, 2026-12-09). En Pivots basta con
  /// «Pivots» (Victor, 2026-12-17).
  String _tituloVista(String vista) => switch (vista) {
    _vInactivxs => 'Sin actividad',
    _vCoaches => 'Equipo técnico',
    _vPivots => 'Pivots',
    _vPersonal => 'Personal de liga',
    // Para quien no puede ajustar nada, «Ajustes de la liga» no dice nada
    // (Victor, 2026-12-09): es la puerta a Comunidad, Inventario y Reglas.
    // Un solo nombre para todxs (Victor, 2026-12-11 noche).
    _vAjustes => 'Más sobre la liga',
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

  /// Una opción del selector, con su logo (o ícono), cuántas personas tiene y
  /// un check si es la que se está viendo (Victor, 2026-12-09).
  Widget _opcionVista(_OpcionVista o, {required bool elegido, required int cantidad, required VoidCallback alTocar}) {
    final p = context.pivot;
    // Mockup «Hoja de abajo»: sin marca de elegido, lo elegido es una pill
    // en rojo sutil (2026-12-11).
    final color = elegido ? PivotExpresivo.sobreActivo(p) : p.texto;
    return InkWell(
      borderRadius: BorderRadius.circular(PivotRadios.chip),
      onTap: alTocar,
      child: AnimatedContainer(
        duration: Movimiento.corto,
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: elegido ? PivotExpresivo.activo(p) : Colors.transparent, borderRadius: BorderRadius.circular(PivotRadios.chip)),
        child: Row(
          children: [
            _logoOIcono(p, o, 30),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                o.titulo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, fontWeight: elegido ? FontWeight.w700 : FontWeight.w600, color: color),
              ),
            ),
            if (cantidad > 0)
              Text(
                '$cantidad',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color.withValues(alpha: 0.72)),
              ),
          ],
        ),
      ),
    );
  }

  /// Elige una vista y cierra la lista (Victor, 2026-12-09).
  void _elegirVista(String clave) {
    // Ajustes de la liga es una subsección de verdad (Victor, 2026-12-11:
    // como vista no tenía atrás y el gesto cerraba la app).
    if (clave == _vAjustes) {
      _irAPestanaLiga(1);
      return;
    }
    setState(() => _vista = clave);
    if (_scroll.hasClients) _scroll.animateTo(0, duration: Movimiento.medio, curve: Movimiento.curva);
  }

  /// Pestaña de Liga: 0 lo que estás viendo, 1 Más sobre la liga (Victor,
  /// 2026-12-11 noche). Se cambia tocando o deslizando a los lados.
  int _pestanaLiga = 0;

  void _irAPestanaLiga(int i) {
    if (i == _pestanaLiga) return;
    setState(() => _pestanaLiga = i);
  }

  /// Una pestaña de Liga: la elegida entra con fundido y un leve
  /// deslizamiento después de que la otra se fue.
  Widget _capaLiga(int i, Widget hijo) {
    final activa = _pestanaLiga == i;
    return IgnorePointer(
      ignoring: !activa,
      child: AnimatedOpacity(
        opacity: activa ? 1 : 0,
        duration: Movimiento.largo,
        curve: activa ? const Interval(0.35, 1, curve: Curves.easeOut) : const Interval(0, 0.35, curve: Curves.easeIn),
        child: AnimatedSlide(
          offset: activa ? Offset.zero : Offset(i == 0 ? -0.04 : 0.04, 0),
          duration: Movimiento.largo,
          curve: Movimiento.curva,
          child: TickerMode(enabled: activa, child: hijo),
        ),
      ),
    );
  }

  Widget _masSobreLaLiga(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([repo, _avisos, ComunidadRepo.de(repo.sesion), ConfigLiga.de(repo.sesion)]),
    builder: (c, _) => ListView(
      padding: EdgeInsets.only(top: altoBarra(c), bottom: 24 + MediaQuery.paddingOf(c).bottom),
      children: [_ajustesLigaVista()],
    ),
  );

  /// Nombrar Pivot desde el FAB de Liga (Victor, 18-12-2026): el mismo asistente
  /// de Pivots y permisos (área, a quién, etc.).
  Future<void> _nombrarPivot() async {
    // Se abre al instante (Victor, 18-12-2026): quiénes ya son Pivots salen de
    // lo ya cargado; si no está, se completa mientras se elige.
    final pr = PivotsRepo(repo.sesion);
    final excluir = <String>{for (final x in PivotsRepo.consultasCargadas(repo.sesion)?.$1 ?? const <PivotInfo>[]) x.username};
    if (excluir.isEmpty) {
      PivotsRepo.consultas(repo.sesion).then((r) => excluir.addAll(r.$1.map((x) => x.username)), onError: (_) {});
    }
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => NombrarPivotAsistente(sesion: repo.sesion, repo: pr, excluir: excluir),
      ),
    );
    if (ok == true && mounted) {
      Avisos(context).mostrar('Listo. Se le avisó a la persona.');
      repo.cargar(forzar: true);
    }
  }

  /// Crear un equipo con el botón flotante (Victor, 2026-12-11: volvió el FAB).
  Future<void> _crearEquipo() async {
    // Un solo equipo sin Pro (Victor, 19-12-2026).
    if (await bloqueadoPro(context, repo.sesion, FuncionPro.equipos)) return;
    if (!mounted) return;
    await SubAjustes.abrir(context, NuevoEquipoScreen(sesion: repo.sesion));
    // Recargar el repo trae también los equipos con su logo (Victor,
    // 2026-12-10: antes había una carga aparte de equipos en la pantalla).
    repo.cargar(forzar: true);
  }

  /// Acción del engranaje de la tarjeta, si esa vista tiene una pantalla de
  /// gestión (Victor, 2026-12-09). Personal y Ajustes se gestionan adentro.
  VoidCallback? _accionVista(String vista) {
    if (vista == _vAjustes) return null;
    // Personal de liga con su engranaje, como Pivots (Victor, 18-12-2026).
    if (vista == _vPersonal) return _pivot ? () => SubAjustes.abrir(context, PersonalLigaScreen(sesion: repo.sesion)) : null;
    if (vista == _vInactivxs) return _pivot ? () => _entrar('Inactivxs') : null;
    if (vista == _vCoaches) return FuncionesLiga.usaCoach(repo.sesion) || _pivot ? () => _entrar('Coaches') : null;
    if (vista == _vPivots) return () => _entrar('Pivots');
    return () => _entrar(vista);
  }

  String _tooltipAccion(String vista) => switch (vista) {
    _vInactivxs => 'Personas inactivas',
    _vCoaches => 'Gestionar equipo técnico',
    _vPivots => 'Gestionar Pivots',
    _vPersonal => 'Gestionar Personal de liga',
    _ => 'Abrir ${_tituloVista(vista)}',
  };

  /// Las vistas que se pueden invitar (Victor, 2026-12-17): cada equipo
  /// configurado, Equipo técnico y Personal de liga, solo para Pivots.
  bool _puedeInvitarVista(String vista) {
    if (!_pivot) return false;
    if (vista == _vCoaches || vista == _vPersonal) return true;
    return _esEquipo(vista) && repo.tiers.containsKey(vista);
  }

  /// El FAB de Liga (Victor, 2026-12-17): uno solo que, al tocarlo, ofrece
  /// invitar a lo que se está mirando (si se puede) y crear un equipo. Con
  /// una sola opción dice cuál es, como el "+" de Calendario.
  Widget _fabLiga() {
    final vista = _vistaActual;
    // Vista vacía que se puede invitar (Victor, 18-12-2026): el FAB se
    // expande en rojo y dice a quién invita, en lugar de botones en la tarjeta.
    final personas = repo.personas;
    if (vista != null && personas != null && _puedeInvitarVista(vista) && !_hayFiltrosVista(vista) && _personasDeVista(vista, personas).isEmpty) {
      final p = context.pivot;
      return FloatingActionButton.extended(
        backgroundColor: p.marca,
        foregroundColor: p.sobreMarca,
        onPressed: () => _invitarVista(vista),
        icon: const Icon(Symbols.person_add_rounded),
        label: Text('Invitar a ${_tituloVista(vista)}'),
      );
    }
    final acciones = <AccionMenu>[
      if (vista != null && _puedeInvitarVista(vista)) AccionMenu(Symbols.person_add_rounded, 'Invitar a ${_tituloVista(vista)}', () => _invitarVista(vista)),
      // En Pivots, también nombrar uno (Victor, 18-12-2026).
      if (vista == _vPivots && repo.sesion.tieneArea('liga')) AccionMenu(Symbols.admin_panel_settings_rounded, 'Nombrar Pivot', _nombrarPivot),
      AccionMenu(Symbols.group_add_rounded, 'Crear un equipo', _crearEquipo),
    ];
    if (acciones.length == 1) {
      final a = acciones.first;
      return FloatingActionButton.extended(onPressed: a.alTocar, icon: Icon(a.icono), label: Text(a.texto));
    }
    // El contexto del propio botón, para que el menú se arme en su lugar.
    return Builder(
      builder: (b) =>
          FloatingActionButton(tooltip: 'Invitar o crear', onPressed: () => MenuAcciones.abrir(b, acciones, abajo: 80), child: const Icon(Symbols.add_rounded)),
    );
  }

  /// Lleva a la acción de invitar que corresponde (Victor, 2026-12-17):
  /// se abre desde el FAB del selector de Liga ("Invitar a …").
  /// comparte el enlace del equipo o de Personal de liga y, en Equipo técnico,
  /// abre donde se suma a alguien que ya está en la liga (no tiene enlace).
  Future<void> _invitarVista(String vista) async {
    if (!_pivot) return;
    if (vista == _vCoaches) {
      // Directo a elegir a quién sumar (Victor, 18-12-2026).
      if (await sumarAlEquipoTecnico(context, repo.sesion) && mounted) repo.cargar(forzar: true);
      return;
    }
    if (vista == _vPersonal) {
      // Alguien de la liga o de afuera, en una hoja (Victor, 18-12-2026).
      await abrirInvitarPersonal(context, repo.sesion);
      if (mounted) repo.cargar(forzar: true);
      return;
    }
    // Registro rápido o completo, con qué es cada uno (Victor, 18-12-2026).
    var codigo = repo.codigoInvitacionEquipo(vista);
    if (codigo == null) {
      await repo.cargarCodigosInvitacion(forzar: true);
      if (!mounted) return;
      codigo = repo.codigoInvitacionEquipo(vista);
    }
    if (codigo == null) {
      Avisos(context).mostrar('No se pudo obtener el enlace de invitación de $vista. Revisa tu conexión.', error: true);
      return;
    }
    await abrirInvitarEquipo(context, nombre: vista, codigo: codigo);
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
    trailing: Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
    onTap: () => _abrir(x),
  );

  /// Áreas de cada Pivot, para filtrar la vista Pivots (Victor, 2026-12-09).
  /// La misma lista que usa Pivots y permisos (Victor, 2026-12-09); si el
  /// inicio de sesión ya la dejó cargada, se usa esa (Victor, 2026-12-10).
  Future<void> _cargarAreasPivots() async {
    final clave = EquipoScreen._claveSesion(repo.sesion);
    final cache = EquipoScreen._cacheAreas;
    if (cache != null && cache.clave == clave) {
      _areasPorPivot = cache.areas;
      _pivotsPrincipales = cache.principales;
      return;
    }
    await EquipoScreen._precargarAreas(repo.sesion);
    if (!mounted) return;
    final nuevo = EquipoScreen._cacheAreas;
    if (nuevo == null || nuevo.clave != clave) return;
    setState(() {
      _areasPorPivot = nuevo.areas;
      _pivotsPrincipales = nuevo.principales;
    });
  }

  /// Ícono junto al título de cada sección (Victor, 2026-12-06).
  IconData _iconoTitulo(String titulo) => switch (titulo) {
    _vInactivxs || 'Inactivxs' => Symbols.bedtime_rounded,
    _vCoaches || 'Coaches' => Symbols.badge_rounded,
    _vPivots || 'Pivots' => Symbols.shield_person_rounded,
    // Credencial: quien trabaja para la liga (Victor, 2026-12-07).
    _vPersonal || 'Personal' => Symbols.id_card_rounded,
    _ => Symbols.groups_rounded,
  };

  Widget _encabezado(PivotPaleta p, String titulo, int n) {
    // El título fijo flota en un pill (Victor, 2026-12-11: sin franjas).
    final contenido = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: PillFlotante(
          alto: 34,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                titulo,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.4, color: p.textoSecundario),
              ),
              const SizedBox(width: 6),
              Text('$n', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
            ],
          ),
        ),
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
      // Escribir por WhatsApp: solo con Pro (Victor, 19-12-2026).
      whatsapp: whatsapp == null
          ? null
          : () => esPro(repo.sesion) ? abrirEnlace(context, whatsapp) : abrirCandadoPro(context, FuncionPro.whatsapp, sesion: repo.sesion),
    );
  }

  /// Archivar desde la lista de Inactivxs (el servidor lo impide con reservas
  /// activas o cuotas pendientes y explica por qué).
  Future<void> _archivar(Integrante x) async {
    final m = Avisos(context);
    final si = await mostrarDialogo<bool>(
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
    m.mostrar('${x.nombreMostrar} quedó archivadx');
    try {
      await repo.archivar(x);
    } catch (e) {
      m.mostrar(e.toString(), error: true);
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
    AccesoLiga.inventario => Symbols.inventory_2_rounded,
    AccesoLiga.tuEquipamiento => Symbols.straighten_rounded,
    AccesoLiga.emergencia => Symbols.build_circle_rounded,
    AccesoLiga.finanzas => Symbols.account_balance_wallet_rounded,
    AccesoLiga.misPagos => Symbols.receipt_long_rounded,
    AccesoLiga.tareas => Symbols.task_alt_rounded,
    AccesoLiga.cursos => Symbols.school_rounded,
    AccesoLiga.progreso => Symbols.trending_up_rounded,
    AccesoLiga.reglasLiga => Symbols.rule_rounded,
    AccesoLiga.reglamento => Symbols.menu_book_rounded,
    AccesoLiga.ajustes => Symbols.settings_rounded,
    AccesoLiga.ajustesLiga => Symbols.settings_rounded,
    AccesoLiga.pivots => Symbols.admin_panel_settings_rounded,
    AccesoLiga.archivadas => Symbols.archive_rounded,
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

  /// Reglas de la liga para el buscador global (Victor, 2026-12-09). El id es
  /// el de la tarjeta de `ReglasLigaScreen`.
  static const _entradasReglas = <EntradaAjuste>[
    EntradaAjuste(
      'cuota',
      'Cuota mensual, fecha límite y recargo',
      'Reglas de la liga',
      'cobro cobros pagar pago pagos mensualidad vence vencimiento fecha límite recargo multa mora gracia atraso',
    ),
    EntradaAjuste('clases', 'Clases sueltas y reservas', 'Reglas de la liga', 'cobro cobros pago reservar clases sueltas cierre sin aprobar cupón cancelar'),
    EntradaAjuste(
      'premios',
      'Recompensas',
      'Reglas de la liga',
      'premio recompensa recompensas punto extra clase gratis saldo a favor racha pronto pago asistencia tareas',
    ),
    EntradaAjuste('puntos', 'Puntos por asistencia', 'Reglas de la liga', 'puntos a tiempo tarde asistencia'),
    EntradaAjuste('equipos', 'Cómo se sube o baja de equipo', 'Reglas de la liga', 'equipos ascenso descenso subir bajar requisitos gracia'),
    EntradaAjuste('ausencias', 'Ausencias, estados y excepciones', 'Reglas de la liga', 'ausencia estado lesión viaje enfermedad excepción no paga mes'),
    EntradaAjuste('deuda', 'Si alguien debe', 'Reglas de la liga', 'cobro cobros deuda debe bloqueo aviso pagar comprobante'),
    EntradaAjuste('sinCobro', 'Descuentos o periodos sin cobro', 'Reglas de la liga', 'sin cobro gratis vacaciones descuento periodo fechas cuota'),
    EntradaAjuste('cupon', 'Clase gratis de bienvenida', 'Reglas de la liga', 'cupón primera clase gratis nueva persona cancelar'),
    EntradaAjuste('racha', 'Racha de asistencia', 'Reglas de la liga', 'racha asistencias seguidas puntos extra'),
    EntradaAjuste('tolerancia', 'Llegadas tarde', 'Reglas de la liga', 'tarde minutos tolerancia llegar atraso'),
    EntradaAjuste('rectificaciones', 'Corregir una asistencia', 'Reglas de la liga', 'rectificación corregir asistencia mal tomada días revisar'),
    EntradaAjuste('minimo', 'Pocas personas en un evento', 'Reglas de la liga', 'cancelar mínimo personas evento'),
    EntradaAjuste('privacidad', 'Quién ve los puntos de otras personas', 'Reglas de la liga', 'ranking puntos privacidad ocultar ver'),
    EntradaAjuste('tecnico', 'Equipo técnico y entrenamientos', 'Reglas de la liga', 'coach entrenador equipo técnico pago entrenamientos'),
    EntradaAjuste('cuentas', 'Cuentas de la liga y transparencia', 'Reglas de la liga', 'cuentas finanzas transparencia movimientos cierre año'),
  ];

  /// Entradas del buscador para las filas de Ajustes de la liga (Victor,
  /// 2026-12-09): reutiliza `EntradaAjuste` y `buscarAjustes`.
  List<EntradaAjuste> get _entradasAjustesLiga => [
    const EntradaAjuste('comunidad', 'Comunidad', 'Ajustes de la liga', 'grupos redes canales whatsapp signal telegram instagram correo enlaces avisos'),
    if (_inventarioVisible)
      const EntradaAjuste('inventario', 'Inventario', 'Ajustes de la liga', 'equipamiento préstamos patines protecciones material tallas'),
    if (_conFinanzas) const EntradaAjuste('tesoreria', 'Finanzas', 'Ajustes de la liga', 'dinero cuentas caja banco saldo plata cuotas cobros movimientos'),
    const EntradaAjuste('reglas', 'Reglas', 'Ajustes de la liga', 'cuota puntos equipos premios ausencias reglas de la liga'),
    if (_pivot) ...entradasLiga.where((e) => const {'salud', 'logo', 'nombre', 'directorio', 'pais', 'ciudad', 'zona', 'moneda'}.contains(e.id)),
  ];

  static IconData _iconoAjuste(String id) => switch (id) {
    'comunidad' => Symbols.forum_rounded,
    'inventario' => Symbols.inventory_2_rounded,
    'tesoreria' || 'finanzas' => Symbols.account_balance_wallet_rounded,
    'reglas' => Symbols.rule_rounded,
    'salud' => Symbols.health_and_safety_rounded,
    'logo' => Symbols.image_rounded,
    'nombre' => Symbols.badge_rounded,
    'directorio' => Symbols.travel_explore_rounded,
    'pais' => Symbols.flag_rounded,
    'ciudad' => Symbols.location_city_rounded,
    'zona' => Symbols.schedule_rounded,
    'moneda' => Symbols.payments_rounded,
    _ => Symbols.tune_rounded,
  };

  /// Reglas que coinciden: las de la liga y las de cada equipo (Victor,
  /// 2026-12-09). Al tocar una se abre Reglas de la liga con `resaltar`.
  List<_ResultadoRegla> _buscarReglas(String q) {
    final n = BuscadorEquipo.normalizar(q);
    if (n.isEmpty) return const [];
    final palabras = n.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    bool coincide(String t) {
      final x = BuscadorEquipo.normalizar(t);
      return palabras.every(x.contains);
    }

    final res = <_ResultadoRegla>[
      for (final e in buscarAjustes(
        q,
        entradas: [
          for (final e in _entradasReglas)
            if (_pivot || !const {'cupon', 'minimo', 'tecnico', 'cuentas'}.contains(e.id)) e,
        ],
      ))
        (clave: e.id, titulo: e.titulo, ruta: 'Reglas de la liga', equipo: null),
    ];
    if (repo.tiers.isNotEmpty && _pivot) {
      final deEquipos = ReglasDeEquipo.entradasBusqueda(repo.tiers.values.toList(), ConfigLiga.de(repo.sesion), conFinanzas: _conFinanzas);
      for (final e in deEquipos) {
        // `palabras` son las de búsqueda; `texto` es lo que se ve (Victor, 2026-12-17).
        if (!coincide('${e.equipo} ${e.titulo} ${e.texto} ${e.palabras} ${e.clave}')) continue;
        res.add((clave: e.clave, titulo: e.titulo, ruta: 'Reglas de ${e.equipo}', equipo: e.equipo));
      }
    }
    return res;
  }

  void _abrirRegla(_ResultadoRegla r) {
    _focoBusqueda.unfocus();
    SubAjustes.abrir<void>(context, ReglasLigaScreen(sesion: repo.sesion, equipo: r.equipo, resaltar: r.clave));
  }

  void _abrirAjusteLiga(EntradaAjuste e) {
    _focoBusqueda.unfocus();
    final s = repo.sesion;
    switch (e.id) {
      case 'comunidad':
        _abrirAtajo(PestanaLiga.redes);
      case 'inventario':
        _abrirAtajo(PestanaLiga.inventario);
      case 'tesoreria' || 'finanzas':
        _abrirAtajo(PestanaLiga.finanzas);
      case 'reglas':
        SubAjustes.abrir<void>(context, ReglasLigaScreen(sesion: s));
      case 'salud':
        SubAjustes.abrir<void>(context, SaludLigaScreen(config: ConfigLiga.de(s)));
      case 'logo':
        unawaited(_elegirLogo(ConfigLiga.de(s)));
      case 'nombre':
        unawaited(_elegirNombre(ConfigLiga.de(s)));
      case 'directorio':
        SubAjustes.abrir<void>(context, DirectorioLigasScreen(sesion: s));
      case 'pais':
        unawaited(_editarPais(ConfigLiga.de(s)));
      case 'ciudad':
        unawaited(_editarCiudad(ConfigLiga.de(s)));
      case 'zona':
        elegirZonaLiga(context, ConfigLiga.de(s));
      case 'moneda':
        elegirMonedaLiga(context, ConfigLiga.de(s));
    }
  }

  /// Resultados agrupados (Victor, 2026-12-03): Cumpleaños, Personas, Reglas,
  /// Ajustes, Canales y Accesos, cada grupo con su encabezado.
  Widget _resultados(BuildContext context, PivotPaleta p, List<Integrante> personas) {
    final hoy = Fechas.hoy();
    final s = repo.sesion;
    final comunidad = ComunidadRepo.de(s);
    final res = BuscadorLiga.buscar(
      _busqueda.text,
      personas,
      canales: [for (final e in comunidad.enlaces) CanalLiga(red: e.red, nombre: e.nombre, url: e.url)],
      permisos: PermisosBuscador(finanzas: _conFinanzas, pivot: _pivot, inventario: _inventarioVisible, reglamento: FuncionesLiga.reglamento(repo.sesion)),
      favoritos: repo.favoritos,
      yo: s.nombre,
      hoy: hoy,
    );
    final reglas = _buscarReglas(_busqueda.text);
    final ajustes = buscarAjustes(_busqueda.text, entradas: _entradasAjustesLiga);
    if (res.vacio && reglas.isEmpty && ajustes.isEmpty) {
      return ListView(
        key: const ValueKey('sin-resultados'),
        // La barra de vidrio está encima del cuerpo: el texto empieza debajo de ella (QA 2026-11-18).
        padding: EdgeInsets.fromLTRB(32, 32 + MediaQuery.paddingOf(context).top, 32, 32),
        children: [
          Icon(Symbols.search_off_rounded, size: 40, color: p.textoSecundario),
          const SizedBox(height: 12),
          Text(
            'No hay resultados con esos filtros',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.texto),
          ),
          const SizedBox(height: 12),
          // Sin resultados en la búsqueda: quitar la búsqueda (Victor, 2026-12-17).
          Center(
            child: OutlinedButton(onPressed: _cerrarBusqueda, child: const Text('Quitar búsqueda')),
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
      if (reglas.isNotEmpty) ...[
        _tituloGrupo(p, 'Reglas', reglas.length),
        for (final r in reglas)
          ListTile(
            key: ValueKey('regla-${r.equipo ?? 'liga'}-${r.clave}-${r.titulo}'),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: Icon(Symbols.rule_rounded, color: p.marcaTexto),
            title: Text(
              r.titulo,
              style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
            ),
            subtitle: Text(r.ruta, style: TextStyle(color: p.textoSecundario)),
            trailing: Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
            onTap: () => _abrirRegla(r),
          ),
      ],
      if (ajustes.isNotEmpty) ...[
        _tituloGrupo(p, 'Ajustes', ajustes.length),
        for (final e in ajustes)
          ListTile(
            key: ValueKey('ajuste-${e.id}-${e.titulo}'),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: Icon(_iconoAjuste(e.id), color: p.marcaTexto),
            title: Text(
              e.titulo,
              style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
            ),
            subtitle: Text(e.ruta, style: TextStyle(color: p.textoSecundario)),
            trailing: Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
            onTap: () => _abrirAjusteLiga(e),
          ),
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
            trailing: Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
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
/// Pivots, Personal de liga) o Ajustes de la liga.
typedef _OpcionVista = ({String clave, String titulo, String logo, IconData icono, bool equipo});

/// Una regla encontrada por el buscador de Liga (Victor, 2026-12-09):
/// `equipo` null = regla de la liga.
typedef _ResultadoRegla = ({String clave, String titulo, String ruta, String? equipo});

/// Lo que la vista Ajustes de la liga muestra sin entrar (Victor, 2026-12-10):
/// cantidad de enlaces de Comunidad y total de Finanzas. Va por sesión.
typedef _CacheAtajos = ({String clave, int enlaces, num? total});

/// Áreas y pivots principales para la vista Pivots (Victor, 2026-12-10).
typedef _CacheAreas = ({String clave, Map<String, List<String>> areas, Set<String> principales});

class _Encabezado extends SliverPersistentHeaderDelegate {
  _Encabezado(this.hijo);
  final Widget hijo;

  static const alto = 42.0;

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
                          child: Icon(Symbols.notifications_off_rounded, size: 16, color: pal.textoSecundario),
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
                icon: Icon(Symbols.emergency_rounded, color: pal.marcaTexto),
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
                icon: Icon(Symbols.archive_rounded, color: pal.textoSecundario),
              ),
            // Flecha en todas las filas, como en Equipo técnico: se toca para
            // ver la ficha (Victor, 18-12-2026).
            Icon(Symbols.chevron_right_rounded, color: pal.textoSecundario),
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

/// Filtros de la vista (Victor, 2026-12-09): roles en un equipo, áreas en
/// Pivots y funciones en Personal de liga. Es una hoja de opciones, sin
/// teclado.
class _HojaFiltros extends StatefulWidget {
  const _HojaFiltros({required this.titulo, required this.opciones, required this.seleccionadas, required this.alAlternar, required this.alLimpiar});
  final String titulo;
  final List<(String, String)> opciones;
  final Set<String> seleccionadas;
  final void Function(String clave) alAlternar;
  final VoidCallback alLimpiar;

  @override
  State<_HojaFiltros> createState() => _HojaFiltrosState();
}

class _HojaFiltrosState extends State<_HojaFiltros> {
  late final Set<String> _sel = {...widget.seleccionadas};

  @override
  Widget build(BuildContext context) {
    return HojaFiltros(
      hayFiltros: _sel.isNotEmpty,
      alQuitar: () {
        setState(_sel.clear);
        widget.alLimpiar();
      },
      alListo: () => Navigator.of(context).pop(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TituloFiltro(widget.titulo),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ChipsFiltro(
              children: [
                for (final (clave, etiqueta) in widget.opciones)
                  ChipFiltro(
                    texto: etiqueta,
                    elegido: _sel.contains(clave),
                    alTocar: (_) {
                      setState(() => _sel.contains(clave) ? _sel.remove(clave) : _sel.add(clave));
                      widget.alAlternar(clave);
                    },
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}
