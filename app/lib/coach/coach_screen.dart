import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderSliver, ScrollDirection;

import '../core/banner_ayuda.dart';
import '../core/barra_superior.dart';
import '../core/desplegable.dart';

import 'package:material_symbols_icons/symbols.dart';
import 'package:flutter/services.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../ajustes/componentes.dart';
import '../core/api.dart';
import '../core/campo_busqueda.dart';
import '../core/esqueleto.dart';
import '../core/encabezado_seccion.dart' show TarjetaCrear, BotonCrear;
import '../core/fechas.dart';
import '../core/onda_avance.dart';
import '../core/tema.dart';
import '../core/tour.dart';
import '../core/vidrio.dart';
import '../eventos/eventos_repo.dart';
import '../eventos/modelos.dart';
import '../eventos/widgets_comunes.dart';
import '../eventos/detalle_screen.dart' show DetalleScreen;
import 'por_evaluar.dart';
import 'nueva_evaluacion.dart';
import 'historial_filtrable.dart';
import 'tus_ingresos.dart' show TusIngresosTarjeta;
import 'mi_progreso_piezas.dart';
import 'armar_plan_screen.dart';
import '../core/atajos_color.dart';
import 'prueba_en_vivo.dart';
import 'selector_personas.dart';
import '../equipo/funciones_tecnicas.dart';
import '../equipo/habilidades_screen.dart';
// Roles de la persona para Evaluar y el Resumen por rol (Victor, 2026-12-09).
import '../equipo/equipo_repo.dart';
// Estadísticas en Progreso › Resumen (Victor, 2026-12-09).
import 'estadisticas_bloque.dart';
import '../ajustes/herramientas_liga.dart';
import '../sesion/sesion.dart';
import '../core/movimiento.dart';
import '../core/hoja_vidrio.dart';
import '../core/filtros.dart';
import '../core/grupo_conectado.dart';
import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/asistente.dart';
import '../core/espacio_barra.dart' show RutaPivot, aireAbajo;
import '../core/fondo_pivot.dart';
import '../core/toast.dart';

/// Coach (Victor, 2026-11-16; rediseño 2026-11-19): portada con atajos
/// (en Ajustes → Herramientas de la liga), ficha deportiva, plan y evaluación
/// de cada evento. Las habilidades y "Marcar habilidades" están en
/// `equipo/habilidades_screen.dart`. Sin datos de salud: solo el estado que
/// ve el equipo.

BarraPivot barraCoach(String titulo, {List<Widget>? acciones, PreferredSizeWidget? abajo}) => BarraPivot(
  title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
  actions: acciones,
  bottom: abajo,
);

/// Para quién es un plan: '' toda la liga, 'nivel:x' un nivel, 'personas:a,b'
/// personas puntuales (2026-11-27) o un equipo (planes por nivel, Victor 2026-11-26).
String paraPlan(String equipo) {
  if (equipo.isEmpty) return 'Toda la liga';
  if (equipo.startsWith('personas:')) {
    final l = equipo.substring(9).split(',').where((x) => x.isNotEmpty).toList();
    return l.length <= 2 ? l.join(' y ') : '${l.length} personas';
  }
  if (equipo.startsWith('nivel:')) return nivelesCoach[equipo.substring(6)] ?? equipo.substring(6);
  return equipo;
}

String errorCoach(Object e) => e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.';

// ─── Coach (Ajustes → Herramientas de la liga) ────────────────────────────

/// Portada de Coach (rediseño de Victor, 2026-11-19): atajos a la vista y
/// nada más. Las fichas y "Marcar habilidades" viven en Equipo; los cursos
/// y la evaluación de cada entrenamiento, en el Calendario. Se quitó el
/// Cronograma (para eso está el Calendario).
/// Entrenamiento (Victor, 2026-11-26): el lugar del coach. Arriba el próximo
/// entrenamiento con su plan, después lo pendiente, los planes y las
/// herramientas con nombres claros. Sin cursos (viven en Cursos) ni "Ajustes
/// de coach". Es la pestaña Entrenamiento de la bandeja ([embebida]) y lo que
/// abre Liga → Coaches para quien es coach.
/// Contenidos de Progreso: qué desplegable está abierto. Siempre hay uno
/// (Habilidades al empezar) y al abrir otro se cierra el anterior (Victor, 2026-12-05).
final contenidosAbierto = ValueNotifier<String>('habilidades');

const infoHabilidades = (
  '¿Qué son las habilidades?',
  'La lista de lo que se aprende en la liga, ordenada en grupos y niveles. Cada persona va logrando habilidades y así sube de nivel.\n\n'
      'Se arman en grupos dentro de cada nivel. El equipo técnico marca cuáles logra cada persona desde Evaluar, y cada persona ve en Mi progreso cuánto le falta para completar su nivel.',
);

const infoPruebas = (
  '¿Qué es una prueba?',
  'Una medición que se repite para ver el progreso: tiempos, vueltas, repeticiones o lo que quieras medir.\n\n'
      'La creas con su unidad (segundos, vueltas) y eliges quiénes participan. En un entrenamiento la empiezas y anotas la marca de cada persona. Cada persona ve sus marcas y cómo mejora en Mi progreso.',
);

const infoPlanes = (
  '¿Qué son los planes de entrenamiento?',
  'El plan de cada entrenamiento: qué se va a trabajar, con ejercicios y tiempos. El equipo técnico lo arma y todo el equipo lo puede consultar antes de ir.',
);

/// Alto de la fila de pills de Progreso: el de la barra común de arriba
/// (Victor, 2026-12-16).
const altoPillsProgreso = PillFlotante.altoBase;

/// Aire entre la barra de pills y el comienzo del contenido de cada pestaña
/// (Victor, 2026-12-16): el mismo `aireBajoBarra` de todas las pantallas.
const aireBajoPillsProgreso = aireBajoBarra;

/// De arriba de la pantalla al borde de abajo de la barra de vidrio de
/// Progreso: barra de estado, margen, pills y margen, como `BarraPivot`
/// (Victor, 2026-12-16). El contenido pasa por detrás y se desenfoca en ella.
double bordeBarraPills(BuildContext context) => MediaQuery.paddingOf(context).top + margenVerticalBarra + altoPillsProgreso + margenVerticalBarra;

/// De arriba de la pantalla al comienzo del contenido de Progreso: la barra
/// más el aire de abajo (Victor, 2026-12-10). Es lo que se aparta cada
/// pestaña para no quedar pegada a las pills.
double arribaContenidoProgreso(BuildContext context) => bordeBarraPills(context) + aireBajoPillsProgreso;

/// Alto de la tarjeta del encabezado de una sección de Contenidos (Victor,
/// 2026-12-10), como las de `SeccionDesplegable`.
const altoTarjetaContenidos = 48.0;

/// Aire entre el encabezado de una sección de Contenidos abierta y su
/// contenido (Victor, 2026-12-10): el relleno de abajo de `SeccionDesplegable`.
const aireContenidoContenidos = 10.0;

/// Lo que ocupa arriba de su contenido un encabezado de Contenidos abierto y
/// fijo: la tarjeta con el título y el contador más su aire (Victor,
/// 2026-12-11). Es el alto real que reserva la máscara.
const altoEncabezadoContenidos = altoTarjetaContenidos + aireContenidoContenidos;

/// Una sección desplegable de Progreso › Contenidos (Victor, 2026-12-10): su
/// encabezado queda fijo arriba mientras el contenido pasa por debajo, y los
/// de las secciones de más abajo se fijan al llegar, así se cambia de sección
/// sin volver arriba.
///
/// El contenido se arma afuera del encabezado (a diferencia de
/// `SeccionDesplegable`, que lo lleva adentro) porque el encabezado va en un
/// sliver fijo. La tarjeta es la misma de `SeccionDesplegable`.
class SeccionContenidos {
  const SeccionContenidos({required this.id, required this.titulo, required this.hijo, this.cantidad, this.info, this.clave, this.sliver});

  /// El contenido como sliver, con sus propios encabezados fijos (Habilidades,
  /// Victor, 2026-12-10). [arriba] es lo que ocupan los encabezados fijos de
  /// Contenidos. Si es null se usa [hijo].
  final Widget Function(double arriba)? sliver;

  /// Clave del grupo: 'habilidades', 'pruebas', 'planes' o 'cursos'.
  final String id;
  final String titulo;
  final Widget hijo;
  final int? cantidad;

  /// Explicación del botón (i), como en `SeccionDesplegable`.
  final (String, String)? info;

  /// Clave del tour, si la sección se enseña en el recorrido de Progreso.
  final GlobalKey? clave;
}

/// Encabezado fijo de una sección de Contenidos (Victor, 2026-12-10). Usa
/// `SeccionDesplegable` para la tarjeta (mismos colores, radios, ayuda y
/// animaciones) y deja el contenido afuera, en un sliver aparte, para poder
/// fijarlo arriba mientras el contenido pasa por debajo. El de la sección
/// abierta queda en el borde de abajo de la barra de vidrio y los de las
/// secciones de más abajo se apilan debajo al llegar.
class _EncabezadoFijo extends SliverPersistentHeaderDelegate {
  _EncabezadoFijo({required this.seccion, required this.claveVista});

  final SeccionContenidos seccion;

  /// El bloque del encabezado completo, para dejarlo a la vista al abrir.
  final GlobalKey claveVista;

  static const _altoTarjeta = altoTarjetaContenidos;

  /// El aire que hay bajo la tarjeta (título y contador) es el mismo con la
  /// sección abierta o cerrada: es el alto real de la cabecera y la máscara
  /// tiene que cortar en su borde inferior (Victor, 2026-12-11).
  double get _abajo => aireContenidoContenidos;

  @override
  double get minExtent => _altoTarjeta + _abajo;

  @override
  double get maxExtent => _altoTarjeta + _abajo;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final tarjeta = SeccionDesplegable(
      grupo: contenidosAbierto,
      id: seccion.id,
      titulo: seccion.titulo,
      cantidad: seccion.cantidad,
      info: seccion.info,
      cerrable: true,
      // Solo el encabezado: el contenido va en su propio sliver (Victor,
      // 2026-12-10).
      hijo: const SizedBox.shrink(),
    );
    return Column(
      key: claveVista,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Máscara (Victor, 2026-12-11 tarde): con el encabezado fijo, lo que
        // pasa por detrás no asoma entre las tarjetas ni se corta de golpe.
        MascaraFija(
          // Siempre: la copia del fondo es igual al fondo, así que no se nota
          // cuando no hay nada detrás (antes no se activaba al quedar fijo debajo
          // de otro fijo y asomaba el contenido).
          activo: true,
          // Sin desvanecido (Victor, 2026-12-17): lo que pasa por detrás se
          // veía asomar en el aire debajo de la tarjeta; la máscara tapa todo
          // el alto del encabezado (tarjeta y aire), igual que `SeccionesFijas`.
          fundido: 0,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SizedBox(
              height: _altoTarjeta + _abajo,
              // La tarjeta de `SeccionDesplegable` mide 58 cerrada y 66 abierta
              // (su relleno de abajo); acá se muestra solo la parte de arriba y
              // el resto queda en el relleno transparente (Victor, 2026-12-10).
              child: OverflowBox(
                alignment: Alignment.topCenter,
                minHeight: 0,
                maxHeight: double.infinity,
                child: seccion.clave == null ? tarjeta : KeyedSubtree(key: seccion.clave, child: tarjeta),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  bool shouldRebuild(_EncabezadoFijo old) => true;
}

/// Igual que un `ValueListenableBuilder`, pero el cambio se aplica en el
/// cuadro siguiente (Victor, 2026-12-17): el botón flotante de Habilidades se
/// apaga al desmontarse esa sección y, si se reconstruye en ese mismo momento,
/// Flutter se queja porque el árbol todavía está bloqueado.
class _EscuchaDespues<T> extends StatefulWidget {
  const _EscuchaDespues({required this.valor, required this.builder});
  final ValueListenable<T> valor;
  final Widget Function(BuildContext context, T valor) builder;

  @override
  State<_EscuchaDespues<T>> createState() => _EscuchaDespuesState<T>();
}

class _EscuchaDespuesState<T> extends State<_EscuchaDespues<T>> {
  late T _valor;
  bool _pendiente = false;

  @override
  void initState() {
    super.initState();
    _valor = widget.valor.value;
    widget.valor.addListener(_alCambiar);
  }

  @override
  void didUpdateWidget(_EscuchaDespues<T> viejo) {
    super.didUpdateWidget(viejo);
    if (viejo.valor == widget.valor) return;
    viejo.valor.removeListener(_alCambiar);
    widget.valor.addListener(_alCambiar);
    _valor = widget.valor.value;
  }

  void _alCambiar() {
    if (_pendiente) return;
    _pendiente = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pendiente = false;
      if (!mounted) return;
      final nuevo = widget.valor.value;
      if (nuevo == _valor) return;
      setState(() => _valor = nuevo);
    });
  }

  @override
  void dispose() {
    widget.valor.removeListener(_alCambiar);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _valor);
}

class CoachScreen extends StatefulWidget {
  const CoachScreen({
    super.key,
    required this.sesion,
    required this.eventos,
    this.embebida = false,
    this.atajosExtra = const [],
    this.encabezado,
    this.despuesDelProximo,
    this.herramienta,
    this.pestanas = false,
    this.contenidosExtra = const [],
    this.contenidosArriba = const [],
    this.miProgreso,
    this.enfoque,
  });

  /// Lo que va primero en «Contenidos» (Reglamento).
  final List<Widget> contenidosArriba;

  /// Pestaña Mi progreso completa (la ficha de la persona). Con ella, los
  /// próximos entrenamientos van en Contenidos.
  final Widget? miProgreso;

  /// Texto «Para enfocarte: …» de la tarjeta número i de próximos
  /// entrenamientos (según tus evaluaciones). Null: sin sugerencia.
  final String? Function(int indice)? enfoque;

  /// Progreso con 3 pestañas (Victor, 2026-12-04): «Resumen», «Evaluar» y
  /// «Contenidos». El [TabController] lo pone la pantalla de afuera
  /// (`DefaultTabController`) y las pills de arriba solo cambian la vista
  /// visible (Victor, 2026-12-09).
  final bool pestanas;

  /// Lo que va además en «Contenidos» (Cursos), con su propio encabezado
  /// fijo al scrollear (Victor, 2026-12-10).
  final List<SeccionContenidos> contenidosExtra;

  /// Atajos que van primero en la grilla (Mi progreso y Cursos, desde Entreno).
  final List<AtajoColor> atajosExtra;

  /// Entreno (mockup B, 2026-11-27): arriba va Mi progreso en lugar de la
  /// grilla, Cursos después del próximo entrenamiento, y las herramientas se
  /// abren desde los íconos de la barra de Entreno ([herramienta]:
  /// 'habilidades' | 'pruebas' | 'entrenadorxs' | 'notificaciones').
  final Widget? encabezado;
  final Widget? despuesDelProximo;
  final ValueNotifier<String?>? herramienta;
  final Sesion sesion;
  final EventosRepo eventos;
  final bool embebida;
  @override
  State<CoachScreen> createState() => _CoachScreenState();
}

class _CoachScreenState extends State<CoachScreen> with TickerProviderStateMixin {
  /// Animación del acomodo de Contenidos (Victor, 2026-12-17).
  late final _acomodo = AcomodoScroll(this);
  Map<String, dynamic>? _d;

  /// Todas las pruebas, también las individuales (QA 2026-12-03: `getCoach`
  /// no las trae y la portada decía que no había ninguna).
  List<Map<String, dynamic>>? _pruebasL;
  String? _error_;
  Sesion get s => widget.sesion;
  bool get _pivot => s.esAdmin && s.adminToken != null;

  @override
  void initState() {
    super.initState();
    NivelesCoach.activar(s);
    _PruebasCoachState._activar(s);
    _cargar();
    widget.eventos.cargar();
    widget.herramienta?.addListener(_abrirHerramienta);
    // Al abrir otra sección de Contenidos, la deja a la vista (Victor,
    // 2026-12-10).
    contenidosAbierto.addListener(_acomodarContenidos);
  }

  @override
  void dispose() {
    widget.herramienta?.removeListener(_abrirHerramienta);
    contenidosAbierto.removeListener(_acomodarContenidos);
    _acomodo.dispose();
    _buscaPersonas.dispose();
    super.dispose();
  }

  /// Encabezado de cada sección de Contenidos, para dejarlo a la vista cuando
  /// se abre (Victor, 2026-12-10).
  final _clavesSeccion = <String, GlobalKey>{};

  GlobalKey _claveSeccion(String id) => _clavesSeccion.putIfAbsent(id, () => GlobalKey(debugLabel: 'contenido-$id'));

  /// Índice de la sección abierta en Contenidos. Lo actualiza `_contenidos`
  /// al armar la lista y lo usa el acomodo para contar los encabezados fijos
  /// de arriba (Victor, 2026-12-16).
  int _indiceAbierto = -1;

  /// Última sección abierta de Contenidos. Al cerrar, el contenido se queda en
  /// el mismo lugar de la lista mientras se pliega; las secciones de abajo
  /// vuelven a la lista después del contenido, no encima (Victor, 2026-12-17).
  int _anclaContenidos = -1;

  /// Alto real de lo que ocupa cada sección de Contenidos, medido aunque se
  /// esté abriendo o cerrando. Sirve para saber hasta dónde va a poder moverse
  /// la lista cuando el contenido nuevo termine de abrirse (Victor, 2026-12-17).
  final _altosContenido = <String, double>{};

  /// Si el contenido de la sección abierta entra en la pantalla, las de abajo
  /// van pegadas después y no fijas sobre la barra (Victor, 18-12-2026: con
  /// poco contenido quedaba mucho espacio vacío). Se decide al abrir, con el
  /// alto medido la vez anterior, para que no cambie mientras se ve.
  String? _decididaPara;
  bool _abajoEnLista = false;

  /// Cajas del contenido (caja normal y sliver de Habilidades) para saber
  /// cuánto ocupan ahora mismo y calcular el final de la lista (Victor,
  /// 2026-12-17).
  final _kCajaContenido = GlobalKey(debugLabel: 'caja-contenido');
  final _kSliverContenido = GlobalKey(debugLabel: 'sliver-contenido');

  /// Último lugar de la caja de contenido cuando la sección abierta era de
  /// las normales. Si se abre una de Habilidades, la caja que sale se dibuja
  /// en su lugar (Victor, 2026-12-17).
  double _posicionCaja = 0;

  /// Al cambiar de sección en Contenidos, la vista se acomoda para que el
  /// encabezado recién abierto quede debajo de los encabezados fijos de arriba
  /// y su contenido se vea (Victor, 2026-12-10; 2026-12-16). Se usa la posición
  /// real del encabezado en la lista: `ensureVisible` con encabezados fijos no
  /// vuelve para atrás.
  void _acomodarContenidos() {
    final abierta = contenidosAbierto.value;
    if (abierta.isEmpty) return;
    // La clave se crea ahora aunque la sección nunca se haya abierto: si
    // venía de la barra de abajo, todavía no tenía encabezado en la lista y
    // `_acomodarContenidos` no la encontraba (Victor, 2026-12-17).
    final clave = _claveSeccion(abierta);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = clave.currentContext;
      final ro = c?.findRenderObject();
      if (c == null || ro is! RenderBox || !ro.hasSize) return;
      final encabezado = ro.parent;
      final scroll = Scrollable.maybeOf(c);
      if (encabezado is! RenderSliver || scroll == null) return;
      final pos = scroll.position;
      // Dónde empieza la sección dentro de la lista, aunque su encabezado
      // esté fijo arriba.
      // Menos el espacio fijo de la barra de pills, que queda arriba, y los
      // encabezados de las secciones de arriba, que quedan fijos y apilados
      // (Victor, 2026-12-16).
      final i = _indiceAbierto;
      final altoArriba = i < 0 ? 0.0 : i * altoEncabezadoContenidos;
      // Mientras se cambia de sección, el contenido que sale se sigue
      // plegando y el nuevo recién empieza: se calcula el final de la lista
      // con el alto real de la sección nueva, para no animar hacia un destino
      // que después se pasa del tope (Victor, 2026-12-17).
      final altoNuevo = _altosContenido[abierta];
      var maxFinal = pos.maxScrollExtent;
      if (altoNuevo != null) {
        var altoActual = 0.0;
        final caja = _kCajaContenido.currentContext?.findRenderObject();
        if (caja is RenderSliver) altoActual += caja.geometry?.scrollExtent ?? 0;
        final sliver = _kSliverContenido.currentContext?.findRenderObject();
        if (sliver is RenderSliver) altoActual += sliver.geometry?.scrollExtent ?? 0;
        maxFinal = (pos.maxScrollExtent + altoNuevo - altoActual).clamp(pos.minScrollExtent, double.infinity).toDouble();
      }
      final destino = (encabezado.constraints.precedingScrollExtent - bordeBarraPills(c) - altoArriba).clamp(pos.minScrollExtent, maxFinal).toDouble();
      if ((destino - pos.pixels).abs() < 1) return;
      _acomodo.ir(pos, destino);
    });
  }

  /// Si la persona mueve el scroll, se suelta el acomodo de Contenidos
  /// (Victor, 2026-12-17).
  bool _alScrollContenidos(ScrollNotification nota) {
    if (nota.depth != 0) return false;
    if ((nota is ScrollStartNotification && nota.dragDetails != null) || (nota is UserScrollNotification && nota.direction != ScrollDirection.idle)) {
      _acomodo.cancelar();
    }
    return false;
  }

  void _abrirHerramienta() {
    final h = widget.herramienta?.value;
    if (h == null) return;
    widget.herramienta!.value = null;
    switch (h) {
      case 'habilidades':
        _abrir(HabilidadesEquipoScreen(sesion: s, lista: true));
      case 'pruebas':
        _abrir(PruebasCoachScreen(sesion: s, jugadorxs: _jugadorxs));
      case 'entrenadorxs':
        _abrir(CoachesScreen(sesion: s));
    }
  }

