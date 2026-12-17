import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'movimiento.dart';
import 'dialogo.dart';
import 'tema.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Sección desplegable (Victor, 2026-12-05): la de Liga (Mirlxs, Quindes,
/// «Más sobre la liga») para usar en cualquier pantalla. Título a la
/// izquierda, número opcional, flecha que gira y contenido que se pliega.
/// Ver DISENO.md.
///
/// Con [grupo] e [id] funciona como en Liga: siempre hay una abierta y al
/// abrir otra se cierra la anterior (Victor, 2026-12-05). [info] pone un
/// botón (i) que abre la explicación en una ventana: dentro de un desplegable
/// la ayuda no es otro desplegable.
class SeccionDesplegable extends StatefulWidget {
  const SeccionDesplegable({
    super.key,
    required this.titulo,
    required this.hijo,
    this.cantidad,
    this.abierta = false,
    this.accion,
    this.grupo,
    this.id,
    this.info,
    this.cerrable = false,
  });
  final String titulo;

  /// En grupo, tocar la abierta la cierra y quedan todas cerradas (Progreso ›
  /// Contenidos, Victor, 2026-12-10).
  final bool cerrable;
  final Widget hijo;
  final int? cantidad;

  /// Si empieza abierta (sin [grupo]).
  final bool abierta;

  /// Botón opcional a la derecha del título (por ejemplo «Crear»).
  final Widget? accion;

  /// Grupo de desplegables con una sola abierta, y la clave de esta.
  final ValueNotifier<String>? grupo;
  final String? id;

  /// Explicación (título y texto) que se abre con el botón (i).
  final (String, String)? info;

  @override
  State<SeccionDesplegable> createState() => _SeccionDesplegableState();
}

class _SeccionDesplegableState extends State<SeccionDesplegable> {
  late bool _propia = widget.abierta;

  bool get _abierta => widget.grupo == null ? _propia : widget.grupo!.value == widget.id;

  void _tocar() {
    final g = widget.grupo;
    if (g == null) return setState(() => _propia = !_propia);
    // En grupo siempre queda una abierta: tocar la abierta no la cierra.
    if (g.value != widget.id) {
      g.value = widget.id!;
    } else if (widget.cerrable) {
      g.value = '';
    }
  }

  void _cambio() => setState(() {});

  @override
  void initState() {
    super.initState();
    widget.grupo?.addListener(_cambio);
  }

  @override
  void didUpdateWidget(SeccionDesplegable viejo) {
    super.didUpdateWidget(viejo);
    if (viejo.grupo != widget.grupo) {
      viejo.grupo?.removeListener(_cambio);
      widget.grupo?.addListener(_cambio);
    }
  }

  @override
  void dispose() {
    widget.grupo?.removeListener(_cambio);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final info = widget.info;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedContainer(
            duration: Movimiento.largo,
            curve: Movimiento.curva,
            // Sin bordes (Victor, 2026-12-11): abierta con el tono activo, como
            // lo elegido; nunca con el tono de las tarjetas informativas.
            decoration: BoxDecoration(color: _abierta ? PivotExpresivo.activo(p) : p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                onTap: _tocar,
                child: SizedBox(
                  height: 48,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 14, right: 8),
                    child: Row(
                      children: [
                        AnimatedDefaultTextStyle(
                          duration: Movimiento.largo,
                          style: Theme.of(context).textTheme.titleMedium!
                              .copyWith(fontSize: 16, fontWeight: FontWeight.w800, color: _abierta ? p.texto : p.textoSecundario),
                          child: Text(widget.titulo),
                        ),
                        if (widget.cantidad != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                            decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                            child: Text(
                              '${widget.cantidad}',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.sobreSuave),
                            ),
                          ),
                        ],
                        const Spacer(),
                        // La ayuda solo se ve con la sección abierta (Victor, 2026-12-06).
                        if (info != null && _abierta)
                          IconButton(
                            tooltip: info.$1,
                            visualDensity: VisualDensity.compact,
                            icon: Icon(Symbols.info_rounded, color: p.textoSecundario),
                            onPressed: () => mostrarInfo(context, info.$1, info.$2),
                          ),
                        ?widget.accion,
                        AnimatedRotation(
                          turns: _abierta ? 0.5 : 0,
                          duration: Movimiento.medio,
                          child: Icon(Symbols.expand_more_rounded, color: _abierta ? p.marcaTexto : p.textoSecundario),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Se pliega con el contenido a la vista, también al cerrar (antes el
          // contenido desaparecía de golpe y solo se achicaba el espacio).
          ContenidoDesplegable(
            abierto: _abierta,
            hijo: Padding(padding: const EdgeInsets.only(top: 8), child: widget.hijo),
          ),
        ],
      ),
    );
  }
}

/// Contenido de un desplegable (Victor, 2026-12-16): se abre y se cierra
/// plegándose, con el mismo movimiento, y se queda montado mientras se cierra.
/// Lo usan `SeccionDesplegable`, `SeccionesFijas` y Progreso › Contenidos para
/// que todos los desplegables se comporten igual.
class ContenidoDesplegable extends StatefulWidget {
  const ContenidoDesplegable({super.key, required this.abierto, required this.hijo, this.claveContenido, this.posicionContenido = 0});
  final bool abierto;
  final Widget hijo;

