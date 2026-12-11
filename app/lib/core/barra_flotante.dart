import 'package:flutter/material.dart';

import 'tema.dart';
import 'tabs_flotantes.dart';
import 'tour.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Barra de abajo flotante (estilo expresivo, Victor 2026-12-10): un pill de
/// vidrio separado de los bordes. La sección activa muestra su ícono lleno y
/// su nombre sobre rojo sutil; las demás, solo el ícono. El contenido pasa
/// por detrás desenfocado. Ver DISENO.md, sección 0.
class BarraFlotante extends StatelessWidget {
  const BarraFlotante({super.key, required this.destinos, required this.indice, required this.alElegir});
  final List<NavigationDestination> destinos;
  final int indice;
  final ValueChanged<int> alElegir;

  static const alto = 72.0;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        // Roja de Pivot, plana: sin degradados ni transparencia (Victor,
        // 2026-12-11 noche).
        child: ClipRRect(
          borderRadius: BorderRadius.circular(alto / 2),
          child: ColoredBox(
            color: p.marca,
            child: DecoratedBox(
              decoration: const BoxDecoration(),
              child: DecoratedBox(
                decoration: const BoxDecoration(),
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
  Widget build(BuildContext context) => ItemPill(
    icono: Symbols.circle,
    iconoWidget: activo ? (destino.selectedIcon ?? destino.icon) : destino.icon,
    texto: destino.label,
    activo: activo,
    alTocar: alTocar,
    alto: 52,
    // Sobre la barra roja: la activa en blanco con el ícono rojo, las demás
    // en blanco translúcido.
    fondoActivo: context.pivot.sobreMarca,
    colorActivo: context.pivot.marca,
    colorInactivo: context.pivot.sobreMarca.withValues(alpha: 0.78),
  );
}