  Future<void> _cargar() async {
    try {
      final pruebas = s.api.post('coachPruebas', {'accion': 'listar'}).then<Map<String, dynamic>?>((x) => x, onError: (_) => null);
      final r = await s.api.get('getCoach');
      NivelesCoach.actualizar(r['niveles'], s);
      final rp = await pruebas;
      if (mounted && rp != null && rp['exito'] != false) {
        _pruebasL = [for (final x in (rp['pruebas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
      }
      if (r['exito'] == false) throw ApiException('${r['error']}');
      if (mounted) setState(() => _d = r);
    } catch (e) {
      if (mounted) setState(() => _error_ = errorCoach(e));
    }
  }

  List<Map<String, dynamic>> get _jugadorxs => [for (final x in (_d?['jugadorxs'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];

  Future<void> _abrir(Widget pantalla) async {
    await SubAjustes.abrir<void>(context, pantalla);
    if (mounted) _cargar();
  }

  /// Plan sin fecha (de un evento cancelado) a un evento próximo.
  Future<void> _asignar(Map<String, dynamic> pl) async {
    final hoy = Fechas.hoy();
    final evs = [
      for (final e in widget.eventos.eventos)
        if (!e.cancelado && !e.fecha.isBefore(hoy)) e,
    ]..sort((a, b) => '${Fechas.iso(a.fecha)} ${a.horaInicio}'.compareTo('${Fechas.iso(b.fecha)} ${b.horaInicio}'));
    final e = await abrirHoja<Evento>(
      context,
      builder: (h) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('¿A qué evento lo pasamos?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            for (final e in evs.take(12))
              ListTile(
                leading: const Icon(Symbols.event_rounded),
                title: Text('${e.tipo} · ${Fechas.dia(e.fecha)} ${Fechas.corta(e.fecha)} · ${e.horaInicio}'),
                onTap: () => Navigator.of(h).pop(e),
              ),
          ],
        ),
      ),
    );
    if (e == null || !mounted) return;
    final m = Avisos(context);
    try {
      final r = await s.api.post('coachGuardar', {'accion': 'asignarPlan', 'id': '${pl['id']}', 'idEvento': e.id, 'fecha': Fechas.iso(e.fecha)});
      if (r['exito'] == false) throw ApiException('${r['error']}');
      m.mostrar('Plan asignado.');
      _cargar();
    } catch (err) {
      m.mostrar(errorCoach(err), error: true);
    }
  }

  /// Entrenamientos que vienen (los próximos primero).
  List<Evento> get _proximos {
    final hoy = Fechas.hoy();
    return [
      for (final e in widget.eventos.eventos)
        if (e.tipo == 'Entrenamiento' && !e.cancelado && !e.finalizado && !e.fecha.isBefore(hoy)) e,
    ]..sort((a, b) => '${Fechas.iso(a.fecha)} ${a.horaInicio}'.compareTo('${Fechas.iso(b.fecha)} ${b.horaInicio}'));
  }

  void _abrirEvento(Evento e) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => DetalleScreen(repo: widget.eventos, eventoId: e.id),
    ),
  );

  /// Con qué empieza cada pestaña: sin barra superior, la barra de vidrio con
  /// las pills que vive en la pantalla de afuera, más el aire (Victor,
  /// 2026-12-10).
  double _arribaLista(BuildContext context) => widget.pestanas ? arribaContenidoProgreso(context) : aireArriba(context);

  Widget _lista(BuildContext context, List<Widget> hijos, {Key? key, ScrollController? scroll}) => RefreshIndicator(
    key: key,
    onRefresh: _cargar,
    child: ListView(controller: scroll, padding: EdgeInsets.fromLTRB(16, _arribaLista(context), 16, aireAbajo(context)), children: hijos),
  );

  /// Pestaña Contenidos (Victor, 2026-12-10): Reglamento arriba y las
  /// secciones desplegables con encabezado fijo. Es un `CustomScrollView` para
  /// que el encabezado de la sección abierta quede fijo en el borde de abajo
  /// de la barra de vidrio mientras su contenido pasa por debajo, y los de las
  /// secciones de más abajo se apilen ahí al llegar para cambiar sin volver
  /// arriba.
  Widget _contenidos(BuildContext context) {
    final planes = widget.miProgreso != null ? _seccionPlanes(context) : null;
    final secciones = <SeccionContenidos>[
      ?planes,
      SeccionContenidos(
        id: 'habilidades',
        titulo: 'Habilidades',
        info: infoHabilidades,
        clave: ClavesTour.progresoHabilidades,
        hijo: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _habilidades(context)),
        // Los grupos con su encabezado fijo debajo del de Habilidades
        // (Victor, 2026-12-10).
        sliver: _puedeGestionarHabilidades ? (arriba) => HabilidadesEnLinea(sesion: s, sliver: true, arribaVisible: arriba) : null,
      ),
      SeccionContenidos(
        id: 'pruebas',
        titulo: 'Pruebas',
        info: infoPruebas,
        hijo: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _pruebas(context)),
      ),
      ...widget.contenidosExtra,
    ];
    return ValueListenableBuilder<String>(
      valueListenable: contenidosAbierto,
      builder: (context, abierta, _) {
        final iAbierta = secciones.indexWhere((s) => s.id == abierta);
        _indiceAbierto = iAbierta;
        if (iAbierta >= 0) _anclaContenidos = iAbierta;
        // Encabezados siempre a la vista (Victor, 2026-12-10): los de arriba
        // y el de la sección abierta se apilan fijos arriba; los de abajo
        // quedan fijos sobre la barra de abajo. Sin ninguna abierta, todos en
        // la lista.
        if (_decididaPara != abierta) {
          _decididaPara = abierta;
          final medido = iAbierta < 0 ? null : _altosContenido[abierta];
          final libre =
              MediaQuery.sizeOf(context).height -
              arribaContenidoProgreso(context) -
              (iAbierta + 1) * (altoTarjetaContenidos + 10) -
              (secciones.length - iAbierta - 1) * (altoTarjetaContenidos + 8) -
              aireAbajo(context) -
              120;
          _abajoEnLista = medido != null && medido < libre;
        }
        final abajo = iAbierta < 0 || _abajoEnLista ? const <SeccionContenidos>[] : secciones.sublist(iAbierta + 1);
        // Cerrada: las secciones que estaban debajo de la última abierta
        // vuelven a la lista después del contenido, para que el contenido no
        // se corra mientras se pliega (Victor, 2026-12-17).
        final ancla = iAbierta >= 0 ? iAbierta : (_anclaContenidos >= 0 && _anclaContenidos < secciones.length ? _anclaContenidos : secciones.length - 1);
        final arriba = secciones.sublist(0, ancla + 1);
        final despues = iAbierta < 0 || _abajoEnLista ? secciones.sublist(ancla + 1) : const <SeccionContenidos>[];
        // Lo que ocupan los encabezados fijos de arriba.
        final altoArriba = iAbierta < 0 ? 0.0 : iAbierta * (altoTarjetaContenidos + 10) + altoEncabezadoContenidos;
        final altoAbajo = abajo.length * (altoTarjetaContenidos + 8);
        final finPantalla = MediaQuery.paddingOf(context).bottom;
        final abiertaSec = iAbierta < 0 ? null : secciones[iAbierta];
        // Dónde queda el contenido dentro de la lista. Al cambiar de sección
        // esta posición cambia; el contenido que sale se queda dibujado en su
        // lugar mientras se pliega (Victor, 2026-12-17).
        final posicionContenido = (iAbierta >= 0 ? iAbierta : (ancla >= 0 ? ancla : 0)) * altoEncabezadoContenidos;
        if (abiertaSec != null && abiertaSec.sliver == null) _posicionCaja = posicionContenido;
        // El contenido que se está yendo tiene que quedar arriba y fuera del
        // flujo: si compartiera lugar con el que entra, uno empujaría al otro
        // y se vería un tirón (Victor, 2026-12-17).
        final anclaSec = ancla >= 0 && ancla < secciones.length ? secciones[ancla] : null;
        final sliverAlFinal = anclaSec?.sliver != null;
        final cajaContenido = SliverCaja(
          key: _kCajaContenido,
          superpuesta: abiertaSec != null && abiertaSec.sliver != null,
          desplazamiento: _posicionCaja - posicionContenido,
          child: ContenidoDesplegable(
            abierto: abiertaSec != null && abiertaSec.sliver == null,
            claveContenido: abiertaSec != null && abiertaSec.sliver == null ? abiertaSec.id : null,
            posicionContenido: posicionContenido,
            hijo: abiertaSec != null && abiertaSec.sliver == null
                ? MideAlto(
                    alMedir: (alto) => _altosContenido[abiertaSec.id] = alto,
                    child: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: abiertaSec.hijo),
                  )
                : const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 10), child: SizedBox.shrink()),
          ),
        );
        final sliverContenido = SliverContenidoDesplegable(
          key: _kSliverContenido,
          abierto: abiertaSec?.sliver != null,
          claveContenido: abiertaSec?.sliver != null ? abiertaSec!.id : null,
          posicionContenido: posicionContenido,
          superpuesta: abiertaSec != null && abiertaSec.sliver == null,
          alMedir: abiertaSec?.sliver != null ? (alto) => _altosContenido[abiertaSec!.id] = alto : null,
          hijo: abiertaSec?.sliver != null ? abiertaSec!.sliver!(altoArriba + bordeBarraPills(context)) : null,
        );
        // Lo que flota abajo de la sección abierta: el pill «Añadir subgrupo»
        // de Habilidades o el FAB «Nueva prueba» de Pruebas.
        double altoFlotante((String, String, VoidCallback)? accion) =>
            (abiertaSec?.id == 'habilidades' && accion != null) || (abiertaSec?.id == 'pruebas' && _hayPruebas) ? 64.0 : 0.0;
        return Padding(
          // El contenido pasa por detrás de las pills (sin el corte duro de
          // antes, Victor 2026-12-11 tarde): un espacio fijo del alto de la
          // barra, con máscara, deja los encabezados justo debajo.
          padding: EdgeInsets.zero,
          child: Stack(
            children: [
              NotificationListener<ScrollNotification>(
                onNotification: _alScrollContenidos,
                child: RefreshIndicator(
                  onRefresh: _cargar,
                  child: CustomScrollView(
                    key: const PageStorageKey('contenidos'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverPersistentHeader(pinned: true, delegate: EspacioFijo(bordeBarraPills(context), conFijos: iAbierta >= 0)),
                      // Aire entre la barra de vidrio y el contenido (Victor,
                      // 2026-12-10).
                      SliverToBoxAdapter(child: SizedBox(height: aireBajoPillsProgreso)),
                      if (widget.contenidosArriba.isNotEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.contenidosArriba),
                          ),
                        ),
                      for (final sec in arriba)
                        SliverPersistentHeader(
                          key: ValueKey('enc-${sec.id}'),
                          pinned: iAbierta >= 0,
                          delegate: _EncabezadoFijo(seccion: sec, claveVista: _claveSeccion(sec.id)),
                        ),
                      // El contenido de la sección abierta se pliega al abrir y
                      // también al cerrar, con la misma pieza que Tareas
                      // (Victor, 2026-12-16). Se queda montado mientras se cierra
                      // en vez de desaparecer de golpe. El que se está yendo va
                      // primero y fuera del flujo para que no empuje al que entra
                      // (Victor, 2026-12-17).
                      if (!sliverAlFinal) sliverContenido,
                      cajaContenido,
                      if (sliverAlFinal) sliverContenido,
                      // Cerrada: las secciones de abajo vuelven a la lista
                      // después del contenido (que ya quedó en cero), no encima
                      // (Victor, 2026-12-17).
                      for (final sec in despues)
                        SliverPersistentHeader(
                          key: ValueKey('enc-${sec.id}'),
                          pinned: false,
                          delegate: _EncabezadoFijo(seccion: sec, claveVista: _claveSeccion(sec.id)),
                        ),
                      // El final de la lista termina justo donde empieza lo que
                      // tapa la barra de abajo: el espacio del botón flotante se
                      // reserva solo cuando ese botón está (Victor, 2026-12-12:
                      // en Pruebas y Planes quedaba un hueco de 64 px).
                      SliverToBoxAdapter(
                        child: _EscuchaDespues<(String, String, VoidCallback)?>(
                          valor: HabilidadesEnLinea.anadirFlotante,
                          builder: (context, accion) => SizedBox(height: altoAbajo + 8 + altoFlotante(accion) + finPantalla),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Los de abajo, fijos encima de la barra inferior (Victor,
              // 2026-12-10).
              // Hasta el borde de abajo: el desvanecido sigue detrás de la barra
              // de abajo (Victor, 2026-12-11: se cortaba y se veía el contenido).
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: AnimatedSize(
                  duration: Movimiento.medio,
                  curve: Movimiento.curva,
                  alignment: Alignment.bottomCenter,
                  // Detrás de las tarjetas fijas, la copia del fondo (definición
                  // global, como `SeccionesFijas`): no se lee nada entre una y
                  // otra ni hay un degradado de otro tono.
                  child: Stack(
                    children: [
                      if (abajo.isNotEmpty) Positioned.fill(child: FondoCopia(desdeAbajo: true, solido: altoAbajo + finPantalla, fundido: 24)),
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, finPantalla),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Lo que flota abajo de la sección abierta: el pill
                            // «Añadir subgrupo» de Habilidades (Victor,
                            // 2026-12-11 tarde) o el FAB «Nueva prueba» de
                            // Pruebas cuando ya hay (Victor, 2026-12-12).
                            _EscuchaDespues<(String, String, VoidCallback)?>(
                              valor: HabilidadesEnLinea.anadirFlotante,
                              builder: (context, accion) {
                                final Widget? flotante = switch (abiertaSec?.id) {
                                  'habilidades' when accion != null => Padding(
                                    key: ValueKey(accion.$1),
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: PillFlotante(
                                        color: PivotExpresivo.activo(context.pivot),
                                        alto: 48,
                                        // Sin el brillo de arriba (Victor, 2026-12-15).
                                        brillo: false,
                                        child: TextButton.icon(
                                          style: TextButton.styleFrom(
                                            foregroundColor: PivotExpresivo.sobreActivo(context.pivot),
                                            minimumSize: const Size(0, 48),
                                            padding: const EdgeInsets.symmetric(horizontal: 18),
                                            shape: const StadiumBorder(),
                                          ),
                                          onPressed: accion.$3,
                                          icon: const Icon(Symbols.add_rounded),
                                          label: Text(accion.$2),
                                        ),
                                      ),
                                    ),
                                  ),
                                  'pruebas' when _hayPruebas => Padding(
                                    key: const ValueKey('nueva-prueba'),
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: FloatingActionButton.extended(
                                        onPressed: _PruebasCoachState.pedirNueva,
                                        icon: const Icon(Symbols.add_rounded),
                                        label: const Text('Nueva prueba'),
                                      ),
                                    ),
                                  ),
                                  _ => null,
                                };
                                return AnimatedSwitcher(
                                  duration: Movimiento.medio,
                                  transitionBuilder: Movimiento.plegable,
                                  child: flotante ?? const SizedBox(key: ValueKey('sin'), width: double.infinity),
                                );
                              },
                            ),
                            for (final sec in abajo)
                              SizedBox(
                                key: ValueKey('abajo-${sec.id}'),
                                height: altoTarjetaContenidos + 8,
                                child: OverflowBox(
                                  alignment: Alignment.topCenter,
                                  minHeight: 0,
                                  maxHeight: double.infinity,
                                  child: SeccionDesplegable(
                                    grupo: contenidosAbierto,
                                    id: sec.id,
                                    titulo: sec.titulo,
                                    cantidad: sec.cantidad,
                                    info: sec.info,
                                    cerrable: true,
                                    hijo: const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Con Mi progreso propio, las pestañas se arman enseguida: Resumen muestra
    // un solo esqueleto, el suyo, y no uno general antes (Victor, 18-12-2026).
    final yaPestanas = widget.pestanas && widget.miProgreso != null && _error_ == null;
    final cuerpo = AnimatedSwitcher(
      duration: Movimiento.medio,
      child: _d == null && !yaPestanas
          ? (_error_ == null
                ? Esqueleto(
                    key: const ValueKey('c'),
                    // Con pestañas el cuerpo pasa por detrás de la barra de
                    // vidrio: el esqueleto arranca debajo (Victor, 2026-12-10).
                    arriba: widget.pestanas ? arribaContenidoProgreso(context) : null,
                  )
                : Center(key: const ValueKey('e'), child: Text(_error_!)))
          : ListenableBuilder(
              key: const ValueKey('l'),
              listenable: widget.eventos,
              builder: (context, _) {
                if (widget.pestanas) {
                  return TabBarView(
                    children: [
                      // Mi progreso completo en su pestaña; los entrenamientos y el equipo
                      // técnico pasan a Contenidos (Victor, 2026-12-05).
                      widget.miProgreso ??
                          _lista(context, key: const PageStorageKey('mi-progreso'), [
                            // Las estadísticas abren el Resumen también cuando no
                            // hay ficha propia (personal de liga, Victor, 2026-12-09).
                            // Yo / La liga arriba de todo (Victor, Pulir nuevo
                            // diseño): en La liga se esconde lo propio.
                            SelectorResumen(sesion: s),
                            EstadisticasBloque(sesion: s),
                            if (widget.encabezado != null) SoloYo(sesion: s, child: widget.encabezado!),
                            ..._proximo(context),
                            ..._sinFecha(context),
                          ]),
                      // Botón flotante «Nueva evaluación» (Victor, 18-12-2026).
                      if (_d == null)
                        Esqueleto(arriba: arribaContenidoProgreso(context))
                      else
                        Stack(
                          children: [
                            Positioned.fill(
                              child: _lista(context, key: const PageStorageKey('evaluar'), [
                                // Cómo se evalúa (Victor, 2026-12-05).
                                BannerAyuda(
                                  clave: 'ayuda.evaluar',
                                  titulo: '¿Cómo se evalúa?',
                                  texto: 'Se evalúa persona por persona. Pivot te sugiere a quién evaluar primero: quienes vienen seguido y hace tiempo no tienen evaluación.',
                                  pasos: [
                                    (Symbols.person_search_rounded, 'Toca a una persona (o búscala con los filtros de nivel y equipo).'),
                                    (Symbols.fact_check_rounded, 'Marca cada habilidad de su nivel como lograda, en proceso o todavía no.'),
                                    (
                                      Symbols.notifications_active_rounded,
                                      'La persona ve el cambio en Mi progreso y recibe un aviso cuando completa un grupo.',
                                    ),
                                  ],
                                ),
                                TarjetasPorEvaluar(sesion: s, pegado: true),
                                ..._evaluar(context),
                                // Aire para que el botón flotante no tape lo último.
                                const SizedBox(height: 72),
                              ]),
                            ),
                            Positioned(
                              right: 16,
                              bottom: MediaQuery.paddingOf(context).bottom + 8,
                              child: FloatingActionButton.extended(
                                heroTag: 'nueva-evaluacion',
                                onPressed: _nuevaEvaluacion,
                                icon: const Icon(Symbols.add_rounded),
                                label: const Text('Nueva evaluación'),
                              ),
                            ),
                          ],
                        ),
                      // Reglamento arriba de todo, y las secciones con su
                      // encabezado fijo (QA Victor, 2026-12-04; encabezados
                      // fijos, Victor, 2026-12-10).
                      if (_d == null) Esqueleto(arriba: arribaContenidoProgreso(context)) else _contenidos(context),
                    ],
                  );
                }
                return _lista(context, [
                  if (widget.encabezado != null)
                    widget.encabezado!
                  else ...[
                    // Atajos de color como en Liga (Victor, 2026-11-27).
                    const SizedBox(height: 8),
                    _atajos(context),
                  ],
                  ..._proximo(context),
                  ?widget.despuesDelProximo,
                  // Lo que falta evaluar (antes en Próximos eventos).
                  TarjetasPorEvaluar(sesion: s),
                  // Habilidades y Pruebas bajan a la portada (QA 2026-11-27).
                  if (widget.encabezado != null)
                    KeyedSubtree(
                      key: ClavesTour.progresoHabilidades,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Desplegables como en Liga (Victor, 2026-12-05).
                          SeccionDesplegable(
                            grupo: contenidosAbierto,
                            id: 'habilidades',
                            info: infoHabilidades,
                            titulo: 'Habilidades',
                            hijo: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _habilidades(context)),
                          ),
                          SeccionDesplegable(
                            grupo: contenidosAbierto,
                            id: 'pruebas',
                            info: infoPruebas,
                            titulo: 'Pruebas',
                            hijo: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _pruebas(context)),
                          ),
                        ],
                      ),
                    ),
                  ..._sinFecha(context),
                ]);
              },
            ),
    );
    if (widget.embebida) return cuerpo;
    return Scaffold(extendBodyBehindAppBar: true, appBar: barraCoach('Progreso'), body: cuerpo);
  }

  /// Entrenamientos de los próximos 7 días (si no hay, el que viene), con
  /// «Armar» o «Ver plan» en cada uno y «Ver más» (QA 2026-11-27).
  bool _verMas = false;
  final _planAbierto = <String>{};

  Future<void> _armarEn(Evento e) async {
    final ok = await SubAjustes.abrir<bool>(context, ArmarPlanScreen(sesion: s, entrenamientos: _proximos, inicial: e));
    if (ok == true && mounted) setState(() {});
  }

  /// Planes de entrenamiento (Victor, 2026-12-06): una sección con los
  /// próximos 6 entrenamientos, su plan (Ver plan) o Armar plan, los planes
  /// sin fecha y Ver todos, que lleva al Calendario. Null si no hay nada que
  /// mostrar (Victor, 2026-12-10).
  SeccionContenidos? _seccionPlanes(BuildContext context) {
    final p = context.pivot;
    // Solo los entrenamientos que ya tienen plan (Victor, 2026-12-06); para
    // armar uno, el botón del final abre el asistente y ahí se elige cuál.
    for (final e in _proximos.take(12)) {
      if (PlanEnEvento.cache[e.id] == null) {
        PlanEnEvento.precargar(s, e.id).then((_) {
          if (mounted) setState(() {});
        }, onError: (_) {});
      }
    }
    final conPlan = [
      for (final e in _proximos.take(12))
        if ((PlanEnEvento.cache[e.id]?['planes'] as List? ?? const []).isNotEmpty) e,
    ];
    final sinFecha = _sinFecha(context);
    if (conPlan.isEmpty && sinFecha.isEmpty && (!s.esCoach || _proximos.isEmpty)) return null;
    return SeccionContenidos(
      id: 'planes',
      titulo: 'Planes de entrenamiento',
      cantidad: conPlan.isEmpty ? null : conPlan.length,
      info: infoPlanes,
      hijo: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (conPlan.isEmpty && sinFecha.isEmpty && s.esCoach)
            TarjetaCrear(
              icono: Symbols.assignment_rounded,
              seccion: 'entrenamientos',
              titulo: 'Todavía no hay planes',
              texto: 'Elige uno de los próximos entrenamientos y arma qué se va a trabajar.',
              boton: 'Armar un plan',
              alTocar: _armarNuevo,
            )
          else ...[
            if (conPlan.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('Los próximos entrenamientos todavía no tienen plan.', style: TextStyle(color: p.textoSecundario)),
              ),
            for (final (i, e) in conPlan.indexed) _tarjetaEntrenamiento(context, e, i),
            ...sinFecha,
            if (s.esCoach && _proximos.isNotEmpty) BotonCrear(texto: 'Armar un plan', alTocar: _armarNuevo),
          ],
        ],
      ),
    );
  }

  Future<void> _armarNuevo() async {
    final ok = await SubAjustes.abrir<bool>(context, ArmarPlanScreen(sesion: s, entrenamientos: _proximos));
    if (ok == true && mounted) setState(() {});
  }

  Widget _tarjetaEntrenamiento(BuildContext context, Evento e, int indice) {
    final p = context.pivot;
    final esCoach = s.esCoach;
    final foco = widget.enfoque?.call(indice);
    final cache = PlanEnEvento.cache[e.id];
    if (cache == null) {
      PlanEnEvento.precargar(s, e.id).then((_) {
        if (mounted) setState(() {});
      }, onError: (_) {});
    }
    final planes = [for (final x in (cache?['planes'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    final abierto = _planAbierto.contains(e.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            InkWell(
              onTap: () => _abrirEvento(e),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                child: Row(
                  children: [
                    const IconoRecuadroCoach(icono: Symbols.sports_rounded),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${Fechas.dia(e.fecha)} ${Fechas.corta(e.fecha)} · ${e.horaInicio}',
                            style: TextStyle(fontWeight: FontWeight.w800, color: p.texto),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            [if (e.lugar.isNotEmpty) e.lugar, e.cantidadAsisten == 1 ? 'Viene 1 persona' : 'Vienen ${e.cantidadAsisten} personas'].join(' · '),
                            style: TextStyle(fontSize: 13, color: p.textoSecundario),
                          ),
                        ],
                      ),
                    ),
                    if (cache != null && planes.isNotEmpty)
                      ActionChip(
                        avatar: Icon(abierto ? Symbols.expand_less_rounded : Symbols.event_note_rounded, size: 18),
                        label: const Text('Ver plan'),
                        onPressed: () => setState(() => abierto ? _planAbierto.remove(e.id) : _planAbierto.add(e.id)),
                      )
                    else if (cache != null && esCoach)
                      FilledButton.tonal(onPressed: () => _armarEn(e), child: const Text('Armar plan')),
                  ],
                ),
              ),
            ),
            // Qué trabajar según tus evaluaciones (Victor, 2026-12-04).
            if (foco != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Symbols.tips_and_updates_rounded, size: 18, color: p.marcaTexto),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(foco, style: TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario)),
                    ),
                  ],
                ),
              ),
            AnimatedSize(
              duration: Movimiento.medio,
              curve: Movimiento.curva,
              alignment: Alignment.topCenter,
              child: abierto ? PlanEnEvento(sesion: s, evento: e) : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _proximo(BuildContext context) {
    final todos = _proximos;
    if (todos.isEmpty) return const [];
    final limite = Fechas.hoy().add(const Duration(days: 7));
    var semana = todos.where((e) => !e.fecha.isAfter(limite)).toList();
    if (semana.isEmpty) semana = [todos.first];
    final lista = _verMas ? todos.take(semana.length + 6).toList() : semana;
    Widget tarjeta(Evento e, int indice) => _tarjetaEntrenamiento(context, e, indice);

    return [
      _titulo(context, lista.length == 1 ? 'PRÓXIMO ENTRENAMIENTO' : 'PRÓXIMOS ENTRENAMIENTOS'),
      AnimatedSize(
        key: ClavesTour.progresoProximos,
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        alignment: Alignment.topCenter,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final (i, e) in lista.indexed) tarjeta(e, i)]),
      ),
      if (todos.length > semana.length)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _verMas = !_verMas),
            icon: Icon(_verMas ? Symbols.expand_less_rounded : Symbols.expand_more_rounded),
            label: Text(_verMas ? 'Ver menos' : 'Ver más entrenamientos'),
          ),
        ),
    ];
  }

  /// Habilidades en Contenidos (Victor, 2026-12-05): una tarjeta con el
  /// resumen (cuántas, en qué grupos) que abre la lista, sin un ícono por
  /// habilidad, y la explicación desplegable.
  List<Widget> _habilidades(BuildContext context) {
    if (_puedeGestionarHabilidades) {
      HabilidadesEnLinea.precargar(s);
      _PruebasCoachState.precargar(s);
    }
    return [
      // Los grupos y sus habilidades aquí mismo, sin subsección (Victor, 2026-12-06).
      if (_puedeGestionarHabilidades)
        // Con pestañas, los acordeones se acomodan debajo del encabezado de
        // la sección, que queda fijo arriba (Victor, 2026-12-10).
        HabilidadesEnLinea(sesion: s, arribaVisible: widget.pestanas ? altoEncabezadoContenidos : null)
      else
        ..._habilidadesResumen(context),
    ];
  }

  bool get _puedeGestionarHabilidades => s.esCoach || s.esAdmin;

  List<Widget> _habilidadesResumen(BuildContext context) {
    final habs = [for (final x in (_d?['habilidades'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    final grupos = <String>[];
    for (final h in habs) {
      final g = '${h['categoria'] ?? ''}'.split(' › ').first.trim();
      if (g.isNotEmpty && !grupos.contains(g)) grupos.add(g);
    }
    void abrir({bool nueva = false}) => _abrir(HabilidadesEquipoScreen(sesion: s, lista: true, nueva: nueva));
    return [
      if (habs.isEmpty)
        TarjetaCrear(
          icono: Symbols.military_tech_rounded,
          seccion: 'entrenamientos',
          titulo: 'Todavía no hay habilidades',
          texto: 'Arma la lista de la liga: cada habilidad suma a los niveles de cada persona.',
          boton: 'Agregar una habilidad',
          alTocar: () => abrir(nueva: true),
        )
      else
        _tarjetaResumen(
          context,
          titulo: '${habs.length} ${habs.length == 1 ? 'habilidad' : 'habilidades'}',
          detalle: grupos.length == 1 ? 'En 1 grupo' : 'En ${grupos.length} grupos',
          etiquetas: grupos,
          boton: 'Ver y ordenar habilidades',
          alTocar: abrir,
        ),
      if (habs.isNotEmpty) BotonCrear(texto: 'Agregar una habilidad', alTocar: () => abrir(nueva: true)),
    ];
  }

  /// Tarjeta tocable con un resumen: número grande, detalle, etiquetas de
  /// texto (sin íconos) y un enlace al final.
  Widget _tarjetaResumen(
    BuildContext context, {
    required String titulo,
    required String detalle,
    required List<String> etiquetas,
    required String boton,
    required VoidCallback alTocar,
  }) {
    final p = context.pivot;
    return Material(
      color: p.tarjeta,
      borderRadius: BorderRadius.circular(PivotRadios.grande),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titulo,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.texto),
              ),
              const SizedBox(height: 2),
              Text(detalle, style: TextStyle(fontSize: 13.5, color: p.textoSecundario)),
              if (etiquetas.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in etiquetas.take(6))
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                        child: Text(
                          e,
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.sobreSuave),
                        ),
                      ),
                    if (etiquetas.length > 6)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Text('y ${etiquetas.length - 6} más', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    boton,
                    style: TextStyle(fontWeight: FontWeight.w700, color: p.marcaTexto),
                  ),
                  Icon(Symbols.chevron_right_rounded, color: p.marcaTexto),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Pestaña Evaluar (Victor, 2026-12-04) ────────────────────────────────
  String? _fNivel, _fEquipo;
  bool _fVienen = false;

  /// Toda la liga en Evaluar (Victor, 18-12-2026): buscador, por equipo de a 3
  /// con «Ver las N» y el filtro «sin evaluar hace más de un mes».
  final _buscaPersonas = TextEditingController();
  String _qPersonas = '';
  bool _fSinEvaluarMes = false;
  final Set<String> _equiposCompletos = {};

  List<Widget> _todaLaLiga(BuildContext context, List<Map<String, dynamic>> todas) {
    final p = context.pivot;
    final q = _qPersonas.trim().toLowerCase();
    final l = todas.where((x) {
      if (q.isNotEmpty && !'${x['nombre']}'.toLowerCase().contains(q)) return false;
      if (_fSinEvaluarMes && _diasDesde(x) <= 30) return false;
      return true;
    }).toList();
    final porEquipo = <String, List<Map<String, dynamic>>>{};
    for (final x in l) {
      (porEquipo['${x['equipo'] ?? ''}'.isEmpty ? 'Sin equipo' : '${x['equipo']}'] ??= []).add(x);
    }
    final equipos = porEquipo.keys.toList()..sort((a, b) => porEquipo[b]!.length.compareTo(porEquipo[a]!.length));
    String sub(Map<String, dynamic> x) {
      final d = _diasDesde(x);
      final a = (x['asistencias30'] as num?)?.toInt() ?? 0;
      return [
        d >= 9999 ? 'Sin evaluaciones' : (d == 0 ? 'Evaluación hoy' : (d == 1 ? 'Evaluación ayer' : 'Evaluación hace $d días')),
        '$a ${a == 1 ? 'asistencia' : 'asistencias'} en 30 días',
      ].join(' · ');
    }

    Widget fila(Map<String, dynamic> x) => ListTile(
      key: ValueKey('persona-${x['username']}'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: AvatarPersona(nombre: '${x['nombre']}', foto: '${x['foto'] ?? ''}', tamano: 40),
      title: Text('${x['nombre']}', maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(sub(x), style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
      trailing: Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
      onTap: () => _abrirFicha(x),
    );
    return [
      _titulo(context, 'TODA LA LIGA'),
      CampoBusqueda(
        controller: _buscaPersonas,
        hint: 'Buscar persona',
        onChanged: (v) => setState(() => _qPersonas = v),
        onLimpiar: () => setState(() => _qPersonas = ''),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: ChipFiltro(texto: 'Sin evaluar hace más de un mes', elegido: _fSinEvaluarMes, alTocar: (v) => setState(() => _fSinEvaluarMes = v)),
      ),
      const SizedBox(height: 4),
      AnimatedSize(
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (l.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'No hay nadie con esos filtros',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: p.textoSecundario),
                ),
              ),
            for (final e in equipos) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 2),
                child: Text('${e.toUpperCase()} · ${porEquipo[e]!.length}', style: PivotEstilos.tituloSeccion(p)),
              ),
              for (final x in (q.isNotEmpty || _equiposCompletos.contains(e) ? porEquipo[e]! : porEquipo[e]!.take(3))) fila(x),
              if (q.isEmpty && porEquipo[e]!.length > 3)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setState(() => _equiposCompletos.contains(e) ? _equiposCompletos.remove(e) : _equiposCompletos.add(e)),
                    child: Text(_equiposCompletos.contains(e) ? 'Ver menos' : 'Ver las ${porEquipo[e]!.length}'),
                  ),
                ),
            ],
          ],
        ),
      ),
    ];
  }

  /// ¿La persona está aprendiendo [nivel]? Es decir, su nivel es el anterior.
  bool _aprendiendo(Map<String, dynamic> x, String nivel) {
    final claves = NivelesCoach.lista.map((n) => n.clave).toList();
    final i = claves.indexOf(nivel);
    if (i < 0) return false;
    var actual = '${x['nivel'] ?? 'sin'}';
    if (actual == 'basicas') actual = 'basica';
    if (actual == 'avanzadas') actual = 'avanzada';
    final j = claves.indexOf(actual); // 'sin' o desconocido = -1
    return j == i - 1;
  }

  int _diasDesde(Map<String, dynamic> x) {
    final f = DateTime.tryParse('${x['ultimaEvaluacion'] ?? ''}');
    return f == null ? 9999 : Fechas.diasEntre(f, Fechas.hoy());
  }

  /// Asistente de una evaluación (Victor, 18-12-2026). Al guardar se recarga:
  /// la persona pasa a «Evaluadas hace poco».
  Future<void> _nuevaEvaluacion() async {
    final todas = _jugadorxs.where((x) => x['estado'] == 'Activx' || x['estado'] == null).where((x) => x['username'] != s.nombre).toList();
    final sugeridas = [...todas.where((x) => _diasDesde(x) > 14 && ((x['asistencias30'] as num?) ?? 0) > 0)]
      ..sort((a, b) => _diasDesde(b).compareTo(_diasDesde(a)));
    final ok = await abrirNuevaEvaluacion(context, sesion: s, personas: todas, sugeridas: {for (final x in sugeridas.take(5)) '${x['username']}'});
    if (ok) await _cargar();
  }

  void _abrirFicha(Map<String, dynamic> x) =>
      _abrir(FichaDeportivaScreen(sesion: s, username: '${x['username']}', nombre: '${x['nombre']}')).then((_) => _cargar());

  /// Sugeridas (5, una por una), filtros compactos y «Evaluadas hace poco».
  List<Widget> _evaluar(BuildContext context) {
    final p = context.pivot;
    final todas = _jugadorxs.where((x) => x['estado'] == 'Activx' || x['estado'] == null).where((x) => x['username'] != s.nombre).toList();
    final filtradas = todas.where((x) {
      // El nivel de una persona es el último que domina: para evaluar «Habilidades
      // básicas» se sugiere a quien todavía está aprendiéndolas (Victor, 2026-12-05).
      if (_fNivel != null && !_aprendiendo(x, _fNivel!)) return false;
      if (_fEquipo != null && x['equipo'] != _fEquipo) return false;
      if (_fVienen && ((x['asistencias30'] as num?) ?? 0) < 4) return false;
      return true;
    }).toList();
    // Primero quien hace más tiempo no se evalúa y viene seguido.
    final sugeridas = [...filtradas]
      ..sort((a, b) {
        final d = _diasDesde(b).compareTo(_diasDesde(a));
        return d != 0 ? d : ((b['asistencias30'] as num?) ?? 0).compareTo((a['asistencias30'] as num?) ?? 0);
      });
    // Solo se sugiere a quien vino en los últimos 30 días: sin venir no hay
    // qué evaluar (Victor, 2026-12-06). De quien no viene se encarga el aviso
    // de ausencias.
    final top = sugeridas.where((x) => _diasDesde(x) > 14 && ((x['asistencias30'] as num?) ?? 0) > 0).take(5).toList();
    final recientes = todas.where((x) => _diasDesde(x) <= 14).toList()..sort((a, b) => _diasDesde(a).compareTo(_diasDesde(b)));
    // Grupos en una fila que se desliza, primero los que tienen más gente (QA 2026-12-04).
    final cuantos = <String, int>{};
    for (final x in todas) {
      final e = '${x['equipo'] ?? ''}';
      if (e.isNotEmpty) cuantos[e] = (cuantos[e] ?? 0) + 1;
    }
    final equipos = cuantos.keys.toList()..sort((a, b) => cuantos[b]!.compareTo(cuantos[a]!));
    String cuando(Map<String, dynamic> x) {
      final d = _diasDesde(x);
      return d >= 9999
          ? 'Sin evaluaciones todavía'
          : (d == 0 ? 'Última evaluación: hoy' : (d == 1 ? 'Última evaluación: ayer' : 'Última evaluación: hace $d días'));
    }

    Widget chip(String t, bool sel, VoidCallback f) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChipFiltro(texto: t, elegido: sel, alTocar: (_) => setState(f)),
    );
    // Con menos de 3 personas para sugerir, los filtros sobran (Victor, 2026-12-06).
    final candidatas = todas.where((x) => _diasDesde(x) > 14 && ((x['asistencias30'] as num?) ?? 0) > 0).length;
    final conFiltros = candidatas >= 3 || _fNivel != null || _fEquipo != null || _fVienen;
    // Nadie por evaluar y sin filtros puestos: solo la tarjeta, sin título (Victor, 2026-12-06).
    // Si hay tarjetas arriba en Por evaluar (ej. «Hoy · Entrenamiento»), no se muestra.
    final sinNadie = candidatas == 0 && _fNivel == null && _fEquipo == null && !_fVienen;
    // Sin nadie por evaluar no se muestra nada (Victor, 18-12-2026: la
    // tarjeta ocupaba espacio).
    if (sinNadie) {
      return [..._recientesEvaluadas(context, recientes), ..._todaLaLiga(context, todas)];
    }
    return [
      _titulo(context, 'SUGERIDAS PARA EVALUAR'),
      if (conFiltros) ...[
        SizedBox(
          height: 40,
          child: BordesDifuminados(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final n in NivelesCoach.lista) chip(n.nombre, _fNivel == n.clave, () => _fNivel = _fNivel == n.clave ? null : n.clave),
                for (final e in equipos) chip(e, _fEquipo == e, () => _fEquipo = _fEquipo == e ? null : e),
                chip('Vienen seguido', _fVienen, () => _fVienen = !_fVienen),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
      AnimatedSwitcher(
        duration: Movimiento.medio,
        child: top.isEmpty
            ? Padding(
                key: const ValueKey('vacio'),
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Column(
                  children: [
                    Text(
                      'No hay resultados con esos filtros',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.textoSecundario),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Se sugieren personas que no se evalúan hace más de 2 semanas.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.textoSecundario),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => setState(() {
                        _fNivel = null;
                        _fEquipo = null;
                        _fVienen = false;
                      }),
                      child: const Text('Quitar filtros'),
                    ),
                  ],
                ),
              )
            : SizedBox(
                key: ValueKey('carrusel-${top.length}-$_fNivel-$_fEquipo-$_fVienen'),
                height: 170,
                child: BordesDifuminados(
                  child: PageView(
                    controller: PageController(viewportFraction: 0.86),
                    padEnds: false,
                    children: [
                      for (final x in top)
                        Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Material(
                            color: p.tarjeta,
                            borderRadius: BorderRadius.circular(PivotRadios.tarjeta + 4),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () => _abrirFicha(x),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        AvatarPersona(nombre: '${x['nombre']}', foto: '${x['foto'] ?? ''}', tamano: 48),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${x['nombre']}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                                              ),
                                              Text(
                                                ['${x['equipo'] ?? ''}', NivelesCoach.nombre('${x['nivel'] ?? ''}')].where((t) => t.isNotEmpty).join(' · '),
                                                style: TextStyle(color: p.textoSecundario),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const Spacer(),
                                    Text(
                                      cuando(x),
                                      style: TextStyle(fontWeight: FontWeight.w700, color: p.marcaTexto),
                                    ),
                                    Text(
                                      '${x['asistencias30'] ?? 0} asistencias en 30 días · ${x['logradas'] ?? 0} habilidades logradas',
                                      style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
      ),
      ..._recientesEvaluadas(context, recientes),
      ..._todaLaLiga(context, todas),
    ];
  }

  List<Widget> _recientesEvaluadas(BuildContext context, List<Map<String, dynamic>> recientes) {
    String cuando(Map<String, dynamic> x) {
      final d = _diasDesde(x);
      return d == 0 ? 'Última evaluación: hoy' : (d == 1 ? 'Última evaluación: ayer' : 'Última evaluación: hace $d días');
    }

    return [
      if (recientes.isNotEmpty) ...[
        _titulo(context, 'EVALUADAS HACE POCO'),
        for (final x in recientes)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: AvatarPersona(nombre: '${x['nombre']}', foto: '${x['foto'] ?? ''}', tamano: 40),
            title: Text('${x['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${cuando(x)} · ${NivelesCoach.nombre('${x['nivel'] ?? ''}')}'),
            trailing: const Icon(Symbols.chevron_right_rounded),
            onTap: () => _abrirFicha(x),
          ),
      ],
    ];
  }

  /// Pruebas en Contenidos (Victor, 2026-12-05): tarjeta resumen y explicación.
  /// Pruebas en Contenidos (Victor, 2026-12-05): las últimas 5 se empiezan
  /// desde aquí mismo; «Ver todas» abre la lista completa.
  List<Widget> _pruebas(BuildContext context) => [_PruebasCoach(sesion: s, jugadorxs: _jugadorxs, embebida: true, alCambiar: _cargar, conFab: widget.pestanas)];

  /// Ya hay pruebas creadas: en Contenidos, «Nueva prueba» va como FAB
  /// (Victor, 2026-12-12); si no hay ninguna, queda el botón de la tarjeta.
  bool get _hayPruebas => _PruebasCoachState.hay.value || (_pruebasL ?? const <Map<String, dynamic>>[]).isNotEmpty;

  /// Herramientas, con nombres que dicen qué hacen (Victor, 2026-11-26).
  Widget _atajos(BuildContext context) {
    final puedeNombrar = s.esCoach || (_pivot && (s.tieneArea('coach') || s.tieneArea('equipo') || s.esAdmin));
    final pruebas = _pruebasL?.length ?? (_d?['pruebas'] as List?)?.length;
    final pendientes = [for (final x in (_d?['pendientes'] as List? ?? const [])) x as Map]
        .fold<int>(0, (a, x) => a + (((x['total'] as num?) ?? 0) - ((x['evaluados'] as num?) ?? 0)).toInt());
    return GrillaAtajos(
      atajos: [
        ...widget.atajosExtra,
        AtajoColor(
          icono: Symbols.military_tech_rounded,
          seccion: 'redes',
          titulo: 'Habilidades',
          detalle: '${_d?['totalHabilidades'] ?? 0} en la lista de la liga',
          alTocar: () => _abrir(HabilidadesEquipoScreen(sesion: s, lista: true)),
        ),
        AtajoColor(
          icono: Symbols.timer_rounded,
          seccion: 'mantenimiento',
          titulo: 'Pruebas',
          detalle: pruebas == null ? 'Medir el progreso' : (pendientes > 0 ? '$pendientes por evaluar' : 'Medir el progreso, en vivo'),
          alTocar: () => _abrir(PruebasCoachScreen(sesion: s, jugadorxs: _jugadorxs)),
        ),
        if (puedeNombrar)
          AtajoColor(
            icono: Symbols.badge_rounded,
            seccion: 'organizacion',
            titulo: 'Equipo técnico',
            detalle: '${(_d?['coaches'] as List? ?? const []).length} en la liga',
            alTocar: () => _abrir(CoachesScreen(sesion: s)),
          ),
        // Notificaciones del equipo técnico: en Mi perfil › Notificaciones (QA 2026-11-27).
      ],
    );
  }

  Widget _titulo(BuildContext context, String t) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 14, 2, 6),
    child: Text(t, style: PivotEstilos.tituloSeccion(context.pivot)),
  );

  /// Planes de eventos cancelados, para pasarlos a otro (Victor, 2026-11-17).
  List<Widget> _sinFecha(BuildContext context) {
    final p = context.pivot;
    final l = [for (final x in (_d?['sinFecha'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    if (l.isEmpty) return const [];
    return [
      _titulo(context, 'PLANES SIN FECHA'),
      for (final x in l)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: p.suave,
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(Symbols.inventory_2_rounded, color: p.sobreSuave),
              title: Text(
                '${paraPlan('${x['equipo'] ?? ''}')} · ${_resumenPlan([x])}',
                style: TextStyle(fontWeight: FontWeight.w700, color: p.sobreSuave),
              ),
              subtitle: Text(
                [for (final b in (x['bloques'] as List? ?? const [])) '${(b as Map)['titulo']}'].join(', '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.sobreSuave),
              ),
              trailing: TextButton(onPressed: () => _asignar(x), child: const Text('Asignar')),
            ),
          ),
        ),
    ];
  }

  static String _resumenPlan(List<Map<String, dynamic>>? l) {
    if (l == null || l.isEmpty) return 'Sin plan';
    if (l.length > 1) return '${l.length} planes (${l.map((x) => paraPlan('${x['equipo'] ?? ''}')).join(', ')})';
    final x = l.first;
    final b = (x['bloques'] as List? ?? const []);
    final min = b.fold<int>(0, (a, y) => a + ((y as Map)['minutos'] as num? ?? 0).toInt());
    return '${b.length} ${b.length == 1 ? 'bloque' : 'bloques'}${min > 0 ? ' · $min min' : ''}${x['compartido'] == true ? ' · compartido' : ''}';
  }
}

/// Pruebas de progreso en su propia pantalla (antes, tercera vista de Coach).
class PruebasCoachScreen extends StatefulWidget {
  const PruebasCoachScreen({super.key, required this.sesion, required this.jugadorxs, this.nueva = false});
  final Sesion sesion;

  /// Abre el formulario de una prueba nueva apenas entra.
  final bool nueva;
  final List<Map<String, dynamic>> jugadorxs;

  @override
  State<PruebasCoachScreen> createState() => _PruebasCoachScreenState();
}

class _PruebasCoachScreenState extends State<PruebasCoachScreen> {
  /// Para abrir el formulario desde el FAB con la lista de esta pantalla
  /// (Victor, 2026-12-12).
  final _clave = GlobalKey<_PruebasCoachState>();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: _PruebasCoachState.hay,
    builder: (context, hay, _) => Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barraCoach('Pruebas'),
      // Con pruebas, «Nueva prueba» es FAB (Victor, 2026-12-12); sin ninguna,
      // el botón de la lista para poder empezar.
      floatingActionButton: hay
          ? FloatingActionButton.extended(
              onPressed: () => _clave.currentState?._editar(),
              icon: const Icon(Symbols.add_rounded),
              label: const Text('Nueva prueba'),
            )
          : null,
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
        children: [_PruebasCoach(key: _clave, sesion: widget.sesion, jugadorxs: widget.jugadorxs, nueva: widget.nueva)],
      ),
    ),
  );
}

