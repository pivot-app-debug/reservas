import 'package:flutter/material.dart';

import '../ajustes/componentes.dart' show SubAjustes;
import '../core/movimiento.dart';
import '../core/tema.dart';
import '../finanzas/pago_coaches_screen.dart' show PagoCoachesScreen;
import '../sesion/sesion.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Rendimiento de una persona del equipo técnico (Victor, 2026-12-06): en el
/// último año, cuánto evaluó, dio feedback, escribió notas y armó planes, mes
/// a mes, y a cuántos entrenamientos llegó a tiempo o tarde. Para Pivots de
/// Finanzas, un acceso a lo que cobró.
class EstadisticasCoach extends StatefulWidget {
  const EstadisticasCoach({super.key, required this.sesion, required this.username, this.anio, this.meses});
  final Sesion sesion;
  final String username;

  /// En Progreso (Victor, 18-12-2026): el año elegido y, si se mira por mes,
  /// los meses elegidos. Sin año, los últimos 12 meses.
  final int? anio;
  final Set<int>? meses;

  @override
  State<EstadisticasCoach> createState() => _EstadisticasCoachState();
}

class _EstadisticasCoachState extends State<EstadisticasCoach> {
  Map<String, dynamic>? _d;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void didUpdateWidget(EstadisticasCoach old) {
    super.didUpdateWidget(old);
    if (old.anio != widget.anio || old.username != widget.username) _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.sesion.api.post('estadisticasCoach', {'username': widget.username, 'adminToken': ?widget.sesion.adminToken, 'anio': ?widget.anio});
      if (mounted && r['exito'] != false) setState(() => _d = r);
    } catch (_) {}
  }

  static const _nombres = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final d = _d;
    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: d == null ? const SizedBox(width: double.infinity) : _contenido(context, p, d),
    );
  }

  Widget _contenido(BuildContext context, PivotPaleta p, Map<String, dynamic> d) {
    int n(Map m, String k) => (m[k] as num?)?.toInt() ?? 0;
    final elegidos = widget.meses;
    final meses = [
      for (final m in (d['porMes'] as List? ?? const []))
        if (elegidos == null || elegidos.contains(int.tryParse('${(m as Map)['mes']}'.split('-').last))) Map<String, dynamic>.from(m as Map),
    ];
    // El total del período elegido.
    final t = <String, dynamic>{
      for (final k in const ['evaluaciones', 'feedback', 'notas', 'planes', 'aTiempo', 'tarde', 'sinVenir', 'cancelados'])
        k: meses.fold<int>(0, (a, m) => a + n(m, k)),
    };
    final periodo = widget.anio == null ? 'en el último año' : (elegidos == null ? 'en ${widget.anio}' : 'en el período');
    final fueron = n(t, 'aTiempo') + n(t, 'tarde');
    final porc = fueron == 0 ? null : (n(t, 'aTiempo') * 100 / fueron).round();
    final actividad = [for (final m in meses) n(m, 'evaluaciones') + n(m, 'feedback') + n(m, 'notas') + n(m, 'planes')];
    final tope = actividad.fold<int>(1, (a, x) => x > a ? x : a);
    final (degradado, _) = PivotPaleta.seccion('entrenamientos', Theme.of(context).brightness);
    Widget dato(String valor, String texto) => Expanded(
      child: Column(
        children: [
          Text(
            valor,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: p.texto),
          ),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: p.textoSecundario),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text('RENDIMIENTO ${periodo.toUpperCase()}', style: PivotEstilos.tituloSeccion(p)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  dato('${n(t, 'evaluaciones')}', 'evaluaciones'),
                  dato('${n(t, 'feedback')}', 'feedback'),
                  dato('${n(t, 'notas')}', 'notas'),
                  dato('${n(t, 'planes')}', 'planes'),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Actividad por mes',
                style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 96,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (i, m) in meses.indexed)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: actividad[i] / tope),
                                duration: Movimiento.largo,
                                curve: Movimiento.curva,
                                builder: (_, v, _) => Container(
                                  height: 4 + 64 * v,
                                  decoration: BoxDecoration(
                                    gradient: actividad[i] == 0 ? null : degradado,
                                    color: actividad[i] == 0 ? p.suave : null,
                                    borderRadius: BorderRadius.circular(PivotRadios.chip / 2),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(_nombres[(int.tryParse('${m['mes']}'.split('-').last) ?? 1) - 1], style: TextStyle(fontSize: 10, color: p.textoSecundario)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Puntualidad',
                style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
              ),
              const SizedBox(height: 4),
              Text(
                porc == null
                    ? 'Todavía no hay entrenamientos con su asistencia.'
                    : 'Llegó a tiempo a ${n(t, 'aTiempo')} de $fueron entrenamientos ($porc %). Tarde: ${n(t, 'tarde')}.',
                style: TextStyle(height: 1.4, color: p.textoSecundario),
              ),
              if (porc != null) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(PivotRadios.chip),
                  child: LinearProgressIndicator(value: porc / 100, minHeight: 8, backgroundColor: PivotExpresivo.secundaria(p), color: p.marca),
                ),
              ],
              if (n(t, 'cancelados') > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    n(t, 'cancelados') == 1 ? 'Se canceló 1 entrenamiento $periodo.' : 'Se cancelaron ${n(t, 'cancelados')} entrenamientos $periodo.',
                    style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                  ),
                ),
            ],
          ),
        ),
        if (widget.sesion.tieneArea('finanzas'))
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: OutlinedButton.icon(
              onPressed: () => SubAjustes.abrir<void>(context, PagoCoachesScreen(sesion: widget.sesion)),
              icon: const Icon(Symbols.payments_rounded),
              label: const Text('Lo que cobra y se le debe'),
            ),
          ),
      ],
    );
  }
}
