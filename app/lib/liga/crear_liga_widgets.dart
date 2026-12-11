import 'package:flutter/material.dart';

import '../core/tema.dart';
import '../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Piezas del asistente de crear liga (Victor, 2026-12-03).

/// Duración y curva únicas para todo el asistente.
/// Lo mismo que [Movimiento.largo] y [Movimiento.curva] (se mantienen los nombres).
const duracionAsistente = Movimiento.largo;
const curvaAsistente = Movimiento.curva;

/// Barra de etapas: una línea fina por etapa, rellena con el color de marca.
/// Sin fondo propio, deja ver el degradado de atrás.
class BarraEtapas extends StatelessWidget {
  const BarraEtapas({super.key, required this.etapas, required this.actual, required this.avance});
  final List<String> etapas;
  final int actual;

  /// Avance dentro de la etapa actual (0 a 1).
  final double avance;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Row(
      children: [
        for (var i = 0; i < etapas.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(PivotRadios.chip),
                  child: SizedBox(
                    height: 4,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColoredBox(color: PivotExpresivo.secundaria(p)),
                        TweenAnimationBuilder<double>(
                          tween: Tween(end: i < actual ? 1 : (i == actual ? avance.clamp(0.08, 1) : 0)),
                          duration: duracionAsistente,
                          curve: curvaAsistente,
                          builder: (_, v, _) => FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: v,
                            child: ColoredBox(color: p.marca),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                AnimatedDefaultTextStyle(
                  duration: duracionAsistente,
                  style: TextStyle(fontSize: 11, fontWeight: i == actual ? FontWeight.w800 : FontWeight.w600, color: i <= actual ? p.texto : p.textoSecundario),
                  child: Text(etapas[i], maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Opción grande para elegir (en vez de interruptores).
class OpcionGrande extends StatelessWidget {
  const OpcionGrande({
    super.key,
    required this.icono,
    required this.titulo,
    this.detalle,
    required this.elegida,
    required this.alTocar,
    this.habilitada = true,
  });
  final IconData icono;
  final String titulo;
  final String? detalle;
  final bool elegida;
  final VoidCallback alTocar;
  final bool habilitada;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedContainer(
        duration: duracionAsistente,
        curve: curvaAsistente,
        decoration: BoxDecoration(
          color: elegida ? PivotExpresivo.activo(p) : p.tarjeta,
          // Elegida en el tono activo, sin borde (mockup «Asistente», 2026-12-11).
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            onTap: habilitada ? alTocar : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(icono, size: 26, color: habilitada ? (elegida ? PivotExpresivo.sobreActivo(p) : p.marcaTexto) : p.apagado),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          titulo,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: habilitada ? (elegida ? PivotExpresivo.sobreActivo(p) : p.texto) : p.apagado,
                          ),
                        ),
                        if (detalle != null) ...[
                          const SizedBox(height: 3),
                          Text(detalle!, style: TextStyle(height: 1.35, color: elegida ? PivotExpresivo.sobreActivo(p) : p.textoSecundario)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedSwitcher(
                    duration: duracionAsistente,
                    transitionBuilder: (h, a) => FadeTransition(
                      opacity: a,
                      child: ScaleTransition(scale: a, child: h),
                    ),
                    child: Icon(
                      elegida ? Symbols.check_circle_rounded : Symbols.radio_button_unchecked_rounded,
                      key: ValueKey(elegida),
                      color: elegida ? p.marcaTexto : p.textoSecundario,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta para elegir el camino (Rápido o Paso a paso), con un desplegable
/// que cuenta qué se crea y cuántos pasos tiene.
class TarjetaCamino extends StatefulWidget {
  const TarjetaCamino({
    super.key,
    required this.icono,
    required this.titulo,
    required this.texto,
    required this.pasos,
    required this.queSeCrea,
    required this.alElegir,
  });
  final IconData icono;
  final String titulo;
  final String texto;
  final String pasos;
  final List<(IconData, String)> queSeCrea;
  final VoidCallback alElegir;

  @override
  State<TarjetaCamino> createState() => _TarjetaCaminoState();
}

class _TarjetaCaminoState extends State<TarjetaCamino> {
  bool _abierta = false;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: widget.alElegir,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 12, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(widget.icono, size: 30, color: p.marcaTexto),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.titulo,
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.texto),
                          ),
                          const SizedBox(height: 4),
                          Text(widget.texto, style: TextStyle(height: 1.4, color: p.textoSecundario)),
                        ],
                      ),
                    ),
                    Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
                  ],
                ),
              ),
            ),
            InkWell(
              onTap: () => setState(() => _abierta = !_abierta),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(62, 6, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.pasos,
                        style: TextStyle(fontWeight: FontWeight.w700, color: p.marcaTexto),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _abierta ? 0.5 : 0,
                      duration: duracionAsistente,
                      child: Icon(Symbols.expand_more_rounded, color: p.marcaTexto),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: duracionAsistente,
              curve: curvaAsistente,
              alignment: Alignment.topCenter,
              child: !_abierta
                  ? const SizedBox(width: double.infinity)
                  : Container(
                      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(color: PivotExpresivo.informativa(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final (i, t) in widget.queSeCrea)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(i, size: 18, color: p.sobreSuave),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(t, style: TextStyle(height: 1.35, color: p.sobreSuave)),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un dato del resumen: título, valor y un lápiz para cambiarlo.
class FilaResumen extends StatelessWidget {
  const FilaResumen({super.key, required this.titulo, required this.valor, this.alEditar});
  final String titulo;
  final String valor;
  final VoidCallback? alEditar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: alEditar,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titulo,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.texto),
                      ),
                      const SizedBox(height: 3),
                      Text(valor, style: TextStyle(height: 1.35, color: p.textoSecundario)),
                    ],
                  ),
                ),
                if (alEditar != null)
                  IconButton(
                    tooltip: 'Cambiar',
                    onPressed: alEditar,
                    icon: Icon(Symbols.edit_rounded, size: 20, color: p.marcaTexto),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Encabezado de una pregunta dentro de un paso.
class PreguntaPaso extends StatelessWidget {
  const PreguntaPaso(this.texto, {super.key, this.detalle});
  final String texto;
  final String? detalle;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            texto,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.texto),
          ),
          if (detalle != null) ...[const SizedBox(height: 4), Text(detalle!, style: TextStyle(height: 1.4, color: p.textoSecundario))],
        ],
      ),
    );
  }
}

/// Contador con – y +.
class Contador extends StatelessWidget {
  const Contador({super.key, required this.etiqueta, required this.valor, required this.min, required this.max, required this.alCambiar, this.sufijo});
  final String etiqueta;
  final int valor;
  final int min;
  final int max;
  final ValueChanged<int> alCambiar;
  final String? sufijo;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Row(
      children: [
        Expanded(
          child: Text(
            etiqueta,
            style: TextStyle(fontWeight: FontWeight.w600, color: p.texto),
          ),
        ),
        IconButton(onPressed: valor <= min ? null : () => alCambiar(valor - 1), icon: const Icon(Symbols.remove_rounded)),
        AnimatedSwitcher(
          duration: duracionAsistente,
          transitionBuilder: (h, a) => FadeTransition(opacity: a, child: h),
          child: Text(
            '$valor${sufijo ?? ''}',
            key: ValueKey(valor),
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.texto),
          ),
        ),
        IconButton(onPressed: valor >= max ? null : () => alCambiar(valor + 1), icon: const Icon(Symbols.add_rounded)),
      ],
    );
  }
}
