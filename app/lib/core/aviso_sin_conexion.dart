import 'package:flutter/material.dart';

import '../eventos/eventos_repo.dart';
import 'tema.dart';
import 'movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Aviso flotante sobre la barra de abajo cuando no hay señal o quedan
/// cambios guardados en el teléfono por subir (Victor, 2026-12-11 noche: un
/// pill, no una banda de todo el ancho). Aparece y se va con un fundido que
/// sube desde la barra.
class AvisoSinConexion extends StatelessWidget {
  const AvisoSinConexion({super.key, required this.repo});
  final EventosRepo repo;

  Widget _pill(
    BuildContext context, {
    required Key key,
    required IconData icono,
    required String texto,
    Widget? accion,
    VoidCallback? alTocar,
    int lineas = 1,
  }) {
    final p = context.pivot;
    return Padding(
      key: key,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Center(
        child: Material(
          color: PivotExpresivo.informativa(p),
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: alTocar,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 10, accion == null ? 18 : 6, 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icono, size: 18, color: p.sobreSuave),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      texto,
                      maxLines: lineas,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.sobreSuave),
                    ),
                  ),
                  if (accion != null) ...[const SizedBox(width: 6), accion],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return ListenableBuilder(
      listenable: Listenable.merge([repo, repo.cola, repo.cola.api.usoGuardado]),
      builder: (context, _) {
        final n = repo.cola.pendientes;
        // Lo que el servidor rechazó al subir queda a la vista hasta que se
        // cierra (QA-019: antes se borraba sin avisar).
        final rechazos = repo.cola.rechazos;
        Widget? aviso;
        if (rechazos.isNotEmpty && n == 0) {
          final cuantos = rechazos.length;
          aviso = _pill(
            context,
            key: const ValueKey('rechazos'),
            icono: Symbols.error_rounded,
            lineas: 3,
            texto: cuantos == 1
                ? 'Un cambio guardado sin conexión no se pudo subir: ${rechazos.first}'
                : '$cuantos cambios guardados sin conexión no se pudieron subir. El último: ${rechazos.last}',
            accion: TextButton(
              onPressed: repo.cola.cerrarRechazos,
              child: Text('Entendido', style: TextStyle(color: p.sobreSuave)),
            ),
          );
        }
        final sin = repo.sinConexion || repo.cola.sinConexion || repo.cola.api.usoGuardado.value;
        final texto = n > 0
            ? (sin ? 'Sin conexión · $n ${n == 1 ? 'cambio guardado' : 'cambios guardados'}' : 'Subiendo $n ${n == 1 ? 'cambio' : 'cambios'}…')
            : (sin ? 'Sin conexión · viendo lo último guardado' : null);
        aviso ??= texto == null
            ? null
            : _pill(
                context,
                key: ValueKey('aviso-$sin-${n > 0}'),
                icono: sin ? Symbols.cloud_off_rounded : Symbols.cloud_upload_rounded,
                texto: texto,
                alTocar: repo.cola.sincronizar,
                accion: n > 0 && sin
                    ? Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Text(
                          'Reintentar',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.sobreSuave),
                        ),
                      )
                    : null,
              );
        return AnimatedSize(
          duration: Movimiento.medio,
          curve: Movimiento.curva,
          alignment: Alignment.bottomCenter,
          child: AnimatedSwitcher(
            duration: Movimiento.medio,
            switchInCurve: Movimiento.curva,
            switchOutCurve: Movimiento.curvaSalida,
            transitionBuilder: (hijo, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(a),
                child: hijo,
              ),
            ),
            child: aviso ?? const SizedBox(key: ValueKey('nada'), width: double.infinity),
          ),
        );
      },
    );
  }
}

/// El mismo aviso de la franja de abajo («viendo lo último guardado») para las
/// pantallas que la tapan, como Reglas, que se abre por encima de la app
/// (Victor, 2026-12-11).
class AvisoGuardado extends StatelessWidget {
  const AvisoGuardado({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Material(
      color: p.suave,
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Icon(Symbols.cloud_off_rounded, size: 18, color: p.sobreSuave),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Sin conexión · viendo lo último guardado',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.sobreSuave),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
