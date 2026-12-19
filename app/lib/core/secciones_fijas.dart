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

  /// Alto de la tarjeta del encabezado y aire debajo. El encabezado ocupa lo
  /// mismo abierta o cerrada, como en Progreso › Contenidos (Victor,
  /// 2026-12-12): así abrir y cerrar no corre los de abajo ni deja un hueco.
  static const altoTarjeta = 48.0;
  static const aireTarjeta = 10.0;
  static const altoEncabezado = altoTarjeta + aireTarjeta;

  @override
  State<SeccionesFijas> createState() => _SeccionesFijasState();
}

class _SeccionesFijasState extends State<SeccionesFijas> with TickerProviderStateMixin {
  final _claves = <String, GlobalKey>{};

  /// Animación del acomodo al abrir una sección (Victor, 2026-12-17): sigue
  /// aunque el contenido todavía esté creciendo, así no se queda a mitad.
  late final _acomodo = AcomodoScroll(this);
  GlobalKey _clave(String id) => _claves.putIfAbsent(id, () => GlobalKey(debugLabel: 'seccion-$id'));

  /// Última sección abierta. Al cerrar, el contenido se queda en el mismo lugar
  /// de la lista (después de ese encabezado y antes de las secciones de abajo)
  /// mientras se pliega; si las secciones de abajo volvieran a la lista por
  /// encima, el contenido se correría de golpe a mitad del cierre (Victor,
  /// 2026-12-17).
  int _ancla = -1;

  /// Con contenido corto, los encabezados de abajo siguen en la lista en vez
  /// de fijarse sobre la barra, como en Progreso › Contenidos (Victor,
  /// 19-12-2026: si no, quedaba un hueco grande entre el contenido y ellos).
  bool _abajoEnLista = false;
  String? _decididaPara;

  /// Alto real del contenido de cada sección, medido aunque todavía se esté
  /// plegando. Sirve para calcular hasta dónde va a poder desplazarse la lista
  /// cuando el contenido nuevo termine de abrirse, y no animar hacia un
  /// destino que después se pasa del final (Victor, 2026-12-17).
  final _altosContenido = <String, double>{};

