import 'dart:ui';

import 'package:flutter/material.dart';

import 'fechas.dart';
import 'selector_fechas.dart';
import 'tema.dart';
import 'movimiento.dart';

/// La ventana, su velo y su desenfoque entran y salen con el mismo movimiento
/// suave del resto de la app (Victor, 2026-12-17).
const _transicionDialogo = AnimationStyle(
  duration: Movimiento.medio,
  reverseDuration: Movimiento.medio,
  curve: Movimiento.curva,
  reverseCurve: Movimiento.curvaSalida,
);

/// Ventanas de Pivot (Victor, 2026-12-11): como las hojas de abajo, vidrio
/// cálido sobre lo de atrás desenfocado, con radio grande (el color y la
/// forma vienen de `dialogTheme`). Mismos parámetros que `showDialog`.
Future<T?> mostrarDialogo<T>({required BuildContext context, required WidgetBuilder builder, bool barrierDismissible = true}) => showDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  // El velo lo pinta (y lo anima) DialogoVidrio; el barrier queda transparente
  // y sin SafeArea para que el desenfoque cubra también las barras del sistema
  // (Victor, 2026-12-17).
  barrierColor: Colors.transparent,
  useSafeArea: false,
  animationStyle: _transicionDialogo,
  builder: (c) => DialogoVidrio(child: builder(c)),
);

/// Desenfoca toda la pantalla detrás de la ventana, incluidas las barras del
/// sistema. El contenido va dentro de un `SafeArea` (Victor, 2026-12-17). No
/// toma los toques: tocar fuera sigue cerrando la ventana como siempre.
class DialogoVidrio extends StatefulWidget {
  const DialogoVidrio({super.key, required this.child});
  final Widget child;

  @override
  State<DialogoVidrio> createState() => _DialogoVidrioState();
}

/// El velo y el desenfoque entran con una transición corta, no de golpe
/// (Victor, 2026-12-12): el fondo de la ventana ya no «aparece». Los dos se
/// animan juntos (Victor, 2026-12-17).
class _DialogoVidrioState extends State<DialogoVidrio> with SingleTickerProviderStateMixin {
  // Más largo y con curva suave en las dos puntas (Victor, 18-12-2026: se
  // sentía de golpe). Al cerrar sigue a la ruta, así se va igual de suave.
  late final _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 520))..forward();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final velo = PivotExpresivo.veloDialogo(context.pivot);
    final ruta = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    return AnimatedBuilder(
      animation: Listenable.merge([_ctrl, ruta]),
      builder: (context, _) {
        final t = _ctrl.value < ruta.value ? _ctrl.value : ruta.value;
        // Velo y desenfoque juntos, con una curva suave en las dos puntas
        // (Victor, 18-12-2026: aún se sentía de golpe).
        final v = Curves.easeInOutSine.transform(t);
        final b = v;
        return Stack(
          // A toda la pantalla, también detrás de las barras del sistema; el
          // contenido va en SafeArea (Victor, 2026-12-17).
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10 * b, sigmaY: 10 * b, tileMode: TileMode.mirror),
                // El velo sigue al desenfoque: los dos entran a la vez (Victor, 2026-12-17).
                child: ColoredBox(color: velo.withValues(alpha: velo.a * v)),
              ),
            ),
            SafeArea(child: widget.child),
          ],
        );
      },
    );
  }
}

/// Ventanas propias de Flutter con el mismo desenfoque (Victor, 2026-12-11):
/// fecha, rango de fechas y hora. Se llaman igual que las de Flutter, con los
/// mismos nombres de parámetros que usa la app.
///
/// Si el campo está vacío (`initialDate` nulo), el calendario abre en el año
/// (Victor, 2026-12-15): así no se guarda el día de hoy por accidente.
Future<DateTime?> elegirFecha({
  required BuildContext context,
  DateTime? initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  DatePickerEntryMode initialEntryMode = DatePickerEntryMode.calendar,
  SelectableDayPredicate? selectableDayPredicate,
  String? helpText,
  String? cancelText,
  String? confirmText,
  String? errorFormatText,
  String? errorInvalidText,
  String? fieldHintText,
  String? fieldLabelText,
  Locale? locale,
  bool useRootNavigator = true,
}) {
  final vacio = initialDate == null;
  // El año que se muestra primero sigue siendo uno permitido: si hoy queda
  // fuera del rango (por ejemplo, una fecha de nacimiento), arranca en el
  // extremo más cercano (Victor, 2026-12-15).
  final hoy = Fechas.hoy();
  final inicial = initialDate ?? (hoy.isBefore(firstDate) ? firstDate : (hoy.isAfter(lastDate) ? lastDate : null));
  // Se abre con nuestro `showDialog` (sin SafeArea) y no con `showDatePicker`,
  // para que el desenfoque cubra las barras del sistema; el SafeArea lo pone
  // DialogoVidrio (Victor, 2026-12-17).
  Widget dialogo = DatePickerDialog(
    initialDate: inicial,
    firstDate: firstDate,
    lastDate: lastDate,
    initialEntryMode: initialEntryMode,
    initialCalendarMode: vacio ? DatePickerMode.year : DatePickerMode.day,
    selectableDayPredicate: selectableDayPredicate,
    helpText: helpText,
    cancelText: cancelText,
    confirmText: confirmText,
    errorFormatText: errorFormatText,
    errorInvalidText: errorInvalidText,
    fieldHintText: fieldHintText,
    fieldLabelText: fieldLabelText,
  );
  final idioma = locale ?? DatePickerTheme.of(context).locale;
  if (idioma != null) dialogo = Localizations.override(context: context, locale: idioma, child: dialogo);
  return showDialog<DateTime>(
    context: context,
    barrierColor: Colors.transparent,
    useSafeArea: false,
    useRootNavigator: useRootNavigator,
    animationStyle: _transicionDialogo,
    builder: (c) => DialogoVidrio(child: dialogo),
  );
}