  /// Clave de la sección: al cambiar de una a otra, la anterior se pliega
  /// mientras entra la nueva.
  final Object? claveContenido;

  /// Dónde queda este contenido dentro de la lista (en píxeles). Al abrir otra
  /// sección el contenido se muda de lugar; el que sale se queda dibujado en
  /// su posición anterior mientras se pliega, en vez de saltar (Victor,
  /// 2026-12-17).
  final double posicionContenido;

  @override
  State<ContenidoDesplegable> createState() => _ContenidoDesplegableState();
}

class _ContenidoDesplegableState extends State<ContenidoDesplegable> {
  /// Arranca cerrado un cuadro para que un desplegable que ya empieza abierto
  /// también entre con la animación (Victor, 2026-12-16).
  bool _arrancando = true;

  /// Clave del hijo que está a la vista y los lugares donde se ubicaron los
  /// que se están yendo, para dibujarlos donde estaban (Victor, 2026-12-17).
  Key? _claveActual;
  double _posicion = 0;
  final _posicionesSalientes = <Key, double>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _arrancando = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final abierto = widget.abierto && !_arrancando;
    final clave = abierto ? ValueKey('abierta-${widget.claveContenido ?? ''}') : ValueKey('cerrada-${widget.claveContenido ?? ''}');
    if (clave != _claveActual) {
      if (_claveActual != null) _posicionesSalientes[_claveActual!] = _posicion;
      _posicionesSalientes.remove(clave);
      _claveActual = clave;
    }
    _posicion = widget.posicionContenido;
    // Nueva función en cada build para que `AnimatedSwitcher` vuelva a armar
    // los hijos que se están yendo con la posición nueva de la lista (Victor,
    // 2026-12-17).
    Widget transicion(Widget hijo, Animation<double> a) {
      final claveHijo = hijo.key;
      final saliente = claveHijo != null && claveHijo != _claveActual ? _posicionesSalientes[claveHijo] : null;
      final plegado = Movimiento.plegable(hijo, a);
      if (saliente == null || saliente == _posicion) return plegado;
      return Transform.translate(offset: Offset(0, saliente - _posicion), child: plegado);
    }

    return AnimatedSwitcher(
      duration: Movimiento.largo,
      switchInCurve: Movimiento.curva,
      switchOutCurve: Movimiento.curvaSalida,
      transitionBuilder: transicion,
      layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
      child: abierto
          ? KeyedSubtree(key: ValueKey('abierta-${widget.claveContenido ?? ''}'), child: widget.hijo)
          : SizedBox(key: ValueKey('cerrada-${widget.claveContenido ?? ''}'), width: double.infinity),
    );
  }
}

/// Contenido plegable dentro de un `CustomScrollView` (Victor, 2026-12-16):
/// como [ContenidoDesplegable], pero para lo que va como sliver y no se puede
/// meter en una caja (por ejemplo los grupos fijos de Habilidades en
/// Progreso › Contenidos). Mantiene el sliver montado mientras se cierra.
class SliverContenidoDesplegable extends StatefulWidget {
  const SliverContenidoDesplegable({
    super.key,
    required this.abierto,
    this.hijo,
    this.claveContenido,
    this.posicionContenido = 0,
    this.superpuesta = false,
    this.alMedir,
  });
  final bool abierto;

  /// El sliver que se muestra abierto. Puede ser null cuando está cerrado: se
  /// guarda el último para terminar de plegarlo.
  final Widget? hijo;
  final Object? claveContenido;

  /// Dónde queda este contenido dentro de la lista (en píxeles). Al abrir otra
  /// sección el sliver se muda de lugar; el que sale se queda dibujado donde
  /// estaba mientras se pliega (Victor, 2026-12-17).
  final double posicionContenido;

  /// Se está yendo porque abrió otra sección: no ocupa lugar en la lista, pero
  /// sigue dibujado en su lugar mientras se pliega (Victor, 2026-12-17). Antes
  /// el contenido nuevo lo empujaba hacia abajo y daba un tirón.
  final bool superpuesta;

