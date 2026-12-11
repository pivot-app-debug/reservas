import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'dialogo.dart';
import 'tema.dart';
import 'movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Banner de explicación arriba de cada sección (Victor, 2026-11-20): qué es,
/// cómo funciona y, si hace falta, un botón para empezar. Se puede colapsar
/// tocando el título y siempre empieza cerrado.
class BannerAyuda extends StatefulWidget {
  const BannerAyuda({super.key, required this.titulo, required this.texto, this.pasos = const [], this.boton, this.clave, this.margenAbajo = 14});
  final String titulo;
  final String texto;
  final List<(IconData, String)> pasos;

  /// Aire de abajo. Se baja cuando lo que sigue ya trae el suyo y el hueco
  /// queda grande, como en Novedades (Victor, 2026-12-11: 12 px como Tareas).
  final double margenAbajo;

  /// Botón opcional al final (ej. "Pagar o reservar").
  final Widget? boton;

  /// Identificador del banner. Si se provee, se recuerda si quedó abierto y
  /// se puede ocultar permanentemente (restaurar desde Mi perfil › Cuenta y acceso).
  final String? clave;

  @override
  State<BannerAyuda> createState() => _BannerAyudaState();
}

class _BannerAyudaState extends State<BannerAyuda> {
  // Siempre empieza cerrado (Victor, 2026-11-20), aunque antes lo hayas abierto.
  bool _abierto = false;

  void _alternar() => setState(() => _abierto = !_abierto);

