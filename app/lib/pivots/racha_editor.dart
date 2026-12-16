import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/config_liga.dart';
import '../core/flotante.dart';
import '../core/movimiento.dart';
import '../core/selector_plazo.dart';
import '../core/tema.dart';
import '../core/espacio_barra.dart';
import '../core/vidrio.dart' show aireArriba;

/// Editor de la racha de asistencia como subsección (Victor, 2026-12-15):
/// interruptor para activarla o desactivarla; apagada se guarda `cada: 0`.
class RachaAsistenciaScreen extends StatefulWidget {
  const RachaAsistenciaScreen({super.key, required this.config, required this.cada, required this.puntos});
  final ConfigLiga config;
  final int cada, puntos;

  @override
  State<RachaAsistenciaScreen> createState() => _RachaAsistenciaScreenState();
}

class _RachaAsistenciaScreenState extends State<RachaAsistenciaScreen> {
  ConfigLiga get c => widget.config;
  late bool _activa = widget.cada > 0 && widget.puntos > 0;
  late int _cada = widget.cada > 0 ? widget.cada : 3;
  late int _puntos = widget.puntos > 0 ? widget.puntos : 2;
  bool _guardando = false;

  bool get _cambio => (_activa ? _cada : 0) != widget.cada || _puntos != widget.puntos;

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    final m = ScaffoldMessenger.of(context);
    try {
      await c.guardarReglas({
        'racha': {'cada': _activa ? _cada : 0, 'puntos': _puntos},
      });
      m.showSnackBar(const SnackBar(content: Text('Guardado. Rige desde hoy; los puntos ya ganados no cambian.')));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.')));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Widget _etiqueta(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      t,
      style: TextStyle(fontWeight: FontWeight.w700, color: context.pivot.texto),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Racha de asistencia', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
        children: [
          BannerAyuda(
            clave: 'reglas_racha_asistencia',
            titulo: '¿Cómo funciona la racha de asistencia?',
            texto: _activa
                ? 'Cada $_cada ${_cada == 1 ? 'asistencia seguida' : 'asistencias seguidas'} suman $_puntos ${_puntos == 1 ? 'punto extra' : 'puntos extra'}.'
                : 'La racha está desactivada: venir seguido no suma puntos extra.',
            pasos: [
              (Symbols.local_fire_department_rounded, 'Una falta vuelve a empezar la cuenta; un evento cancelado no la corta.'),
              (Symbols.history_rounded, 'Rige desde hoy; los puntos ya ganados no cambian.'),
            ],
          ),
          const SizedBox(height: 4),
          Material(
            color: p.tarjeta,
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Activar racha de asistencia', style: TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(_activa ? 'Activada' : 'Desactivada'),
                    value: _activa,
                    onChanged: (v) => setState(() => _activa = v),
                  ),
                  AnimatedSize(
                    duration: Movimiento.medio,
                    curve: Movimiento.curva,
                    alignment: Alignment.topCenter,
                    child: !_activa
                        ? const SizedBox(width: double.infinity)
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 8),
                              _etiqueta('Asistencias seguidas'),
                              SelectorNumero(
                                valor: _cada,
                                min: 2,
                                max: 20,
                                etiqueta: _cada == 1 ? 'asistencia seguida' : 'asistencias seguidas',
                                alCambiar: (v) => setState(() => _cada = v.toInt()),
                              ),
                              const SizedBox(height: 12),
                              _etiqueta('Puntos extra'),
                              SelectorNumero(
                                valor: _puntos,
                                min: 1,
                                max: 20,
                                etiqueta: _puntos == 1 ? 'punto extra' : 'puntos extra',
                                alCambiar: (v) => setState(() => _puntos = v.toInt()),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _cambio && !_guardando ? _guardar : null, child: Text(_guardando ? 'Guardando…' : 'Guardar')),
        ],
      ),
    );
  }
}
