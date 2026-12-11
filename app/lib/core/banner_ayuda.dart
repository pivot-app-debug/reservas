import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tema.dart';
import 'movimiento.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Banner de explicación arriba de cada sección (Victor, 2026-11-20): qué es,
/// cómo funciona y, si hace falta, un botón para empezar. Se puede colapsar
/// tocando el título y siempre empieza cerrado.
class BannerAyuda extends StatefulWidget {
  const BannerAyuda({super.key, required this.titulo, required this.texto, this.pasos = const [], this.boton, this.clave});
  final String titulo;
  final String texto;
  final List<(IconData, String)> pasos;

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
  bool _oculto = false;

  static const _claveOcultas = 'banners_ocultos';
  final Set<String> _ocultas = {};

  void _alternar() => setState(() => _abierto = !_abierto);

  Future<void> _leerOcultas() async {
    if (widget.clave == null) return;
    try {
      final pr = await SharedPreferences.getInstance();
      final lista = pr.getStringList(_claveOcultas) ?? const <String>[];
      if (mounted) setState(() => _ocultas.addAll(lista));
    } catch (_) {}
  }

  Future<void> _guardarOcultas() async {
    if (widget.clave == null) return;
    try {
      final pr = await SharedPreferences.getInstance();
      await pr.setStringList(_claveOcultas, _ocultas.toList());
    } catch (_) {}
  }

  /// Oculta la tarjeta sin salir de la pantalla, avisando antes dónde se
  /// vuelve a mostrar (Victor, 2026-12-09).
  Future<void> _ocultar() async {
    final si = await showDialog<bool>(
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
    setState(() => _oculto = true);
    _ocultas.add(widget.clave!);
    _guardarOcultas();
  }

  @override
  void initState() {
    super.initState();
    _leerOcultas();
  }

  @override
  Widget build(BuildContext context) {
    if (_oculto) return const SizedBox(width: double.infinity);
    final p = context.pivot;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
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
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: !_abierto
                ? const SizedBox(width: double.infinity)
                : Padding(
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
