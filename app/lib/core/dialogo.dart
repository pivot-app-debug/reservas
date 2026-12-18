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
  // Calendario propio (Victor, 18-12-2026): arriba, grande, la fecha elegida;
  // debajo, el mes y el año en que estás, cada uno con su botón. Sin elegir
  // un día no se puede aceptar. Si el campo está vacío, abre eligiendo el año.
  return mostrarDialogo<DateTime>(
    context: context,
    builder: (_) => _VentanaFecha(
      inicial: initialDate,
      desde: firstDate,
      hasta: lastDate,
      permitido: selectableDayPredicate,
      titulo: helpText,
      cancelar: cancelText ?? 'Cancelar',
      aceptar: confirmText ?? 'Aceptar',
    ),
  );
}

const _mesesLargos = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
const _diasLargos = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];

String _may(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

enum _ModoFecha { dia, mes, anio }

class _VentanaFecha extends StatefulWidget {
  const _VentanaFecha({
    required this.inicial,
    required this.desde,
    required this.hasta,
    required this.permitido,
    required this.titulo,
    required this.cancelar,
    required this.aceptar,
  });
  final DateTime? inicial;
  final DateTime desde;
  final DateTime hasta;
  final SelectableDayPredicate? permitido;
  final String? titulo;
  final String cancelar;
  final String aceptar;

  @override
  State<_VentanaFecha> createState() => _VentanaFechaState();
}

class _VentanaFechaState extends State<_VentanaFecha> {
  DateTime? _sel;
  late DateTime _mes;
  late _ModoFecha _modo;

  static DateTime _solo(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    _sel = widget.inicial == null ? null : _solo(widget.inicial!);
    final hoy = Fechas.hoy();
    final base = _sel ?? (hoy.isBefore(widget.desde) ? widget.desde : (hoy.isAfter(widget.hasta) ? widget.hasta : hoy));
    _mes = DateTime(base.year, base.month);
    _modo = _sel == null ? _ModoFecha.anio : _ModoFecha.dia;
  }

  bool _puede(DateTime d) => !d.isBefore(_solo(widget.desde)) && !d.isAfter(_solo(widget.hasta)) && (widget.permitido == null || widget.permitido!(d));

  bool get _hayAntes => DateTime(_mes.year, _mes.month).isAfter(DateTime(widget.desde.year, widget.desde.month));
  bool get _hayDespues => DateTime(_mes.year, _mes.month).isBefore(DateTime(widget.hasta.year, widget.hasta.month));

  void _mover(int n) => setState(() => _mes = DateTime(_mes.year, _mes.month + n));

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final sel = _sel;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.titulo ?? 'Elige una fecha', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
            const SizedBox(height: 4),
            // La fecha elegida, grande y completa.
            AnimatedSwitcher(
              duration: Movimiento.medio,
              transitionBuilder: Movimiento.fundido,
              child: Text(
                sel == null ? 'Todavía no elegiste' : '${_may(_diasLargos[sel.weekday - 1])} ${sel.day} de ${_mesesLargos[sel.month - 1]} de ${sel.year}',
                key: ValueKey(sel),
                style: TextStyle(fontSize: 22, height: 1.2, fontWeight: FontWeight.w800, color: sel == null ? p.textoSecundario : p.texto),
              ),
            ),
            const SizedBox(height: 14),
            // Mes y año en que estás, cada uno con su botón.
            Row(
              children: [
                IconButton(
                  tooltip: 'Mes anterior',
                  onPressed: _modo == _ModoFecha.dia && _hayAntes ? () => _mover(-1) : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(child: _boton(p, _may(_mesesLargos[_mes.month - 1]), _ModoFecha.mes)),
                const SizedBox(width: 8),
                Expanded(child: _boton(p, '${_mes.year}', _ModoFecha.anio)),
                IconButton(
                  tooltip: 'Mes siguiente',
                  onPressed: _modo == _ModoFecha.dia && _hayDespues ? () => _mover(1) : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 300,
              child: AnimatedSwitcher(
                duration: Movimiento.medio,
                transitionBuilder: Movimiento.fundido,
                child: switch (_modo) {
                  _ModoFecha.dia => _dias(p),
                  _ModoFecha.mes => _meses(p),
                  _ModoFecha.anio => _anios(p),
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(widget.cancelar)),
                const SizedBox(width: 4),
                FilledButton(onPressed: sel == null ? null : () => Navigator.of(context).pop(sel), child: Text(widget.aceptar)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _boton(PivotPaleta p, String texto, _ModoFecha modo) {
    final activo = _modo == modo;
    return Material(
      color: activo ? p.marca : PivotExpresivo.secundaria(p),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _modo = activo ? _ModoFecha.dia : modo),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  texto,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w800, color: activo ? p.sobreMarca : p.texto),
                ),
              ),
              Icon(activo ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 20, color: activo ? p.sobreMarca : p.textoSecundario),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dias(PivotPaleta p) {
    final primero = DateTime(_mes.year, _mes.month);
    final huecos = primero.weekday - 1;
    final cuantos = DateTime(_mes.year, _mes.month + 1, 0).day;
    final hoy = Fechas.hoy();
    return Column(
      key: ValueKey('d-${_mes.year}-${_mes.month}'),
      children: [
        Row(
          children: [
            for (final d in const ['L', 'M', 'M', 'J', 'V', 'S', 'D'])
              Expanded(
                child: Center(
                  child: Text(
                    d,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textoSecundario),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: GridView.count(
            crossAxisCount: 7,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < huecos; i++) const SizedBox.shrink(),
              for (var n = 1; n <= cuantos; n++)
                Builder(
                  builder: (_) {
                    final d = DateTime(_mes.year, _mes.month, n);
                    final elegido = _sel != null && _sel == d;
                    final esHoy = d == hoy;
                    final ok = _puede(d);
                    return Padding(
                      padding: const EdgeInsets.all(2),
                      child: Material(
                        color: elegido ? p.marca : Colors.transparent,
                        shape: CircleBorder(side: esHoy && !elegido ? BorderSide(color: p.marcaTexto) : BorderSide.none),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: ok ? () => setState(() => _sel = d) : null,
                          child: Center(
                            child: Text(
                              '$n',
                              style: TextStyle(
                                fontWeight: elegido || esHoy ? FontWeight.w800 : FontWeight.w500,
                                color: elegido ? p.sobreMarca : (ok ? p.texto : p.textoSecundario.withValues(alpha: 0.4)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _meses(PivotPaleta p) => GridView.count(
    key: const ValueKey('m'),
    crossAxisCount: 3,
    childAspectRatio: 2.2,
    mainAxisSpacing: 6,
    crossAxisSpacing: 6,
    children: [
      for (var m = 1; m <= 12; m++)
        Builder(
          builder: (_) {
            final ok = !DateTime(_mes.year, m + 1, 0).isBefore(_solo(widget.desde)) && !DateTime(_mes.year, m).isAfter(widget.hasta);
            final actual = _mes.month == m;
            return Material(
              color: actual ? p.marca : PivotExpresivo.secundaria(p),
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              child: InkWell(
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                onTap: ok
                    ? () => setState(() {
                        _mes = DateTime(_mes.year, m);
                        _modo = _ModoFecha.dia;
                      })
                    : null,
                child: Center(
                  child: Text(
                    _may(_mesesLargos[m - 1].substring(0, 3)),
                    style: TextStyle(fontWeight: FontWeight.w700, color: actual ? p.sobreMarca : (ok ? p.texto : p.textoSecundario.withValues(alpha: 0.4))),
                  ),
                ),
              ),
            );
          },
        ),
    ],
  );

  Widget _anios(PivotPaleta p) {
    final anios = [for (var y = widget.hasta.year; y >= widget.desde.year; y--) y];
    final i = anios.indexOf(_mes.year);
    return GridView.count(
      key: const ValueKey('a'),
      controller: ScrollController(initialScrollOffset: i < 0 ? 0 : ((i ~/ 3) * 52.0 - 100).clamp(0, double.infinity)),
      crossAxisCount: 3,
      childAspectRatio: 2.2,
      mainAxisSpacing: 6,
      crossAxisSpacing: 6,
      children: [
        for (final y in anios)
          Material(
            color: y == _mes.year ? p.marca : PivotExpresivo.secundaria(p),
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            child: InkWell(
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              // Después del año, el mes: así se ve en qué mes y año estás.
              onTap: () => setState(() {
                _mes = DateTime(y, _mes.month);
                if (_mes.isBefore(DateTime(widget.desde.year, widget.desde.month))) _mes = DateTime(widget.desde.year, widget.desde.month);
                if (_mes.isAfter(DateTime(widget.hasta.year, widget.hasta.month))) _mes = DateTime(widget.hasta.year, widget.hasta.month);
                _modo = _ModoFecha.mes;
              }),
              child: Center(
                child: Text(
                  '$y',
                  style: TextStyle(fontWeight: FontWeight.w700, color: y == _mes.year ? p.sobreMarca : p.texto),
                ),
              ),
            ),
          ),
      ],
    );
  }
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