// ─── Plan de un evento ─────────────────────────────────────────

class PlanEventoScreen extends StatefulWidget {
  const PlanEventoScreen({super.key, required this.sesion, required this.evento, this.plan, this.otros = const [], this.equipo = '', this.coaches = const []});
  final Sesion sesion;
  final Evento evento;
  final Map<String, dynamic>? plan;
  final List<Map<String, dynamic>> otros;

  /// Para qué equipo es el plan ('' = toda la liga).
  final String equipo;

  /// Coaches aprobadxs, para elegir quién lo da.
  final List<Map<String, dynamic>> coaches;
  @override
  State<PlanEventoScreen> createState() => _PlanEventoScreenState();
}

class _PlanEventoScreenState extends State<PlanEventoScreen> {
  late final List<Map<String, dynamic>> _bloques = [for (final b in (widget.plan?['bloques'] as List? ?? const [])) Map<String, dynamic>.from(b as Map)];
  late bool _compartido = widget.plan?['compartido'] == true;
  // Quién da el plan (Victor, 2026-11-17).
  late final Set<String> _da = {
    for (final x in (widget.plan?['da'] as List? ?? const [])) x is Map ? '${x['username']}' : '$x',
    if (widget.plan == null) ?widget.sesion.nombre,
  };
  late List<Map<String, dynamic>> _coaches = widget.coaches;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    NivelesCoach.activar(widget.sesion);
    if (_coaches.isEmpty) {
      widget.sesion.api.get('getCoach').then((r) {
        NivelesCoach.actualizar(r['niveles'], widget.sesion);
        if (mounted) setState(() => _coaches = [for (final c in (r['coaches'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)]);
      }, onError: (_) {});
    }
  }

  Future<void> _bloque([int? i]) async {
    final b = i == null ? null : _bloques[i];
    final r = await Navigator.of(context).push<Map<String, dynamic>>(MaterialPageRoute(builder: (_) => BloqueCoachScreen(bloque: b)));
    if (r == null) return;
    setState(() {
      if (i == null) {
        _bloques.add(r);
      } else {
        _bloques[i] = r;
      }
    });
  }

  Future<void> _copiar() async {
    final otros = widget.otros.where((x) => x['id_evento'] != widget.evento.id || '${x['equipo'] ?? ''}' != widget.equipo).toList();
    final x = await abrirHoja<Map<String, dynamic>>(
      context,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Copiar el plan de otro evento', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
            for (final o in otros)
              ListTile(
                leading: const Icon(Symbols.content_copy_rounded),
                title: Text('${_fechaDe(o)}${'${o['equipo'] ?? ''}'.isEmpty ? '' : ' · ${o['equipo']}'}'),
                subtitle: Text(
                  [for (final b in (o['bloques'] as List? ?? const [])) '${(b as Map)['titulo']}'].join(', '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => Navigator.of(c).pop(o),
              ),
          ],
        ),
      ),
    );
    if (x == null) return;
    setState(() {
      _bloques
        ..clear()
        ..addAll([for (final b in (x['bloques'] as List? ?? const [])) Map<String, dynamic>.from(b as Map)]);
    });
  }

