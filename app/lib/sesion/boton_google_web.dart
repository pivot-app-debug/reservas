import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;
import 'package:web/web.dart' as dom;

/// Botón oficial de Google para la web (Flutter web no permite abrir el
/// selector desde un botón propio). (Victor, 2026-12-16)
/// [ancho]: el de los demás botones (Google admite de 200 a 400 px).
/// Se guarda uno por ancho (QA-008): devolver el mismo widget evita que
/// Flutter lo vuelva a armar en cada rebuild y parpadee mientras Google lo mide.
final _porAncho = <int, Widget>{};
bool _oculto = false;

Widget? botonGoogleWeb({double ancho = 300}) {
  _ocultarOficial();
  return _porAncho.putIfAbsent(ancho.clamp(200, 400).round(), () => _boton(ancho));
}

/// El botón oficial se dibuja invisible (sigue recibiendo el toque) porque
/// encima se muestra el mismo botón rojo que en Android. (Victor, 2026-12-16)
void _ocultarOficial() {
  if (_oculto) return;
  _oculto = true;
  final estilo = dom.HTMLStyleElement()..textContent = '[id^="sign_in_button_"] { opacity: 0 !important; }';
  dom.document.head?.append(estilo);
}

Widget _boton(double ancho) => SizedBox(
  height: 52,
  child: web.renderButton(
    configuration: web.GSIButtonConfiguration(
      type: web.GSIButtonType.standard,
      shape: web.GSIButtonShape.pill,
      size: web.GSIButtonSize.large,
      text: web.GSIButtonText.continueWith,
      minimumWidth: ancho.clamp(200, 400).toDouble(),
      locale: 'es',
    ),
  ),
);