  /// Oculta la tarjeta sin salir de la pantalla, avisando antes dónde se
  /// vuelve a mostrar (Victor, 2026-12-09).
  Future<void> _ocultar() async {
    final si = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('¿Ocultar esta tarjeta?'),
        content: const Text('Deja de aparecer. Si después la quieres de vuelta, ve a Mi perfil, Cuenta y acceso, y toca Restablecer tarjetas informativas.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Ocultar')),
        ],
      ),
    );
    if (si != true || !mounted) return;
    TarjetasOcultas.instancia.ocultar(widget.clave!);
  }

  @override
  void initState() {
    super.initState();
    TarjetasOcultas.instancia.cargar();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: TarjetasOcultas.instancia,
    builder: (context, _) {
      final oculta = widget.clave != null && TarjetasOcultas.instancia.oculta(widget.clave!);
      // Se va plegándose, sin corte (y no aparece un instante antes de saber
      // si estaba oculta: `oculta` es true hasta cargar).
      return AnimatedSize(
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: Movimiento.medio,
          transitionBuilder: Movimiento.plegable,
          child: oculta ? const SizedBox(key: ValueKey('oculta'), width: double.infinity) : KeyedSubtree(key: const ValueKey('ve'), child: _tarjeta(context)),
        ),
      );
    },
  );

  Widget _tarjeta(BuildContext context) {
    final p = context.pivot;
    return Container(
      margin: EdgeInsets.only(bottom: widget.margenAbajo),
      decoration: BoxDecoration(color: PivotExpresivo.informativa(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            onTap: _alternar,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
              child: Row(
                children: [
                  Icon(Symbols.info_rounded, size: 20, color: p.sobreSuave),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.titulo,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.sobreSuave),
                    ),
                  ),
                  if (widget.clave != null)
                    IconButton(
                      tooltip: 'Ocultar',
                      icon: const Icon(Symbols.visibility_off_rounded, size: 20),
                      onPressed: _ocultar,
                      color: p.sobreSuave.withValues(alpha: 0.6),
                    ),
                  AnimatedRotation(
                    turns: _abierto ? 0.5 : 0,
                    duration: Movimiento.corto,
                    child: Icon(Symbols.expand_more_rounded, color: p.sobreSuave),
                  ),
                ],
              ),
            ),
          ),
          // Al cerrar, el texto se va con fundido y plegándose, no de golpe
          // (Victor, 2026-12-11). Es el mismo movimiento de SeccionDesplegable.
          AnimatedSwitcher(
            duration: Movimiento.medio,
            switchInCurve: Movimiento.curva,
            switchOutCurve: Movimiento.curvaSalida,
            transitionBuilder: Movimiento.plegable,
            layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
            child: !_abierto
                ? const SizedBox(key: ValueKey('cerrada'), width: double.infinity)
                : Padding(
                    key: const ValueKey('abierta'),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.texto, style: TextStyle(height: 1.35, color: p.sobreSuave)),
                        for (final (i, t) in widget.pasos)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(i, size: 18, color: p.sobreSuave),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(t, style: TextStyle(height: 1.35, color: p.sobreSuave)),
                                ),
                              ],
                            ),
                          ),
                        if (widget.boton != null) ...[const SizedBox(height: 14), SizedBox(width: double.infinity, child: widget.boton)],
                        if (widget.clave != null) ...[
                          const SizedBox(height: 14),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _ocultar,
                              icon: const Icon(Symbols.visibility_off_rounded, size: 18),
                              label: const Text('Ocultar tarjeta informativa'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Tarjetas informativas ocultas (Victor, 2026-12-11: volvían a aparecer).
/// Antes se guardaban pero nunca se leían al abrir la pantalla. Ahora se
/// leen al empezar (hasta entonces no se muestra ninguna con clave), se
/// guardan en el teléfono y en la cuenta (acción `tarjetasOcultas`), así
/// duran aunque cambies de teléfono.
class TarjetasOcultas extends ChangeNotifier {
  TarjetasOcultas._();
  static final instancia = TarjetasOcultas._();

  static const clavePrefs = 'banners_ocultos';

  /// La pone `main.dart` (la misma de la sesión).
  Api? api;

  final Set<String> _claves = {};
  bool _listo = false;
  Future<void>? _cargando;
  String? _sincronizadoCon;

  bool oculta(String clave) => !_listo || _claves.contains(clave);

  /// Como recién abierta la app (para los tests).
  @visibleForTesting
  void reiniciar() {
    _claves.clear();
    _listo = false;
    _cargando = null;
    _sincronizadoCon = null;
  }

  Future<void> cargar() {
    final c = _cargando ??= () async {
      try {
        final pr = await SharedPreferences.getInstance();
        _claves.addAll(pr.getStringList(clavePrefs) ?? const <String>[]);
      } catch (_) {}
      _listo = true;
      notifyListeners();
    }();
    _sincronizar();
    return c;
  }

  /// Una vez por sesión: trae las del servidor; si el servidor no tiene
  /// ninguna y el teléfono sí (las de antes de este cambio), las sube.
  Future<void> _sincronizar() async {
    final a = api, t = a?.token;
    if (a == null || t == null || _sincronizadoCon == t) return;
    _sincronizadoCon = t;
    try {
      await _cargando;
      final r = await a.post('tarjetasOcultas');
      final lista = (r['lista'] as List? ?? const []).map((e) => '$e').toSet();
      if (lista.isEmpty && _claves.isNotEmpty) {
        await a.post('tarjetasOcultas', {'lista': jsonEncode(_claves.toList())});
      } else if (!setEquals(lista, _claves)) {
        _claves
          ..clear()
          ..addAll(lista);
        await _guardarLocal();
        notifyListeners();
      }
    } catch (_) {
      _sincronizadoCon = null;
    }
  }

  Future<void> _guardarLocal() async {
    try {
      final pr = await SharedPreferences.getInstance();
      await pr.setStringList(clavePrefs, _claves.toList());
    } catch (_) {}
  }

  Future<void> _subir() async {
    try {
      await api?.post('tarjetasOcultas', {'lista': jsonEncode(_claves.toList())});
    } catch (_) {}
  }

  Future<void> ocultar(String clave) async {
    _claves.add(clave);
    _listo = true;
    notifyListeners();
    await _guardarLocal();
    await _subir();
  }

  /// Mi perfil, Cuenta y acceso: Restablecer tarjetas informativas.
  Future<void> restablecer() async {
    _claves.clear();
    notifyListeners();
    await _guardarLocal();
    await _subir();
  }
}