  static String _fechaDe(Map o) {
    final d = DateTime.tryParse('${o['fecha']}');
    return d == null ? '${o['fecha']}' : '${Fechas.dia(d)} ${Fechas.corta(d)}';
  }

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    try {
      final r = await widget.sesion.api.post('coachGuardar', {
        'accion': 'plan',
        'idEvento': widget.evento.id,
        'fecha': Fechas.iso(widget.evento.fecha),
        'bloques': jsonEncode(_bloques),
        'compartido': _compartido,
        'equipo': widget.equipo,
        'da': jsonEncode(_da.toList()),
      });
      if (r['exito'] == false) throw ApiException('${r['error']}');
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _guardando = false);
      Avisos(context).mostrar(errorCoach(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final e = widget.evento;
    final min = _bloques.fold<int>(0, (a, b) => a + ((b['minutos'] as num?) ?? 0).toInt());
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barraCoach(
        'Plan del evento',
        acciones: [
          if (widget.otros.any((x) => x['id_evento'] != e.id || '${x['equipo'] ?? ''}' != widget.equipo))
            IconButton(tooltip: 'Copiar de otro evento', onPressed: _copiar, icon: const Icon(Symbols.content_copy_rounded)),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(
            '${e.tipo} · ${Fechas.dia(e.fecha)} ${Fechas.corta(e.fecha)} · ${e.horaInicio}',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.texto),
          ),
          Text(
            [e.lugar, widget.equipo.isEmpty ? 'Toda la liga' : 'Para ${paraPlan(widget.equipo)}'].where((x) => x.isNotEmpty).join(' · '),
            style: TextStyle(color: p.textoSecundario),
          ),
          const SizedBox(height: 14),
          if (_coaches.isNotEmpty) ...[
            Text(
              'Quién lo da',
              style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in _coaches)
                  FilterChip(
                    label: Text('${c['nombre']}'),
                    selected: _da.contains('${c['username']}'),
                    onSelected: (v) => setState(() => v ? _da.add('${c['username']}') : _da.remove('${c['username']}')),
                  ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          if (_bloques.isEmpty) Text('Agrega los bloques del entrenamiento en orden.', style: TextStyle(color: p.textoSecundario)),
          for (var i = 0; i < _bloques.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: p.tarjeta,
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: p.suave,
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(color: p.sobreSuave, fontWeight: FontWeight.w700),
                    ),
                  ),
                  title: Text('${_bloques[i]['titulo']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(['${_bloques[i]['minutos']} min', if ('${_bloques[i]['detalle'] ?? ''}'.isNotEmpty) '${_bloques[i]['detalle']}'].join(' · ')),
                  onTap: () => _bloque(i),
                  trailing: PopupMenuButton<String>(
                    onSelected: (a) => setState(() {
                      final b = _bloques.removeAt(i);
                      if (a == 'subir') _bloques.insert(i - 1, b);
                      if (a == 'bajar') _bloques.insert(i + 1, b);
                    }),
                    itemBuilder: (_) => [
                      if (i > 0) const PopupMenuItem(value: 'subir', child: Text('Subir')),
                      if (i < _bloques.length - 1) const PopupMenuItem(value: 'bajar', child: Text('Bajar')),
                      const PopupMenuItem(value: 'quitar', child: Text('Quitar')),
                    ],
                  ),
                ),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(onPressed: _bloque, icon: const Icon(Symbols.add_rounded), label: const Text('Agregar bloque')),
          ),
          if (min > 0)
            Text(
              'Total: $min minutos',
              style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
            ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(widget.equipo.isEmpty ? 'La liga ve qué veremos' : 'El equipo ve qué veremos'),
            subtitle: const Text('Aparece en el detalle del evento.'),
            value: _compartido,
            onChanged: (v) => setState(() => _compartido = v),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: _guardando ? null : _guardar, child: Text(_bloques.isEmpty && widget.plan != null ? 'Quitar el plan' : 'Guardar')),
        ],
      ),
    );
  }
}

/// Para qué equipo se arma el plan (Victor, 2026-11-17): coach de un equipo,
/// ese; coach de toda la liga, toda la liga o un equipo. Con una sola
/// opción no pregunta. null = canceló.
Future<String?> elegirEquipoPlan(BuildContext context, Map<String, dynamic> d, List<Map<String, dynamic>> hechos) async {
  final equipos = [for (final e in (d['equiposPlan'] as List? ?? const [])) '$e'];
  final opciones = [if (d['deTodaLaLiga'] == true) '', ...equipos];
  if (opciones.isEmpty) return '';
  if (opciones.length == 1) return opciones.first;
  final hay = {for (final x in hechos) '${x['equipo'] ?? ''}'};
  return abrirHoja<String>(
    context,
    builder: (h) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('¿Para quién es el plan?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          ),
          for (final o in opciones)
            ListTile(
              leading: Icon(o.isEmpty ? Symbols.groups_rounded : Symbols.group_rounded),
              title: Text(o.isEmpty ? 'Toda la liga' : o),
              subtitle: Text(hay.contains(o) ? 'Ya tiene plan: editarlo' : 'Sin plan'),
              trailing: hay.contains(o) ? Icon(Symbols.assignment_turned_in_rounded, color: h.pivot.marcaTexto) : null,
              onTap: () => Navigator.of(h).pop(o),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

/// Plan del evento en su detalle (Victor, 2026-11-17: siempre visible, uno
/// por equipo y quién lo da). El resto lo ve si el coach lo compartió.
class PlanEnEvento extends StatefulWidget {
  const PlanEnEvento({super.key, required this.sesion, required this.evento, this.mostrarBotonArmar = true});
  final Sesion sesion;
  final Evento evento;
  final bool mostrarBotonArmar;

  /// Plan ya cargado (Victor, 2026-11-26: que aparezca al abrir el evento).
  /// Se llena al ver la bandeja o el timeline; al abrir el evento se muestra
  /// enseguida y se refresca por detrás.
  static final cache = <String, Map<String, dynamic>>{};
  static final version = ValueNotifier<int>(0);

  static Future<Map<String, dynamic>?> precargar(Sesion s, String idEvento, {bool forzar = false}) async {
    if (!forzar && cache.containsKey(idEvento)) return cache[idEvento];
    final r = await s.api.get('getPlanEvento', {'idEvento': idEvento});
    if (r['exito'] == false) return null;
    return cache[idEvento] = r;
  }

  @override
  State<PlanEnEvento> createState() => _PlanEnEventoState();
}

class _PlanEnEventoState extends State<PlanEnEvento> {
  late Map<String, dynamic>? _r = PlanEnEvento.cache[widget.evento.id];

  @override
  void initState() {
    super.initState();
    PlanEnEvento.version.addListener(_alCambiarVersion);
    _cargar();
  }

  @override
  void dispose() {
    PlanEnEvento.version.removeListener(_alCambiarVersion);
    super.dispose();
  }

  void _alCambiarVersion() {
    if (mounted) setState(() => _r = PlanEnEvento.cache[widget.evento.id]);
  }

  Future<void> _cargar() async {
    try {
      final r = await PlanEnEvento.precargar(widget.sesion, widget.evento.id, forzar: true);
      if (mounted && r != null) setState(() => _r = r);
    } catch (_) {
      if (mounted) setState(() => _r ??= const {});
    }
  }

  List<Map<String, dynamic>> get _planes => [for (final x in (_r?['planes'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];

  /// Desde el detalle usa el mismo asistente de Progreso (QA 2026-11-27).
  Future<void> _armar() async {
    final ok = await SubAjustes.abrir<bool>(context, ArmarPlanScreen(sesion: widget.sesion, entrenamientos: [widget.evento], inicial: widget.evento));
    if (ok == true) {
      await _cargar();
      PlanEnEvento.version.value++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final esCoach = _r?['esCoach'] == true;
    final planes = _planes;
    final varios = planes.length > 1 || planes.any((x) => '${x['equipo'] ?? ''}'.isNotEmpty);
    final evaluar = esCoach && widget.evento.finalizado && FuncionesLiga.coach(widget.sesion);
    // Sin plan (Victor, 2026-12-06): nada de tarjeta vacía. En el detalle, el
    // botón Armar plan vive en la barra superior a la derecha (Victor, 2026-12-08).
    if (_r == null || (planes.isEmpty && !evaluar)) {
      if (!widget.mostrarBotonArmar) return const SizedBox.shrink();
      return AnimatedSize(
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        child: _r != null && esCoach && !widget.evento.finalizado
            ? Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(onPressed: _armar, icon: const Icon(Symbols.assignment_rounded), label: const Text('Armar plan')),
                ),
              )
            : const SizedBox(width: double.infinity),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Symbols.assignment_rounded, color: p.marcaTexto),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Plan del evento',
                    style: TextStyle(fontWeight: FontWeight.w800, color: p.texto),
                  ),
                ),
                if (esCoach) TextButton(onPressed: _armar, child: Text(planes.isEmpty ? 'Armar' : 'Armar o editar')),
              ],
            ),
            if (planes.isEmpty) Text('Todavía sin plan.', style: TextStyle(color: p.textoSecundario)),
            for (final pl in planes) ...[
              if (varios)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    paraPlan('${pl['equipo'] ?? ''}'),
                    style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                  ),
                ),
              if ((pl['da'] as List? ?? const []).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Lo da: ${[for (final d in pl['da'] as List) '${(d as Map)['nombre']}'].join(', ')}',
                    style: TextStyle(fontSize: 13, color: p.textoSecundario),
                  ),
                ),
              for (final b in (pl['bloques'] as List? ?? const []))
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('• ${(b as Map)['titulo']}${(b['minutos'] as num? ?? 0) > 0 ? ' (${b['minutos']} min)' : ''}', style: TextStyle(color: p.texto)),
                ),
              if (esCoach && pl['compartido'] != true)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('Solo lo ve el equipo técnico.', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                ),
            ],
            // Al terminar: los entrenamientos se evalúan siempre desde aquí
            // (Victor, 2026-11-19); el resto, feedback por persona.
            if (evaluar)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                // Una sola pantalla para evaluar, sea el evento que sea (Victor, 2026-11-20).
                child: FilledButton.icon(
                  onPressed: () => EvaluarScreen.abrir(context, widget.sesion, {
                    'idEvento': widget.evento.id,
                    'fecha': Fechas.iso(widget.evento.fecha),
                    'tipo': widget.evento.tipo,
                  }),
                  icon: const Icon(Symbols.rate_review_rounded),
                  label: const Text('Evaluar'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ─── Ficha deportiva ───────────────────────────────────────────────────────

const _niveles = {'no': 'Aún no', 'proceso': 'En proceso', 'logrado': 'Logrado'};

/// Quién ve una nota, feedback o prueba (Victor, 2026-11-17): Usuarios (la
/// persona), Pivots, Coaches, cada uno por separado; "Yo" = solo quien la
/// escribe. Se guarda "jugadorx,pivots" o "yo". Los valores viejos de uno
/// solo eran escalonados.
Set<String> quienVeDe(String v) => switch (v.trim()) {
  'jugadorx' => {'jugadorx', 'pivots', 'coaches'},
  'pivots' => {'pivots', 'coaches'},
  'coaches' => {'coaches'},
  final s => {
    for (final x in s.split(','))
      if (const ['jugadorx', 'pivots', 'coaches'].contains(x.trim())) x.trim(),
  },
};

// Con una sola opción lleva coma, para no leerse como los valores viejos.
String _codigoQuienVe(Set<String> s) => s.isEmpty ? 'yo' : '${const ['jugadorx', 'pivots', 'coaches'].where(s.contains).join(',')}${s.length == 1 ? ',' : ''}';

const _opcionesQuienVe = [
  ('jugadorx', 'Usuarios', Symbols.person_outline_rounded),
  ('pivots', 'Pivots', Symbols.shield_rounded),
  ('coaches', 'Equipo técnico', Symbols.sports_rounded),
];

/// "Usuarios y Pivots", "Solo yo".
String textoQuienVe(String v) {
  final s = quienVeDe(v);
  final l = [
    for (final o in _opcionesQuienVe)
      if (s.contains(o.$1)) o.$2,
  ];
  return l.isEmpty ? 'Solo yo' : (l.length > 1 ? '${l.sublist(0, l.length - 1).join(', ')} y ${l.last}' : l.first);
}

class QuienVe extends StatelessWidget {
  const QuienVe({super.key, required this.valor, required this.alCambiar});
  final String valor;
  final ValueChanged<String> alCambiar;

  @override
  Widget build(BuildContext context) {
    final s = quienVeDe(valor);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final o in _opcionesQuienVe)
          // Sin la marca de elegido: tapaba el ícono (QA 2026-12-03); lo
          // elegido se ve por el color.
          FilterChip(
            showCheckmark: false,
            avatar: Icon(o.$3, size: 16),
            label: Text(o.$2),
            selected: s.contains(o.$1),
            onSelected: (v) => alCambiar(
              _codigoQuienVe(
                {...s}
                  ..removeWhere((x) => x == o.$1)
                  ..addAll([if (v) o.$1]),
              ),
            ),
          ),
        FilterChip(
          showCheckmark: false,
          avatar: const Icon(Symbols.lock_outline_rounded, size: 16),
          label: const Text('Yo'),
          selected: s.isEmpty,
          onSelected: (_) => alCambiar('yo'),
        ),
      ],
    );
  }
}

class FichaDeportivaScreen extends StatefulWidget {
  const FichaDeportivaScreen({super.key, required this.sesion, this.username, this.nombre, this.embebida = false, this.altoSuperior = 0});
  final Sesion sesion;

  /// Dentro de Entrenamiento (sin su propia barra).
  final bool embebida;

  /// Espacio de más arriba cuando va dentro de una pestaña de Progreso, para
  /// que la fila de pills no tape el contenido (Victor, 2026-12-09).
  final double altoSuperior;

  /// Sin username: la propia (desde Ajustes).
  final String? username;
  final String? nombre;
  @override
  State<FichaDeportivaScreen> createState() => _FichaDeportivaScreenState();
}

class _FichaDeportivaScreenState extends State<FichaDeportivaScreen> {
  Map<String, dynamic>? _d;
  String? _error_;
  Sesion get s => widget.sesion;
  bool get _puedeEditar => _d?['puedeEditar'] == true;

  /// Roles reales de la persona en su ficha de Equipo (`Integrante.roles`):
  /// el progreso por rol se arma solo con ellos (Victor, 2026-12-11).
  List<String> _rolesPersona = const [];

  @override
  void initState() {
    super.initState();
    NivelesCoach.activar(s);
    _cargar();
    _cargarRoles();
  }

  /// Los roles salen de la lista de Equipo (la misma que ve el resto de la
  /// app), no de un rol por defecto (Victor, 2026-12-11).
  Future<void> _cargarRoles() async {
    try {
      final repo = EquipoRepo.de(s);
      await repo.cargar();
      final p = repo.persona(widget.username ?? s.nombre ?? '');
      if (!mounted) return;
      setState(() => _rolesPersona = p?.roles ?? const []);
    } catch (_) {}
  }

  Future<void> _cargar() async {
    try {
      // Tus ingresos se pide a la vez y el Resumen aparece todo junto
      // (Victor, 18-12-2026: la tarjeta llegaba después).
      final res = await Future.wait<Object?>([
        s.api.get('getFichaDeportiva', {'username': ?widget.username, if (s.adminToken != null) 'adminToken': s.adminToken}),
        if (widget.embebida && widget.username == null && s.esCoach) TusIngresosTarjeta.precargar(s),
      ]);
      final r = res.first as Map<String, dynamic>;
      NivelesCoach.actualizar(r['niveles'], s);
      if (r['exito'] == false) throw ApiException('${r['error']}');
      if (mounted) setState(() => _d = r);
    } catch (e) {
      if (mounted) setState(() => _error_ = errorCoach(e));
    }
  }

  Future<bool> _guardar(Map<String, Object?> q) async {
    try {
      final r = await s.api.post('coachGuardar', {'username': _d?['username'], ...q});
      if (r['exito'] == false) throw ApiException('${r['error']}');
      await _cargar();
      return true;
    } catch (e) {
      if (mounted) Avisos(context).mostrar(errorCoach(e), error: true);
      return false;
    }
  }