  /// Caja del contenido que se está mostrando (la del `AnimatedSwitcher`), para
  /// saber cuánto mide en este cuadro: mientras se cambia de sección todavía
  /// aporta el alto de la sección anterior.
  final _kContenido = GlobalKey(debugLabel: 'contenido-secciones');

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
    _acomodo.dispose();
    super.dispose();
  }

  /// Deja el encabezado recién abierto debajo de los encabezados fijos de
  /// arriba, con su contenido a la vista (con `ensureVisible` no vuelve hacia
  /// arriba).
  void _acomodar() {
    final abierta = widget.abierta.value;
    if (abierta.isEmpty) return;
    final i = widget.secciones.indexWhere((s) => s.id == abierta);
    if (i < 0) return;
    // La clave se crea ahora, aunque la sección nunca se haya abierto: si
    // venía de la barra de abajo, todavía no tenía encabezado en la lista y
    // `_acomodar` no la encontraba (Victor, 2026-12-17). Así el primer cuadro
    // ya la puede acomodar.
    final clave = _clave(abierta);
    // El mismo alto alineado al píxel que reserva la lista (abajo).
    final margenArriba = _alPixel(widget.margenArriba);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = clave.currentContext;
      final ro = c?.findRenderObject();
      if (c == null || ro is! RenderBox || !ro.hasSize) return;
      final encabezado = ro.parent;
      final scroll = Scrollable.maybeOf(c);
      if (encabezado is! RenderSliver || scroll == null) return;
      final pos = scroll.position;
      // Los encabezados de arriba quedan fijos y apilados debajo de la barra:
      // el recién abierto va debajo de ellos, no encima de su contenido
      // (Victor, 2026-12-16).
      final altoArriba = i * SeccionesFijas.altoEncabezado;
      // El alto del contenido animado todavía no es el definitivo: la sección
      // que sale se sigue plegando y la nueva recién empieza a abrirse. Se usa
      // el alto real de la nueva para saber el final de la lista y no animar
      // hacia un destino que después se pasa del tope (Victor, 2026-12-17:
      // Archivadas con muchas tarjetas a Recurrentes con una sola).
      final cajaContenido = _kContenido.currentContext?.findRenderObject();
      final altoNuevo = _altosContenido[abierta];
      var maxFinal = pos.maxScrollExtent;
      if (cajaContenido is RenderBox && cajaContenido.hasSize && altoNuevo != null) {
        // Largo real de la lista (suma de los slivers), no `maxScrollExtent`:
        // con poco contenido el máximo queda en 0 y no dice cuánto falta para
        // llenar la pantalla. Antes se animaba hacia un destino que después no
        // existía y la vista volvía de golpe (Victor, 18-12-2026: Recurrentes
        // con todo cerrado).
        final vp = c.findAncestorRenderObjectOfType<RenderViewport>();
        var largo = 0.0;
        var hijo = vp?.firstChild;
        while (hijo != null) {
          largo += hijo.geometry?.scrollExtent ?? 0;
          hijo = vp!.childAfter(hijo);
        }
        final largoFinal = largo + altoNuevo - cajaContenido.size.height;
        maxFinal = (largoFinal - pos.viewportDimension).clamp(pos.minScrollExtent, double.infinity).toDouble();
      }
      final destino = (encabezado.constraints.precedingScrollExtent - margenArriba - altoArriba).clamp(pos.minScrollExtent, maxFinal).toDouble();
      if ((destino - pos.pixels).abs() < 1) return;
      _acomodo.ir(pos, destino);
    });
  }

  /// Si la persona mueve el scroll, se suelta el acomodo (Victor, 2026-12-17).
  bool _alScroll(ScrollNotification nota) {
    if (nota.depth != 0) return false;
    if ((nota is ScrollStartNotification && nota.dragDetails != null) || (nota is UserScrollNotification && nota.direction != ScrollDirection.idle)) {
      _acomodo.cancelar();
    }
    return false;
  }

  /// Alinea una medida al píxel del teléfono. El espacio de la barra se pinta
  /// con `FondoCopia` (pieza global): con una fracción de píxel, esa copia y
  /// la cabecera de arriba se encontraban en un borde y asomaba una línea de
  /// 1 px (Victor, 2026-12-12). Es la misma medida que usa el aire de abajo.
  double _alPixel(double alto) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return (alto * dpr).roundToDouble() / dpr;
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
        if (i >= 0) _ancla = i;
        // Cerrada: los encabezados que estaban debajo de la abierta vuelven a
        // la lista, pero después del contenido, para que el contenido no se
        // mueva mientras se cierra (Victor, 2026-12-17).
        final ancla = i >= 0 ? i : (_ancla >= 0 && _ancla < secs.length ? _ancla : secs.length - 1);
        final arriba = secs.sublist(0, ancla + 1);
        if (_decididaPara != abierta) {
          _decididaPara = abierta;
          final medido = i < 0 ? null : _altosContenido[abierta];
          final libre =
              MediaQuery.sizeOf(context).height -
              widget.margenArriba -
              (i + 1) * SeccionesFijas.altoEncabezado -
              (secs.length - i - 1) * (SeccionesFijas.altoTarjeta + 8) -
              MediaQuery.paddingOf(context).bottom -
              120;
          // Sin medir todavía: en la lista, y si resulta largo se fijan abajo
          // después (igual que Contenidos, Victor 19-12-2026).
          _abajoEnLista = medido == null || medido < libre;
          if (medido == null && i >= 0) {
            // Se mide cuando el contenido termina de armarse (unos cuadros).
            var intentos = 0;
            void revisar(Duration _) {
              final alto = _altosContenido[abierta];
              if (!mounted || widget.abierta.value != abierta) return;
              if (alto == null) {
                if (++intentos < 20) WidgetsBinding.instance.addPostFrameCallback(revisar);
                return;
              }
              if (alto >= libre) setState(() => _abajoEnLista = false);
            }

            WidgetsBinding.instance.addPostFrameCallback(revisar);
          }
        }
        final despues = i < 0 || _abajoEnLista ? secs.sublist(ancla + 1) : const <SeccionFija>[];
        final abajo = i < 0 || _abajoEnLista ? const <SeccionFija>[] : secs.sublist(i + 1);
        final abiertaSec = i < 0 ? null : secs[i];
        // Dónde queda el contenido dentro de la lista. Al cambiar de sección
        // esta posición cambia; el contenido que sale se queda dibujado en su
        // lugar mientras se pliega (Victor, 2026-12-17).
        final posicionContenido = (i >= 0 ? i : (ancla >= 0 ? ancla : 0)) * SeccionesFijas.altoEncabezado;
        const paso = SeccionesFijas.altoTarjeta + 8;
        final finPantalla = MediaQuery.paddingOf(context).bottom;
        final margenArriba = _alPixel(widget.margenArriba);
        // Lo que tapa la barra de abajo: el botón flotante (cuando hay) y los
        // encabezados de las secciones de abajo, sobre la barra de la app.
        final altoTapa = abajo.length * paso + 8 + (widget.flotante == null ? 0 : 64) + finPantalla;
        final vista = CustomScrollView(
          controller: widget.controller,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Espacio fijo de la barra: los encabezados se apilan debajo.
            SliverPersistentHeader(pinned: true, delegate: EspacioFijo(margenArriba, conFijos: i >= 0)),
            if (widget.arriba.isNotEmpty)
              SliverPadding(
                // El mismo aire bajo la barra que el resto de la app
                // (`aireBajoBarra`), no un número suelto (Victor, 2026-12-12).
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                sliver: SliverToBoxAdapter(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.arriba),
                ),
              ),
            for (final s in arriba)
              SliverPersistentHeader(
                key: ValueKey('enc-${s.id}'),
                pinned: i >= 0,
                delegate: _Encabezado(tarjeta: _tarjeta(s), clave: _clave(s.id)),
              ),
            // El contenido de la sección abierta se pliega al abrir y también
            // al cerrar, con la misma pieza que Contenidos (Victor, 2026-12-16).
            // Se queda montado mientras se cierra en vez de desaparecer de golpe.
            SliverToBoxAdapter(
              key: const ValueKey('contenido'),
              child: ContenidoDesplegable(
                key: _kContenido,
                abierto: abiertaSec != null,
                claveContenido: abiertaSec?.id,
                posicionContenido: posicionContenido,
                hijo: abiertaSec == null
                    ? const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 10), child: SizedBox.shrink())
                    : MideAlto(
                        // Se mide sin importar que todavía esté plegándose: el
                        // hijo conserva su alto real aunque el `SizeTransition`
                        // lo recorte (Victor, 2026-12-17).
                        alMedir: (alto) => _altosContenido[abiertaSec.id] = alto,
                        child: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 10), child: abiertaSec.hijo),
                      ),
              ),
            ),
            // Cerrada: las secciones de abajo vuelven a la lista después del
            // contenido (que ya quedó en cero), no encima (Victor, 2026-12-17).
            for (final s in despues)
              SliverPersistentHeader(
                key: ValueKey('enc-${s.id}'),
                pinned: false,
                delegate: _Encabezado(tarjeta: _tarjeta(s), clave: _clave(s.id)),
              ),
            // El final de la lista termina justo donde empiezan las barras de
            // abajo (Victor, 2026-12-12): antes sobraban 64 px y quedaba un
            // hueco en blanco al llegar al final.
            // Animado: al cerrar, el final no se acorta de golpe y la lista no
            // da un tirón (Victor, 19-12-2026: igual que Contenidos).
            SliverToBoxAdapter(
              child: AnimatedContainer(duration: Movimiento.medio, curve: Movimiento.curva, height: altoTapa),
            ),
          ],
        );
        return Stack(
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: _alScroll,
              child: widget.onRefresh == null ? vista : RefreshIndicator(onRefresh: widget.onRefresh!, child: vista),
            ),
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

class _Encabezado extends SliverPersistentHeaderDelegate {
  _Encabezado({required this.tarjeta, required this.clave});
  final Widget tarjeta;
  final GlobalKey clave;

  /// El encabezado ocupa lo mismo abierta o cerrada: la tarjeta (48) y su
  /// aire (10). Igual que Progreso › Contenidos, así abrir y cerrar no corre
  /// las demás secciones ni deja un hueco (Victor, 2026-12-12).
  double get _alto => SeccionesFijas.altoEncabezado;

  @override
  double get minExtent => _alto;
  @override
  double get maxExtent => _alto;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => MascaraFija(
    key: clave,
    // Siempre: la copia del fondo es igual al fondo, así que no se nota
    // cuando no hay nada detrás (antes no se activaba al quedar fijo debajo
    // de otro fijo y asomaba el contenido).
    activo: true,
    // Sin desvanecido (Victor, 2026-12-17): lo que pasa por detrás se veía
    // asomar en el aire debajo de la tarjeta; la máscara tapa todo el alto del
    // encabezado (tarjeta y aire) y corta en su borde.
    fundido: 0,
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
