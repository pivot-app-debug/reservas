import 'dart:ui';

import 'package:flutter/material.dart';

import 'tema.dart';
import 'movimiento.dart';
import 'flotante.dart' show BarraPivot;

/// Fondo de vidrio para barras: desenfoca lo que pasa por detrás.
class Vidrio extends StatefulWidget {
  const Vidrio({super.key, required this.child, this.abajo = false});
  final Widget child;

  /// Barra inferior (hoy se ve igual que las de arriba).
  final bool abajo;

  @override
  State<Vidrio> createState() => _VidrioState();
}

/// En reposo la barra de arriba es del color de la página, sin desenfoque
/// (Victor, 2026-11-16: el desenfoque tomaba el color de la tarjeta de abajo
/// y unas barras se veían rojizas y otras blancas). El vidrio aparece recién
/// cuando el contenido pasa por detrás.
class _VidrioState extends State<Vidrio> {
  ScrollNotificationObserverState? _obs;
  bool _debajo = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.abajo) return;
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
    final p = context.pivot;
    // Todas las barras iguales (Victor, 2026-11-13 arriba y 2026-11-14 abajo):
    // solo el desenfoque con el fondo translúcido, sin tinte, degradado,
    // reflejo ni borde. Se volvió a esto (Victor, 2026-12-10): el acabado
    // glossy y las máscaras de los bordes quedaron solo donde se piden.
    final vidrio = widget.abajo || _obs == null || _debajo;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: PivotVidrio.desenfoque, sigmaY: PivotVidrio.desenfoque, tileMode: TileMode.mirror),
        // Estilo expresivo (2026-12-10): en reposo la barra es transparente y
        // se ve el fondo con brillo; cuando el contenido pasa por detrás
        // aparece el vidrio (translúcido y desenfocado).
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: vidrio ? 1 : 0),
          duration: Movimiento.corto,
          child: widget.child,
          builder: (context, a, hijo) {
            final plano = PivotVidrio.plano(p);
            return ColoredBox(
              color: plano.withValues(alpha: plano.a * a),
              child: hijo,
            );
          },
        ),
      ),
    );
  }
}

/// Franja que desvanece el contenido contra la barra de abajo (Victor,
/// 2026-12-09): el cuerpo pasa por detrás (`extendBody`) y así no queda un
/// corte sólido entre la barra y el contenido. Va arriba de la barra, con el
/// color de la barra abajo.
class FranjaVidrio extends StatelessWidget {
  const FranjaVidrio({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SizedBox(
      width: double.infinity,
      height: PivotVidrio.altoFranja,
      child: DecoratedBox(decoration: BoxDecoration(gradient: PivotVidrio.franja(context.pivot))),
    ),
  );
}

/// Alto de la barra superior de vidrio (estado + toolbar) para dejar ese
/// espacio arriba del contenido cuando el cuerpo pasa por detrás
/// (`extendBodyBehindAppBar`). Se calcula con un `context` de fuera del
/// Scaffold (Victor, 2026-11-14: barras de vidrio en toda la app).
// Con `viewPadding` da lo mismo desde fuera o desde dentro del Scaffold
// (dentro, `padding.top` ya incluye la barra y quedaba un hueco: Victor,
// 2026-11-16, espacio en blanco en Reglas).
// Dentro del cuerpo de un Scaffold con barra, `viewPadding.top` llega en 0
// y el contenido quedaba ~20 px debajo de la barra (Victor, 2026-11-17:
// tarjetas cortadas en Notificaciones y Tareas). Se lee de la ventana.
// Desde dentro del cuerpo se usa el alto real de la barra del Scaffold
// (cuenta pestañas, barras de progreso y barras más altas).
double altoBarra(BuildContext context) {
  // Una sección metida bajo la cabecera de otra pantalla (Novedades y Tareas
  // en el Calendario) usa el alto de esa cabecera.
  final cab = context.dependOnInheritedWidgetOfExactType<AltoCabecera>();
  if (cab != null) return cab.alto;
  // Una pantalla metida en una pestaña (sin barra propia) usa la barra de la
  // pantalla que la contiene.
  var s = Scaffold.maybeOf(context);
  while (s != null) {
    final real = s.appBarMaxHeight;
    if (real != null) return real;
    s = Scaffold.maybeOf(s.context);
  }
  // Sin un Scaffold con barra arriba (por ejemplo desde el `build` de una
  // pantalla, antes de su propio Scaffold): la barra de Pivot mide
  // `BarraPivot.alto` (72), no 56 como la de Material. Con 56 el contenido
  // quedaba 16 px pegado a los botones (Victor, 2026-12-11 noche).
  return MediaQueryData.fromView(View.of(context)).viewPadding.top + BarraPivot.alto;
}

/// Aire entre la barra de arriba y el contenido (Victor, 2026-12-11 noche:
/// títulos y textos quedaban pegados a la barra).
const aireBajoBarra = 12.0;

/// Dónde empieza el contenido de una pantalla con barra arriba: el alto de la
/// barra más [aireBajoBarra]. Úsalo como padding de arriba del primer scroll.
double aireArriba(BuildContext context) => altoBarra(context) + aireBajoBarra;

/// Alto de la cabecera flotante bajo la que va una sección embebida (ver
/// [altoBarra]).
class AltoCabecera extends InheritedWidget {
  const AltoCabecera({super.key, required this.alto, required super.child});
  final double alto;

  @override
  bool updateShouldNotify(AltoCabecera o) => o.alto != alto;
}