  Future<void> _evaluar(Map h) async {
    final n = await abrirHoja<String>(
      context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('${h['nombre']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
            for (final x in _niveles.entries)
              ListTile(
                leading: Icon(x.key == h['nivel'] ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded),
                title: Text(x.value),
                onTap: () => Navigator.of(c).pop(x.key),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (n == null || n == h['nivel']) return;
    await _guardar({'accion': 'evaluar', 'habilidadId': h['id'], 'nivel': n});
  }

  Future<void> _nuevaMarca(Map<String, dynamic> pr) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => NuevaMarcaScreen(
          sesion: widget.sesion,
          pr: pr,
          username: _d?['username'] ?? '',
          alGuardar: (v) async {
            await _guardar({'accion': 'marca', 'pruebaId': pr['id'], 'username': _d?['username'], 'valor': v, 'fecha': Fechas.iso(Fechas.hoy())});
            await _cargar();
          },
        ),
      ),
    );
    if (ok == true && mounted) Avisos(context).mostrar('Marca guardada');
  }

  Future<void> _nuevaNota() async {
    final r = await abrirFormulario<(String, bool, String)>(context, pieFijo: true, builder: (_) => const _EditorNota());
    if (r == null) return;
    if (await _guardar({'accion': 'nota', 'texto': r.$1, 'porVoz': r.$2, 'visible': r.$3}) && mounted) {
      Avisos(context).mostrar('Nota guardada');
    }
  }

  // Uno abierto a la vez: Estás trabajando o un logro (Victor, 2026-12-06).
  String? _abiertoProgreso = 'trabajando';
  void _alternar(String k) => setState(() => _abiertoProgreso = _abiertoProgreso == k ? null : k);

  /// Las habilidades de un nivel, por grupo.
  /// Habilidades de un nivel por grupo. Con [logros], un grupo completo es un
  /// logro plegado (Victor, 2026-11-27); dentro de un nivel completo, no.
  Widget _filaHab(BuildContext context, Map<String, dynamic> h) {
    final fecha = h['fecha'] == null ? null : 'Desde el ${Fechas.corta(DateTime.parse('${h['fecha']}').toLocal())}';
    // Sin los roles al lado de cada habilidad (Victor, 18-12-2026): con muchos
    // roles se rompía y se confundía con el estado.
    final pie = fecha == null ? null : Text(fecha);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text('${h['nombre']}', style: const TextStyle(fontSize: 15)),
      subtitle: pie,
      trailing: _Nivel(nivel: h['nivel'] as String?),
      onTap: _puedeEditar ? () => _evaluar(h) : null,
    );
  }

  List<Widget> _filasNivel(BuildContext context, List<Map<String, dynamic>> habs, String nivel, [Map<String, String>? logros, VoidCallback? alHistorial]) {
    final g = <String, List<Map<String, dynamic>>>{};
    for (final h in habs.where((h) => '${h['tipo'] ?? NivelesCoach.primero}' == nivel)) {
      (g['${h['categoria']}'] ??= []).add(h);
    }
    return [
      for (final c in g.entries)
        // Los grupos en curso pasan a En lo que estás trabajando: se pliegan
        // sin cortar (Victor, 2026-12-17).
        AnimatedSize(
          key: ValueKey('g${nivel}|${c.key}'),
          duration: Movimiento.medio,
          curve: Movimiento.curva,
          alignment: Alignment.topCenter,
          child: _grupoNivel(context, c.key, c.value, nivel, logros, alHistorial),
        ),
    ];
  }

  /// Un grupo de habilidades de un nivel (Victor, 2026-12-17): logro plegado,
  /// grupo en curso (oculto porque está en En lo que estás trabajando) o el
  /// título con sus habilidades.
  Widget _grupoNivel(BuildContext context, String nombre, List<Map<String, dynamic>> hs, String nivel, Map<String, String>? logros, VoidCallback? alHistorial) {
    final p = context.pivot;
    if (logros?['$nivel|$nombre'] case final fecha?) {
      return _LogroNivel(
        titulo: nombre,
        fecha: fecha,
        grupo: true,
        abierto: _abiertoProgreso == '$nivel|$nombre',
        alAbrir: () => _alternar('$nivel|$nombre'),
        hijos: [for (final h in hs) _filaHab(context, h)],
        alHistorial: alHistorial,
      );
    }
    if (logros != null) {
      // Los grupos en curso están en En lo que estás trabajando (Victor, 2026-12-06).
      return const SizedBox(width: double.infinity);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Text(nombre.toUpperCase(), style: PivotEstilos.tituloSeccion(p)),
        const SizedBox(height: 4),
        for (final h in hs) _filaHab(context, h),
      ],
    );
  }

  /// Un nivel de Progreso (Victor, 2026-12-17): logro plegado, nivel completo
  /// que se ve en «Ver todos» (se pliega) o nivel en curso con sus grupos.
  Widget _bloqueNivel(
    BuildContext context,
    NivelCoach n,
    List<Map<String, dynamic>> habs,
    Map<String, String> logros,
    String? ultimoLogro,
    Map<String, String> logrosVisibles,
    VoidCallback? alHistorial,
  ) {
    final p = context.pivot;
    if (logros.containsKey(n.clave) && n.clave == ultimoLogro) {
      return _LogroNivel(
        titulo: n.nombre,
        fecha: logros[n.clave]!,
        abierto: _abiertoProgreso == n.clave,
        alAbrir: () => _alternar(n.clave),
        hijos: _filasNivel(context, habs, n.clave),
        alHistorial: alHistorial,
      );
    }
    // Nivel ya completo que no es el último: se ve en «Ver todos».
    if (logros.containsKey(n.clave)) return const SizedBox(width: double.infinity);
    // Nivel en curso: solo sus grupos ya completos, como logros.
    if (logrosVisibles.keys.any((k) => k.startsWith('${n.clave}|'))) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 20),
          Text(
            n.nombre,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.texto),
          ),
          Text(
            '${habs.where((h) => '${h['tipo'] ?? NivelesCoach.primero}' == n.clave && h['nivel'] == 'logrado').length} de ${habs.where((h) => '${h['tipo'] ?? NivelesCoach.primero}' == n.clave).length} logradas · ${n.textoRegla}',
            style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
          ),
          ..._filasNivel(context, habs, n.clave, logrosVisibles, alHistorial),
        ],
      );
    }
    return const SizedBox(width: double.infinity);
  }

  /// Nombre lindo de un logro guardado como clave (Victor, 2026-12-09):
  /// `nivel` para un nivel completo y `nivel|grupo` para un grupo completo.
  String _tituloLogro(String clave) {
    final partes = clave.split('|');
    final nivel = NivelesCoach.lista.where((n) => n.clave == partes.first).firstOrNull;
    final nombreNivel = nivel?.nombre ?? partes.first;
    if (partes.length > 1) return 'Grupo completo: ${partes[1]}';
    return 'Nivel completo: $nombreNivel';
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    final habs = [for (final h in (d?['habilidades'] as List? ?? const [])) Map<String, dynamic>.from(h as Map)];
    final logros = {for (final x in (d?['logros'] as List? ?? const [])) '${(x as Map)['clave']}': '${x['fecha'] ?? ''}'};
    // Logros completados: solo se muestra el último y, si hay más, un botón
    // para verlos todos (Victor, 2026-12-09).
    final entradasLogro = [for (final e in logros.entries) (clave: e.key, titulo: _tituloLogro(e.key), fecha: e.value)]
      ..sort((a, b) => b.fecha.compareTo(a.fecha));
    final ultimoLogro = entradasLogro.isEmpty ? null : entradasLogro.first.clave;
    final logrosVisibles = {
      for (final e in logros.entries)
        if (e.key == ultimoLogro) e.key: e.value,
    };
    final notas = [for (final n in (d?['notas'] as List? ?? const [])) Map<String, dynamic>.from(n as Map)];
    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: widget.embebida ? Colors.transparent : null,
      // Sin la lista de habilidades en la barra al ver el progreso de otra
      // persona: crear y editar habilidades es en Contenidos, no acá
      // (Victor, 2026-12-11).
      appBar: widget.embebida ? null : barraCoach(widget.username == null ? 'Mi progreso' : 'Progreso de ${widget.nombre ?? 'la persona'}'),
      // En la página de otra persona: Evaluar (abre la evaluación ya en sus
      // habilidades) y la nota como botón chico (Victor, 18-12-2026).
      floatingActionButton: !_puedeEditar
          ? null
          : widget.username == null || widget.username == s.nombre
          ? FloatingActionButton.extended(onPressed: _nuevaNota, icon: const Icon(Symbols.mic_none_rounded), label: const Text('Nota'))
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FloatingActionButton.small(heroTag: 'nota-persona', tooltip: 'Nota', onPressed: _nuevaNota, child: const Icon(Symbols.mic_none_rounded)),
                const SizedBox(height: 10),
                FloatingActionButton.extended(
                  heroTag: 'evaluar-persona',
                  onPressed: () async {
                    final ok = await abrirNuevaEvaluacion(
                      context,
                      sesion: s,
                      personas: const [],
                      sugeridas: const {},
                      persona: {'username': widget.username, 'nombre': widget.nombre ?? widget.username},
                    );
                    if (ok) await _cargar();
                  },
                  icon: const Icon(Symbols.fact_check_rounded),
                  label: const Text('Evaluar'),
                ),
              ],
            ),
      body: AnimatedSwitcher(
        duration: Movimiento.medio,
        child: d == null
            ? (_error_ == null
                  ? Esqueleto(
                      key: const ValueKey('c'),
                      forma: FormaEsqueleto.ajustes,
                      // Debajo de la barra de vidrio de Progreso (Victor,
                      // 2026-12-10).
                      arriba: widget.embebida ? arribaContenidoProgreso(context) : null,
                    )
                  : Center(key: const ValueKey('e'), child: Text(_error_!)))
            : ListView(
                key: const ValueKey('l'),
                // Embebida en Progreso no hay barra propia: arriba está la
                // barra de vidrio con las pills y el aire de abajo (Victor,
                // 2026-12-10).
                padding: EdgeInsets.fromLTRB(
                  16,
                  (widget.embebida ? arribaContenidoProgreso(context) + widget.altoSuperior : aireArriba(context) + widget.altoSuperior),
                  16,
                  aireAbajo(context),
                ),
                children: [
                  // Estadísticas arriba del Resumen (Victor, 2026-12-09): la
                  // vista corta de la persona y, según el rol, la de la liga.
                  // Solo dentro de Entrenamiento; en la subsección suelta no.
                  // Todos los grupos en curso en una sola tarjeta (Victor,
                  // 2026-12-06), arriba de todo como en el mockup (2026-12-11).
                  EnLoQueTrabajas(
                    deOtra: widget.username != null && widget.username != s.nombre,
                    habs: habs,
                    completos: logros,
                    fila: (h) => _filaHab(context, h),
                    abierto: _abiertoProgreso == 'trabajando',
                    alAbrir: () => _alternar('trabajando'),
                  ),
                  if (widget.embebida && widget.username == null) ...[const SizedBox(height: 12), EstadisticasBloque(sesion: s, conSelector: true)],
                  // Curva de los últimos meses y por qué avanzas lento, en lugar de
                  // la barra y las asistencias (Victor, 2026-12-05).
                  if (habs.isNotEmpty) CurvaProgreso(habs: habs),
                  if (widget.username == null) PorQueAvanzas(d: d, habs: habs, sesion: s),
                  // Por rol (Victor, 2026-12-10): solo con los roles reales de
                  // su ficha y si alguno tiene habilidades logradas; sin roles,
                  // no se muestra (Victor, 2026-12-11).
                  _PorRol(
                    habs: habs,
                    rolesPersona: _rolesPersona,
                    sesion: widget.username == null || widget.username == s.nombre ? s : null,
                    alCambiarRoles: () async {
                      await EquipoRepo.de(s).cargar(forzar: true);
                      await _cargarRoles();
                    },
                  ),
                  // Por niveles de la liga (Victor, 2026-11-27): un nivel completo es
                  // un logro y sus habilidades se pliegan; también cada grupo completo.
                  // Sin el título «Logros» (Victor, notas del doc).
                  // Solo los grupos de su equipo (Victor, 18-12-2026).
                  for (final n in NivelesCoach.paraPersona(s, widget.username, habs))
                    if (habs.any((h) => '${h['tipo'] ?? NivelesCoach.primero}' == n.clave))
                      // Un nivel pasa de "en curso" a "completo" (o al revés)
                      // sin cortar (Victor, 2026-12-17).
                      AnimatedSize(
                        key: ValueKey('nivel-${n.clave}'),
                        duration: Movimiento.medio,
                        curve: Movimiento.curva,
                        alignment: Alignment.topCenter,
                        child: _bloqueNivel(
                          context,
                          n,
                          habs,
                          logros,
                          ultimoLogro,
                          logrosVisibles,
                          entradasLogro.length > 1 ? () => SubAjustes.abrir<void>(context, _TodosLosLogros(entradas: entradasLogro)) : null,
                        ),
                      ),
                  _ProgresoFicha(
                    d: d,
                    puedeEditar: _puedeEditar,
                    esPropia: widget.username == null || widget.username == s.nombre,
                    alMarca: (pr) => _nuevaMarca(pr),
                  ),
                  // Resultados de cursos (Victor, 2026-12-06).
                  CursosDePersona(sesion: s, username: widget.username),
                  // Sin notas no se muestra nada; con notas, la última en una tarjeta
                  // que abre el historial (Victor, 2026-12-06).
                  if (notas.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    TarjetaUltimo(
                      etiqueta: notas.first['porVoz'] == true ? 'Tu última nota de voz' : 'Tu última nota',
                      texto: '${notas.first['texto']}',
                      pie: '${notas.first['coachNombre']} · ${Fechas.corta(DateTime.parse('${notas.first['fecha']}').toLocal())}',
                      icono: notas.first['porVoz'] == true ? Symbols.mic_none_rounded : Symbols.sticky_note_2_rounded,
                      cantidad: notas.length,
                      alTocar: () => SubAjustes.abrir<void>(
                        context,
                        _HistorialNotas(
                          notas: notas,
                          puedeBorrar: _puedeEditar,
                          yo: s.nombre ?? '',
                          alBorrar: (n) => _guardar({'accion': 'borrarNota', 'id': n['id']}),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Nivel y próximo paso (Victor, 2026-11-26, etapa 2): en qué nivel está la
/// persona, qué le falta para el siguiente y lo que está trabajando.
/// Un nivel completo (Victor, 2026-11-27): se ve como logro y sus habilidades
/// quedan plegadas; se abren tocándolo.
class _LogroNivel extends StatelessWidget {
  const _LogroNivel({
    required this.titulo,
    required this.fecha,
    required this.abierto,
    required this.alAbrir,
    required this.hijos,
    this.grupo = false,
    this.alHistorial,
  });
  final String titulo;

  /// «Ver historial de logros» dentro de la tarjeta, como «Ver historial de
  /// feedback» (Victor, 2026-12-10). Solo en el último logro.
  final VoidCallback? alHistorial;

  /// Un grupo dentro de un nivel (más chico, con menos espacio arriba).
  final bool grupo;
  final String fecha;
  final bool abierto;
  final VoidCallback alAbrir;
  final List<Widget> hijos;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final (degradado, sobre) = PivotPaleta.seccion('entrenamientos', Theme.of(context).brightness);
    final cuando = DateTime.tryParse(fecha)?.toLocal();
    return Padding(
      padding: EdgeInsets.only(top: grupo ? 10 : 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: p.tarjeta,
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  onTap: alAbrir,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Container(
                          width: grupo ? 36 : 44,
                          height: grupo ? 36 : 44,
                          decoration: BoxDecoration(gradient: degradado, borderRadius: BorderRadius.circular(PivotRadios.chip + 2)),
                          child: Icon(grupo ? Symbols.verified_rounded : Symbols.military_tech_rounded, color: sobre, size: grupo ? 20 : 24),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                grupo ? 'Grupo completo' : 'Logro completado',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.marcaTexto),
                              ),
                              Text(
                                titulo,
                                style: TextStyle(fontSize: grupo ? 15 : 16, fontWeight: FontWeight.w800, color: p.texto),
                              ),
                              Text(
                                abierto
                                    ? 'Toca para plegar sus habilidades'
                                    : (cuando == null ? 'Toca para ver sus habilidades' : 'Desde el ${Fechas.corta(cuando)} · toca para ver sus habilidades'),
                                style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                              ),
                            ],
                          ),
                        ),
                        AnimatedRotation(
                          turns: abierto ? 0.5 : 0,
                          duration: Movimiento.medio,
                          child: Icon(Symbols.expand_more_rounded, color: p.textoSecundario),
                        ),
                      ],
                    ),
                  ),
                ),
                // Las habilidades se abren dentro de la misma tarjeta, sin saltos (Victor, 2026-12-06).
                Plegable(
                  abierto: abierto,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 10, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...hijos,
                        if (alHistorial != null)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: alHistorial,
                              icon: const Icon(Symbols.history_rounded),
                              label: const Text('Ver historial de logros'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Nivel extends StatelessWidget {
  const _Nivel({required this.nivel});
  final String? nivel;
  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final (fondo, texto) = switch (nivel) {
      'logrado' => (p.marca, p.sobreMarca),
      'proceso' => (p.suave, p.sobreSuave),
      _ => (p.apagadoFondo, p.textoSecundario),
    };
    return AnimatedContainer(
      duration: Movimiento.corto,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(PivotRadios.chip)),
      child: Text(
        nivel == null ? 'Sin evaluar' : _niveles[nivel]!,
        style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: texto),
      ),
    );
  }
}

/// Nota escrita o dictada, y quién más la ve.
class _EditorNota extends StatefulWidget {
  const _EditorNota();
  @override
  State<_EditorNota> createState() => _EditorNotaState();
}

class _EditorNotaState extends State<_EditorNota> {
  final _texto = TextEditingController();
  bool _porVoz = false;
  String _visible = 'jugadorx,';

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  void _guardar() => Navigator.of(context).pop((_texto.text.trim(), _porVoz, _visible));

  @override
  Widget build(BuildContext context) {
    return HojaBase(
      titulo: 'Nueva nota',
      hayCambios: _texto.text.trim().isNotEmpty,
      accion: ('Guardar nota', _texto.text.trim().isEmpty ? null : _guardar),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _texto,
            minLines: 3,
            maxLines: 8,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Ej. Mejoró el T-stop; le cuesta caer en dos rodillas.',
              suffixIcon: BotonDictar(controlador: _texto, alDictar: () => setState(() => _porVoz = true)),
            ),
          ),
          const SizedBox(height: 12),
          const Text('¿Quién la ve?', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          QuienVe(valor: _visible, alCambiar: (v) => setState(() => _visible = v)),
        ],
      ),
    );
  }
}

// ─── Pivots: coaches de la liga ────────────────────────────────────────────

