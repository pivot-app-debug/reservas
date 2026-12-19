import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'grupo_conectado.dart';

import 'package:flutter/services.dart';

import 'package:material_symbols_icons/symbols.dart';

import 'campo_busqueda.dart';
import 'movimiento.dart';
import 'fondo_pivot.dart';
import 'tema.dart';
import 'toast.dart';

/// Piezas flotantes del estilo expresivo (Victor, 2026-12-10; mockups en el
/// lienzo «Pivot — estilo nuevo»). Las barras de arriba dejan de ser una
/// franja: cada control flota en un pill de vidrio y el contenido pasa por
/// detrás. Ver DISENO.md, sección 0.

/// Pill de vidrio: fondo translúcido con desenfoque, tinte cálido, un
/// reflejo suave arriba (gloss) y sombra. Sin línea de luz en el borde.
/// Más grande y con más contraste desde el 11/12 (Victor: las navs casi no
/// se distinguían).
class PillFlotante extends StatelessWidget {
  const PillFlotante({
    super.key,
    required this.child,
    this.alto = PillFlotante.altoBase,
    this.padding = EdgeInsets.zero,
    this.circulo = false,
    this.color,
    this.brillo = true,
  });
  final Widget child;
  final double alto;
  final EdgeInsetsGeometry padding;

  /// Botón redondo (ancho = alto).
  final bool circulo;

  /// Color propio en vez del vidrio (por ejemplo el activo de un FAB).
  final Color? color;

  /// Reflejo blanco de arriba (gloss). En false queda solo el color, sin
  /// brillo (Victor, 2026-12-15).
  final bool brillo;

