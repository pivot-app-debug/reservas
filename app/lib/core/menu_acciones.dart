import 'package:flutter/material.dart';

import 'dialogo.dart';
import 'tema.dart';
import 'movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Una opción del menú del "+".
class AccionMenu {
  const AccionMenu(this.icono, this.texto, this.alTocar);
  final IconData icono;
  final String texto;
  final VoidCallback alTocar;
}

/// Menú del "+" (el de Calendario, para toda la app): opciones con ícono y
/// texto que suben escalonadas desde el botón, que gira a ×.
class MenuAcciones extends StatefulWidget {
  const MenuAcciones({super.key, required this.acciones, this.abajo = 0, this.ancla});
  final List<AccionMenu> acciones;

  /// Dónde está el botón que abrió el menú, en pantalla (Victor, 18-12-2026:
  /// el + del menú quedaba más abajo que el FAB). Si se pasa, manda sobre [abajo].
  final Rect? ancla;

  /// Alto de la barra inferior debajo del FAB (0 en pantallas sin barra).
  final double abajo;

  static Future<void> abrir(BuildContext context, List<AccionMenu> acciones, {double abajo = 0}) async {
    if (acciones.length == 1) {
      acciones.first.alTocar();
      return;
    }
    // El botón que se tocó: el menú se arma justo encima, en el mismo lugar.
    Rect? ancla;
    final caja = context.findRenderObject();
    if (caja is RenderBox && caja.hasSize) ancla = caja.localToGlobal(Offset.zero) & caja.size;
    final elegida = await showGeneralDialog<AccionMenu>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      // El velo y el desenfoque los pinta DialogoVidrio, animados (Victor, 2026-12-17).
      barrierColor: Colors.transparent,
      transitionDuration: Movimiento.largo,
      pageBuilder: (c, _, _) => DialogoVidrio(
        child: MenuAcciones(acciones: acciones, abajo: abajo, ancla: ancla),
      ),
      transitionBuilder: (c, a, _, hijo) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: hijo,
      ),
    );
    elegida?.alTocar();
  }

  @override
  State<MenuAcciones> createState() => _MenuAccionesState();
}

class _MenuAccionesState extends State<MenuAcciones> {
  @override
  Widget build(BuildContext context) {
    // La animación de la propia ruta: al abrir va hacia adelante y al cerrar
    // (tocar ×, el velo o atrás) se invierte sola, así el "+" también gira de vuelta.
    final Animation<double> ruta = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    final p = context.pivot;
    final n = widget.acciones.length;
    // DialogoVidrio ya pone SafeArea: con el ancla se resta lo que corre.
    final mq = MediaQuery.of(context);
    final ancla = widget.ancla;
    final relleno = ancla == null
        ? EdgeInsets.only(right: 16, bottom: 16 + widget.abajo)
        : EdgeInsets.only(
            right: (mq.size.width - ancla.right - mq.padding.right).clamp(0, double.infinity),
            bottom: (mq.size.height - ancla.bottom - mq.padding.bottom).clamp(0, double.infinity),
          );
    return SafeArea(
      child: Padding(
        // Mismo lugar que el FAB que se tocó.
        padding: relleno,
        child: Align(
          alignment: Alignment.bottomRight,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (var i = 0; i < n; i++)
                Builder(
                  builder: (context) {
                    // La más cercana al botón aparece primero.
                    final inicio = (n - 1 - i) * 0.12;
                    final anim = CurvedAnimation(
                      parent: ruta,
                      curve: Interval(inicio, (inicio + 0.6).clamp(0, 1), curve: Movimiento.curva),
                    );
                    final ac = widget.acciones[i];
                    return FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(anim),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Material(
                            color: p.tarjeta,
                            elevation: 3,
                            shadowColor: p.velo,
                            borderRadius: BorderRadius.circular(PivotRadios.boton),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(PivotRadios.boton),
                              onTap: () => Navigator.of(context).pop(ac),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(ac.icono, color: p.marcaTexto),
                                    const SizedBox(width: 12),
                                    // Un texto largo (por ejemplo "Invitar a Equipo
                                    // técnico") se acorta con puntos suspensivos y no
                                    // desborda en pantallas angostas (Victor, 2026-12-17).
                                    Flexible(
                                      child: Text(
                                        ac.texto,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: p.texto),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              FloatingActionButton(
                heroTag: null,
                tooltip: 'Cerrar',
                onPressed: () => Navigator.of(context).pop(),
                child: RotationTransition(
                  turns: Tween(begin: 0.0, end: 0.125).animate(CurvedAnimation(parent: ruta, curve: Movimiento.curva)),
                  child: const Icon(Symbols.add_rounded),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
