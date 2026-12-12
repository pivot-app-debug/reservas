import 'package:flutter/material.dart';

import 'fechas.dart';
import 'tema.dart';
import 'movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Calendario de un mes para elegir una fecha o un rango (ida y vuelta).
/// Mismo criterio que los calendarios inline de la web (`_evAntCalRender()`,
/// `_evCrearCalRender()`): días pasados o fuera de límite deshabilitados,
/// el primer toque fija "desde", el segundo "hasta".
class SelectorFechas extends StatefulWidget {
  const SelectorFechas({super.key, required this.desde, this.hasta, this.rango = false, this.deshabilitado, this.repite, required this.alCambiar});

  final DateTime? desde;
  final DateTime? hasta;
  final bool rango;
  final bool Function(DateTime dia)? deshabilitado;

  /// Días en que se repite el evento elegido (Victor, 2026-12-12): se marcan
  /// en rojo sutil para ver la frecuencia en el mes.
  final bool Function(DateTime dia)? repite;
  final void Function(DateTime? desde, DateTime? hasta) alCambiar;

  @override
  State<SelectorFechas> createState() => _SelectorFechasState();
}

class _SelectorFechasState extends State<SelectorFechas> {
  late DateTime _mes;
  int _direccion = 1;

  static const _cabecera = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

  @override
  void initState() {
    super.initState();
    final base = widget.desde ?? Fechas.hoy();
    _mes = DateTime(base.year, base.month);
  }

  void _mover(int delta) => setState(() {
    _direccion = delta;
    _mes = DateTime(_mes.year, _mes.month + delta);
  });

  void _tocar(DateTime dia) {
    if (!widget.rango) {
      widget.alCambiar(dia, null);
      return;
    }
    final d = widget.desde, h = widget.hasta;
    if (d == null || h != null) {
      widget.alCambiar(dia, null);
    } else if (dia.isBefore(d)) {
      widget.alCambiar(dia, null);
    } else {
      widget.alCambiar(d, dia);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final t = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            IconButton(tooltip: 'Mes anterior', icon: const Icon(Symbols.chevron_left_rounded), onPressed: () => _mover(-1)),
            Expanded(
              child: Text(
                Fechas.mesAnio(_mes),
                textAlign: TextAlign.center,
                style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(tooltip: 'Mes siguiente', icon: const Icon(Symbols.chevron_right_rounded), onPressed: () => _mover(1)),
          ],
        ),
        Row(
          children: [
            for (final c in _cabecera)
              Expanded(
                child: Center(
                  child: Text(
                    c,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.textoSecundario),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        AnimatedSwitcher(
          duration: Movimiento.medio,
          transitionBuilder: (c, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: Offset(0.1 * _direccion, 0), end: Offset.zero).animate(a),
              child: c,
            ),
          ),
          child: KeyedSubtree(key: ValueKey(_mes), child: _grilla(p)),
        ),
      ],
    );
  }

  Widget _grilla(PivotPaleta p) {
    final hoy = Fechas.hoy();
    final primero = DateTime(_mes.year, _mes.month, 1);
    final diasMes = DateTime(_mes.year, _mes.month + 1, 0).day;
    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.1,
      children: [
        for (var i = 0; i < primero.weekday - 1; i++) const SizedBox.shrink(),
        for (var d = 1; d <= diasMes; d++) _celda(p, DateTime(_mes.year, _mes.month, d), hoy),
      ],
    );
  }

  Widget _celda(PivotPaleta p, DateTime dia, DateTime hoy) {
    final off = widget.deshabilitado?.call(dia) ?? false;
    final d = widget.desde, h = widget.hasta;
    final extremo = (d != null && dia == d) || (h != null && dia == h);
    final enRango = d != null && h != null && dia.isAfter(d) && dia.isBefore(h);
    // Rango como un pill continuo (Victor, 2026-12-11 noche): el inicio y el
    // fin en rojo Pivot y, uniéndolos, un pill de rojo sutil sin cortes. El
    // pill se redondea al empezar y al terminar el rango y en los bordes de
    // cada semana (lunes y domingo, primero y último del mes).
    final conRango = d != null && h != null && h.isAfter(d) && !dia.isBefore(d) && !dia.isAfter(h);
    final ultimoMes = DateTime(dia.year, dia.month + 1, 0).day;
    final abreIzq = conRango && (dia == d || dia.weekday == DateTime.monday || dia.day == 1);
    final cierraDer = conRango && (dia == h || dia.weekday == DateTime.sunday || dia.day == ultimoMes);
    final esHoy = dia == hoy;
    const circulo = 36.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: LayoutBuilder(
        builder: (context, c) {
          final borde = ((c.maxWidth - circulo) / 2).clamp(0.0, c.maxWidth);
          const r = Radius.circular(circulo / 2);
          return Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // El pill del rango, de la mitad del inicio a la mitad del fin.
              Positioned(
                // Medio píxel de más hacia el vecino: sin costuras entre días.
                left: abreIzq ? borde : -0.5,
                right: cierraDer ? borde : -0.5,
                height: circulo,
                child: AnimatedOpacity(
                  duration: Movimiento.corto,
                  opacity: conRango ? 1 : 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: PivotExpresivo.activo(p),
                      borderRadius: BorderRadius.horizontal(left: abreIzq ? r : Radius.zero, right: cierraDer ? r : Radius.zero),
                    ),
                  ),
                ),
              ),
              InkWell(
                customBorder: const CircleBorder(),
                onTap: off ? null : () => _tocar(dia),
                child: AnimatedContainer(
                  duration: Movimiento.corto,
                  width: circulo,
                  height: circulo,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    // Hoy en la superficie secundaria, sin aro rojo (estilo expresivo).
                    color: extremo
                        ? p.marca
                        : (widget.repite?.call(dia) ?? false)
                        ? PivotExpresivo.activo(p)
                        : (esHoy && !conRango ? PivotExpresivo.secundaria(p) : null),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${dia.day}',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: extremo || esHoy ? FontWeight.w700 : FontWeight.w500,
                      color: extremo
                          ? p.sobreMarca
                          : (off
                                ? p.apagado
                                : (enRango || (widget.repite?.call(dia) ?? false) ? PivotExpresivo.sobreActivo(p) : (esHoy ? p.marcaTexto : p.texto))),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
