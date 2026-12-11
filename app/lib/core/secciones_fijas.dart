import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'desplegable.dart';
import 'fondo_pivot.dart';
import 'flotante.dart';
import 'movimiento.dart';

/// Una sección de [SeccionesFijas].
class SeccionFija {
  const SeccionFija({required this.id, required this.titulo, required this.hijo, this.cantidad, this.info});
  final String id;
  final String titulo;
  final Widget hijo;
  final int? cantidad;
  final (String, String)? info;
}

/// Secciones desplegables que se comportan como Progreso › Contenidos
/// (Victor, 2026-12-11 noche): una abierta a la vez; su encabezado y los de
/// arriba quedan fijos debajo de la barra mientras el contenido pasa por
/// detrás; los de abajo quedan fijos sobre la barra de abajo; al abrir una,
/// la vista se acomoda para que su encabezado quede arriba.
class SeccionesFijas extends StatefulWidget {
  const SeccionesFijas({
    super.key,
    required this.secciones,
    required this.abierta,
    required this.margenArriba,
    this.arriba = const [],
    this.flotante,
    this.onRefresh,
    this.controller,
  });

  final List<SeccionFija> secciones;

  /// Id de la sección abierta ('' = ninguna).
  final ValueNotifier<String> abierta;

  /// Lo que ocupa la barra de arriba (los encabezados se fijan debajo).
  final double margenArriba;

  /// Lo que va antes de las secciones (tarjetas informativas, avisos).
  final List<Widget> arriba;

  /// Botón flotante, encima de los encabezados fijos de abajo.
  final Widget? flotante;
  final Future<void> Function()? onRefresh;
  final ScrollController? controller;

  /// Alto de la tarjeta del encabezado y aire debajo (abierta / cerrada).
  static const altoTarjeta = 48.0;
  static const aireAbierta = 8.0;
  static const aireCerrada = 10.0;

  @override
  State<SeccionesFijas> createState() => _SeccionesFijasState();
}

class _SeccionesFijasState extends State<SeccionesFijas> {
  final _claves = <String, GlobalKey>{};
  GlobalKey _clave(String id) => _claves.putIfAbsent(id, () => GlobalKey(debugLabel: 'seccion-$id'));

  @override
  void initState() {
    super.initState();
    widget.abierta.addListener(_acomodar);
  }

  @override
  void didUpdateWidget(SeccionesFijas viejo) {
    super.didUpdateWidget(viejo);
    if (viejo.abierta != widget.abierta) {
      viejo.abierta.removeListener(_acomodar);
      widget.abierta.addListener(_acomodar);
    }
  }

  @override
  void dispose() {
    widget.abierta.removeListener(_acomodar);
    super.dispose();
  }