  /// Alto real del contenido, medido aunque el sliver todavía se esté
  /// plegando. Sirve para saber hasta dónde va a poder moverse la lista cuando
  /// termine de abrir (Victor, 2026-12-17).
  final ValueChanged<double>? alMedir;

  @override
  State<SliverContenidoDesplegable> createState() => _SliverContenidoDesplegableState();
}

class _SliverContenidoDesplegableState extends State<SliverContenidoDesplegable> with SingleTickerProviderStateMixin {
  late final AnimationController _control;
  late final CurvedAnimation _animacion;
  Widget? _hijo;
  Object? _clave;
  double _posicionHijo = 0;

  @override
  void initState() {
    super.initState();
    _control = AnimationController(vsync: this, duration: Movimiento.largo);
    _animacion = CurvedAnimation(parent: _control, curve: Movimiento.curva, reverseCurve: Movimiento.curvaSalida);
    _control.addStatusListener(_alTerminar);
    if (widget.abierto && widget.hijo != null) {
      _hijo = widget.hijo;
      _clave = widget.claveContenido;
      _posicionHijo = widget.posicionContenido;
      _control.forward(from: 0);
    }
  }

  void _alTerminar(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && mounted && !widget.abierto) setState(() => _hijo = null);
  }

  @override
  void didUpdateWidget(SliverContenidoDesplegable viejo) {
    super.didUpdateWidget(viejo);
    if (widget.abierto) {
      final nuevo = widget.hijo;
      if (nuevo == null) return;
      if (_hijo == null || widget.claveContenido != _clave || !viejo.abierto) {
        _hijo = nuevo;
        _clave = widget.claveContenido;
        _posicionHijo = widget.posicionContenido;
        _control.forward(from: 0);
      } else {
        _hijo = nuevo;
        _posicionHijo = widget.posicionContenido;
      }
    } else if (viejo.abierto) {
      _control.reverse();
    }
  }

  @override
  void dispose() {
    _control.removeStatusListener(_alTerminar);
    _animacion.dispose();
    _control.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hijo = _hijo;
    if (hijo == null) return const SliverToBoxAdapter(child: SizedBox.shrink());
    // Al cerrarse por haber abierto otra sección, el sliver cambió de lugar en
    // la lista: se dibuja desplazado a donde estaba para que no salte (Victor,
    // 2026-12-17).
    final desplazamiento = widget.abierto ? 0.0 : _posicionHijo - widget.posicionContenido;
    final alMedir = widget.alMedir;
    return AnimatedBuilder(
      animation: _animacion,
      builder: (_, _) {
        final medir = alMedir;
        final medido = medir == null ? hijo : SliverMide(alMedir: medir, child: hijo);
        Widget plegado = SliverPlegable(factor: _animacion.value, desplazamientoPintado: desplazamiento, child: medido);
        Widget contenido = SliverFadeTransition(opacity: _animacion, sliver: plegado);
        if (widget.superpuesta) contenido = _SliverSuperpuesto(desplazamiento: desplazamiento, child: contenido);
        return contenido;
      },
    );
  }
}

/// Acompasa el scroll al abrir una sección (Victor, 2026-12-17). `animateTo`
/// se corta en el primer cuadro si el destino pasa del final actual de la
/// lista: mientras el contenido se abre, `maxScrollExtent` todavía no incluye
/// todo su alto. Esta animación vuelve a aplicar el destino en cada cuadro,
/// limitándose al final que haya en ese momento, y sigue cuando la lista crece.
class AcomodoScroll {
  AcomodoScroll(this._vsync);
  final TickerProvider _vsync;
  AnimationController? _control;

  void ir(ScrollPosition pos, double destino) {
    final desde = pos.pixels;
    if ((destino - desde).abs() < 1) return;
    final viejo = _control;
    _control = null;
    viejo?.dispose();
    final control = AnimationController(vsync: _vsync, duration: Movimiento.largo);
    _control = control;
    // Lo que estuviera moviéndose se detiene: manda la sección recién abierta
    // (Victor, 2026-12-17).
    pos.jumpTo(desde);
    control.addListener(() {
      if (!pos.hasPixels) return;
      final avance = Movimiento.curva.transform(control.value);
      pos.jumpTo(desde + (destino - desde) * avance);
    });
    control.forward().whenComplete(() {
      if (_control != control || !pos.hasPixels) return;
      pos.jumpTo(destino.clamp(pos.minScrollExtent, pos.maxScrollExtent).toDouble());
    });
  }

