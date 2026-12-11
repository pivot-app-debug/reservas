import 'dart:ui';

import 'package:flutter/material.dart';

import 'tema.dart';

/// Ventanas de Pivot (Victor, 2026-12-11): como las hojas de abajo, vidrio
/// cálido sobre lo de atrás desenfocado, con radio grande (el color y la
/// forma vienen de `dialogTheme`). Mismos parámetros que `showDialog`.
Future<T?> mostrarDialogo<T>({required BuildContext context, required WidgetBuilder builder, bool barrierDismissible = true}) => showDialog<T>(
  context: context,
  barrierDismissible: barrierDismissible,
  builder: (c) => DialogoVidrio(child: builder(c)),
);

/// Desenfoca toda la pantalla detrás de la ventana. No toma los toques: tocar
/// fuera sigue cerrando la ventana como siempre.
class DialogoVidrio extends StatelessWidget {
  const DialogoVidrio({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: IgnorePointer(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: ColoredBox(color: PivotExpresivo.veloDialogo(context.pivot).withValues(alpha: 0)),
          ),
        ),
      ),
      child,
    ],
  );
}

/// Ventanas propias de Flutter con el mismo desenfoque (Victor, 2026-12-11):
/// fecha, rango de fechas y hora. Se llaman igual que las de Flutter, con los
/// mismos nombres de parámetros que usa la app.
Future<DateTime?> elegirFecha({
  required BuildContext context,
  required DateTime initialDate,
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
}) => showDatePicker(
  context: context,
  initialDate: initialDate,
  firstDate: firstDate,
  lastDate: lastDate,
  initialEntryMode: initialEntryMode,
  selectableDayPredicate: selectableDayPredicate,
  helpText: helpText,
  cancelText: cancelText,
  confirmText: confirmText,
  errorFormatText: errorFormatText,
  errorInvalidText: errorInvalidText,
  fieldHintText: fieldHintText,
  fieldLabelText: fieldLabelText,
  locale: locale,
  useRootNavigator: useRootNavigator,
  builder: (c, hijo) => DialogoVidrio(child: hijo ?? const SizedBox.shrink()),
);

Future<DateTimeRange?> elegirRangoFechas({
  required BuildContext context,
  DateTimeRange? initialDateRange,
  required DateTime firstDate,
  required DateTime lastDate,
  DatePickerEntryMode initialEntryMode = DatePickerEntryMode.calendar,
  String? helpText,
  String? cancelText,
  String? confirmText,
  String? saveText,
  String? errorFormatText,
  String? errorInvalidText,
  String? errorInvalidRangeText,
  String? fieldStartHintText,
  String? fieldEndHintText,
  String? fieldStartLabelText,
  String? fieldEndLabelText,
  Locale? locale,
  bool useRootNavigator = true,
}) => showDateRangePicker(
  context: context,
  initialDateRange: initialDateRange,
  firstDate: firstDate,
  lastDate: lastDate,
  initialEntryMode: initialEntryMode,
  helpText: helpText,
  cancelText: cancelText,
  confirmText: confirmText,
  saveText: saveText,
  errorFormatText: errorFormatText,
  errorInvalidText: errorInvalidText,
  errorInvalidRangeText: errorInvalidRangeText,
  fieldStartHintText: fieldStartHintText,
  fieldEndHintText: fieldEndHintText,
  fieldStartLabelText: fieldStartLabelText,
  fieldEndLabelText: fieldEndLabelText,
  locale: locale,
  useRootNavigator: useRootNavigator,
  builder: (c, hijo) => DialogoVidrio(child: hijo ?? const SizedBox.shrink()),
);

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
}) => showTimePicker(
  context: context,
  initialTime: initialTime,
  helpText: helpText,
  cancelText: cancelText,
  confirmText: confirmText,
  initialEntryMode: initialEntryMode,
  useRootNavigator: useRootNavigator,
  builder: (c, hijo) => DialogoVidrio(child: hijo ?? const SizedBox.shrink()),
);