  /// Deja el encabezado recién abierto justo debajo de la barra (con
  /// encabezados fijos `ensureVisible` no vuelve hacia arriba).
  void _acomodar() {
    final clave = _claves[widget.abierta.value];
    if (clave == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = clave.currentContext;
      final ro = c?.findRenderObject();
      if (c == null || ro is! RenderBox || !ro.hasSize) return;
      final encabezado = ro.parent;
      final scroll = Scrollable.maybeOf(c);
      if (encabezado is! RenderSliver || scroll == null) return;
      final pos = scroll.position;
      final destino = (encabezado.constraints.precedingScrollExtent - widget.margenArriba).clamp(pos.minScrollExtent, pos.maxScrollExtent).toDouble();
      if ((destino - pos.pixels).abs() < 1) return;
      pos.animateTo(destino, duration: Movimiento.largo, curve: Movimiento.curva);
    });
  }

  Widget _tarjeta(SeccionFija s) =>
      SeccionDesplegable(grupo: widget.abierta, id: s.id, titulo: s.titulo, cantidad: s.cantidad, info: s.info, cerrable: true, hijo: const SizedBox.shrink());

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: widget.abierta,
      builder: (context, abierta, _) {
        final secs = widget.secciones;
        final i = secs.indexWhere((s) => s.id == abierta);
        final arriba = i < 0 ? secs : secs.sublist(0, i + 1);
        final abajo = i < 0 ? const <SeccionFija>[] : secs.sublist(i + 1);
        final abiertaSec = i < 0 ? null : secs[i];
        const paso = SeccionesFijas.altoTarjeta + 8;
        final finPantalla = MediaQuery.paddingOf(context).bottom;
        final vista = CustomScrollView(
          controller: widget.controller,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Espacio fijo de la barra: los encabezados se apilan debajo.
            SliverPersistentHeader(pinned: true, delegate: _Espacio(widget.margenArriba)),
            if (widget.arriba.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                sliver: SliverToBoxAdapter(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.arriba),
                ),
              ),
            for (final (k, s) in arriba.indexed)
              SliverPersistentHeader(
                key: ValueKey('enc-${s.id}'),
                pinned: i >= 0,
                delegate: _Encabezado(tarjeta: _tarjeta(s), abierta: k == i, clave: _clave(s.id)),
              ),
            if (abiertaSec != null)
              SliverPadding(
                key: ValueKey('cont-${abiertaSec.id}'),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                sliver: SliverToBoxAdapter(child: _Aparecer(child: abiertaSec.hijo)),
              ),
            SliverToBoxAdapter(child: SizedBox(height: abajo.length * paso + 96 + finPantalla + (widget.flotante == null ? 0 : 64))),
          ],
        );
        return Stack(
          children: [
            widget.onRefresh == null ? vista : RefreshIndicator(onRefresh: widget.onRefresh!, child: vista),
            // Los de abajo, fijos sobre la barra de abajo, con el botón
            // flotante encima.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedSize(
                duration: Movimiento.medio,
                curve: Movimiento.curva,
                alignment: Alignment.bottomCenter,
                child: Stack(
                  children: [
                    if (abajo.isNotEmpty) Positioned.fill(child: FondoCopia(desdeAbajo: true, solido: abajo.length * paso + finPantalla, fundido: 24)),
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, finPantalla),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (widget.flotante != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Align(alignment: Alignment.centerRight, child: widget.flotante),
                            ),
                          for (final s in abajo)
                            SizedBox(
                              key: ValueKey('abajo-${s.id}'),
                              height: paso,
                              child: OverflowBox(alignment: Alignment.topCenter, minHeight: 0, maxHeight: double.infinity, child: _tarjeta(s)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Espacio extends SliverPersistentHeaderDelegate {
  _Espacio(this.alto);
  final double alto;

  @override
  double get minExtent => alto;
  @override
  double get maxExtent => alto;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => const SizedBox.expand();

  @override
  bool shouldRebuild(_Espacio old) => old.alto != alto;
}

class _Encabezado extends SliverPersistentHeaderDelegate {
  _Encabezado({required this.tarjeta, required this.abierta, required this.clave});
  final Widget tarjeta;
  final bool abierta;
  final GlobalKey clave;

  double get _alto => SeccionesFijas.altoTarjeta + (abierta ? SeccionesFijas.aireAbierta : SeccionesFijas.aireCerrada);

  @override
  double get minExtent => _alto;
  @override
  double get maxExtent => _alto;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => MascaraFija(
    key: clave,
    activo: overlapsContent || shrinkOffset > 0,
    fundido: abierta ? 4 : 10,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: SizedBox(
        height: _alto,
        child: OverflowBox(alignment: Alignment.topCenter, minHeight: 0, maxHeight: double.infinity, child: tarjeta),
      ),
    ),
  );

  @override
  bool shouldRebuild(_Encabezado old) => true;
}

class _Aparecer extends StatelessWidget {
  const _Aparecer({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Movimiento.largo,
    curve: Movimiento.curva,
    child: child,
    builder: (_, v, hijo) => ClipRect(
      child: Align(
        alignment: Alignment.topCenter,
        heightFactor: v,
        child: Opacity(
          opacity: v,
          child: Transform.translate(offset: Offset(0, -12 * (1 - v)), child: hijo),
        ),
      ),
    ),
  );
}
