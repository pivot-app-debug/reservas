import 'dart:async';

import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'movimiento.dart';
import 'tema.dart';

/// Aviso pill de Pivot (Victor, 2026-12-16): un aviso corto arriba de todo,
/// en una pill con ícono y texto, que se reemplaza si llega otro y se va solo
/// a los dos segundos. Reemplaza a los SnackBar en el resto de la app.
class Avisos {
  Avisos(this.context);

  /// Pantalla desde la que se pidió el aviso: si ya se cerró, no se muestra
  /// (Victor, 2026-12-16).
  final BuildContext context;

  /// Muestra un aviso. [error] pinta el ícono y el texto en el rojo de error.
  void mostrar(String texto, {bool error = false, Duration? duracion}) {
    if (!context.mounted) return;
    mostrarToast(context, texto, error: error, duracion: duracion);
  }
}

/// Muestra el aviso pill arriba de todo (Victor, 2026-12-16).
void mostrarToast(BuildContext context, String texto, {bool error = false, Duration? duracion}) {
  if (!context.mounted) return;
  _ToastPill.mostrar(context, texto, error: error, duracion: duracion);
}

/// Quita el aviso pill que esté en pantalla (Victor, 2026-12-16).
void ocultarToast({bool inmediato = true}) => _ToastPill.ocultar(inmediato: inmediato);

/// Quita el aviso al cambiar de pantalla (Victor, 2026-12-16): así un aviso
/// de una pantalla no aparece en otra.
class ObservadorToast extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => ocultarToast();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => ocultarToast();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => ocultarToast();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) => ocultarToast();
}

/// Datos de un aviso en pantalla (Victor, 2026-12-16). El número cambia en
/// cada aviso para que el cambio se anime aunque el texto sea el mismo.
class _DatosToast {
  const _DatosToast(this.id, this.texto, {required this.error, required this.info, required this.duracion});
  final int id;
  final String texto;
  final bool error;
  final bool info;
  final Duration duracion;
}

/// Un solo aviso a la vez en toda la app (Victor, 2026-12-16), dibujado en la
/// capa de arriba para que no tape botones de abajo ni la barra de navegación
/// y para que el teclado abierto no lo mueva.
abstract final class _ToastPill {
  static OverlayEntry? _entrada;
  static OverlayState? _overlay;
  static final _aviso = ValueNotifier<_DatosToast?>(null);
  static int _secuencia = 0;

  static void mostrar(BuildContext context, String texto, {required bool error, Duration? duracion}) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    final esError = error || _pareceError(texto);
    final esInfo = !esError && _pareceInfo(texto);
    final datos = _DatosToast(++_secuencia, texto, error: esError, info: esInfo, duracion: duracion ?? const Duration(seconds: 2));
    if (_entrada != null && (!_entrada!.mounted || _overlay != overlay)) {
      if (_entrada!.mounted) _entrada!.remove();
      _entrada = null;
      _overlay = null;
    }
    if (_entrada == null) {
      _overlay = overlay;
      final entrada = OverlayEntry(builder: (_) => const _CapaToast());
      _entrada = entrada;
      // Se pone el dato antes de insertar para que la entrada nazca con su
      // animación de aparición (Victor, 2026-12-16).
      _aviso.value = datos;
      overlay.insert(entrada);
    } else {
      _aviso.value = datos;
    }
  }

  /// Avisos que se leen como error aunque el llamado no lo haya marcado
  /// (Victor, 2026-12-16).
  static bool _pareceError(String texto) {
    final t = texto.trimLeft();
    return t.startsWith('No se pudo') ||
        t.startsWith('No se pudieron') ||
        t.startsWith('No pudimos') ||
        t.startsWith('No encontramos') ||
        t.startsWith('No reconocimos') ||
        t.startsWith('Error');
  }

  /// Avisos que explican o piden algo, sin ser un error (Victor, 2026-12-16):
  /// usan el ícono de información en vez del check.
  static bool _pareceInfo(String texto) {
    final t = texto.trimLeft();
    return t.startsWith('No ') ||
        t.startsWith('Sin ') ||
        t.startsWith('Elige') ||
        t.startsWith('Indica') ||
        t.startsWith('Primero') ||
        t.startsWith('Ya ') ||
        t.startsWith('Solo ') ||
        t.startsWith('Tu ') ||
        t.startsWith('La ') ||
        t.startsWith('El ') ||
        t.startsWith('Este ') ||
        t.startsWith('Para ') ||
        t.startsWith('Todavía') ||
        t.startsWith('Nadie') ||
        t.startsWith('Leyendo') ||
        t.startsWith('Subiendo') ||
        t.startsWith('Tienes ') ||
        t.startsWith('Revisa') ||
        t.startsWith('Usa ') ||
        t.startsWith('Escribe ');
  }

  static void _quitarEntrada() {
    if (_aviso.value != null) return;
    final entrada = _entrada;
    _entrada = null;
    _overlay = null;
    if (entrada != null && entrada.mounted) entrada.remove();
  }

  static void ocultar({required bool inmediato}) {
    _aviso.value = null;
    if (inmediato) _quitarEntrada();
  }
}