  /// Alto de los controles flotantes de arriba.
  static const altoBase = 58.0;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final radio = BorderRadius.circular(alto / 2);
    // Sólido, sin sombra ni desenfoque (Victor, 2026-12-11 tarde). Queda el
    // degradado suave del tinte y del reflejo.
    return ClipRRect(
      borderRadius: radio,
      // El color y el degradado en capas: en una sola `BoxDecoration` el
      // degradado tapaba el color y el pill quedaba transparente.
      child: ColoredBox(
        color: color ?? PivotExpresivo.vidrio(p),
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: brillo ? (color == null ? PivotExpresivo.tinte(p) : PivotExpresivo.gloss(p)) : null),
          child: SizedBox(
            height: alto,
            width: circulo ? alto : null,
            child: Padding(
              padding: padding,
              child: Center(widthFactor: circulo ? null : 1, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón de ícono redondo para usar dentro de un [PillFlotante].
class IconoFlotante extends StatelessWidget {
  const IconoFlotante({super.key, required this.icono, required this.alTocar, this.tooltip, this.tam = 52});
  final Widget icono;
  final VoidCallback? alTocar;
  final String? tooltip;
  final double tam;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: alTocar,
    icon: IconTheme.merge(data: const IconThemeData(size: 27), child: icono),
    color: context.pivot.texto,
    constraints: BoxConstraints.tightFor(width: tam, height: tam),
    padding: EdgeInsets.zero,
    style: IconButton.styleFrom(shape: const CircleBorder()),
  );
}

/// Atrás redondo flotante (subsecciones, asistentes, pantallas internas).
class BotonAtrasFlotante extends StatelessWidget {
  const BotonAtrasFlotante({super.key, this.alTocar, this.cerrar = false});
  final VoidCallback? alTocar;

  /// Con una × en vez de la flecha (pantallas que se abren como ventana).
  final bool cerrar;

  @override
  Widget build(BuildContext context) => PillFlotante(
    circulo: true,
    child: IconoFlotante(
      tooltip: cerrar ? 'Cerrar' : 'Volver',
      icono: Icon(cerrar ? Symbols.close_rounded : Symbols.arrow_back_rounded),
      alTocar: alTocar ?? () => Navigator.maybePop(context),
    ),
  );
}

/// Título de una pantalla interna en un pill flotante al lado del atrás.
class TituloFlotante extends StatelessWidget {
  const TituloFlotante({super.key, required this.child, this.ocupado = false});
  final Widget child;

  /// Muestra un indicador chico de carga al lado del título (en vez de la
  /// línea roja de carga, Victor 2026-12-11).
  final bool ocupado;

  @override
  Widget build(BuildContext context) => PillFlotante(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: DefaultTextStyle.merge(
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: context.pivot.texto),
            child: child,
          ),
        ),
        AnimatedSize(
          duration: Movimiento.corto,
          child: ocupado
              ? const Padding(
                  padding: EdgeInsets.only(left: 10),
                  child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              : const SizedBox.shrink(),
        ),
      ],
    ),
  );
}

/// Pill de confirmación que reemplaza a la de la cabecera (Victor,
/// 2026-12-16): ícono de check y texto corto, en el tono de los avisos.
class PillAvisoBarra extends StatelessWidget {
  const PillAvisoBarra({super.key, required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Semantics(
      liveRegion: true,
      label: texto,
      child: PillFlotante(
        color: PivotExpresivo.informativa(p),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Symbols.check_circle_rounded, size: 20, color: p.sobreSuave),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                texto,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.sobreSuave),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Muestra en su pill los avisos cortos de `Avisos.mostrar` (Victor,
/// 2026-12-16): pasa a la pill de confirmación y a los dos segundos vuelve.
/// Se anota en [AvisoBarra] mientras está montada; si no es la cabecera de
/// adelante o hay una búsqueda abierta, el aviso sigue por el toast.
class AvisoEnBarra extends StatefulWidget {
  const AvisoEnBarra({super.key, required this.enBusqueda, required this.hijo});

  /// La cabecera está en modo búsqueda: no se reemplaza su pill (Victor,
  /// 2026-12-16).
  final bool enBusqueda;
  final Widget hijo;

  @override
  State<AvisoEnBarra> createState() => _AvisoEnBarraState();
}

class _AvisoEnBarraState extends State<AvisoEnBarra> {
  ReceptorAvisoBarra? _receptor;
  Timer? _vida;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_receptor != null) return;
    _receptor = AvisoBarra.registrarReceptor(context: context, enBusqueda: () => widget.enBusqueda || _hayBuscador(context as Element));
    AvisoBarra.actual.addListener(_alCambiar);
    _alCambiar();
  }

  /// La pill actual tiene un buscador (también si viene envuelto, como el de
  /// Liga): no se reemplaza, el aviso sigue por el toast (Victor, 2026-12-16).
  /// Se ignora el buscador que es solo un botón (el de Mi perfil lo envuelve
  /// en `IgnorePointer`).
  bool _hayBuscador(Element raiz) {
    var hay = false;
    void visitar(Element e, {bool ignorado = false}) {
      if (hay) return;
      final w = e.widget;
      final suyo = ignorado || (w is IgnorePointer && w.ignoring);
      if (!suyo && (w is CampoBusqueda || w is CampoBusquedaBarra)) {
        hay = true;
        return;
      }
      e.visitChildren((hijo) => visitar(hijo, ignorado: suyo));
    }

    visitar(raiz);
    return hay;
  }

  void _alCambiar() {
    _vida?.cancel();
    _vida = null;
    final datos = AvisoBarra.actual.value;
    final mio = datos != null && datos.receptor == _receptor?.id ? datos : null;
    if (mio == null) return;
    _vida = Timer(mio.duracion, () {
      if (!mounted) return;
      final actual = AvisoBarra.actual.value;
      if (actual != null && actual.id == mio.id) AvisoBarra.limpiar();
    });
  }

  @override
  void dispose() {
    _vida?.cancel();
    AvisoBarra.actual.removeListener(_alCambiar);
    _receptor?.liberar();
    _receptor = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AvisoBarraDatos?>(
      valueListenable: AvisoBarra.actual,
      builder: (context, datos, _) {
        final aviso = datos != null && datos.receptor == _receptor?.id ? datos : null;
        return AnimatedSwitcher(
          duration: Movimiento.medio,
          switchInCurve: Movimiento.curva,
          switchOutCurve: Movimiento.curvaSalida,
          layoutBuilder: (actual, previos) => Stack(alignment: AlignmentDirectional.centerStart, children: [...previos, ?actual]),
          transitionBuilder: (hijo, a) => Movimiento.fundido(hijo, a),
          child: aviso == null
              ? KeyedSubtree(key: const ValueKey('normal'), child: widget.hijo)
              : KeyedSubtree(
                  key: ValueKey('aviso-${aviso.id}'),
                  child: PillAvisoBarra(texto: aviso.texto),
                ),
        );
      },
    );
  }
}

/// Barra de arriba de Pivot (Victor, 2026-12-11): sin banda ni borde de
/// fondo. El atrás es un botón redondo flotante, el título va en un pill a
/// su lado y las acciones juntas en otro pill a la derecha. Recibe los
/// mismos parámetros que `AppBar` (los de color se ignoran: todo es vidrio).
class BarraPivot extends StatelessWidget implements PreferredSizeWidget {
  const BarraPivot({
    super.key,
    this.title,
    this.actions,
    this.bottom,
    this.leading,
    this.toolbarHeight,
    this.titleSpacing,
    this.automaticallyImplyLeading = true,
    this.foregroundColor,
    this.backgroundColor,
    this.surfaceTintColor,
    this.scrolledUnderElevation,
    this.flexibleSpace,
    this.ocupado = false,
  });

  /// Guardando o cargando: un indicador chico junto al título.
  final bool ocupado;

  final Widget? title;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final Widget? leading;
  final double? toolbarHeight;
  final double? titleSpacing;
  final bool automaticallyImplyLeading;
  final Color? foregroundColor;
  // Se aceptan para no cambiar cada pantalla, pero no se usan.
  final Color? backgroundColor;
  final Color? surfaceTintColor;
  final double? scrolledUnderElevation;
  final Widget? flexibleSpace;

  /// Alto de la barra: pills de 52 con 6 arriba y abajo.
  static const alto = 72.0;

  /// Un solo botón de acción (sin contar espacios): va en un círculo.
  bool get _unaAccion {
    final reales = (actions ?? const <Widget>[]).where((w) => w is! SizedBox).toList();
    // Solo si es un botón de ícono (un pill de texto no cabe en un círculo).
    return reales.length == 1 && (reales.first is IconButton || reales.first is IconoFlotante || reales.first is AccionRedonda);
  }

  /// Alto de la última fila de pills (la barra o la fila de abajo) y lo que
  /// queda debajo de ella.
  double get _ultimaFila => bottom == null || _abajoEsCarga ? (toolbarHeight ?? alto) : bottom!.preferredSize.height;
  double get _margenAbajo => bottom == null || _abajoEsCarga ? 0 : 8;

  /// Una línea de carga de 2 px no se dibuja: pasa a ser un indicador chico.
  bool get _abajoEsCarga => bottom != null && bottom!.preferredSize.height <= 4;

  @override
  Size get preferredSize => Size.fromHeight((toolbarHeight ?? alto) + (bottom == null || _abajoEsCarga ? 0 : bottom!.preferredSize.height + 8));

  @override
  Widget build(BuildContext context) {
    final ruta = ModalRoute.of(context);
    final puedeVolver = ruta?.impliesAppBarDismissal ?? false;
    final cerrar = ruta is PageRoute && ruta.fullscreenDialog;
    Widget? lead;
    if (leading != null) {
      final l = leading!;
      lead = l is IconButton || l is BackButton || l is CloseButton ? PillFlotante(circulo: true, child: l) : l;
    } else if (automaticallyImplyLeading && puedeVolver) {
      lead = BotonAtrasFlotante(cerrar: cerrar);
    }
    final t = title;
    // Un título de texto (o de dos líneas, como fecha y nombre) va en su pill:
    // sin pill se leía encima de lo que pasaba por detrás (Victor, 2026-12-11).
    final esTexto = t is Text || t is Column;
    // Las confirmaciones cortas cambian la pill de la barra por la suya
    // (Victor, 2026-12-16); si la pill actual es un buscador, no se toca.
    final Widget? titulo = t == null
        ? null
        : AvisoEnBarra(
            enBusqueda: t is CampoBusqueda || t is CampoBusquedaBarra,
            hijo: esTexto ? TituloFlotante(ocupado: ocupado || _abajoEsCarga, child: t) : t,
          );
    // Un Mes / Año (GrupoConectado) va solo, sin la pill de fondo: al
    // agrandarse la elección, los bordes no coincidían (Victor, 18-12-2026).
    final soloGrupo = actions != null && actions!.where((w) => w is! SizedBox).every((w) => w is GrupoConectado);
    final acciones = actions == null || actions!.isEmpty
        ? null
        : soloGrupo
        ? Row(mainAxisSize: MainAxisSize.min, children: actions!)
        : PillFlotante(
            // Con un solo botón, un círculo (no un óvalo).
            circulo: _unaAccion,
            padding: _unaAccion ? EdgeInsets.zero : const EdgeInsets.symmetric(horizontal: 3),
            child: IconTheme.merge(
              data: IconThemeData(color: context.pivot.texto, size: 25),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: _unaAccion
                    ? [
                        for (final w in actions!)
                          if (w is! SizedBox) w,
                      ]
                    : actions!,
              ),
            ),
          );
    final fila = Row(
      children: [
        ?lead,
        if (lead != null && t != null) const SizedBox(width: 8),
        if (titulo != null)
          esTexto
              ? Flexible(
                  child: Align(alignment: AlignmentDirectional.centerStart, child: titulo),
                )
              : Expanded(child: titulo)
        else
          const Spacer(),
        if (acciones != null) ...[const SizedBox(width: 8), acciones],
      ],
    );
    final b = bottom;
    // Sin `AppBar` (2026-12-11): el AppBar recorta su contenido y cortaba la
    // sombra de los pills en su borde de abajo, y eso se veía como una banda.
    // Aquí los pills flotan sin recorte.
    final barra = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: toolbarHeight ?? alto,
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: fila),
        ),
        if (b != null && !_abajoEsCarga)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SizedBox(
              height: b.preferredSize.height,
              child: b is TabBar ? PillFlotante(alto: b.preferredSize.height, padding: const EdgeInsets.all(4), child: b) : b,
            ),
          ),
      ],
    );
    final tema = Theme.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: estiloBarraSistema(tema.brightness),
      child: Semantics(
        container: true,
        child: IconTheme.merge(
          data: IconThemeData(color: foregroundColor ?? context.pivot.texto),
          child: DefaultTextStyle.merge(
            style: tema.textTheme.titleLarge?.copyWith(color: foregroundColor ?? context.pivot.texto),
            child: Stack(
              clipBehavior: Clip.none,
              fit: StackFit.passthrough,
              children: [
                // De la mitad de los pills hacia arriba no se ve lo de atrás;
                // de la mitad al borde de los pills se desvanece (Victor,
                // 2026-12-11 noche).
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: MediaQuery.viewPaddingOf(context).top + preferredSize.height,
                  child: FondoCopia(
                    solido: MediaQuery.viewPaddingOf(context).top + preferredSize.height - _ultimaFila / 2 - _margenAbajo,
                    fundido: PillFlotante.altoBase / 2,
                  ),
                ),
                SafeArea(bottom: false, child: barra),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Desvanecido mínimo solo debajo de la barra de estado (la hora y la
/// batería), y solo cuando el contenido pasa por detrás. No es una banda:
/// los pills flotan solos.
class VeloEstado extends StatefulWidget {
  const VeloEstado({super.key});

  @override
  State<VeloEstado> createState() => _VeloEstadoState();
}

class _VeloEstadoState extends State<VeloEstado> {
  ScrollNotificationObserverState? _obs;
  bool _debajo = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final o = ScrollNotificationObserver.maybeOf(context);
    if (o == _obs) return;
    _obs?.removeListener(_alScroll);
    _obs = o?..addListener(_alScroll);
  }

  void _alScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return;
    final d = n.metrics.extentBefore > 0.5;
    if (d != _debajo) setState(() => _debajo = d);
  }

  @override
  void dispose() {
    _obs?.removeListener(_alScroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = context.pivot.fondo;
    final alto = MediaQuery.viewPaddingOf(context).top + 14;
    return IgnorePointer(
      child: Align(
        alignment: Alignment.topCenter,
        child: AnimatedOpacity(
          opacity: _debajo ? 1 : 0,
          duration: Movimiento.corto,
          child: SizedBox(
            height: alto,
            width: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [f.withValues(alpha: 0.85), f.withValues(alpha: 0)]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Velo de arriba: solo un desvanecido mínimo bajo la barra de estado, para
/// que la hora se lea; los pills (el `child`) flotan sin banda detrás
/// (Victor, 2026-12-11).
class VeloArriba extends StatelessWidget {
  const VeloArriba({super.key, required this.child, this.margenAbajo = 12});
  final Widget child;

  /// Espacio entre el borde de abajo de los pills y el del `child`.
  final double margenAbajo;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // De la mitad de los pills hacia arriba no se ve lo de atrás; de la
        // mitad al borde de los pills se desvanece (Victor, 2026-12-11 noche).
        Positioned.fill(
          child: LayoutBuilder(
            builder: (context, c) {
              final finPills = c.maxHeight - margenAbajo;
              final pill = PillFlotante.altoBase;
              return FondoCopia(solido: finPills - pill / 2, fundido: pill / 2);
            },
          ),
        ),
        child,
      ],
    );
  }
}

/// Desenfoca lo que pasa detrás de una tarjeta fija (encabezados que quedan
/// arriba al hacer scroll), sin franja de fondo: solo la tarjeta flota
/// (Victor, 2026-12-11). Con [activo] en false no desenfoca (nada detrás).
class VidrioTarjeta extends StatelessWidget {
  const VidrioTarjeta({super.key, required this.child, this.activo = true, this.alto});
  final Widget child;
  final bool activo;

  /// Alto de la tarjeta (si el hijo mide más que lo que se ve).
  final double? alto;

  @override
  Widget build(BuildContext context) {
    if (!activo) return child;
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: alto,
          bottom: alto == null ? 0 : null,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            child: BackdropFilter(filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: const SizedBox.expand()),
          ),
        ),
        child,
      ],
    );
  }
}

/// Máscara de un encabezado fijo (definición global, Victor 2026-12-11
/// noche): lo que pasa por detrás de los encabezados apilados no asoma entre
/// ellos ni por debajo. Pinta una copia exacta del fondo de la pantalla
/// (`FondoCopia`, con sus brillos y en el mismo lugar, así no se nota una
/// franja de otro tono) y se desvanece en sus últimos [fundido] píxeles (el
/// aire bajo la tarjeta): nunca pinta fuera de su lugar, así no tapa el
/// encabezado fijo que sigue. Con [activo] en false no pinta nada (el
/// encabezado todavía no está fijo).
class MascaraFija extends StatelessWidget {
  const MascaraFija({super.key, required this.child, this.activo = true, this.fundido = 14});
  final Widget child;
  final bool activo;

  /// Alto del desvanecido de abajo.
  final double fundido;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        // Un píxel más arriba: tapa la costura con el fijo de arriba cuando
        // la posición cae entre píxeles (se veía una línea del contenido).
        Positioned(
          left: 0,
          right: 0,
          top: -1,
          bottom: 0,
          child: AnimatedOpacity(
            opacity: activo ? 1 : 0,
            duration: Movimiento.corto,
            child: LayoutBuilder(
              builder: (_, c) => FondoCopia(solido: (c.maxHeight - fundido).clamp(0.0, double.infinity), fundido: fundido),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// Espacio fijo arriba de una lista con encabezados fijos (lo que ocupa la
/// barra de arriba). Tapa lo que pasa por detrás con la copia del fondo: del
/// todo si hay encabezados fijos debajo ([conFijos]) y, si no, se desvanece
/// en su borde de abajo. Lo usan `SeccionesFijas` y Progreso › Contenidos.
class EspacioFijo extends SliverPersistentHeaderDelegate {
  EspacioFijo(this.alto, {this.conFijos = false});
  final double alto;
  final bool conFijos;

  static const fundido = 16.0;

  @override
  double get minExtent => alto;
  @override
  double get maxExtent => alto;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => conFijos
      // Un píxel de más abajo, por la costura con el primer fijo; con el mismo
      // desvanecido que el resto para que la nav no termine en un borde sólido
      // (Victor, 2026-12-17).
      ? Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: alto + 1,
              // Sólido hasta el fijo de abajo (Victor, 18-12-2026): con el
              // desvanecido, lo que pasaba por detrás se leía entre la barra y
              // el primer encabezado. La copia del fondo es igual al fondo, así
              // que no se ve un borde.
              child: FondoCopia(solido: alto + 1, fundido: 0),
            ),
          ],
        )
      : FondoCopia(solido: (alto - fundido).clamp(0.0, alto), fundido: fundido);

  @override
  bool shouldRebuild(EspacioFijo old) => old.alto != alto || old.conFijos != conFijos;
}

/// Marca un botón de la barra de arriba que es solo un ícono, para que vaya
/// en un círculo (por ejemplo la lupa de una sección).
abstract class AccionRedonda implements Widget {}
