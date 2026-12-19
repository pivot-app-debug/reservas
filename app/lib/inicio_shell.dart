import 'core/vista_previa_pro.dart';
import 'core/plan_pro.dart';
import 'pivots/bandeja_repo.dart' show BandejaRepo;

import 'package:flutter/material.dart';

import 'reservas/comprobante.dart' show recordarComprobante;

import 'package:flutter/services.dart';

import 'liga/directorio_screen.dart';
import 'pivots/reglas_liga_screen.dart';
import 'ajustes/componentes.dart';
import 'core/config_liga.dart';
import 'core/fechas.dart';
import 'core/tema.dart';
import 'core/barra_flotante.dart';
import 'core/datos_pendientes.dart';
import 'core/tour.dart';
import 'ajustes/ajustes_screen.dart';
import 'core/aviso_sin_conexion.dart';
import 'equipo/equipo_repo.dart';
import 'ajustes/herramientas_liga.dart' show FuncionesLiga;
import 'coach/coach_screen.dart' show PlanEnEvento;
import 'coach/entrenamiento_screen.dart';
import 'cursos/cursos_screen.dart' show estadoCursos;
import 'eventos/tipos_evento.dart' show kTipoSocial;
import 'equipo/avisos_liga.dart';
import 'equipo/equipo_screen.dart';
import 'eventos/eventos_repo.dart';
import 'eventos/widgets_comunes.dart' show AvatarPersona;
import 'eventos/timeline_screen.dart';
import 'sesion/sesion.dart';
import 'core/navegacion.dart';
import 'core/aviso_cambio_equipo.dart';
import 'push/avisos_obligatorios.dart';
import 'ajustes/retiro_pin.dart';
import 'ajustes/completar_perfil.dart';
import 'finanzas/deuda_screen.dart';
import 'core/movimiento.dart';
import 'core/toast.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Estructura principal con la barra de navegación inferior. En esta
/// primera versión solo Eventos es nativo; el resto abre la web mientras se
/// migra (decisión 2026-11-06, ver MANIFEST.md "App Android").
class InicioShell extends StatefulWidget {
  const InicioShell({super.key, required this.sesion, required this.repo});
  final Sesion sesion;
  final EventosRepo repo;

  @override
  State<InicioShell> createState() => _InicioShellState();
}

class _InicioShellState extends State<InicioShell> with WidgetsBindingObserver {
  int _indice = 0;

  /// Pestañas desde las que otra pantalla saltó a esta (ej. «Equipo técnico»
  /// en Liga abre Progreso). El gesto de atrás vuelve a la anterior en vez de
  /// cerrar la app (QA Victor, 2026-12-03). Tocar la barra de abajo la limpia.
  final _historial = <int>[];
  final _irAHoy = SenalHoy();

  // Cada pestaña con su propio Navigator (Victor, 2026-11-17): al entrar a una
  // subsección (Cursos, Tareas, una ficha…) la barra de abajo sigue visible.
  // Se identifican por su nombre (no por posición). Cada pestaña visitada
  // queda viva y recuerda dónde estabas (Victor, 2026-11-17). Desde
  // 2026-11-19 son siempre tres: Calendario, Equipo y Ajustes.
  final _navs = <String, GlobalKey<NavigatorState>>{};
  final _heroes = <String, HeroController>{};
  final _toastObservadores = <String, ObservadorToast>{};
  final _visitadas = <String>{};
  String _actual = '';
  GlobalKey<NavigatorState> _nav(String i) => _navs[i] ??= GlobalKey<NavigatorState>(debugLabel: 'pestana-$i');

  /// Llave de cada pestaña: la de Progreso depende del plan.
  String _idPestana(String label) => label == 'Progreso' && !esPro(widget.sesion) ? 'Progreso-vista-previa' : label;