/// Rango de fechas (Victor, 2026-12-11 noche): un calendario propio que pinta
/// el rango como un pill continuo, con el inicio y el fin en rojo Pivot
/// (`SelectorFechas`), en una ventana con el fondo desenfocado. Mismos
/// parámetros que `showDateRangePicker` (los que la app usa).
Future<DateTimeRange?> elegirRangoFechas({
  required BuildContext context,
  DateTimeRange? initialDateRange,
  required DateTime firstDate,
  required DateTime lastDate,
  String? helpText,
  String? cancelText,
  String? saveText,
  bool useRootNavigator = true,
}) => mostrarDialogo<DateTimeRange>(
  context: context,
  builder: (d) => _VentanaRango(
    inicial: initialDateRange,
    desde: firstDate,
    hasta: lastDate,
    titulo: helpText ?? 'Elige las fechas',
    cancelar: cancelText ?? 'Cancelar',
    aceptar: saveText ?? 'Aplicar',
  ),
);

class _VentanaRango extends StatefulWidget {
  const _VentanaRango({required this.inicial, required this.desde, required this.hasta, required this.titulo, required this.cancelar, required this.aceptar});
  final DateTimeRange? inicial;
  final DateTime desde, hasta;
  final String titulo, cancelar, aceptar;

  @override
  State<_VentanaRango> createState() => _VentanaRangoState();
}

class _VentanaRangoState extends State<_VentanaRango> {
  late DateTime? _d = widget.inicial?.start;
  late DateTime? _h = widget.inicial?.end;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final d = _d, h = _h;
    return AlertDialog(
      title: Text(widget.titulo),
      contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SelectorFechas(
              desde: d,
              hasta: h,
              rango: true,
              deshabilitado: (x) => x.isBefore(DateUtils.dateOnly(widget.desde)) || x.isAfter(DateUtils.dateOnly(widget.hasta)),
              alCambiar: (a, b) => setState(() {
                _d = a;
                _h = b;
              }),
            ),
            const SizedBox(height: 6),
            Text(
              d == null ? 'Toca el primer día y luego el último.' : (h == null ? 'Ahora toca el último día.' : 'Del ${Fechas.corta(d)} al ${Fechas.corta(h)}'),
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.w600, color: p.marcaTexto),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(widget.cancelar)),
        FilledButton(
          onPressed: d == null ? null : () => Navigator.pop(context, DateTimeRange(start: d, end: h ?? d)),
          child: Text(widget.aceptar),
        ),
      ],
    );
  }
}

/// Hora con el reloj del sistema y el mismo desenfoque. Se llama distinto del
/// elegirHora de ruedas de core/selector_hora.dart para no chocar
/// (Victor, 2026-12-11).
Future<TimeOfDay?> elegirHoraSistema({
  required BuildContext context,
  required TimeOfDay initialTime,
  String? helpText,
  String? cancelText,
  String? confirmText,
  TimePickerEntryMode initialEntryMode = TimePickerEntryMode.dial,
  bool useRootNavigator = true,
}) => showDialog<TimeOfDay>(
  context: context,
  barrierColor: Colors.transparent,
  useSafeArea: false,
  useRootNavigator: useRootNavigator,
  animationStyle: _transicionDialogo,
  builder: (c) => DialogoVidrio(
    child: TimePickerDialog(initialTime: initialTime, helpText: helpText, cancelText: cancelText, confirmText: confirmText, initialEntryMode: initialEntryMode),
  ),
);