/// Capa del aviso dentro del Overlay (Victor, 2026-12-16).
class _CapaToast extends StatefulWidget {
  const _CapaToast();

  @override
  State<_CapaToast> createState() => _CapaToastState();
}

class _CapaToastState extends State<_CapaToast> with SingleTickerProviderStateMixin {
  late final _control = AnimationController(vsync: this, duration: Movimiento.medio);
  late final _animacion = CurvedAnimation(parent: _control, curve: Movimiento.curva);
  Timer? _vida;

  @override
  void initState() {
    super.initState();
    _ToastPill._aviso.addListener(_alCambiar);
    _control.addStatusListener(_alTerminar);
    final datos = _ToastPill._aviso.value;
    if (datos != null) {
      _control.forward();
      _programarVida(datos);
    }
  }

  void _alCambiar() {
    final datos = _ToastPill._aviso.value;
    _vida?.cancel();
    if (datos != null) {
      _programarVida(datos);
      _control.forward();
    } else {
      _control.reverse();
    }
  }

  /// El tiempo de vida va con esta capa: si la pantalla se desmonta, se
  /// cancela junto con el aviso (Victor, 2026-12-16).
  void _programarVida(_DatosToast datos) {
    _vida?.cancel();
    _vida = Timer(datos.duracion, () {
      if (!mounted) return;
      final actual = _ToastPill._aviso.value;
      if (actual != null && actual.id == datos.id) _ToastPill.ocultar(inmediato: false);
    });
  }

  void _alTerminar(AnimationStatus estado) {
    if (estado == AnimationStatus.dismissed && _ToastPill._aviso.value == null) _ToastPill._quitarEntrada();
  }

  @override
  void dispose() {
    _vida?.cancel();
    _ToastPill._aviso.removeListener(_alCambiar);
    _control.removeStatusListener(_alTerminar);
    _control.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final arriba = MediaQuery.paddingOf(context).top + 8;
    return Positioned(
      top: arriba,
      left: 12,
      right: 12,
      child: IgnorePointer(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: FadeTransition(
              opacity: _animacion,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, -0.2), end: Offset.zero).animate(_animacion),
                child: ValueListenableBuilder<_DatosToast?>(
                  valueListenable: _ToastPill._aviso,
                  builder: (context, datos, _) => AnimatedSwitcher(
                    duration: Movimiento.medio,
                    switchInCurve: Movimiento.curva,
                    switchOutCurve: Movimiento.curvaSalida,
                    layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
                    child: datos == null ? const SizedBox(key: ValueKey('sin-aviso')) : _pill(p, datos),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Pill del aviso (Victor, 2026-12-16): el tono informativo de la casa,
  /// ícono de check, información o error y texto. El error usa el rojo de
  /// texto de la paleta para que se lea a simple vista.
  Widget _pill(PivotPaleta p, _DatosToast datos) {
    final color = datos.error ? p.marcaTexto : p.sobreSuave;
    final icono = datos.error ? Symbols.error_rounded : (datos.info ? Symbols.info_rounded : Symbols.check_circle_rounded);
    return Semantics(
      key: ValueKey(datos.id),
      liveRegion: true,
      label: datos.texto,
      child: Material(
        color: PivotExpresivo.informativa(p),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icono, size: 18, color: color),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  datos.texto,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
