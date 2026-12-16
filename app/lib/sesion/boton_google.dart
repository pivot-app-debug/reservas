import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/asistente.dart' show EstiloBoton;
import '../core/iconos_marca.dart';
import '../core/movimiento.dart';
import '../core/tema.dart';
import 'boton_google_otro.dart' if (dart.library.js_interop) 'boton_google_web.dart' as capa;

/// Botón «Continuar con Google»: el mismo en toda la app, en Android y en web.
/// En Android abre el selector nativo con [alTocar]. En la web, Google solo
/// deja elegir cuenta desde su botón oficial, así que ese botón va montado
/// invisible encima del rojo: se ve igual que en Android y el toque lo recibe
/// Google. (Victor, 2026-12-16)
class BotonGoogle extends StatelessWidget {
  const BotonGoogle({super.key, this.alTocar, this.cargando = false, this.webListo = true});

  /// Inicio de sesión con Google fuera de la web. (Victor, 2026-12-16)
  final VoidCallback? alTocar;

  /// Muestra el indicador de carga y no deja tocar: inicio en curso o, en la
  /// web, esperando a que Google esté listo. (Victor, 2026-12-16)
  final bool cargando;

  /// En la web: si Google ya está listo, monta su botón oficial. Antes de eso
  /// solo se muestra el indicador, sin el texto que el paquete dibuja mientras
  /// carga. (Victor, 2026-12-16)
  final bool webListo;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return LayoutBuilder(
      builder: (context, c) {
        final oficial = webListo ? capa.botonGoogleWeb(ancho: c.maxWidth) : null;
        return SizedBox(
          height: 56,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // En la web el toque tiene que llegar al botón oficial que va
              // encima; sin esto, el rojo lo taparía. (Victor, 2026-12-16)
              IgnorePointer(
                ignoring: kIsWeb || cargando,
                child: AnimatedOpacity(
                  opacity: cargando ? 0 : 1,
                  duration: Movimiento.medio,
                  child: FilledButton.icon(
                    style: EstiloBoton.principal,
                    onPressed: cargando ? null : (kIsWeb ? () {} : alTocar),
                    icon: Icon(IconosMarca.google, size: 18),
                    label: const Text('Continuar con Google'),
                  ),
                ),
              ),
              if (oficial != null) IgnorePointer(ignoring: cargando, child: oficial),
              Center(
                child: IgnorePointer(
                  child: AnimatedSwitcher(
                    duration: Movimiento.medio,
                    transitionBuilder: Movimiento.fundido,
                    child: cargando
                        ? SizedBox(
                            key: const ValueKey('cargando-google'),
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.5, color: p.sobreMarca),
                          )
                        : const SizedBox.shrink(key: ValueKey('google-listo')),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
