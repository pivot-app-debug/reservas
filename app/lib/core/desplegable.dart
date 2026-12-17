import 'package:flutter/material.dart';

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
  const ContenidoDesplegable({super.key, required this.abierto, required this.hijo, this.claveContenido});
  final bool abierto;
  final Widget hijo;

  /// Clave de la sección: al cambiar de una a otra, la anterior se pliega
  /// mientras entra la nueva.
  final Object? claveContenido;

  @override
  State<ContenidoDesplegable> createState() => _ContenidoDesplegableState();
}

class _ContenidoDesplegableState extends State<ContenidoDesplegable> {
  /// Arranca cerrado un cuadro para que un desplegable que ya empieza abierto
  /// también entre con la animación (Victor, 2026-12-16).
  bool _arrancando = true;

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
    return AnimatedSwitcher(
      duration: Movimiento.largo,
      switchInCurve: Movimiento.curva,
      switchOutCurve: Movimiento.curvaSalida,
      transitionBuilder: Movimiento.plegable,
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
  const SliverContenidoDesplegable({super.key, required this.abierto, this.hijo, this.claveContenido});
  final bool abierto;

  /// El sliver que se muestra abierto. Puede ser null cuando está cerrado: se
  /// guarda el último para terminar de plegarlo.
  final Widget? hijo;
  final Object? claveContenido;

  @override
  State<SliverContenidoDesplegable> createState() => _SliverContenidoDesplegableState();
}

class _SliverContenidoDesplegableState extends State<SliverContenidoDesplegable> with SingleTickerProviderStateMixin {
  late final AnimationController _control;
  late final CurvedAnimation _animacion;
  Widget? _hijo;
  Object? _clave;

  @override
  void initState() {
    super.initState();
    _control = AnimationController(vsync: this, duration: Movimiento.largo);
    _animacion = CurvedAnimation(parent: _control, curve: Movimiento.curva, reverseCurve: Movimiento.curvaSalida);
    _control.addStatusListener(_alTerminar);
    if (widget.abierto && widget.hijo != null) {
      _hijo = widget.hijo;
      _clave = widget.claveContenido;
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
        _control.forward(from: 0);
      } else {
        _hijo = nuevo;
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
    return AnimatedBuilder(
      animation: _animacion,
      builder: (_, _) => SliverFadeTransition(
        opacity: _animacion,
        sliver: SliverPlegable(factor: _animacion.value, child: hijo),
      ),
    );
  }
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
  barrierColor: PivotExpresivo.veloDialogo(context.pivot),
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