/// Elige qué equipos lleva un coach. Vacío = todos. Null si se cancela.
Future<List<String>?> elegirEquiposCoach(BuildContext context, Sesion s, List<String> actuales) async {
  List<String> equipos;
  try {
    final r = await s.api.get('getTiers', {'adminToken': s.adminToken});
    equipos = [for (final t in (r['tiers'] as List? ?? const [])) '${(t as Map)['nombre']}'];
  } catch (_) {
    equipos = const [];
  }
  if (!context.mounted) return null;
  final sel = {...actuales};
  return abrirHoja<List<String>>(
    context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('¿Qué equipos lleva?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Ve y sigue solo a la gente de esos equipos.', style: TextStyle(fontSize: 13, color: c.pivot.textoSecundario)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(label: const Text('Todos'), selected: sel.isEmpty, onSelected: (_) => set(sel.clear)),
                  for (final e in equipos) FilterChip(label: Text(e), selected: sel.contains(e), onSelected: (v) => set(() => v ? sel.add(e) : sel.remove(e))),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: () => Navigator.of(c).pop(sel.toList()), child: const Text('Listo')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class CoachesScreen extends StatefulWidget {
  const CoachesScreen({super.key, required this.sesion});
  final Sesion sesion;
  @override
  State<CoachesScreen> createState() => _CoachesScreenState();
}

class _CoachesScreenState extends State<CoachesScreen> {
  List<Map<String, dynamic>>? _l;
  Sesion get s => widget.sesion;

  @override
  void initState() {
    super.initState();
    _llamar({'accion': 'listar'});
  }

  Future<void> _llamar(Map<String, Object?> q) async {
    try {
      final r = await s.api.post('adminCoaches', {'adminToken': s.adminToken, ...q});
      if (r['exito'] == false) throw ApiException('${r['error']}');
      if (mounted) setState(() => _l = [for (final c in (r['coaches'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)]);
    } catch (e) {
      if (mounted) Avisos(context).mostrar(errorCoach(e), error: true);
    }
  }

  Future<void> _nombrar() async {
    final elegida = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => NombrarCoachScreen(sesion: s, coaches: _l ?? const []),
      ),
    );
    if (elegida == null || !mounted) return;
    final eq = await elegirEquiposCoach(context, s, const []);
    if (eq == null) return;
    await _llamar({'accion': 'nombrar', 'username': elegida['nombre'], 'equipos': jsonEncode(eq)});
  }

  Future<void> _opciones(Map<String, dynamic> c) async {
    final a = await abrirHoja<String>(
      context,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('${c['nombre']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
            if (c['estado'] == 'pendiente')
              ListTile(leading: const Icon(Symbols.check_rounded), title: const Text('Aprobar'), onTap: () => Navigator.of(h).pop('aprobar')),
            if (c['estado'] == 'aprobado')
              ListTile(leading: const Icon(Symbols.groups_rounded), title: const Text('Cambiar equipos'), onTap: () => Navigator.of(h).pop('equipos')),
            ListTile(
              leading: Icon(Symbols.person_remove_rounded, color: h.pivot.marcaTexto),
              title: Text(
                c['estado'] == 'pendiente' ? 'Rechazar solicitud' : ('${c['username']}' == s.nombre ? 'Dejar el equipo técnico' : 'Quitar del equipo técnico'),
                style: TextStyle(color: h.pivot.marcaTexto),
              ),
              onTap: () => Navigator.of(h).pop(c['estado'] == 'pendiente' ? 'rechazar' : 'quitar'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (a == null || !mounted) return;
    if (a == 'aprobar' || a == 'equipos') {
      final eq = await elegirEquiposCoach(context, s, [for (final e in (c['equipos'] as List? ?? const [])) '$e']);
      if (eq == null) return;
      await _llamar({'accion': a, 'username': c['username'], 'equipos': jsonEncode(eq)});
    } else {
      await _llamar({'accion': a, 'username': c['username']});
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _l;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barraCoach('Equipo técnico'),
      body: l == null
          ? const Esqueleto()
          : ListView(
              padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
              children: [
                Text(
                  'El equipo técnico ve a la gente de sus equipos (sin datos de salud), sigue su progreso, arma el plan de cada evento y toma asistencia.',
                  style: TextStyle(fontSize: 14, height: 1.35, color: p.texto),
                ),
                const SizedBox(height: 12),
                if (l.isEmpty)
                  TarjetaCrear(
                    icono: Symbols.badge_rounded,
                    seccion: 'entrenamientos',
                    titulo: 'Todavía no hay nadie en el equipo técnico',
                    texto: 'Quienes siguen el progreso del equipo aparecen aquí.',
                  ),
                for (final c in l)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: AvatarPersona(nombre: '${c['nombre']}', foto: '${c['foto'] ?? ''}', tamano: 44),
                    // Con sus funciones técnicas en pills (Victor, 2026-12-03).
                    title: Row(
                      children: [
                        Flexible(
                          child: Text(
                            '${c['nombre']}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 6),
                        PillsFunciones(funciones: [for (final f in (c['funciones'] as List? ?? const [])) '$f'], siempre: c['estado'] != 'pendiente'),
                      ],
                    ),
                    subtitle: Text(
                      c['estado'] == 'pendiente'
                          ? 'Pidió sumarse al equipo técnico${'${c['mensaje'] ?? ''}'.isEmpty ? '' : ': ${c['mensaje']}'}'
                          : ((c['equipos'] as List? ?? const []).isEmpty ? 'Todos los equipos' : (c['equipos'] as List).join(' · ')),
                    ),
                    trailing: const Icon(Symbols.more_horiz_rounded),
                    onTap: () => _opciones(c),
                  ),
                // Debajo del último coach, siempre visible (QA 2026-11-26: antes
                // estaba arriba y desaparecía cuando no había coaches).
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: OutlinedButton.icon(
                    onPressed: _nombrar,
                    icon: const Icon(Symbols.add_rounded),
                    label: const Text('Sumar al equipo técnico'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Subsección para marcar habilidades por grupos desplegables (reemplaza el
/// bottom sheet; Victor, 2026-12-09).
class HabilidadesEvaluarScreen extends StatefulWidget {
  const HabilidadesEvaluarScreen({
    super.key,
    required this.sesion,
    required this.username,
    required this.nombre,
    required this.cambiosIniciales,
    this.embebida = false,
    this.alCambiar,
    this.consulta,
  });
  final Sesion sesion;
  final String username, nombre;
  final Map<String, String> cambiosIniciales;

  /// Búsqueda que viene de afuera (Nueva evaluación pone el buscador fijo
  /// arriba, Victor 18-12-2026). Con ella, no se muestra el buscador propio.
  final String? consulta;

  /// Dentro de la tarjeta de Evaluar (Victor, 2026-12-08: los grupos ahí
  /// mismo, sin botón ni otra pantalla). Los cambios se escriben directo en
  /// [cambiosIniciales] y se avisa con [alCambiar].
  final bool embebida;
  final VoidCallback? alCambiar;

  @override
  State<HabilidadesEvaluarScreen> createState() => _HabilidadesEvaluarScreenState();
}

class _HabilidadesEvaluarScreenState extends State<HabilidadesEvaluarScreen> {
  List<Map<String, dynamic>>? _habs;
  late final Map<String, String> _cambios = widget.embebida ? widget.cambiosIniciales : Map<String, String>.from(widget.cambiosIniciales);
  final _ctlQ = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _ctlQ.dispose();
    super.dispose();
  }

  final Set<String> _abiertos = {};

  /// Roles de la persona (Victor, 2026-12-09): primero se califican las
  /// habilidades de sus roles y las que no tienen rol.
  List<String> _rolesPersona = const [];

  /// Se pudieron leer sus roles de la ficha. Si no, se muestran todas.
  bool _rolesOk = false;

  /// «Ver todas»: las habilidades de otros roles, al final y a pedido.
  bool _verTodas = false;

  /// Grupos que la persona ya domina: abajo y a pedido (Victor, 18-12-2026).
  bool _verDominadas = false;

  String get _consulta => widget.consulta ?? _q;

  /// Todas sus habilidades del grupo ya estaban en Sí antes de esta evaluación.
  bool _dominado(List<Map<String, dynamic>> l) => l.isNotEmpty && l.every((h) => h['nivel'] == 'logrado');

  @override
  void initState() {
    super.initState();
    NivelesCoach.activar(widget.sesion);
    widget.sesion.api
        .get('getFichaDeportiva', {'username': widget.username, 'todas': 'true'})
        .then(
          (r) {
            if (mounted) setState(() => _habs = [for (final h in (r['habilidades'] as List? ?? const [])) Map<String, dynamic>.from(h as Map)]);
          },
          onError: (_) {
            if (mounted) setState(() => _habs = const []);
          },
        );
    _cargarRoles();
  }

  /// Los roles salen de la ficha de la persona en Equipo (`getEquipo`), que es
  /// la misma lista que usa el resto de la app (Victor, 2026-12-09).
  Future<void> _cargarRoles() async {
    try {
      final repo = EquipoRepo.de(widget.sesion);
      await repo.cargar();
      final p = repo.persona(widget.username);
      if (!mounted) return;
      setState(() {
        _rolesPersona = p?.roles ?? const [];
        _rolesOk = p != null;
      });
    } catch (_) {
      if (mounted) setState(() => _rolesOk = false);
    }
  }

  String? _nivel(Map<String, dynamic> h) => _cambios['${h['id']}'] ?? (h['nivel'] as String?);

  /// Roles de jugador de la habilidad, en minúsculas para comparar
  /// (Victor, 2026-12-09).
  List<String> _rolesDe(Map<String, dynamic> h) => [for (final r in (h['roles'] as List? ?? const [])) '$r'.toLowerCase()];

  /// Aplica a la persona: no tiene rol propio o comparte alguno con ella
  /// (Victor, 2026-12-09).
  bool _aplica(Map<String, dynamic> h) {
    final roles = _rolesDe(h);
    if (roles.isEmpty) return true;
    // Sin sus roles no se puede filtrar: se usan todas (Victor, 2026-12-09).
    if (!_rolesOk) return true;
    final mios = _rolesPersona.map((r) => r.toLowerCase()).toSet();
    return roles.any(mios.contains);
  }

  bool _coincide(Map<String, dynamic> h) {
    final q = _consulta.trim().toLowerCase();
    return q.isEmpty || '${h['nombre']} ${h['categoria']}'.toLowerCase().contains(q);
  }

  Map<String, List<Map<String, dynamic>>> _agrupar(List<Map<String, dynamic>> l) {
    final g = <String, List<Map<String, dynamic>>>{};
    for (final h in l.where(_coincide)) {
      final c = '${h['categoria'] ?? 'Sin categoría'}';
      g.putIfAbsent(c, () => []).add(h);
    }
    return g;
  }

  Widget _buscador() => CampoBusqueda(controller: _ctlQ, hint: 'Buscar en habilidades', onChanged: (v) => setState(() => _q = v));

  @override
  Widget build(BuildContext context) {
    if (widget.embebida) {
      return AnimatedSize(
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        alignment: Alignment.topCenter,
        child: _habs == null
            ? const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: EsqueletoFilas(filas: 3))
            : _habs!.isEmpty
            ? TarjetaCrear(
                icono: Symbols.military_tech_rounded,
                seccion: 'entrenamientos',
                titulo: 'No hay habilidades aún registradas',
                texto: 'Las habilidades de la liga aparecen aquí.',
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [if (_habs!.length > 12 && widget.consulta == null) _buscador(), ..._hijosLista(context)],
              ),
      );
    }
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text('Habilidades de ${widget.nombre}', style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: _buscador()),
            Expanded(
              child: _habs == null
                  ? const Esqueleto(forma: FormaEsqueleto.lista, arriba: 8)
                  : _habs!.isEmpty
                  ? TarjetaCrear(
                      icono: Symbols.military_tech_rounded,
                      seccion: 'entrenamientos',
                      titulo: 'No hay habilidades aún registradas',
                      texto: 'Las habilidades de la liga aparecen aquí.',
                    )
                  : _lista(context),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: () => Navigator.of(context).pop(_cambios), child: const Text('Listo')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lista(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8), children: _hijosLista(context));

  List<Widget> _hijosLista(BuildContext context) {
    final p = context.pivot;
    final l = _habs!;
    final mostrarTodas = !_rolesOk || _verTodas;
    final propias = mostrarTodas ? l : l.where(_aplica).toList();
    final otras = mostrarTodas ? const <Map<String, dynamic>>[] : l.where((h) => !_aplica(h)).toList();
    final nOtras = otras.where(_coincide).length;
    final grupos = _agrupar(propias);
    // Primero lo que le falta; lo que ya domina, abajo (Victor, 18-12-2026).
    // Con búsqueda se muestra todo junto.
    final buscando = _consulta.trim().isNotEmpty;
    final pendientes = [
      for (final e in grupos.entries)
        if (buscando || !_dominado(e.value)) e,
    ];
    final dominados = [
      for (final e in grupos.entries)
        if (!buscando && _dominado(e.value)) e,
    ];
    Widget grupo(MapEntry<String, List<Map<String, dynamic>>> e) => ExpansionTile(
      key: ValueKey('grupo:${e.key}'),
      initiallyExpanded: _abiertos.contains(e.key),
      onExpansionChanged: (ab) => setState(() => ab ? _abiertos.add(e.key) : _abiertos.remove(e.key)),
      title: Text(
        e.key,
        style: TextStyle(fontWeight: FontWeight.w800, color: p.texto),
      ),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      children: [
        for (final h in e.value)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${h['nombre']}'),
            subtitle: Text('${h['categoria']}'),
            trailing: GrupoConectado<String>(
              showSelectedIcon: false,
              emptySelectionAllowed: true,
              style: const ButtonStyle(visualDensity: VisualDensity.compact),
              segments: const [
                ButtonSegment(value: 'no', label: Text('No')),
                ButtonSegment(value: 'proceso', label: Text('Proceso')),
                ButtonSegment(value: 'logrado', label: Text('Sí')),
              ],
              selected: {?_nivel(h)},
              onSelectionChanged: (v) {
                setState(() {
                  if (v.isNotEmpty) _cambios['${h['id']}'] = v.first;
                });
                widget.alCambiar?.call();
              },
            ),
          ),
      ],
    );
    return [
      // Sin roles en su ficha se muestran primero las que no tienen rol;
      // las demás quedan detrás de «Ver todas» (Victor, 2026-12-09).
      if (_rolesOk && _rolesPersona.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'La persona no tiene roles asignados: se muestran las habilidades sin rol.',
            style: TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario),
          ),
        ),
      if (_rolesOk && _rolesPersona.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'Sus roles: ${_rolesPersona.join(' · ')}. Se muestran primero sus habilidades.',
            style: TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario),
          ),
        ),
      if (buscando && grupos.isEmpty && nOtras == 0)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            children: [
              Text(
                'No hay resultados con esos filtros',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textoSecundario),
              ),
              if (widget.consulta == null) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () {
                    _ctlQ.clear();
                    setState(() => _q = '');
                  },
                  child: const Text('Quitar búsqueda'),
                ),
              ],
            ],
          ),
        ),
      for (final e in pendientes) grupo(e),
      if (dominados.isNotEmpty) ...[
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _verDominadas = !_verDominadas),
            icon: Icon(_verDominadas ? Symbols.expand_less_rounded : Symbols.expand_more_rounded),
            label: Text(_verDominadas ? 'Ocultar habilidades dominadas' : 'Ver habilidades dominadas (${dominados.length})'),
          ),
        ),
        AnimatedSize(
          duration: Movimiento.medio,
          curve: Movimiento.curva,
          alignment: Alignment.topCenter,
          child: _verDominadas
              ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final e in dominados) grupo(e)])
              : const SizedBox(width: double.infinity),
        ),
      ],
      // Las de otros roles, al final y solo si se piden (Victor, 2026-12-09).
      if (_rolesOk && (!_verTodas ? nOtras > 0 : l.any((h) => !_aplica(h))))
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _verTodas = !_verTodas),
            icon: Icon(_verTodas ? Symbols.expand_less_rounded : Symbols.expand_more_rounded),
            label: Text(_verTodas ? 'Ver solo las de sus roles' : 'Ver todas (${otras.length})'),
          ),
        ),
    ];
  }
}

/// Fila de Ajustes para pedir ser coach (o ver el pedido).
class FilaSerCoach extends StatelessWidget {
  const FilaSerCoach({super.key, required this.sesion});
  final Sesion sesion;

  Future<void> _pedir(BuildContext context) async {
    final mensaje = TextEditingController();
    final ok = await abrirFormulario<bool>(
      context,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(c).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Quiero sumarme al equipo técnico', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
              'Un Pivot revisa tu pedido. Al aprobarlo tendrás las herramientas del equipo técnico en Progreso para seguir el progreso de la gente que entrenas, armar el plan de cada evento, evaluar los entrenamientos y tomar asistencia.',
              style: TextStyle(height: 1.35, color: c.pivot.textoSecundario),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: mensaje,
              minLines: 1,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Mensaje para los Pivots (opcional)'),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Enviar pedido')),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      final r = await sesion.api.post('pedirCoach', {'mensaje': mensaje.text.trim()});
      if (r['exito'] == false) throw ApiException('${r['error']}');
      await sesion.cargarCoach();
      if (context.mounted) Avisos(context).mostrar('Pedido enviado. Te avisamos cuando un Pivot lo revise.');
    } catch (e) {
      if (context.mounted) Avisos(context).mostrar(errorCoach(e), error: true);
    }
  }

  Future<void> _dejar(BuildContext context) async {
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Dejar el equipo técnico?'),
        content: const Text(
          'Dejas de ver las herramientas de entrenamiento. Las evaluaciones y notas que hiciste se conservan. Puedes volver a pedirlo cuando quieras.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Quitarme')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = await sesion.api.post('dejarDeSerCoach', {});
      if (r['exito'] == false) throw ApiException('${r['error']}');
      await sesion.cargarCoach();
      if (context.mounted) Avisos(context).mostrar('Ya no estás en el equipo técnico.');
    } catch (e) {
      if (context.mounted) Avisos(context).mostrar(errorCoach(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: sesion,
    builder: (context, _) {
      final e = sesion.coachEstado;
      if (e == 'aprobado') {
        return FilaAjuste(
          icono: Symbols.sports_rounded,
          seccion: 'coach',
          titulo: 'Dejar el equipo técnico',
          valor: 'Dejas el equipo técnico; tus evaluaciones se conservan',
          alTocar: () => _dejar(context),
        );
      }
      return FilaAjuste(
        icono: Symbols.sports_rounded,
        seccion: 'coach',
        titulo: 'Quiero sumarme al equipo técnico',
        valor: e == 'pendiente' ? 'Pedido enviado: un Pivot lo está revisando' : 'Pide las herramientas de entrenamiento',
        alTocar: e == 'pendiente' ? null : () => _pedir(context),
      );
    },
  );
}

// ─── Etapa 3: pruebas, progreso y feedback ─────────────────────────────────

String _num(num v) => v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);

/// Pruebas y feedback dentro de la ficha deportiva.
class _ProgresoFicha extends StatelessWidget {
  const _ProgresoFicha({required this.d, required this.puedeEditar, required this.esPropia, required this.alMarca});
  final Map<String, dynamic> d;
  final bool puedeEditar;

  /// La ficha es de la propia persona (sin username, o el de la sesión).
  final bool esPropia;
  final void Function(Map<String, dynamic>) alMarca;