  /// La persona tomó el scroll: manda lo que está haciendo (Victor, 2026-12-17).
  void cancelar() {
    final viejo = _control;
    _control = null;
    viejo?.dispose();
  }

  void dispose() {
    final viejo = _control;
    _control = null;
    viejo?.dispose();
  }
}

/// Mide el alto real de su hijo aunque un `SizeTransition` lo esté recortando
/// mientras se abre o se cierra (Victor, 2026-12-17).
class MideAlto extends SingleChildRenderObjectWidget {
  const MideAlto({super.key, required this.alMedir, super.child});
  final ValueChanged<double> alMedir;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderMideAlto(alMedir);

  @override
  void updateRenderObject(BuildContext context, RenderMideAlto renderObject) {
    renderObject.alMedir = alMedir;
  }
}

class RenderMideAlto extends RenderProxyBox {
  RenderMideAlto(this._alMedir);
  ValueChanged<double> _alMedir;
  double? _ultimo;

  set alMedir(ValueChanged<double> valor) {
    _alMedir = valor;
    _ultimo = null;
  }

  @override
  void performLayout() {
    super.performLayout();
    if (!hasSize || size.height == _ultimo) return;
    _ultimo = size.height;
    _alMedir(size.height);
  }
}

/// Mide el alto real de un sliver hijo aunque un `SliverPlegable` lo esté
/// plegando (Victor, 2026-12-17).
class SliverMide extends SingleChildRenderObjectWidget {
  const SliverMide({super.key, required this.alMedir, required super.child});
  final ValueChanged<double> alMedir;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderSliverMide(alMedir);

  @override
  void updateRenderObject(BuildContext context, RenderSliverMide renderObject) {
    renderObject.alMedir = alMedir;
  }
}

class RenderSliverMide extends RenderProxySliver {
  RenderSliverMide(this._alMedir);
  ValueChanged<double> _alMedir;
  double? _ultimo;

  set alMedir(ValueChanged<double> valor) {
    _alMedir = valor;
    _ultimo = null;
  }

  @override
  void performLayout() {
    final hijo = child;
    if (hijo == null) {
      geometry = SliverGeometry.zero;
      return;
    }
    hijo.layout(constraints, parentUsesSize: true);
    geometry = hijo.geometry!;
    final alto = geometry!.scrollExtent;
    if (alto == _ultimo) return;
    _ultimo = alto;
    _alMedir(alto);
  }
}

/// Caja de contenido de un sliver (Victor, 2026-12-17). Normal se comporta como
/// un `SliverToBoxAdapter`. Con [superpuesta] no ocupa lugar en la lista pero
/// se sigue dibujando en su lugar: así el contenido que se está yendo no es
/// empujado por el que está entrando.
class SliverCaja extends SingleChildRenderObjectWidget {
  const SliverCaja({super.key, required this.superpuesta, this.desplazamiento = 0, required super.child});
  final bool superpuesta;

  /// Cuánto se dibuja más arriba el contenido superpuesto (Victor, 2026-12-17).
  final double desplazamiento;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderSliverCaja(superpuesta: superpuesta, desplazamiento: desplazamiento);

  @override
  void updateRenderObject(BuildContext context, RenderSliverCaja renderObject) {
    if (renderObject.superpuesta == superpuesta && renderObject.desplazamiento == desplazamiento) return;
    renderObject.superpuesta = superpuesta;
    renderObject.desplazamiento = desplazamiento;
    renderObject.markNeedsLayout();
  }
}

class RenderSliverCaja extends RenderSliverSingleBoxAdapter {
  RenderSliverCaja({required this.superpuesta, required this.desplazamiento});
  bool superpuesta;

  /// Cuánto se dibuja más arriba el contenido superpuesto (Victor, 2026-12-17).
  double desplazamiento;

  @override
  void performLayout() {
    final hijo = child;
    if (hijo == null) {
      geometry = SliverGeometry.zero;
      return;
    }
    hijo.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    final alto = hijo.size.height;
    if (superpuesta) {
      geometry = SliverGeometry(
        scrollExtent: 0,
        paintExtent: 0,
        layoutExtent: 0,
        hitTestExtent: 0,
        maxPaintExtent: 0,
        visible: alto > 0,
        hasVisualOverflow: false,
      );
      setChildParentData(hijo, constraints, geometry!);
      // Si la lista ya estaba scrolleada, se le da el desplazamiento que tenía
      // el contenido viejo para que siga dibujado donde estaba (Victor,
      // 2026-12-17). Sin scroll, el desplazamiento ya lo hace el propio
      // contenido al mudarse de sección.
      if (constraints.scrollOffset > 0) {
        final datos = hijo.parentData! as SliverPhysicalParentData;
        datos.paintOffset = datos.paintOffset + Offset(0, desplazamiento);
      }
      return;
    }
    final pintado = calculatePaintOffset(constraints, from: 0, to: alto);
    final cache = calculateCacheOffset(constraints, from: 0, to: alto);
    geometry = SliverGeometry(
      scrollExtent: alto,
      paintExtent: pintado,
      cacheExtent: cache,
      maxPaintExtent: alto,
      hitTestExtent: pintado,
      hasVisualOverflow: alto > constraints.remainingPaintExtent || constraints.scrollOffset > 0,
    );
    setChildParentData(hijo, constraints, geometry!);
  }

