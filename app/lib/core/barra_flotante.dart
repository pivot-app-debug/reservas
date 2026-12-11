import 'package:flutter/material.dart';

import 'flotante.dart';
import 'fondo_pivot.dart';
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
    // Lo que queda entre el borde de la pantalla y el de la barra.
    final debajo = (MediaQuery.viewPaddingOf(context).bottom < 12 ? 12.0 : MediaQuery.viewPaddingOf(context).bottom) + 8;
    return Stack(
      children: [
        // De la mitad de la barra hacia abajo no se ve lo de atrás; de la mitad
        // al borde de arriba de la barra se desvanece (Victor, 2026-12-11 noche).
        Positioned.fill(
          child: FondoCopia(desdeAbajo: true, solido: debajo + alto / 2, fundido: alto / 2),
        ),
        SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            // Rojo sutil sólido como los pills de arriba (Victor, 2026-12-11
            // noche: el rojo entero cansaba); la elegida en su pill.
            // Deslizar el dedo a los lados sobre la barra cambia de sección,
            // siguiendo al dedo (Victor, 2026-12-11 noche).
            child: LayoutBuilder(
              builder: (context, c) {
                void seguir(double x) {
                  if (destinos.isEmpty) return;
                  final i = ((x - 10) / ((c.maxWidth - 20) / destinos.length)).floor().clamp(0, destinos.length - 1);
                  if (i != indice) alElegir(i);
                }

                return GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragStart: (d) => seguir(d.localPosition.dx),
                  onHorizontalDragUpdate: (d) => seguir(d.localPosition.dx),
                  child: PillFlotante(
                    alto: alto,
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
                );
              },
            ),
          ),
        ),
      ],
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
  );
}
