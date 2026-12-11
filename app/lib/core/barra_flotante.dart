import 'dart:ui';

import 'package:flutter/material.dart';

import 'movimiento.dart';
import 'tema.dart';
import 'tour.dart';

/// Barra de abajo flotante (estilo expresivo, Victor 2026-12-10): un pill de
/// vidrio separado de los bordes. La sección activa muestra su ícono lleno y
/// su nombre sobre rojo sutil; las demás, solo el ícono. El contenido pasa
/// por detrás desenfocado. Ver DISENO.md, sección 0.
class BarraFlotante extends StatelessWidget {
  const BarraFlotante({super.key, required this.destinos, required this.indice, required this.alElegir});
  final List<NavigationDestination> destinos;
  final int indice;
  final ValueChanged<int> alElegir;

  static const alto = 68.0;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(alto / 2),
            boxShadow: [BoxShadow(color: PivotExpresivo.sombra(p), blurRadius: 30, offset: const Offset(0, 10))],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(alto / 2),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: PivotVidrio.desenfoque, sigmaY: PivotVidrio.desenfoque),
              child: DecoratedBox(
                decoration: BoxDecoration(color: PivotExpresivo.vidrio(p), gradient: PivotExpresivo.tinte(p)),
                child: SizedBox(
                  height: alto,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (var i = 0; i < destinos.length; i++)
                          _Item(
                            key: i < ClavesTour.items.length ? ClavesTour.items[i] : null,
                            destino: destinos[i],
                            activo: i == indice,
                            alTocar: () => alElegir(i),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({super.key, required this.destino, required this.activo, required this.alTocar});
  final NavigationDestination destino;
  final bool activo;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final color = activo ? PivotExpresivo.sobreActivo(p) : p.textoSecundario;
    final icono = IconTheme.merge(
      data: IconThemeData(color: color, fill: activo ? 1 : 0, size: 24),
      child: activo ? (destino.selectedIcon ?? destino.icon) : destino.icon,
    );
    final contenido = AnimatedContainer(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      height: 48,
      padding: EdgeInsets.symmetric(horizontal: activo ? 16 : 14),
      decoration: BoxDecoration(
        color: activo ? PivotExpresivo.activo(p) : PivotExpresivo.activo(p).withValues(alpha: 0),
        borderRadius: BorderRadius.circular(24),
      ),
      child: AnimatedSize(
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            icono,
            if (activo) ...[
              const SizedBox(width: 8),
              Text(
                destino.label,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: color),
              ),
            ],
          ],
        ),
      ),
    );
    return Semantics(
      selected: activo,
      button: true,
      label: destino.label,
      excludeSemantics: true,
      child: Tooltip(
        message: destino.tooltip ?? destino.label,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(borderRadius: BorderRadius.circular(24), onTap: alTocar, child: contenido),
        ),
      ),
    );
  }
}