  @override
  bool hitTest(SliverHitTestResult result, {required double mainAxisPosition, required double crossAxisPosition}) =>
      !superpuesta && super.hitTest(result, mainAxisPosition: mainAxisPosition, crossAxisPosition: crossAxisPosition);

  @override
  bool hitTestChildren(SliverHitTestResult result, {required double mainAxisPosition, required double crossAxisPosition}) =>
      !superpuesta && super.hitTestChildren(result, mainAxisPosition: mainAxisPosition, crossAxisPosition: crossAxisPosition);
}

/// Saca un sliver del flujo sin desmontarlo: lo dibuja en su lugar mientras se
/// va (Victor, 2026-12-17). Los siguientes slivers empiezan donde empieza este.
class _SliverSuperpuesto extends SingleChildRenderObjectWidget {
  const _SliverSuperpuesto({required this.desplazamiento, required super.child});
  final double desplazamiento;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderSliverSuperpuesto(desplazamiento);

  @override
  void updateRenderObject(BuildContext context, _RenderSliverSuperpuesto renderObject) {
    if (renderObject.desplazamiento == desplazamiento) return;
    renderObject.desplazamiento = desplazamiento;
    renderObject.markNeedsLayout();
  }
}

class _RenderSliverSuperpuesto extends RenderProxySliver {
  _RenderSliverSuperpuesto(this.desplazamiento);
  double desplazamiento;

  @override
  void performLayout() {
    final hijo = child;
    if (hijo == null) {
      geometry = SliverGeometry.zero;
      return;
    }
    // El sliver quedó en el lugar del contenido nuevo; se le da el desplazamiento
    // del viejo para que su parte interna (los grupos fijos, por ejemplo) siga
    // donde estaba aunque la vista esté scrolleada (Victor, 2026-12-17).
    hijo.layout(
      constraints.copyWith(
        scrollOffset: (constraints.scrollOffset - desplazamiento).clamp(0.0, double.infinity),
        precedingScrollExtent: constraints.precedingScrollExtent + desplazamiento,
      ),
      parentUsesSize: true,
    );
    geometry = SliverGeometry(
      scrollExtent: 0,
      paintExtent: 0,
      layoutExtent: 0,
      hitTestExtent: 0,
      maxPaintExtent: 0,
      visible: hijo.geometry!.visible,
      hasVisualOverflow: false,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final hijo = child;
    if (hijo == null || !hijo.geometry!.visible) return;
    context.paintChild(hijo, offset);
  }

  @override
  bool hitTest(SliverHitTestResult result, {required double mainAxisPosition, required double crossAxisPosition}) => false;

  @override
  bool hitTestChildren(SliverHitTestResult result, {required double mainAxisPosition, required double crossAxisPosition}) => false;
}

/// Ventana con una explicación, con fundido y escala como el resto de la app.
/// Es la ayuda que va dentro de un desplegable (botón (i)).
Future<void> mostrarInfo(BuildContext context, String titulo, String texto) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: 'Cerrar',
  transitionDuration: Movimiento.medio,
  transitionBuilder: (_, a, _, hijo) => FadeTransition(
    opacity: CurvedAnimation(parent: a, curve: Movimiento.curva),
    child: ScaleTransition(
      scale: Tween(begin: 0.94, end: 1.0).animate(CurvedAnimation(parent: a, curve: Movimiento.curva)),
      child: hijo,
    ),
  ),
  // El velo y el desenfoque los pinta el propio DialogoVidrio, animados juntos
  // (Victor, 2026-12-17); el barrier de la ruta va transparente.
  barrierColor: Colors.transparent,
  // Vidrio con desenfoque detrás, como las hojas (Victor, 2026-12-11).
  pageBuilder: (d, _, _) => DialogoVidrio(
    child: AlertDialog(
      icon: const Icon(Symbols.info_rounded),
      title: Text(titulo),
      content: SingleChildScrollView(child: Text(texto, style: const TextStyle(height: 1.45))),
      actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('Entendido'))],
    ),
  ),
);