  @override
  Widget build(BuildContext context) {
    final pruebas = [for (final x in (d['pruebas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    final feedback = [for (final x in (d['feedback'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sin título de sección: cada tarjeta dice lo suyo (Victor, 2026-12-06).
        if (pruebas.isNotEmpty) const SizedBox(height: 12),
        for (final pr in pruebas) _TarjetaPrueba(pr: pr, puedeEditar: puedeEditar, alMarca: () => alMarca(pr)),
        // Tu último feedback en una tarjeta; el historial por tema al tocarla (Victor, 2026-12-06).
        if (feedback.isNotEmpty) ...[
          const SizedBox(height: 12),
          // Tu feedback: los últimos 6 al abrirla y el historial abajo (Victor, 2026-12-06).
          _TuFeedback(feedback: feedback, esPropia: esPropia),
        ],
      ],
    );
  }
}

class _TuFeedback extends StatefulWidget {
  const _TuFeedback({required this.feedback, required this.esPropia});
  final List<Map<String, dynamic>> feedback;

  /// Propio: «Tu feedback»; de otra persona: «Feedback».
  final bool esPropia;

  @override
  State<_TuFeedback> createState() => _TuFeedbackState();
}

class _TuFeedbackState extends State<_TuFeedback> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final (degradado, sobre) = PivotPaleta.seccion('entrenamientos', Theme.of(context).brightness);
    final items = <Map<String, dynamic>>[
      for (final t in widget.feedback)
        for (final x in (t['items'] as List? ?? const [])) {...Map<String, dynamic>.from(x as Map), 'tema': '${t['tema']}'},
    ]..sort((a, b) => '${b['fecha']}'.compareTo('${a['fecha']}'));
    final ult = items.firstOrNull;
    String texto(Map<String, dynamic> u) =>
        [if (u['nota'] != null) '${u['nota']}/10', if ('${u['comentario'] ?? ''}'.isNotEmpty) '${u['comentario']}'].join(' · ');
    String pie(Map<String, dynamic> u) => '${u['coachNombre']} · ${Fechas.corta(DateTime.parse('${u['fecha']}'))}';
    return Material(
      color: p.tarjeta,
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _abierto = !_abierto),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(gradient: degradado, borderRadius: BorderRadius.circular(PivotRadios.chip + 2)),
                    child: Icon(Symbols.forum_rounded, color: sobre),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.esPropia ? 'Tu feedback' : 'Feedback',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.marcaTexto),
                        ),
                        if (ult != null) ...[
                          Text(
                            '${ult['tema']}',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                          ),
                          Text(
                            texto(ult),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(height: 1.35, color: p.texto),
                          ),
                          Text(pie(ult), style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                        ],
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _abierto ? 0.5 : 0,
                    duration: Movimiento.medio,
                    child: Icon(Symbols.expand_more_rounded, color: p.textoSecundario),
                  ),
                ],
              ),
            ),
          ),
          Plegable(
            abierto: _abierto,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final u in items.skip(1).take(5))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${u['tema']}',
                        style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                      ),
                      subtitle: Text('${texto(u)}\n${pie(u)}', style: TextStyle(height: 1.35, color: p.textoSecundario)),
                    ),
                ],
              ),
            ),
          ),
          // A la vista, sin abrir la tarjeta (mockup de Resumen, Victor 18-12-2026).
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => SubAjustes.abrir<void>(
                  context,
                  // Con buscador, fechas y filtro por tema (Victor, 18-12-2026).
                  HistorialFiltrable(
                    titulo: 'Historial de feedback',
                    etiquetaGrupo: 'Tema',
                    items: [
                      for (final u in items)
                        (
                          titulo: '${u['tema']}',
                          detalle: '${texto(u)}\n${pie(u)}',
                          fecha: DateTime.tryParse('${u['fecha']}'),
                          grupo: '${u['tema']}',
                          cuerpo: null,
                        ),
                    ],
                  ),
                ),
                icon: const Icon(Symbols.history_rounded),
                label: Text(widget.esPropia ? 'Ver todo tu feedback' : 'Ver todo el feedback'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaPrueba extends StatelessWidget {
  const _TarjetaPrueba({required this.pr, required this.puedeEditar, required this.alMarca});
  final Map<String, dynamic> pr;
  final bool puedeEditar;
  final VoidCallback alMarca;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final marcas = [for (final m in (pr['marcas'] as List? ?? const [])) Map<String, dynamic>.from(m as Map)];
    final valores = [for (final m in marcas) (m['valor'] as num).toDouble()];
    final mas = pr['masEsMejor'] != false;
    String? cambio;
    if (valores.length >= 2) {
      final dif = valores.last - valores[valores.length - 2];
      final mejora = mas ? dif > 0 : dif < 0;
      cambio = dif == 0 ? 'Igual que la vez anterior' : '${dif > 0 ? '+' : ''}${_num(dif)} ${pr['unidad']} · ${mejora ? 'mejoró' : 'bajó'}';
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${pr['nombre']}',
                  style: TextStyle(fontWeight: FontWeight.w800, color: p.texto),
                ),
              ),
              if (puedeEditar) TextButton.icon(onPressed: alMarca, icon: const Icon(Symbols.add_rounded, size: 18), label: const Text('Anotar')),
            ],
          ),
          if (valores.isEmpty)
            Text('Sin resultados todavía.', style: TextStyle(color: p.textoSecundario))
          else ...[
            Text('Última: ${_num(valores.last)} ${pr['unidad']} · Mejor: ${_num(pr['mejor'] as num)} ${pr['unidad']}', style: TextStyle(color: p.texto)),
            if (cambio != null) Text(cambio, style: TextStyle(fontSize: 13, color: p.textoSecundario)),
            if (valores.length >= 2)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: SizedBox(
                  height: 56,
                  width: double.infinity,
                  child: CustomPaint(painter: _Curva(valores, p.marca, p.tarjetaBorde)),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Curva simple del progreso de una prueba.
class _Curva extends CustomPainter {
  _Curva(this.v, this.color, this.base);
  final List<double> v;
  final Color color, base;
  @override
  void paint(Canvas c, Size s) {
    final mn = v.reduce((a, b) => a < b ? a : b), mx = v.reduce((a, b) => a > b ? a : b);
    final rango = (mx - mn) == 0 ? 1 : mx - mn;
    Offset pt(int i) => Offset(v.length == 1 ? s.width / 2 : i * s.width / (v.length - 1), s.height - 6 - (v[i] - mn) / rango * (s.height - 12));
    c.drawLine(Offset(0, s.height - 1), Offset(s.width, s.height - 1), Paint()..color = base);
    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < v.length; i++) {
      path.lineTo(pt(i).dx, pt(i).dy);
    }
    c.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    for (var i = 0; i < v.length; i++) {
      c.drawCircle(pt(i), 3.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_Curva o) => o.v != v || o.color != color;
}

class _AsistentePrueba extends StatefulWidget {
  const _AsistentePrueba({required this.prueba, required this.jugadorxs});
  final Map<String, dynamic>? prueba;
  final List<Map<String, dynamic>> jugadorxs;
  @override
  State<_AsistentePrueba> createState() => _AsistentePruebaState();
}

class _AsistentePruebaState extends State<_AsistentePrueba> {
  late final x = widget.prueba;
  late final _nombre = TextEditingController(text: '${x?['nombre'] ?? ''}');
  late final _unidad = TextEditingController(text: '${x?['unidad'] ?? 'vueltas'}');
  late bool _mas = x?['masEsMejor'] != false;
  late bool _activa = x?['activa'] != false;
  late String _visible = '${x?['visible'] ?? 'jugadorx,'}';
  late final Set<String> _personas = {
    ...[for (final u in (x?['personas'] as List? ?? const [])) '$u'],
  };
  int _paso = 0;
  bool _adelante = true;

  static const _titulos = ['Qué se mide', 'Personas', 'Resultados'];

  @override
  void dispose() {
    _nombre.dispose();
    _unidad.dispose();
    super.dispose();
  }

  void _ir(int d) => setState(() {
    _adelante = d > 0;
    _paso += d;
  });

  @override
  Widget build(BuildContext context) {
    final ultimo = _paso == _titulos.length - 1;
    return Asistente(
      titulo: x == null ? 'Nueva prueba' : 'Editar prueba',
      indice: _paso,
      total: _titulos.length,
      tituloPaso: _titulos[_paso],
      ayuda: switch (_paso) {
        0 => 'Algo que se mide cada vez para ver el progreso. Ej. "5 minutos: vueltas".',
        1 => 'Sin nadie elegido, la prueba es para todo el equipo.',
        _ => null,
      },
      clavePaso: _paso,
      adelante: _adelante,
      alAtras: () => _ir(-1),
      textoBoton: ultimo ? 'Guardar' : 'Siguiente',
      alContinuar: _nombre.text.trim().isEmpty
          ? null
          : ultimo
          ? () => Navigator.of(context).pop(<String, Object?>{
              'nombre': _nombre.text.trim(),
              'unidad': _unidad.text.trim(),
              'masEsMejor': _mas,
              'activa': _activa,
              'visible': _visible,
              'personas': jsonEncode(_personas.toList()),
            })
          : () => _ir(1),
      cuerpo: ListView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
        children: switch (_paso) {
          0 => [
            TextField(
              controller: _nombre,
              autofocus: x == null,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej. Vueltas en 5 minutos'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _unidad,
              decoration: const InputDecoration(labelText: 'Se mide en', hintText: 'vueltas, segundos, repeticiones'),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Más es mejor'),
              subtitle: Text(_mas ? 'Ej. más vueltas' : 'Menos es mejor, ej. menos segundos'),
              value: _mas,
              onChanged: (v) => setState(() => _mas = v),
            ),
          ],
          1 => [
            // Buscador y chips en vez de una pill por persona (QA 2026-12-03).
            SelectorPersonas(
              personas: widget.jugadorxs,
              elegidas: _personas,
              alCambiar: (v) => setState(() {
                _personas
                  ..clear()
                  ..addAll(v);
              }),
            ),
          ],
          _ => [
            const Text('¿Quién ve los resultados?', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            QuienVe(valor: _visible, alCambiar: (v) => setState(() => _visible = v)),
            if (x != null)
              SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('En uso'), value: _activa, onChanged: (v) => setState(() => _activa = v)),
          ],
        },
      ),
    );
  }
}

/// Pruebas del coach: crear, editar y a quién se le hacen.
class _PruebasCoach extends StatefulWidget {
  const _PruebasCoach({
    super.key,
    required this.sesion,
    required this.jugadorxs,
    this.nueva = false,
    this.embebida = false,
    this.alCambiar,
    this.conFab = false,
  });
  final Sesion sesion;

  /// Dentro del desplegable Pruebas de Contenidos, sin subsección (Victor, 2026-12-06).
  final bool embebida;
  final VoidCallback? alCambiar;
  final bool nueva;
  final List<Map<String, dynamic>> jugadorxs;

  /// Dentro de Contenidos, donde «Nueva prueba» es el FAB de la sección
  /// (Victor, 2026-12-12): sin el botón al final de la lista.
  final bool conFab;
  @override
  State<_PruebasCoach> createState() => _PruebasCoachState();
}

class _PruebasCoachState extends State<_PruebasCoach> {
  // Precargadas por liga/sesión: al abrir el desplegable ya están, sin
  // esqueleto, y no se mezclan con las de otra liga (Victor, 2026-12-16).
  static final Map<String, List<Map<String, dynamic>>> _caches = {};
  static final Map<String, Future<void>> _cargando = {};
  static String _claveDe(Sesion s) => '${s.api.token ?? ''}|${s.nombre ?? ''}';
  static List<Map<String, dynamic>>? _cacheDe(Sesion s) => _caches[_claveDe(s)];
  static String? _claveActiva;
  static void _activar(Sesion s) {
    final k = _claveDe(s);
    if (_claveActiva == k) return;
    _claveActiva = k;
    hay.value = _cacheDe(s)?.isNotEmpty ?? false;
  }

  List<Map<String, dynamic>>? _l;

  /// Si ya hay pruebas creadas: «Nueva prueba» va como FAB solo cuando la
  /// sección tiene contenido (Victor, 2026-12-12); vacía queda el botón de
  /// siempre para poder empezar.
  static final hay = ValueNotifier<bool>(false);

  /// La sección abierta en Contenidos pide una prueba nueva desde el FAB: se
  /// usa su formulario y su lista se refresca sola (Victor, 2026-12-12).
  static final _pedirNueva = ValueNotifier<int>(0);
  static void pedirNueva() => _pedirNueva.value++;

  static Future<void> precargar(Sesion s) {
    _activar(s);
    final k = _claveDe(s);
    return _cargando[k] ??= () async {
      try {
        final r = await s.api.post('coachPruebas', {'accion': 'listar'});
        if (r['exito'] != false) _caches[k] = [for (final x in (r['pruebas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
        if (_claveActiva == k) hay.value = _caches[k]?.isNotEmpty ?? false;
      } catch (_) {}
    }();
  }

  @override
  void initState() {
    super.initState();
    _activar(widget.sesion);
    _l = _cacheDe(widget.sesion);
    _pedirNueva.addListener(_alPedirNueva);
    _llamar({'accion': 'listar'});
    if (widget.nueva) WidgetsBinding.instance.addPostFrameCallback((_) => _editar());
  }

  @override
  void dispose() {
    _pedirNueva.removeListener(_alPedirNueva);
    super.dispose();
  }

  void _alPedirNueva() {
    if (widget.embebida && mounted) _editar();
  }

  Future<void> _llamar(Map<String, Object?> q) async {
    final k = _claveDe(widget.sesion);
    try {
      final r = await widget.sesion.api.post('coachPruebas', q);
      if (r['exito'] == false) throw ApiException('${r['error']}');
      final lista = [for (final x in (r['pruebas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
      _caches[k] = lista;
      if (_claveActiva == k) hay.value = lista.isNotEmpty;
      if (mounted) setState(() => _l = lista);
      if (q['accion'] != 'listar') widget.alCambiar?.call();
    } catch (e) {
      if (mounted) Avisos(context).mostrar(errorCoach(e), error: true);
    }
  }

  Future<void> _editar([Map<String, dynamic>? x]) async {
    // Por pasos, con el marco de todos los asistentes (mockup «Asistente», Victor 2026-12-11).
    final r = await Navigator.of(context).push<Map<String, Object?>>(
      RutaPivot(
        builder: (_) => _AsistentePrueba(prueba: x, jugadorxs: widget.jugadorxs),
      ),
    );
    if (r == null || '${r['nombre']}'.trim().isEmpty) return;
    await _llamar({'accion': 'guardar', 'id': x?['id'], ...r});
  }

  Future<void> _borrar(Map<String, dynamic> x) async {
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Borrar ${x['nombre']}?'),
        content: const Text('Si ya tiene resultados anotados, queda guardada pero deja de usarse.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok == true) await _llamar({'accion': 'borrar', 'id': x['id']});
  }

  Future<void> _opciones(Map<String, dynamic> x) async {
    final op = await abrirHoja<String>(
      context,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Symbols.edit_rounded), title: const Text('Editar'), onTap: () => Navigator.pop(h, 'editar')),
            ListTile(leading: const Icon(Symbols.delete_outline_rounded), title: const Text('Borrar'), onTap: () => Navigator.pop(h, 'borrar')),
          ],
        ),
      ),
    );
    if (op == 'editar') await _editar(x);
    if (op == 'borrar') await _borrar(x);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _l;
    if (l == null) return const EsqueletoFilas();
    if (widget.embebida) {
      // Todas las pruebas aquí mismo, con tres puntos para editar o borrar (Victor, 2026-12-06).
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (l.isEmpty)
            TarjetaCrear(
              icono: Symbols.timer_rounded,
              seccion: 'entrenamientos',
              titulo: 'Todavía no hay pruebas',
              texto: 'Crea una para medir el progreso: vueltas, tiempos o lo que quieras.',
              boton: 'Crear una prueba',
              alTocar: _editar,
            )
          else ...[
            Material(
              color: p.tarjeta,
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final (i, x) in l.reversed.indexed) ...[
                    if (i > 0) const SizedBox(height: 2),
                    ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                      title: Text(
                        '${x['nombre']}',
                        style: TextStyle(fontWeight: FontWeight.w700, color: x['activa'] == false ? p.apagado : p.texto),
                      ),
                      subtitle: Text(
                        [
                          'En ${x['unidad']}',
                          (x['personas'] as List? ?? const []).isEmpty ? 'todo el equipo' : '${(x['personas'] as List).length} personas',
                          if (x['activa'] == false) 'sin usar',
                        ].join(' · '),
                        style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (x['activa'] != false) BotonEmpezarPrueba(sesion: widget.sesion, prueba: x, jugadorxs: widget.jugadorxs),
                          IconButton(tooltip: 'Opciones', icon: const Icon(Symbols.more_vert_rounded), onPressed: () => _opciones(x)),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // Con pruebas, «Nueva prueba» es el FAB de la sección (Victor,
            // 2026-12-12); vacía, TarjetaCrear.
            if (!widget.conFab) BotonCrear(texto: 'Crear una prueba', alTocar: _editar, rojo: true),
          ],
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pruebas que se repiten para ver el progreso, como contar vueltas en 5 minutos. Los resultados se anotan en la ficha de cada persona.',
          style: TextStyle(fontSize: 14, height: 1.35, color: p.texto),
        ),
        const SizedBox(height: 10),
        for (final x in l)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Symbols.timer_rounded, color: x['activa'] == false ? p.apagado : p.marcaTexto),
            title: Text(
              '${x['nombre']}',
              style: TextStyle(fontWeight: FontWeight.w700, color: x['activa'] == false ? p.apagado : p.texto),
            ),
            subtitle: Text(
              [
                'En ${x['unidad']}',
                (x['personas'] as List? ?? const []).isEmpty
                    ? 'para todas las personas'
                    : ((x['personas'] as List).length == 1 ? 'individual' : '${(x['personas'] as List).length} personas'),
                'Lo ven: ${textoQuienVe('${x['visible']}')}',
              ].join(' · '),
            ),
            trailing: x['activa'] == false
                ? const Icon(Symbols.edit_rounded, size: 18)
                : BotonEmpezarPrueba(sesion: widget.sesion, prueba: x, jugadorxs: widget.jugadorxs),
            onTap: () => _editar(x),
          ),
        // Con pruebas, «Nueva prueba» es el FAB de la pantalla (Victor,
        // 2026-12-12); sin ninguna, este botón para poder empezar.
        if (!_PruebasCoachState.hay.value)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(onPressed: _editar, icon: const Icon(Symbols.add_rounded), label: const Text('Nueva prueba')),
          ),
      ],
    );
  }
}

/// Nota del 1 al 10 que siempre cabe en el ancho (Victor, 2026-11-17: los
/// números se cortaban y costaba tocarlos). Tocar la elegida la quita.
class EscalaDiez extends StatelessWidget {
  const EscalaDiez({super.key, required this.valor, required this.alCambiar});
  final int? valor;
  final ValueChanged<int?> alCambiar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Row(
      children: [
        for (var n = 1; n <= 10; n++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Semantics(
                button: true,
                selected: valor == n,
                label: 'Nota $n',
                child: InkWell(
                  borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                  onTap: () => alCambiar(valor == n ? null : n),
                  child: AnimatedContainer(
                    duration: Movimiento.corto,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: valor == n ? p.marca : p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                    child: Text(
                      '$n',
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: valor == n ? p.sobreMarca : p.sobreSuave),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ─── Evaluar a quienes vinieron (Victor, 2026-11-17) ────────────────────────
// Una persona por pantalla, deslizando: qué trabajó, cómo le fue (1 a 10),
// comentario por voz o texto, prueba del día y habilidades. Pocos toques.

class EvaluarScreen extends StatefulWidget {
  const EvaluarScreen({super.key, required this.sesion, required this.idEvento, required this.fecha, required this.titulo});
  final Sesion sesion;
  final String idEvento, fecha, titulo;

  static Future<void> abrir(BuildContext context, Sesion s, Map<String, dynamic> pend) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EvaluarScreen(sesion: s, idEvento: '${pend['idEvento']}', fecha: '${pend['fecha']}', titulo: tituloPendiente(pend)),
    ),
  );

  @override
  State<EvaluarScreen> createState() => _EvaluarScreenState();
}

/// "Ayer · Entrenamiento", "Lunes 16 · Scrimmage".
String tituloPendiente(Map<String, dynamic> x) {
  final f = DateTime.tryParse('${x['fecha']}');
  final hoy = Fechas.hoy();
  final dia = f == null
      ? ''
      : (Fechas.iso(f) == Fechas.iso(hoy) ? 'Hoy' : (Fechas.iso(f) == Fechas.iso(hoy.subtract(const Duration(days: 1))) ? 'Ayer' : Fechas.corta(f)));
  return [dia, if ('${x['tipo'] ?? ''}'.isNotEmpty) '${x['tipo']}'].join(' · ');
}

class _EvaluarScreenState extends State<EvaluarScreen> {
  Sesion get s => widget.sesion;
  final _pagina = PageController();
  int _i = 0;
  bool _cargando = true, _guardando = false;
  String? _error_;
  List<Map<String, dynamic>> _personas = [];
  List<String> _temas = [];
  List<Map<String, dynamic>> _pruebas = [];
  final Set<String> _hechos = {};
  String _visible = 'jugadorx,';

  // Lo de cada persona.
  final Map<String, Set<String>> _temasDe = {};
  final Map<String, int?> _nota = {};
  final Map<String, TextEditingController> _com = {};
  final Set<String> _porVoz = {};
  final Map<String, Map<String, String>> _marcas = {}; // persona → prueba → valor
  final Map<String, Map<String, String>> _niveles = {}; // persona → habilidad → nivel nuevo

  @override
  void initState() {
    super.initState();
    NivelesCoach.activar(s);
    _cargar();
  }

  @override
  void dispose() {
    _pagina.dispose();
    for (final c in _com.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final res = await Future.wait([
        s.api.get('coachFeedbackEvento', {'idEvento': widget.idEvento}),
        s.api.get('coachPruebas', {'accion': 'listar'}).catchError((_) => <String, dynamic>{}),
      ]);
      final r = res[0];
      if (r['exito'] == false) throw ApiException('${r['error']}');
      final hecho = {for (final h in (r['hecho'] as List? ?? const [])) '${(h as Map)['username']}'};
      // A una misma persona no se le evalua a sí misma (Victor, 2026-12-09).
      // Entre coaches del equipo sí: cada quien evalúa a quien dio la clase.
      final yo = s.nombre;
      final personas = [
        for (final x in (r['personas'] as List? ?? const []))
          if (x is Map && '${x['username']}' != yo) Map<String, dynamic>.from(x),
      ];
      // Primero quienes faltan evaluar.
      personas.sort((a, b) => (hecho.contains(a['username']) ? 1 : 0).compareTo(hecho.contains(b['username']) ? 1 : 0));
      if (!mounted) return;
      setState(() {
        _personas = personas;
        _hechos.addAll(hecho);
        _temas = [for (final t in (r['temas'] as List? ?? const [])) '$t'];
        _pruebas = [
          for (final p in (res[1]['pruebas'] as List? ?? const []))
            if ((p as Map)['activa'] != false) Map<String, dynamic>.from(p),
        ];
        _cargando = false;
      });
    } catch (e) {
      if (mounted) setState(() => _error_ = errorCoach(e));
    }
  }

  TextEditingController _c(String u) => _com[u] ??= TextEditingController();

  bool _tieneAlgo(String u) =>
      _nota[u] != null ||
      (_temasDe[u]?.isNotEmpty ?? false) ||
      _c(u).text.trim().isNotEmpty ||
      (_marcas[u]?.values.any((v) => v.trim().isNotEmpty) ?? false) ||
      (_niveles[u]?.isNotEmpty ?? false);

  /// Guarda lo de esta persona y pasa a la siguiente.
  Future<void> _guardarYSeguir() async {
    final x = _personas[_i];
    final u = '${x['username']}';
    if (_tieneAlgo(u)) {
      setState(() => _guardando = true);
      final m = Avisos(context);
      try {
        final temas = (_temasDe[u]?.isNotEmpty ?? false) ? _temasDe[u]!.toList() : ['General'];
        final com = _c(u).text.trim();
        if (_nota[u] != null || com.isNotEmpty || (_temasDe[u]?.isNotEmpty ?? false)) {
          final r = await s.api.post('coachFeedbackEvento', {
            'accion': 'guardar',
            'idEvento': widget.idEvento,
            'fecha': widget.fecha,
            'visible': _visible,
            'items': jsonEncode([
              for (final (i, t) in temas.indexed)
                {'username': u, 'tema': t, 'nota': _nota[u], 'comentario': i == 0 ? com : '', 'porVoz': _porVoz.contains(u), 'trabajo': true},
            ]),
          });
          if (r['exito'] == false) throw ApiException('${r['error']}');
        }
        for (final e in (_marcas[u] ?? const <String, String>{}).entries) {
          if (e.value.trim().isEmpty) continue;
          final r = await s.api.post('coachPruebas', {
            'accion': 'marca',
            'pruebaId': e.key,
            'username': u,
            'valor': e.value.trim(),
            'idEvento': widget.idEvento,
            'fecha': widget.fecha,
          });
          if (r['exito'] == false) throw ApiException('${r['error']}');
        }
        for (final e in (_niveles[u] ?? const <String, String>{}).entries) {
          await s.api.post('coachGuardar', {'accion': 'evaluar', 'username': u, 'habilidadId': e.key, 'nivel': e.value});
        }
        _hechos.add(u);
        _marcas.remove(u);
        _niveles.remove(u);
      } catch (e) {
        m.mostrar(errorCoach(e), error: true);
        if (mounted) setState(() => _guardando = false);
        return;
      }
      if (!mounted) return;
      setState(() => _guardando = false);
    }
    _siguiente();
  }

  void _siguiente() {
    if (_i < _personas.length - 1) {
      _pagina.nextPage(duration: Movimiento.largo, curve: Movimiento.curva);
    } else {
      final n = _hechos.length;
      Navigator.of(context).pop();
      Avisos(context).mostrar('Listo: $n de ${_personas.length} ${_personas.length == 1 ? 'persona evaluada' : 'personas evaluadas'}.');
    }
  }

  Future<void> _elegirVisible() async {
    await abrirHoja<void>(
      context,
      builder: (h) => StatefulBuilder(
        builder: (h, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('¿Quién ve las notas de hoy?', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                QuienVe(
                  valor: _visible,
                  alCambiar: (v) {
                    set(() {});
                    setState(() => _visible = v);
                  },
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: () => Navigator.of(h).pop(), child: const Text('Listo')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      // Solo el título arriba (Victor, 2026-11-20: se cortaba con "quién lo ve" al lado).
      appBar: BarraPivot(
        title: Text('Evaluar · ${widget.titulo}', style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: AnimatedSwitcher(
        duration: Movimiento.medio,
        child: _cargando
            ? (_error_ == null ? const Esqueleto(key: ValueKey('c')) : Center(key: const ValueKey('e'), child: Text(_error_!)))
            : _personas.isEmpty
            ? ListView(
                key: const ValueKey('v'),
                padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
                children: [
                  TarjetaCrear(
                    icono: Symbols.groups_rounded,
                    seccion: 'entrenamientos',
                    titulo: 'Nadie de tus equipos vino a este evento',
                    texto: 'Cuando alguien de tus equipos venga, aparece aquí para evaluarlo.',
                  ),
                ],
              )
            : Column(
                key: const ValueKey('l'),
                children: [
                  // Progreso: una rayita por persona. Arranca debajo de la
                  // barra (Victor, 2026-12-11).
                  Padding(
                    padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 8),
                    child: Row(
                      children: [
                        for (var k = 0; k < _personas.length; k++)
                          Expanded(
                            child: AnimatedContainer(
                              duration: Movimiento.corto,
                              height: 4,
                              margin: const EdgeInsets.symmetric(horizontal: 1.5),
                              decoration: BoxDecoration(
                                color: _hechos.contains(_personas[k]['username']) ? p.marca : (k == _i ? p.sobreSuave : p.suave),
                                borderRadius: BorderRadius.circular(PivotRadios.chip),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pagina,
                      itemCount: _personas.length,
                      onPageChanged: (k) => setState(() => _i = k),
                      itemBuilder: (context, k) => _persona(context, _personas[k]),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      child: Row(
                        children: [
                          TextButton(onPressed: _guardando ? null : _siguiente, child: const Text('Omitir')),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton(
                              onPressed: _guardando ? null : _guardarYSeguir,
                              child: _guardando
                                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                                  : Text(_i == _personas.length - 1 ? 'Guardar y terminar' : 'Guardar y seguir'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _persona(BuildContext context, Map<String, dynamic> x) {
    final p = context.pivot;
    final u = '${x['username']}';
    final temas = {..._temas, ...?_temasDe[u]}.toList();
    final pruebas = [
      for (final pr in _pruebas)
        if ((pr['personas'] as List? ?? const []).isEmpty || (pr['personas'] as List).contains(u)) pr,
    ];
    Widget titulo(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
      child: Text(t, style: PivotEstilos.tituloSeccion(p)),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        Row(
          children: [
            AvatarPersona(nombre: '${x['nombre']}', foto: '${x['foto'] ?? ''}', tamano: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${x['nombre']}',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.texto),
                  ),
                  Text(
                    '${_i + 1} de ${_personas.length}${_hechos.contains(u) ? ' · ya evaluada hoy' : ''}',
                    style: TextStyle(fontSize: 13, color: p.textoSecundario),
                  ),
                ],
              ),
            ),
          ],
        ),
        // ¿Quién ve esta información (Victor, 2026-12-09).
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Esta información la ven tú y los Pivots de la liga. Toca abajo para cambiarlo.',
                  style: TextStyle(fontSize: 13, color: p.sobreSuave),
                ),
              ),
              TextButton(onPressed: _elegirVisible, child: const Text('Quién lo ve')),
            ],
          ),
        ),
        titulo('¿CÓMO LE FUE? (1 A 10)'),
        EscalaDiez(valor: _nota[u], alCambiar: (n) => setState(() => _nota[u] = n)),
        titulo('NOTA'),
        TextField(
          controller: _c(u),
          minLines: 2,
          maxLines: 6,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Escribe o toca el micrófono',
            suffixIcon: BotonDictar(controlador: _c(u), alDictar: () => setState(() => _porVoz.add(u))),
          ),
        ),
        titulo('LO QUE TRABAJÓ'),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'Lo del plan del evento que trabajó esta persona, o agrega lo suyo (su plan personal de hoy).',
            style: TextStyle(fontSize: 13, color: p.textoSecundario),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in temas)
              FilterChip(
                label: Text(t),
                selected: _temasDe[u]?.contains(t) ?? false,
                onSelected: (v) => setState(() => v ? (_temasDe[u] ??= {}).add(t) : _temasDe[u]?.remove(t)),
              ),
            ActionChip(
              avatar: const Icon(Symbols.add_rounded, size: 18),
              label: const Text('+ Agregar'),
              onPressed: () async {
                final ctl = TextEditingController();
                final t = await mostrarDialogo<String>(
                  context: context,
                  builder: (d) => AlertDialog(
                    scrollable: true,
                    title: const Text('Agregar al plan'),
                    content: TextField(
                      controller: ctl,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(hintText: 'Ej. Frenos'),
                    ),
                    actions: [
                      TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Cancelar')),
                      FilledButton(onPressed: () => Navigator.of(d).pop(ctl.text.trim()), child: const Text('Agregar')),
                    ],
                  ),
                );
                if (t != null && t.isNotEmpty) setState(() => (_temasDe[u] ??= {}).add(t));
              },
            ),
          ],
        ),
        if (pruebas.isNotEmpty) ...[
          titulo('PRUEBAS DE HOY'),
          for (final pr in pruebas)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: TextField(
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (v) => (_marcas[u] ??= {})['${pr['id']}'] = v,
                decoration: InputDecoration(labelText: '${pr['nombre']}', suffixText: '${pr['unidad'] ?? ''}', helperText: 'Vacío si no la hizo'),
              ),
            ),
        ],
        titulo('HABILIDADES'),
        // Los grupos de habilidades aquí mismo, desplegables, y el estado se
        // elige en la fila (Victor, 2026-12-08): sin botón ni otra pantalla.
        HabilidadesEvaluarScreen(
          key: ValueKey('habs:$u'),
          sesion: s,
          username: u,
          nombre: '${x['nombre']}',
          cambiosIniciales: _niveles.putIfAbsent(u, () => {}),
          embebida: true,
          alCambiar: () => setState(() {}),
        ),
      ],
    );
  }
}

/// Dictado como en WhatsApp (Victor, 2026-11-17): tocar el micrófono empieza a
/// dictar y el botón se agranda mientras escucha; otro toque lo para. También
/// se puede mantener presionado y soltar al terminar. Al empezar suena un
/// aviso corto y vibra (Victor, 2026-12-11).
class BotonDictar extends StatefulWidget {
  const BotonDictar({super.key, required this.controlador, this.alDictar});
  final TextEditingController controlador;

  /// Se llama al terminar de dictar (para marcar "por voz").
  final VoidCallback? alDictar;
  @override
  State<BotonDictar> createState() => _BotonDictarState();
}

class _BotonDictarState extends State<BotonDictar> {
  final _voz = SpeechToText();
  bool _escuchando = false;
  bool _iniciando = false;

  /// Si se soltó mientras prendía el micrófono: no hay que empezar a escuchar.
  bool _soltarPendiente = false;
  String _antes = '';

  @override
  void dispose() {
    _voz.cancel();
    super.dispose();
  }

  Future<void> _empezar() async {
    if (_escuchando || _iniciando) return;
    final m = Avisos(context);
    // Aviso al empezar, como en WhatsApp (Victor, 2026-12-11).
    SystemSound.play(SystemSoundType.click);
    HapticFeedback.mediumImpact();
    _iniciando = true;
    _soltarPendiente = false;
    _antes = widget.controlador.text.trim();
    final ok = await _voz.initialize(
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') && mounted) setState(() => _escuchando = false);
      },
      onError: (_) {
        if (mounted) setState(() => _escuchando = false);
      },
    );
    _iniciando = false;
    if (!mounted) return;
    if (!ok) {
      setState(() => _escuchando = false);
      m.mostrar('Este teléfono no permite dictar. Revisa el permiso del micrófono.');
      return;
    }
    if (_soltarPendiente) return;
    setState(() => _escuchando = true);
    await _voz.listen(
      listenOptions: SpeechListenOptions(partialResults: true, listenMode: ListenMode.dictation, localeId: 'es_ES'),
      onResult: (r) {
        final t = r.recognizedWords;
        widget.controlador.text = _antes.isEmpty ? t : '$_antes $t';
        widget.controlador.selection = TextSelection.collapsed(offset: widget.controlador.text.length);
      },
    );
  }

  Future<void> _soltar() async {
    if (_iniciando) {
      _soltarPendiente = true;
      return;
    }
    if (!_escuchando) return;
    await _voz.stop();
    if (!mounted) return;
    setState(() => _escuchando = false);
    widget.alDictar?.call();
  }

  void _tocar() => _escuchando ? _soltar() : _empezar();

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Semantics(
      button: true,
      label: _escuchando ? 'Detener el dictado' : 'Dictar',
      child: GestureDetector(
        onTap: _tocar,
        onLongPressStart: (_) => _empezar(),
        onLongPressEnd: (_) => _soltar(),
        onLongPressCancel: _soltar,
        child: AnimatedContainer(
          duration: Movimiento.corto,
          margin: const EdgeInsets.all(4),
          width: _escuchando ? 48 : 40,
          height: _escuchando ? 48 : 40,
          decoration: BoxDecoration(color: _escuchando ? p.marca : p.suave, shape: BoxShape.circle),
          child: Icon(Symbols.mic_rounded, color: _escuchando ? p.sobreMarca : p.sobreSuave),
        ),
      ),
    );
  }
}

/// Subsección para editar o crear un bloque de plan de coach.
/// Reemplaza el bottom sheet con campos de texto para evitar cierres accidentales al escribir.
class BloqueCoachScreen extends StatefulWidget {
  const BloqueCoachScreen({super.key, required this.bloque});
  final Map<String, dynamic>? bloque;

  @override
  State<BloqueCoachScreen> createState() => _BloqueCoachScreenState();
}

class _BloqueCoachScreenState extends State<BloqueCoachScreen> {
  late final titulo = TextEditingController();
  late final detalle = TextEditingController();
  late int minutos = 0;

  @override
  void initState() {
    super.initState();
    titulo.text = widget.bloque?['titulo'] ?? '';
    detalle.text = widget.bloque?['detalle'] ?? '';
    minutos = (widget.bloque?['minutos'] as num?)?.toInt() ?? 15;
  }

  @override
  void dispose() {
    titulo.dispose();
    detalle.dispose();
    super.dispose();
  }

  void _guardar() {
    if (titulo.text.trim().isEmpty) return;
    Navigator.of(context).pop({'titulo': titulo.text.trim(), 'detalle': detalle.text.trim(), 'minutos': minutos});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(widget.bloque == null ? 'Nuevo bloque' : 'Editar bloque', style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              TextField(
                controller: titulo,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Qué se hace', hintText: 'Ej. Calentamiento, técnica, juego'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: detalle,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Detalle (opcional)'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(child: Text('Duración')),
                  IconButton(onPressed: minutos <= 5 ? null : () => setState(() => minutos -= 5), icon: const Icon(Symbols.remove_rounded)),
                  Text('$minutos min', style: const TextStyle(fontWeight: FontWeight.w700)),
                  IconButton(onPressed: minutos >= 240 ? null : () => setState(() => minutos += 5), icon: const Icon(Symbols.add_rounded)),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: _guardar, child: const Text('Listo')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Subsección para registrar una nueva marca/resultado de prueba.
/// Reemplaza el bottom sheet con campo de texto para evitar cierres accidentales al escribir.
class NuevaMarcaScreen extends StatefulWidget {
  const NuevaMarcaScreen({super.key, required this.sesion, required this.pr, required this.username, required this.alGuardar});
  final Sesion sesion;
  final Map<String, dynamic> pr;
  final String username;
  final void Function(String valor) alGuardar;

  @override
  State<NuevaMarcaScreen> createState() => _NuevaMarcaScreenState();
}

class _NuevaMarcaScreenState extends State<NuevaMarcaScreen> {
  late final c = TextEditingController();

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final v = c.text.trim();
    if (v.isEmpty) return;
    try {
      final r = await widget.sesion.api.post('coachPruebas', {
        'accion': 'marca',
        'pruebaId': widget.pr['id'],
        'username': widget.username,
        'valor': v,
        'fecha': Fechas.iso(Fechas.hoy()),
      });
      if (r['exito'] == false) throw ApiException('${r['error']}');
      widget.alGuardar(v);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) Avisos(context).mostrar(errorCoach(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text('${widget.pr['nombre']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              TextField(
                controller: c,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Resultado de hoy', suffixText: '${widget.pr['unidad']}'),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: _guardar, child: const Text('Guardar')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Subsección para nombrar un nuevo coach. Reemplaza el bottom sheet con buscador
/// para evitar cierres accidentales al escribir con el teclado abierto.
class NombrarCoachScreen extends StatefulWidget {
  const NombrarCoachScreen({super.key, required this.sesion, required this.coaches});
  final Sesion sesion;
  final List<Map<String, dynamic>> coaches;

  @override
  State<NombrarCoachScreen> createState() => _NombrarCoachScreenState();
}

class _NombrarCoachScreenState extends State<NombrarCoachScreen> {
  // Null mientras carga: antes era late y la pantalla se veía gris un momento
  // (Victor, 18-12-2026).
  List<Map<String, dynamic>>? _personas;
  final _q = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    _cargarPersonas();
  }

  Future<void> _cargarPersonas() async {
    try {
      final r = await widget.sesion.api.get('adminGetRosterEquipo', {'adminToken': widget.sesion.adminToken});
      if (mounted) setState(() => _personas = [for (final x in (r['personas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)]);
    } catch (e) {
      if (mounted) Avisos(context).mostrar(errorCoach(e), error: true);
    }
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ya = {
      for (final c in widget.coaches)
        if (c['estado'] == 'aprobado') c['username'],
    };
    final filtrados = (_personas ?? const <Map<String, dynamic>>[])
        .where((x) => !ya.contains(x['nombre']) && '${x['nombreDerby']} ${x['nombre']}'.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    // Buscador en la barra y sin título (Victor, 18-12-2026).
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: CampoBusqueda(
          controller: _q,
          autofocus: true,
          hint: 'Buscar a quién sumar al equipo técnico',
          onChanged: (v) => setState(() => _query = v),
          onLimpiar: () => setState(() => _query = ''),
        ),
      ),
      body: AnimatedSwitcher(
        duration: Movimiento.medio,
        child: _personas == null
            ? Esqueleto(forma: FormaEsqueleto.lista, key: const ValueKey('c'), arriba: aireArriba(context))
            : ListView(
                key: const ValueKey('l'),
                padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
                children: [
                  for (final x in filtrados)
                    ListTile(
                      leading: AvatarPersona(nombre: '${x['nombreDerby'] ?? x['nombre']}', foto: '${x['fotoPerfil'] ?? ''}', tamano: 40),
                      title: Text('${(x['nombreDerby'] ?? '').toString().isEmpty ? x['nombre'] : x['nombreDerby']}'),
                      subtitle: Text('@${x['nombre']}'),
                      onTap: () => Navigator.of(context).pop(x),
                    ),
                ],
              ),
      ),
    );
  }
}

/// Ícono en recuadro con el degradado de Entrenamiento.
class IconoRecuadroCoach extends StatelessWidget {
  const IconoRecuadroCoach({super.key, required this.icono});
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    final (degradado, sobre) = PivotPaleta.seccion('entrenamientos', Theme.of(context).brightness);
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(gradient: degradado, borderRadius: BorderRadius.circular(PivotRadios.chip + 2)),
      child: Icon(icono, color: sobre),
    );
  }
}

/// Pill «Empezar» de una prueba (antes «En vivo», Victor 2026-12-05).
class BotonEmpezarPrueba extends StatelessWidget {
  const BotonEmpezarPrueba({super.key, required this.sesion, required this.prueba, required this.jugadorxs, this.alTerminar});
  final Sesion sesion;
  final Map<String, dynamic> prueba;
  final List<Map<String, dynamic>> jugadorxs;
  final VoidCallback? alTerminar;

  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
    style: FilledButton.styleFrom(minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: 14), shape: const StadiumBorder()),
    onPressed: () => SubAjustes.abrir<bool>(context, PruebaEnVivoScreen(sesion: sesion, prueba: prueba, jugadorxs: jugadorxs)).then((_) => alTerminar?.call()),
    icon: const Icon(Symbols.play_arrow_rounded, size: 20),
    label: const Text('Empezar'),
  );
}

/// Historial de notas (Victor, 2026-12-06).
class _HistorialNotas extends StatelessWidget {
  const _HistorialNotas({required this.notas, required this.puedeBorrar, required this.yo, required this.alBorrar});
  final List<Map<String, dynamic>> notas;
  final bool puedeBorrar;
  final String yo;
  final void Function(Map<String, dynamic>) alBorrar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(title: const Text('Notas')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context) + 4, 16, 16),
        children: [
          for (final n in notas)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${n['texto']}', style: TextStyle(height: 1.35, color: p.texto)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (n['porVoz'] == true) ...[Icon(Symbols.mic_none_rounded, size: 14, color: p.textoSecundario), const SizedBox(width: 4)],
                      Expanded(
                        child: Text(
                          [
                            '${n['coachNombre']}',
                            Fechas.corta(DateTime.parse('${n['fecha']}').toLocal()),
                            if (puedeBorrar) 'Lo ven: ${textoQuienVe('${n['visible']}')}',
                          ].join(' · '),
                          style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                        ),
                      ),
                      if (puedeBorrar && n['coach'] == yo)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Borrar nota',
                          icon: const Icon(Symbols.delete_outline_rounded, size: 18),
                          onPressed: () {
                            alBorrar(n);
                            Navigator.of(context).pop();
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Todos los logros completados, en una subsección (Victor, 2026-12-09): en
/// Resumen queda solo el último para no llenar la vista.
class _TodosLosLogros extends StatelessWidget {
  const _TodosLosLogros({required this.entradas});
  final List<({String clave, String titulo, String fecha})> entradas;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: barraCoach('Logros completados'),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 32),
        children: [
          for (final e in entradas)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: p.tarjeta,
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Icon(Symbols.emoji_events_rounded, color: p.marcaTexto),
                  title: Text(e.titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(_fechaTexto(e.fecha), style: TextStyle(color: p.textoSecundario)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String _fechaTexto(String iso) {
    final d = DateTime.tryParse(iso.substring(0, iso.length < 10 ? iso.length : 10));
    return d == null ? iso : Fechas.corta(d);
  }
}

/// Progreso por rol de jugador (Victor, 2026-12-10): una tarjeta como
/// «Tu feedback», con los roles reales de la ficha de la persona y solo cuando
/// alguno tiene habilidades logradas; sin roles, no se muestra (Victor,
/// 2026-12-11). Arriba lo último logrado; al abrirla, el avance de cada rol y
/// «Ver historial por rol».
/// Por rol, rediseñado (mockup de Resumen, Victor 18-12-2026): pills grandes
/// de sus roles con el principal primero, «Te faltan N habilidades de X» con
/// su barra y, en la propia ficha, elegir el rol principal (es el primero de
/// sus roles en la ficha, así no hace falta otro dato en el servidor).
class _PorRol extends StatefulWidget {
  const _PorRol({required this.habs, required this.rolesPersona, this.sesion, this.alCambiarRoles});
  final List<Map<String, dynamic>> habs;

  /// Roles reales de la persona (`Integrante.roles`), el principal primero.
  /// Si está vacío no hay progreso por rol.
  final List<String> rolesPersona;

  /// Solo en la propia ficha: para guardar el rol principal.
  final Sesion? sesion;
  final VoidCallback? alCambiarRoles;

  @override
  State<_PorRol> createState() => _PorRolState();
}

class _PorRolState extends State<_PorRol> {
  String? _visto;
  bool _guardando = false;

  static List<String> _rolesDe(Map<String, dynamic> h) => [for (final r in (h['roles'] as List? ?? const [])) '$r'.trim()]..removeWhere((r) => r.isEmpty);

  /// Los roles de la ficha (sin repetir, en su orden) con las habilidades que
  /// les aplican: las que no tienen roles son para todas las personas. Un rol
  /// sin habilidades no se muestra.
  Map<String, List<Map<String, dynamic>>> _porRol() {
    final mios = <String>[];
    for (final r in widget.rolesPersona) {
      final n = r.trim();
      if (n.isEmpty || mios.any((x) => x.toLowerCase() == n.toLowerCase())) continue;
      mios.add(n);
    }
    if (mios.isEmpty) return const {};
    final m = <String, List<Map<String, dynamic>>>{for (final r in mios) r: <Map<String, dynamic>>[]};
    for (final h in widget.habs) {
      final deHabilidad = _rolesDe(h);
      for (final r in mios) {
        if (deHabilidad.isEmpty || deHabilidad.any((x) => x.toLowerCase() == r.toLowerCase())) m[r]!.add(h);
      }
    }
    m.removeWhere((_, hs) => hs.isEmpty);
    return m;
  }

  Future<void> _elegirPrincipal(List<String> roles) async {
    final s = widget.sesion;
    if (s == null) return;
    final elegido = await abrirHoja<String>(
      context,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text('Tu rol principal', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Va primero en tu progreso y en tu ficha.', style: TextStyle(color: h.pivot.textoSecundario)),
            ),
            for (final r in roles)
              ListTile(
                leading: Icon(r == roles.first ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded),
                title: Text(r),
                onTap: () => Navigator.of(h).pop(r),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (elegido == null || elegido == roles.first || !mounted) return;
    // Todos sus roles de la ficha, con el elegido primero.
    final todos = [elegido, ...widget.rolesPersona.where((x) => x.trim().toLowerCase() != elegido.toLowerCase())];
    setState(() => _guardando = true);
    final ok = await guardarConAviso(context, () => s.guardarDatos({'roles': todos.join(',')}), ok: 'Tu rol principal es $elegido');
    if (!mounted) return;
    setState(() {
      _guardando = false;
      if (ok) _visto = elegido;
    });
    if (ok) widget.alCambiarRoles?.call();
  }

  @override
  Widget build(BuildContext context) {
    final roles = _porRol();
    if (roles.isEmpty) return const SizedBox.shrink();
    final p = context.pivot;
    final lista = roles.keys.toList();
    final visto = lista.contains(_visto) ? _visto! : lista.first;
    final habsRol = roles[visto]!;
    final total = habsRol.length;
    final hechas = habsRol.where((h) => h['nivel'] == 'logrado').length;
    final faltan = total - hechas;
    final logradas = [
      for (final e in roles.entries)
        for (final h in e.value)
          if (h['nivel'] == 'logrado') (rol: e.key, h: h),
    ]..sort((a, b) => '${b.h['fecha'] ?? ''}'.compareTo('${a.h['fecha'] ?? ''}'));
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('TUS ROLES', style: PivotEstilos.tituloSeccion(p)),
              const SizedBox(height: 10),
              // Pills grandes, el principal primero y con su estrella. Con
              // muchos roles se deslizan de lado, con difuminado (Victor,
              // 18-12-2026).
              SizedBox(
                height: 48,
                // Sin salirse de la tarjeta (Victor, 18-12-2026).
                child: BordesDifuminados(
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final (i, r) in lista.indexed)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            key: ValueKey('rol-$r'),
                            showCheckmark: false,
                            avatar: i == 0 ? Icon(Symbols.star_rounded, size: 18, color: r == visto ? PivotExpresivo.sobreActivo(p) : p.marcaTexto) : null,
                            label: Text(r, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            selected: r == visto,
                            onSelected: (_) => setState(() => _visto = r),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              AnimatedSwitcher(
                duration: Movimiento.medio,
                transitionBuilder: Movimiento.fundido,
                child: Column(
                  key: ValueKey('avance-$visto-$hechas'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      faltan == 0
                          ? 'Dominas todas las habilidades de $visto'
                          : 'Te ${faltan == 1 ? 'falta 1 habilidad' : 'faltan $faltan habilidades'} de $visto',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                    ),
                    const SizedBox(height: 8),
                    OndaAvance(valor: total == 0 ? 0 : hechas / total, color: p.marca, fondo: PivotExpresivo.secundaria(p)),
                    const SizedBox(height: 4),
                    Text('$hechas de $total logradas', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                  ],
                ),
              ),
              Wrap(
                spacing: 4,
                children: [
                  if (widget.sesion != null && lista.length > 1)
                    TextButton.icon(
                      onPressed: _guardando ? null : () => _elegirPrincipal(lista),
                      icon: const Icon(Symbols.star_rounded),
                      // Ya hay uno: el primero de sus roles (Victor, 18-12-2026).
                      label: const Text('Cambiar rol principal'),
                    ),
                  if (logradas.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => SubAjustes.abrir<void>(
                        context,
                        // Con buscador, fechas y filtro por rol (Victor, 18-12-2026).
                        HistorialFiltrable(
                          titulo: 'Historial por rol',
                          etiquetaGrupo: 'Rol',
                          items: [
                            for (final x in logradas)
                              (
                                titulo: '${x.h['nombre']}',
                                detalle: [x.rol, if (DateTime.tryParse('${x.h['fecha'] ?? ''}') case final f?) Fechas.corta(f.toLocal())].join(' · '),
                                fecha: DateTime.tryParse('${x.h['fecha'] ?? ''}')?.toLocal(),
                                grupo: x.rol,
                                cuerpo: null,
                              ),
                          ],
                        ),
                      ),
                      icon: const Icon(Symbols.history_rounded),
                      label: const Text('Ver historial por rol'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
