import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'movimiento.dart';
import 'tema.dart';

/// Grupo conectado (estilo expresivo, Victor 2026-12-10): reemplaza al
/// `SegmentedButton` con la misma forma de usarlo. Los botones van juntos con
/// 4 px entre sí; los de las puntas son redondos por fuera y todos tienen
/// esquinas redondeadas por dentro (Victor no quería bordes duros). Lo elegido
/// va en rojo de marca y el resto en la superficie secundaria. Ver DISENO.md.
class GrupoConectado<T> extends StatelessWidget {
  const GrupoConectado({
    super.key,
    required this.segments,
    required this.selected,
    this.onSelectionChanged,
    this.emptySelectionAllowed = false,
    this.multiSelectionEnabled = false,
    this.showSelectedIcon = true,
    this.style,
  });

  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onSelectionChanged;
  final bool emptySelectionAllowed;
  final bool multiSelectionEnabled;
  final bool showSelectedIcon;

  /// Solo se usa su densidad (compacto = más bajo).
  final ButtonStyle? style;

  static const _separacion = 4.0;

  void _tocar(T valor) {
    final cb = onSelectionChanged;
    if (cb == null) return;
    final elegido = selected.contains(valor);
    if (multiSelectionEnabled) {
      final nuevo = {...selected};
      if (elegido) {
        if (nuevo.length > 1 || emptySelectionAllowed) nuevo.remove(valor);
      } else {
        nuevo.add(valor);
      }
      cb(nuevo);
      return;
    }
    if (elegido) {
      if (emptySelectionAllowed) cb(<T>{});
      return;
    }
    cb({valor});
  }

  @override
  Widget build(BuildContext context) {
    final compacto = (style?.visualDensity?.vertical ?? 0) < 0;
    final alto = compacto ? 40.0 : 48.0;
    final interno = compacto ? 12.0 : 16.0;
    return LayoutBuilder(
      builder: (context, c) {
        final estirar = c.hasTightWidth;
        final hijos = <Widget>[];
        for (var i = 0; i < segments.length; i++) {
          if (i > 0) hijos.add(const SizedBox(width: _separacion));
          final primero = i == 0, ultimo = i == segments.length - 1;
          final radio = BorderRadius.horizontal(left: Radius.circular(primero ? alto / 2 : interno), right: Radius.circular(ultimo ? alto / 2 : interno));
          final b = _Boton<T>(
            segmento: segments[i],
            elegido: selected.contains(segments[i].value),
            alto: alto,
            radio: radio,
            conCheck: showSelectedIcon,
            alTocar: onSelectionChanged == null || !segments[i].enabled ? null : () => _tocar(segments[i].value),
          );
          hijos.add(estirar ? Expanded(child: b) : b);
        }
        return Row(mainAxisSize: estirar ? MainAxisSize.max : MainAxisSize.min, children: hijos);
      },
    );
  }
}

class _Boton<T> extends StatelessWidget {
  const _Boton({required this.segmento, required this.elegido, required this.alto, required this.radio, required this.conCheck, required this.alTocar});
  final ButtonSegment<T> segmento;
  final bool elegido;
  final double alto;
  final BorderRadius radio;
  final bool conCheck;
  final VoidCallback? alTocar;

  // Como la barra de abajo: el elegido queda a tamaño completo y los demás se
  // achican un poco (Victor, 2026-12-15).
  static const _escalaElegido = 1.0;
  static const _escalaInactivo = 0.9;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final color = elegido ? p.sobreMarca : p.texto;
    final icono = elegido && conCheck && segmento.icon == null ? const Icon(Symbols.check_rounded) : segmento.icon;
    Widget contenido = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icono != null) ...[
          IconTheme.merge(
            data: IconThemeData(size: 18, color: color, fill: elegido ? 1 : 0),
            child: icono,
          ),
          if (segmento.label != null) const SizedBox(width: 6),
        ],
        if (segmento.label != null)
          Flexible(
            child: DefaultTextStyle.merge(
              style: TextStyle(fontSize: 14, fontWeight: elegido ? FontWeight.w700 : FontWeight.w600, color: color),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              child: segmento.label!,
            ),
          ),
      ],
    );
    if (segmento.tooltip != null) contenido = Tooltip(message: segmento.tooltip!, child: contenido);
    return Semantics(
      button: true,
      selected: elegido,
      enabled: alTocar != null,
      child: Opacity(
        opacity: segmento.enabled ? 1 : 0.45,
        child: AnimatedScale(
          scale: elegido ? _escalaElegido : _escalaInactivo,
          duration: Movimiento.medio,
          curve: Movimiento.curva,
          child: AnimatedContainer(
            duration: Movimiento.corto,
            curve: Movimiento.curva,
            height: alto,
            decoration: BoxDecoration(color: elegido ? p.marca : PivotExpresivo.secundaria(p), borderRadius: radio),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: radio,
                onTap: alTocar,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Center(child: contenido),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
