import 'package:flutter/material.dart';

import '../eventos/eventos_repo.dart';
import 'tema.dart';
import 'movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Franja sobre la barra de navegación cuando no hay señal o quedan cambios
/// guardados en el teléfono por subir. Aparece y se va deslizándose.
class AvisoSinConexion extends StatelessWidget {
  const AvisoSinConexion({super.key, required this.repo});
  final EventosRepo repo;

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
          aviso = Material(
            key: const ValueKey('rechazos'),
            color: p.suave,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
              child: Row(
                children: [
                  Icon(Symbols.error_rounded, size: 18, color: p.sobreSuave),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      cuantos == 1
                          ? 'Un cambio guardado sin conexión no se pudo subir: ${rechazos.first}'
                          : '$cuantos cambios guardados sin conexión no se pudieron subir. El último: ${rechazos.last}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.sobreSuave),
                    ),
                  ),
                  TextButton(
                    onPressed: repo.cola.cerrarRechazos,
                    child: Text('Entendido', style: TextStyle(color: p.sobreSuave)),
                  ),
                ],
              ),
            ),
          );
        }
        final sin = repo.sinConexion || repo.cola.sinConexion || repo.cola.api.usoGuardado.value;
        final texto = n > 0
            ? (sin ? 'Sin conexión · $n ${n == 1 ? 'cambio guardado' : 'cambios guardados'} en el teléfono' : 'Subiendo $n ${n == 1 ? 'cambio' : 'cambios'}…')
            : (sin ? 'Sin conexión · viendo lo último guardado' : null);
        return AnimatedSize(
          duration: Movimiento.medio,
          curve: Movimiento.curva,
          alignment: Alignment.bottomCenter,
          child:
              aviso ??
              (texto == null
                  ? const SizedBox(width: double.infinity)
                  : Material(
                      color: p.suave,
                      child: InkWell(
                        onTap: repo.cola.sincronizar,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: Row(
                            children: [
                              Icon(sin ? Symbols.cloud_off_rounded : Symbols.cloud_upload_rounded, size: 18, color: p.sobreSuave),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  texto,
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.sobreSuave),
                                ),
                              ),
                              if (n > 0 && sin)
                                Text(
                                  'Reintentar',
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.sobreSuave),
                                ),
                            ],
                          ),
                        ),
                      ),
                    )),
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