  Widget _pestana(String i, Widget pagina, {required bool enabled}) => NavigatorPopHandler(
    // Solo la pestaña visible responde al botón o gesto de atrás.
    enabled: enabled,

    onPopWithResult: (_) => _nav(i).currentState?.maybePop(),
    child: Navigator(
      key: _nav(i),
      observers: [_heroes[i] ??= HeroController(), _toastObservadores[i] ??= ObservadorToast()],
      onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => pagina),
    ),
  );

  /// Vuelve al inicio de la pestaña actual (si había entrado a una subsección).
  bool _alInicioDePestana() {
    final n = _nav(_idPestana(_actual)).currentState;
    if (n == null || !n.canPop()) return false;
    n.popUntil((r) => r.isFirst);
    return true;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Navegacion.ir.addListener(_irAPestana);
    // Coach (ahora en Ajustes → Herramientas de la liga, Victor 2026-11-19).
    widget.sesion.cargarCoach();
    // Ajustes y reglas de la liga (inactividad, tolerancia…) desde el inicio.
    ConfigLiga.de(widget.sesion).addListener(_alCambiarConfig);
    // Liga y todo lo que usa, cargado antes de entrar (Victor, 2026-12-10):
    // personas, equipos con sus logos, Comunidad, finanzas y el enlace de
    // Personal de liga. Al abrir Liga no se ve la carga progresiva.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) EquipoScreen.precargarLiga(widget.sesion, contexto: context);
    });

    // Datos del perfil pendientes: al entrar, sin tapar el tour de primera vez.
    Future.delayed(const Duration(milliseconds: 2500), _recordarDatos);
    // Avisos de Liga (viajes, lesiones, cosas para llevar) aunque no hayas
    // entrado a Liga: la lista del equipo se pide una vez, un rato después.
    Future.delayed(const Duration(seconds: 4), () {
      if (!mounted) return;
      AvisosLiga.de(widget.sesion);
      EquipoRepo.de(widget.sesion).cargar();
      // Punto de cursos nuevos en Entrenamiento aunque no hayas entrado.
      estadoCursos(widget.sesion).then((e) => Navegacion.puntoEntrenamiento.value = e.nuevos);
      // Plan de los 2 próximos eventos ya cargado (Victor, 2026-11-26: que
      // "Plan del evento" aparezca al abrir el evento, sin esperar).
      final hoy = Fechas.hoy();
      final prox = [
        for (final e in widget.repo.eventos)
          if (e.tipo != kTipoSocial && !e.cancelado && !e.finalizado && !e.fecha.isBefore(hoy)) e,
      ]..sort((a, b) => a.fecha.compareTo(b.fecha));
      for (final e in prox.take(2)) {
        PlanEnEvento.precargar(widget.sesion, e.id).ignore();
      }
    });
  }

  Future<void> _recordarDatos() async {
    // Ya no depende de haber visto el recorrido del Calendario (Victor,
    // 2026-11-17): si hay un recorrido en pantalla, espera a que termine.
    for (var i = 0; i < 60 && mounted && Tour.activo; i++) {
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    if (!mounted || Tour.activo) return;
    // Si la persona ya entró a un asistente o a editar algo, los recordatorios
    // de abajo esperan a que vuelva al inicio: no salen encima y no se
    // pierden (Victor, 2026-12-13).
    await Navegacion.esperarInicio(context);
    if (!mounted) return;
    // El PIN se retira (Victor, 2026-12-04): aviso diario y, vencido, contraseña obligatoria.
    await RetiroPin.siCorresponde(context, widget.sesion);
    if (!mounted) return;
    // Perfil completo pedido al crear la liga (2026-12-04).
    await CompletarPerfil.siCorresponde(context, widget.sesion);
    if (!mounted) return;
    // Sugerir notificaciones (Victor, 2026-11-28: ya no obligatorias; cada pocos días).
    // Solo a personas activas: quien no está Activx no recibe avisos de
    // eventos (Victor, 2026-11-20), así que no se le pide activarlos.
    final estado = '${widget.sesion.datos['estado_miembro'] ?? ''}'.trim();
    if (estado.isEmpty || estado == 'Activx') await PantallaAvisos.siCorresponde(context, widget.sesion.api);
    if (!mounted) return;
    // Pantalla de pago si la liga bloquea a quien debe (Victor, 2026-11-26).
    await PantallaDeuda.siCorresponde(context, widget.repo);
    if (!mounted) return;
    // Pago sin comprobante: se insiste cada vez que abre la app (Victor, 2026-11-28).
    await recordarComprobante(context, widget.repo);
    if (!mounted) return;
    // Cambio de equipo por ver (Victor, 2026-11-16).
    await mostrarAvisoCambioEquipo(context, widget.sesion);
    if (!mounted) return;
    // Liga creada por el camino rápido (Victor, 2026-11-17).
    await SugerenciaReglas.siCorresponde(context, widget.sesion, abrir: () => SubAjustes.abrir(context, ReglasLigaScreen(sesion: widget.sesion)));
    if (!mounted) return;
    await DatosPendientes.recordarSiCorresponde(context, widget.sesion, abrir: (clave) => abrirPendiente(context, widget.sesion, clave));
  }

  void _alCambiarConfig() {
    if (mounted) setState(() {});
  }

  /// Otra pantalla pidió abrir una pestaña (ej. Mi perfil desde tu ficha).
  void _irAPestana() {
    final p = Navegacion.ir.value;
    if (p == null || !mounted) return;
    Navegacion.ir.value = null;
    ocultarToast();
    Navigator.of(context).popUntil((r) => r.isFirst);
    // La pestaña que se deja queda donde estaba (Victor, 2026-11-17): solo
    // vuelve a su inicio al tocar de nuevo su ícono o al ir atrás.

    final nuevo = switch (p) {
      Pestana.calendario => 0,
      Pestana.entrenamiento => 1,
      Pestana.equipo => 2,
      Pestana.perfil => 3,
    };
    if (nuevo == _indice) return;
    if (nuevo == 1 && !FuncionesLiga.progreso(widget.sesion)) return;
    setState(() {
      _historial
        ..remove(nuevo)
        ..add(_indice);
      _indice = nuevo;
    });
  }

  /// Atrás estando en el inicio de una pestaña a la que se llegó por un salto:
  /// vuelve a la pestaña anterior.
  void _volverPestana(bool hecho, Object? _) {
    if (hecho || _historial.isEmpty) return;
    // Si la pestaña tiene una subsección abierta, atrás la cierra (lo maneja
    // su propio Navigator).
    if (_nav(_idPestana(_actual)).currentState?.canPop() ?? false) return;
    ocultarToast();
    setState(() => _indice = _historial.removeLast());
  }

  @override
  void dispose() {
    Navegacion.ir.removeListener(_irAPestana);
    ConfigLiga.de(widget.sesion).removeListener(_alCambiarConfig);
    WidgetsBinding.instance.removeObserver(this);
    _irAHoy.dispose();
    super.dispose();
  }

  // El número del ícono de Eventos se actualiza al volver a la app (por si cambió el día).
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed) {
      setState(() {});
      // Al volver a la app: subir lo guardado sin señal.
      widget.repo.cola.sincronizar();
      // Por si activó o apagó las notificaciones en los ajustes del teléfono:
      // si las apagó, se sugiere de nuevo (respeta los días entre sugerencias).
      final est = '${widget.sesion.datos['estado_miembro'] ?? ''}'.trim();
      if (est.isEmpty || est == 'Activx') {
        PantallaAvisos.siCorresponde(context, widget.sesion.api);
      } else {
        EstadoAvisos.revisar(widget.sesion.api);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final indiceActual = _indice;
    final destinos = <(NavigationDestination, Widget)>[
      (
        // Ícono con la fecha de hoy (como Google Calendar); tocarlo estando
        // en Eventos lleva a hoy.
        NavigationDestination(
          // Lejos de hoy en el timeline: flecha hacia hoy con un puntito
          // rojo; al volver, regresa el número del día (opción A, 2026-11-16).
          // Punto rojo si hay novedades en Notificaciones (Victor, 2026-11-17).
          icon: ListenableBuilder(
            listenable: Listenable.merge([BandejaRepo.de(widget.sesion), Navegacion.puntoCalendario]),
            // El punto va centrado sobre la esquina redondeada del recuadro del
            // día (el Badge de Material lo dejaba metido y descuadrado; QA 2026-11-18).
            builder: (context, hijo) => Stack(
              clipBehavior: Clip.none,
              children: [
                hijo!,
                Positioned(
                  right: -2.5,
                  top: -2.5,
                  child: AnimatedScale(
                    // También si hay algo nuevo en Tareas o Cursos (Victor, 2026-11-22).
                    scale: BandejaRepo.de(widget.sesion).hayNovedades || Navegacion.puntoCalendario.value ? 1 : 0,
                    duration: Movimiento.medio,
                    curve: Curves.easeOutBack,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(color: PivotPaleta.marcadorAlerta, shape: BoxShape.circle),
                    ),
                  ),
                ),
              ],
            ),
            // Hoy: recuadro rojo con el número claro. Otra fecha del timeline o un
            // evento abierto: el número de ese día (Victor, 2026-11-22).
            child: ListenableBuilder(
              listenable: Listenable.merge([_irAHoy.lejos, _irAHoy.dia, Navegacion.diaEvento]),
              builder: (context, _) {
                final hoy = Fechas.hoy();
                final evento = Navegacion.diaEvento.value;
                // Fuera del Calendario se mantiene el día que mirabas (Victor, 2026-11-22).
                final DateTime dia = evento ?? (_irAHoy.lejos.value == 0 ? hoy : (_irAHoy.dia.value ?? hoy));
                // Relleno rojo solo estando en Calendario (Victor, 2026-11-22).
                final esHoy = evento == null && Fechas.soloDia(dia) == hoy && indiceActual == 0;
                return AnimatedSwitcher(
                  duration: Movimiento.medio,
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (hijo, anim) => FadeTransition(
                    opacity: anim,
                    child: ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(anim), child: hijo),
                  ),
                  child: _IconoHoy(key: ValueKey('${dia.day}-$esHoy'), dia: dia.day, relleno: esHoy),
                );
              },
            ),
          ),
          label: 'Calendario',
          tooltip: 'Calendario · tócalo de nuevo para ir a hoy',
        ),
        TimelineScreen(repo: widget.repo, irAHoy: _irAHoy),
      ),
      (
        // Entrenamiento en la barra, para todxs (Victor, 2026-11-26).
        NavigationDestination(
          icon: ValueListenableBuilder<bool>(
            valueListenable: Navegacion.puntoEntrenamiento,
            builder: (context, v, _) =>
                Badge(isLabelVisible: v, smallSize: 9, backgroundColor: PivotPaleta.marcadorAlerta, child: const Icon(Symbols.trending_up_rounded)),
          ),
          selectedIcon: ValueListenableBuilder<bool>(
            valueListenable: Navegacion.puntoEntrenamiento,
            builder: (context, v, _) =>
                Badge(isLabelVisible: v, smallSize: 9, backgroundColor: PivotPaleta.marcadorAlerta, child: const Icon(Symbols.trending_up_rounded)),
          ),
          label: 'Progreso',
        ),
        // Sin Pro, el Pivot ve Progreso con candado (Victor, 19-12-2026).
        esPro(widget.sesion)
            ? EntrenamientoScreen(sesion: widget.sesion, eventos: widget.repo)
            : VistaPreviaPro(
                sesion: widget.sesion,
                funcion: FuncionPro.progreso,
                construir: (d) => EntrenamientoScreen(sesion: d, eventos: EventosRepo(d)),
              ),
      ),
      (
        // Equipo pasó a Liga (Victor, 2026-11-22): Comunidad, Redes, Inventario y Finanzas.
        NavigationDestination(
          icon: ValueListenableBuilder<bool>(
            valueListenable: Navegacion.puntoLiga,
            builder: (context, v, _) =>
                Badge(isLabelVisible: v, smallSize: 9, backgroundColor: PivotPaleta.marcadorAlerta, child: const Icon(Symbols.group_rounded)),
          ),
          selectedIcon: ValueListenableBuilder<bool>(
            valueListenable: Navegacion.puntoLiga,
            builder: (context, v, _) =>
                Badge(isLabelVisible: v, smallSize: 9, backgroundColor: PivotPaleta.marcadorAlerta, child: const Icon(Symbols.group_rounded)),
          ),
          label: 'Liga',
        ),
        EquipoScreen(repo: EquipoRepo.de(widget.sesion)),
      ),
      // Finanzas y Coach salieron de la barra (Victor, 2026-11-19): viven en
      // Ajustes → Herramientas de la liga, junto con Mi Liga.
      // Ajustes (antes Mi perfil): ícono de engranaje (Victor, 2026-11-16).
      (
        // Mi perfil con tu avatar (Victor, 2026-11-22).
        NavigationDestination(
          icon: ListenableBuilder(
            listenable: widget.sesion,
            builder: (context, _) => AvatarPersona(nombre: widget.sesion.nombreMostrar, foto: widget.sesion.fotoPerfil, tamano: 26),
          ),
          label: 'Mi perfil',
        ),
        AjustesScreen(sesion: widget.sesion, eventos: widget.repo),
      ),
    ];
    // Progreso se esconde si la liga lo apagó (interruptor por liga, 17-12-2026):
    // la barra muestra solo las pestañas visibles y traduce su posición.
    final reales = [
      for (var i = 0; i < destinos.length; i++)
        if (i != 1 || (!esPro(widget.sesion) || FuncionesLiga.progreso(widget.sesion))) i,
    ];
    if (!reales.contains(_indice)) _indice = 0;
    final indice = _indice.clamp(0, destinos.length - 1);
    _actual = destinos[indice].$1.label;
    // La pestaña que se ve es la que miran los recordatorios para no salir
    // encima de un asistente abierto (Victor, 2026-12-13).
    Navegacion.navPestana = _nav(_idPestana(_actual));
    if (Navegacion.pestanaActual.value != _actual) {
      WidgetsBinding.instance.addPostFrameCallback((_) => Navegacion.pestanaActual.value = _actual);
    }
    _visitadas
      ..add(_actual)
      ..retainWhere((l) => destinos.any((d) => d.$1.label == l));

    ClavesTour.destinos = destinos.length;
    // Barra de estado con íconos que contrastan en las pestañas sin AppBar.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: estiloBarraSistema(Theme.of(context).brightness),
      child: Scaffold(
        // Barra de abajo de vidrio: el contenido pasa por detrás desenfocado.
        extendBody: true,
        // Con extendBody, el "+" de cada pestaña quedaba detrás de la barra
        // (bug, Victor 2026-11-13: "desapareció el FAB de Calendario"): el
        // Scaffold de adentro ubica el botón con viewPadding, que no incluía la barra.
        body: PopScope<Object?>(
          canPop: _historial.isEmpty,
          onPopInvokedWithResult: _volverPestana,
          child: Builder(
            builder: (context) {
              final mq = MediaQuery.of(context);
              return MediaQuery(
                data: mq.copyWith(viewPadding: mq.viewPadding.copyWith(bottom: mq.padding.bottom)),
                // Todas las pestañas visitadas siguen montadas, una encima de
                // otra; la activa aparece con un fundido.
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    for (final d in destinos)
                      if (_visitadas.contains(d.$1.label))
                        // Progreso cambia de pantalla al tener o perder Pro
                        // (Victor, 19-12-2026): otra llave arma su Navigator
                        // de nuevo con la pantalla que corresponde.
                        KeyedSubtree(
                          key: ValueKey(_idPestana(d.$1.label)),
                          child: CapaPestana(
                            activa: d.$1.label == _actual,
                            child: _pestana(_idPestana(d.$1.label), d.$2, enabled: d.$1.label == _actual),
                          ),
                        ),
                  ],
                ),
              );
            },
          ),
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AvisoSinConexion(repo: widget.repo),
            // Barra flotante de vidrio (estilo expresivo, Victor 2026-12-10).
            BarraFlotante(
              key: ClavesTour.navegacion,
              indice: reales.indexOf(indice),
              destinos: [for (final r in reales) destinos[r].$1],
              alElegir: (pos) {
                final i = reales[pos];
                if (_historial.isNotEmpty) setState(_historial.clear);
                // Tocar la pestaña en la que estás: si hay una subsección abierta,
                // atrás la cierra; si no, se avisa a la sección para que vuelva a
                // su inicio (Calendario a su píldora, Progreso a Resumen, Liga y
                // Mi perfil arriba) (Victor, 2026-12-17).
                if (i == indice && _alInicioDePestana()) return;
                if (i == indice) {
                  Navegacion.arriba.value = (_actual, Navegacion.arriba.value.$2 + 1);
                  return;
                }
                // El Calendario queda donde estaba (con su flecha hacia hoy si corresponde).
                ocultarToast();
                setState(() => _indice = i);
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Ícono de Eventos: cuadrado redondeado con el número del día adentro
/// (como el de Google Calendar). Siempre en contorno: la selección ya la marca el fondo
/// de la pestaña (un ícono lleno se veía como un cuadrado sin forma).
class _IconoHoy extends StatelessWidget {
  const _IconoHoy({super.key, required this.dia, this.relleno = false});
  final int dia;

  /// Hoy: recuadro rojo lleno y número claro.
  final bool relleno;

  @override
  Widget build(BuildContext context) {
    final tema = IconTheme.of(context);
    final p = context.pivot;
    // Hoy: siempre rojo Pivot con el número en blanco (Victor, 2026-12-11
    // noche: con el color del ícono quedaba un rojo oscuro).
    final trazo = relleno ? p.marca : (tema.color ?? p.texto);
    final color = relleno ? p.sobreMarca : trazo;
    return SizedBox(
      width: 24,
      height: 24,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Cuadrado redondeado simple (sin las anillas del ícono de Material,
          // que apretaban el número) y el día en Nunito Black.
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: relleno ? trazo : null,
              border: Border.all(color: trazo, width: 2),
              borderRadius: BorderRadius.circular(PivotRadios.iconoDia),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              '$dia',
              textAlign: TextAlign.center,
              style: PivotTexto.numeroIcono(color, tam: dia > 9 ? 11.5 : 12.5),
            ),
          ),
        ],
      ),
    );
  }
}

