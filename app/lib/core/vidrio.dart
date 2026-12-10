import 'dart:ui';

import 'package:flutter/material.dart';

import 'tema.dart';
import 'movimiento.dart';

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
    // Todas las barras iguales (Victor, 2026-11-13 arriba y 2026-11-14
    // abajo): el desenfoque con el fondo translúcido. Sin brillo ni línea:
    // como estaban antes, el acabado glossy quedó solo en la franja que
    // desvanece el contenido contra la barra (Victor, 2026-12-09).
    final vidrio = widget.abajo || _obs == null || _debajo;
    // El desenfoque está siempre debajo y encima se desvanece el color de
    // la página (Victor, 2026-11-16: al cruzar dos capas a medias, por un
    // instante el contenido se veía nítido sobre la barra). Así lo que pasa
    // por detrás siempre queda desenfocado.
    final cuerpo = Stack(
      children: [
        Positioned.fill(child: IgnorePointer(child: ColoredBox(color: PivotVidrio.plano(p)))),
        Positioned.fill(
          child: IgnorePointer(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: vidrio ? 0 : 1),
              duration: Movimiento.corto,
              builder: (context, a, _) => ColoredBox(color: p.fondo.withValues(alpha: a)),
            ),
          ),
        ),
        widget.child,
      ],
    );
    // En la barra de arriba, el borde de abajo se desvanece para que el
    // contenido no corte contra ella (Victor, 2026-12-09): la máscara va
    // sobre el vidrio, no sobre los íconos, que están en la parte alta.
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: PivotVidrio.desenfoque, sigmaY: PivotVidrio.desenfoque, tileMode: TileMode.mirror),
        child: widget.abajo
            ? cuerpo
            : ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (r) => LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: const [Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
                  stops: const [0, 0.8, 1],
                ).createShader(r),
                child: cuerpo,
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
  // Una pantalla metida en una pestaña (sin barra propia) usa la barra de la
  // pantalla que la contiene.
  var s = Scaffold.maybeOf(context);
  while (s != null) {
    final real = s.appBarMaxHeight;
    if (real != null) return real;
    s = Scaffold.maybeOf(s.context);
  }
  return MediaQueryData.fromView(View.of(context)).viewPadding.top + kToolbarHeight;
}
