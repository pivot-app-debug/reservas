import 'package:flutter/material.dart';

import 'movimiento.dart';
import 'tema.dart';
import 'dialogo.dart';

/// Cambios sin guardar (Victor, 2026-12-05). En una pantalla de ajustes que se
/// guarda con un botón:
/// - el botón «Guardar» aparece abajo solo cuando hay cambios
///   ([BotonGuardarCambios], en `bottomNavigationBar` del Scaffold);
/// - al volver atrás con cambios, se pregunta antes de salir
///   ([ProtegerCambios], envolviendo el Scaffold).
class BotonGuardarCambios extends StatelessWidget {
  const BotonGuardarCambios({super.key, required this.hayCambios, required this.guardando, required this.alGuardar, this.texto = 'Guardar'});
  final bool hayCambios, guardando;
  final VoidCallback alGuardar;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.bottomCenter,
      child: !hayCambios && !guardando
          ? const SizedBox(width: double.infinity)
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: Movimiento.medio,
                  curve: Movimiento.curva,
                  builder: (_, v, hijo) => Opacity(
                    opacity: v,
                    child: Transform.translate(offset: Offset(0, 12 * (1 - v)), child: hijo),
                  ),
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: guardando ? null : alGuardar,
                    child: guardando ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: p.sobreMarca)) : Text(texto),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Pregunta «Hay cambios sin guardar» al volver atrás si [hayCambios].
class ProtegerCambios extends StatelessWidget {
  const ProtegerCambios({super.key, required this.hayCambios, required this.child});
  final bool hayCambios;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !hayCambios,
    onPopInvokedWithResult: (salio, _) async {
      if (salio) return;
      final nav = Navigator.of(context);
      if (await confirmarSalirSinGuardar(context)) nav.pop();
    },
    child: child,
  );
}

Future<bool> confirmarSalirSinGuardar(BuildContext context) async =>
    await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Hay cambios sin guardar'),
        content: const Text('Si sales ahora, los cambios se pierden.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Salir sin guardar')),
          FilledButton(onPressed: () => Navigator.pop(d, false), child: const Text('Seguir editando')),
        ],
      ),
    ) ==
    true;
