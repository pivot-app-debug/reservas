import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'flotante.dart';
import 'movimiento.dart';
import 'tema.dart';

/// Piezas comunes de los filtros de Pivot (Victor, 2026-12-16): el mismo
/// botón de filtros que Reglas, Calendario e Historial, los mismos chips y
/// títulos, y la misma estructura de hoja. Ver DISENO.md.

/// Botón de filtros: círculo de 52 con el ícono de 27 y un punto de marca
/// cuando hay filtros activos. Va en el buscador, en la pill de la barra o en
/// las acciones de `BarraPivot` (ahí solo si es la única acción).
class BotonFiltros extends StatelessWidget implements AccionRedonda {
  const BotonFiltros({super.key, required this.alTocar, this.activos = false});

  final VoidCallback alTocar;
  final bool activos;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return IconoFlotante(
      tooltip: activos ? 'Filtros (activos)' : 'Filtros',
      icono: Badge(isLabelVisible: activos, smallSize: 8, backgroundColor: p.marca, child: const Icon(Symbols.tune_rounded)),
      alTocar: alTocar,
    );
  }
}

/// Título chico en mayúsculas de un grupo de filtros (Victor, 2026-12-16):
/// mismo estilo que los títulos de sección, sin ícono.
class TituloFiltro extends StatelessWidget {
  const TituloFiltro(this.texto, {super.key, this.arriba = 14, this.izquierda = 20});

  final String texto;
  final double arriba;
  final double izquierda;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: EdgeInsets.fromLTRB(izquierda, arriba, izquierda, 8),
      child: Text(texto.toUpperCase(), style: PivotEstilos.tituloSeccion(p)),
    );
  }
}

/// Chip de filtro unificado (Victor, 2026-12-16): sin íconos ni tilde; lo
/// elegido usa el tono activo de `chipTheme`. [alQuitar] muestra la × para
/// quitar ese filtro.
class ChipFiltro extends StatelessWidget {
  const ChipFiltro({super.key, required this.texto, required this.elegido, this.alTocar, this.alQuitar});

  final String texto;
  final bool elegido;
  final ValueChanged<bool>? alTocar;
  final VoidCallback? alQuitar;

  @override
  Widget build(BuildContext context) => FilterChip(showCheckmark: false, label: Text(texto), selected: elegido, onSelected: alTocar, onDeleted: alQuitar);
}

/// Varios chips de filtro con la misma separación en toda la app.
class ChipsFiltro extends StatelessWidget {
  const ChipsFiltro({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: children);
}

/// Hoja de filtros común (Victor, 2026-12-16): título «Filtros», «Quitar
/// filtros» arriba a la derecha, contenido con scroll y el botón «Listo»
/// abajo. Las pantallas eligen si aplican al instante o al tocar Listo; los
/// pasos internos (fechas, opciones) van sin encabezado ni Listo propios.
class HojaFiltros extends StatelessWidget {
  const HojaFiltros({super.key, required this.child, this.hayFiltros = false, this.alQuitar, this.alListo, this.encabezado = true});

  final Widget child;
  final bool hayFiltros;
  final VoidCallback? alQuitar;
  final VoidCallback? alListo;
  final bool encabezado;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // El encabezado, el cuerpo y «Listo» entran y salen con el mismo
          // movimiento que el resto de la app (Victor, 2026-12-16): al pasar a
          // una subpantalla no desaparecen de golpe.
          AnimatedSwitcher(
            duration: Movimiento.medio,
            switchInCurve: Movimiento.curva,
            switchOutCurve: Movimiento.curvaSalida,
            transitionBuilder: Movimiento.plegable,
            layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
            child: encabezado
                ? Padding(
                    key: const ValueKey('encabezado'),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Filtros',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: AnimatedOpacity(
                            opacity: hayFiltros ? 1 : 0,
                            duration: Movimiento.corto,
                            child: TextButton(
                              style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: const Size(0, 44)),
                              onPressed: hayFiltros ? alQuitar : null,
                              child: const FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: Text('Quitar filtros')),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox(key: ValueKey('sin-encabezado'), width: double.infinity),
          ),
          Flexible(
            child: AnimatedSize(
              duration: Movimiento.medio,
              curve: Movimiento.curva,
              alignment: Alignment.topCenter,
              child: SingleChildScrollView(
                child: AnimatedSwitcher(
                  duration: Movimiento.medio,
                  switchInCurve: Movimiento.curva,
                  switchOutCurve: Movimiento.curvaSalida,
                  transitionBuilder: Movimiento.fundido,
                  layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
                  child: child,
                ),
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: Movimiento.medio,
            switchInCurve: Movimiento.curva,
            switchOutCurve: Movimiento.curvaSalida,
            transitionBuilder: Movimiento.plegable,
            layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
            child: alListo != null
                ? Padding(
                    key: const ValueKey('listo'),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      onPressed: alListo,
                      child: const Text('Listo'),
                    ),
                  )
                : const SizedBox(key: ValueKey('sin-listo'), width: double.infinity),
          ),
        ],
      ),
    );
  }
}