/// Una pestaña de la barra: la activa se ve y recibe toques; las otras quedan
/// montadas (con su pila de pantallas) pero ocultas y en pausa.
///
/// La primera vez que se muestra (al abrir la app o al entrar por primera vez
/// a la pestaña) la capa nace en opacidad 0 y entra con el fundido corto de la
/// app, en vez de aparecer de golpe (Victor, 2026-12-17).
class CapaPestana extends StatefulWidget {
  const CapaPestana({super.key, required this.activa, required this.child});
  final bool activa;
  final Widget child;

  @override
  State<CapaPestana> createState() => _CapaPestanaState();
}

class _CapaPestanaState extends State<CapaPestana> with SingleTickerProviderStateMixin {
  late final AnimationController _control;
  late final CurvedAnimation _animacion;
  late final Animation<Offset> _deslizamiento;

  @override
  void initState() {
    super.initState();
    // El controlador arranca en 0: la pestaña entra con fundido también la
    // primera vez que se monta (Victor, 2026-12-17).
    _control = AnimationController(vsync: this, duration: Movimiento.corto);
    // La misma curva en los dos sentidos: la que entra sube rápido y la que
    // sale queda casi opaca hasta el final, así entre las dos no se ve el
    // fondo de abajo (Victor, 2026-12-17).
    _animacion = CurvedAnimation(parent: _control, curve: Movimiento.curva);
    _deslizamiento = Tween<Offset>(begin: const Offset(0, 0.02), end: Offset.zero).animate(_animacion);
    if (widget.activa) _control.forward();
  }

  @override
  void didUpdateWidget(CapaPestana viejo) {
    super.didUpdateWidget(viejo);
    if (widget.activa == viejo.activa) return;
    // La que se va sigue montada y se desvanece; la que vuelve entra de nuevo
    // con el mismo fundido (Victor, 2026-12-17).
    if (widget.activa) {
      _control.forward();
    } else {
      _control.reverse();
    }
  }

  @override
  void dispose() {
    _animacion.dispose();
    _control.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _animacion,
    child: SlideTransition(
      position: _deslizamiento,
      child: IgnorePointer(
        ignoring: !widget.activa,
        child: ExcludeSemantics(
          excluding: !widget.activa,
          child: ExcludeFocus(
            excluding: !widget.activa,
            child: TickerMode(enabled: widget.activa, child: widget.child),
          ),
        ),
      ),
    ),
  );
}
