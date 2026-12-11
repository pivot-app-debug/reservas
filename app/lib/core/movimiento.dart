import 'package:animations/animations.dart';
import 'package:flutter/material.dart';

/// Movimiento de toda la app (Victor, 2026-12-05): duraciones, curvas y
/// transiciones en un solo lugar. Cambiar algo aquí lo cambia en todas las
/// pantallas. Ver DISENO.md.
abstract final class Movimiento {
  /// Cambios chicos: un ícono, un color, un contador.
  static const corto = Duration(milliseconds: 200);

  /// Lo normal: abrir o cerrar un bloque, cambiar de pestaña o de filtro.
  static const medio = Duration(milliseconds: 240);

  /// Cambios grandes: pasos de un asistente, pantallas completas.
  static const largo = Duration(milliseconds: 300);

  /// Curva de toda la app.
  /// Brillos del fondo (FondoPivot): ida y vuelta lenta, y el deslizamiento
  /// al cambiar de sección.
  static const derivaFondo = Duration(seconds: 18);
  static const cambioFondo = Duration(milliseconds: 900);

  /// Entrar o salir de una pantalla (`TransicionPivot`).
  static const pantalla = Duration(milliseconds: 340);

  /// Brillo que recorre los esqueletos de carga.
  static const brilloEsqueleto = Duration(milliseconds: 1600);

  /// Una vuelta de la onda de avance (`OndaAvance`).
  static const onda = Duration(milliseconds: 1500);

  static const curva = Curves.easeOutCubic;

  /// Curva de salida (lo que se va).
  static const curvaSalida = Curves.easeInCubic;

  /// Fundido con un leve deslizamiento: para cambiar contenido en el lugar.
  static Widget fundido(Widget hijo, Animation<double> a) => FadeTransition(
    opacity: a,
    child: SlideTransition(
      position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(CurvedAnimation(parent: a, curve: curva)),
      child: hijo,
    ),
  );

  /// Pasos de un asistente: sale uno y después entra el otro (eje horizontal).
  static Widget pasoAsistente(Widget hijo, Animation<double> a, Animation<double> a2) => SharedAxisTransition(
    animation: a,
    secondaryAnimation: a2,
    transitionType: SharedAxisTransitionType.horizontal,
    fillColor: Colors.transparent,
    child: hijo,
  );

  /// Cambiar entre vistas del mismo nivel (pestañas, grupos): sale y entra.
  static Widget cambioVista(Widget hijo, Animation<double> a, Animation<double> a2) =>
      FadeThroughTransition(animation: a, secondaryAnimation: a2, fillColor: Colors.transparent, child: hijo);

  /// Abrir o cerrar un bloque plegable.
  static Widget plegable(Widget hijo, Animation<double> a) => FadeTransition(
    opacity: a,
    child: SizeTransition(sizeFactor: a, alignment: Alignment.topCenter, child: hijo),
  );
}

/// Plegar o desplegar sin saltos (Victor, 2026-12-06): el contenido se queda
/// dibujado mientras se cierra, recortado y con fundido, en lugar de
/// desaparecer de golpe y después achicar una caja vacía.
class Plegable extends StatelessWidget {
  const Plegable({super.key, required this.abierto, required this.child});
  final bool abierto;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: abierto ? 1 : 0),
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      child: child,
      builder: (_, v, hijo) => v == 0
          ? const SizedBox(width: double.infinity)
          : ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: v,
                child: Opacity(opacity: v, child: hijo),
              ),
            ),
    );
  }
}
