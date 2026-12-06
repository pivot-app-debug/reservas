import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/config_liga.dart';
import '../core/esqueleto.dart';
import '../core/tema.dart';
import '../sesion/sesion.dart';
import 'crear_liga_widgets.dart';

/// Perfil de la liga (Victor, 2026-12-04, Bloque 4 de la hoja de ruta del
/// asistente): preguntas que prenden o apagan partes de Pivot. Se responden
/// al crear la liga (paso a paso) y se pueden rehacer en Ajustes de la liga ›
/// «Perfil de la liga». Cada respuesta va a lo que ya existe: `coachActivo`,
/// `finanzasActiva`, `personalPagaCuota` y la regla `pago_coaches`.
class PerfilLiga {
  bool? equipoTecnico;

  /// 'no' | 'porcentaje' | 'fijo'.
  String? pagoTecnico;
  int porcentaje = 25;
  final monto = TextEditingController();
  bool? finanzas;
  bool? personalPagaCuota;

  /// Qué falta responder (null = listo).
  String? falta() {
    if (equipoTecnico == null) return 'Elige si tienen equipo técnico.';
    if (equipoTecnico! && pagoTecnico == null) return 'Elige si se le paga al equipo técnico.';
    if (equipoTecnico! && pagoTecnico == 'fijo' && montoNumero == null) return 'Escribe cuánto se le paga por entrenamiento.';
    if (finanzas == null) return 'Elige si llevan las cuentas en Pivot.';
    if (personalPagaCuota == null) return 'Elige si el personal de liga paga cuota.';
    return null;
  }

  double? get montoNumero {
    final n = double.tryParse(monto.text.trim().replaceAll(',', '.'));
    return n == null || n <= 0 ? null : n;
  }

  Map<String, Object?> json() => {
    'equipoTecnico': equipoTecnico ?? true,
    'finanzas': finanzas ?? true,
    'personalPagaCuota': personalPagaCuota ?? false,
    if (equipoTecnico != false && pagoTecnico != null) 'pagoTecnico': {'modo': pagoTecnico, 'porcentaje': porcentaje, 'monto': montoNumero ?? 0},
  };

  /// Texto para el resumen.
  String resumen(String simbolo) {
    final tecnico = switch ((equipoTecnico, pagoTecnico)) {
      (false, _) => 'Sin equipo técnico.',
      (_, 'porcentaje') => 'Equipo técnico con el $porcentaje % de lo cobrado.',
      (_, 'fijo') => 'Equipo técnico con $simbolo ${monto.text.trim()} por entrenamiento.',
      _ => 'Equipo técnico sin pago.',
    };
    return [
      tecnico,
      finanzas == false ? 'Las cuentas se llevan fuera de Pivot.' : 'Cuentas de la liga en Pivot.',
      personalPagaCuota == true ? 'El personal de liga paga cuota.' : 'El personal de liga no paga cuota.',
    ].join('\n');
  }

  void dispose() => monto.dispose();
}

/// Las preguntas, para usar dentro de una lista (asistente o pantalla).
List<Widget> preguntasPerfilLiga(PerfilLiga x, {required String simbolo, required VoidCallback alCambiar}) {
  Widget op(IconData i, String t, String? d, bool elegida, VoidCallback f) => OpcionGrande(
    icono: i,
    titulo: t,
    detalle: d,
    elegida: elegida,
    alTocar: () {
      f();
      alCambiar();
    },
  );
  Widget abrir(bool v, List<Widget> hijos) => AnimatedSize(
    duration: duracionAsistente,
    curve: curvaAsistente,
    alignment: Alignment.topCenter,
    child: v ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos) : const SizedBox(width: double.infinity),
  );
  return [
    const PreguntaPaso('¿Tienen equipo técnico?', detalle: 'Entrenadores y bench que arman los entrenamientos y evalúan el progreso.'),
    op(
      Icons.sports_rounded,
      'Sí, tenemos equipo técnico',
      'Se activa Progreso: habilidades, pruebas y planes de entrenamiento.',
      x.equipoTecnico == true,
      () => x.equipoTecnico = true,
    ),
    op(Icons.do_not_disturb_on_outlined, 'No por ahora', 'Se puede activar después.', x.equipoTecnico == false, () => x.equipoTecnico = false),
    abrir(x.equipoTecnico == true, [
      const PreguntaPaso('¿Se le paga al equipo técnico por entrenar?'),
      op(Icons.volunteer_activism_outlined, 'No, es voluntario', null, x.pagoTecnico == 'no', () => x.pagoTecnico = 'no'),
      op(
        Icons.percent_rounded,
        'Un porcentaje de lo cobrado',
        'De las cuotas y clases de cada mes, repartido por entrenamiento dado.',
        x.pagoTecnico == 'porcentaje',
        () => x.pagoTecnico = 'porcentaje',
      ),
      abrir(x.pagoTecnico == 'porcentaje', [
        Contador(
          etiqueta: 'Porcentaje para el equipo técnico',
          valor: x.porcentaje,
          min: 5,
          max: 100,
          sufijo: ' %',
          alCambiar: (v) {
            x.porcentaje = v;
            alCambiar();
          },
        ),
      ]),
      op(
        Icons.payments_outlined,
        'Un monto fijo por entrenamiento',
        'Cada entrenador cobra lo mismo por cada entrenamiento que da.',
        x.pagoTecnico == 'fijo',
        () => x.pagoTecnico = 'fijo',
      ),
      abrir(x.pagoTecnico == 'fijo', [
        TextField(
          controller: x.monto,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => alCambiar(),
          decoration: InputDecoration(labelText: 'Monto por entrenamiento', prefixText: '$simbolo '),
        ),
        const SizedBox(height: 10),
      ]),
    ]),
    const PreguntaPaso('¿Llevan las cuentas de la liga en Pivot?', detalle: 'Ingresos, gastos, saldos y cierre del año.'),
    op(Icons.account_balance_wallet_outlined, 'Sí, en Pivot', 'Se activa Finanzas para los Pivots de esa área.', x.finanzas == true, () => x.finanzas = true),
    op(
      Icons.do_not_disturb_on_outlined,
      'No, las llevamos aparte',
      'Las cuotas y los pagos se registran igual.',
      x.finanzas == false,
      () => x.finanzas = false,
    ),
    const PreguntaPaso('¿El personal de liga paga cuota?', detalle: 'Quien solo es SO, NSO, equipo técnico u otro rol de personal, sin ningún rol de jugador.'),
    op(Icons.money_off_rounded, 'No paga', 'Lo más común: ayuda a la liga sin pagar.', x.personalPagaCuota == false, () => x.personalPagaCuota = false),
    op(Icons.payments_outlined, 'Sí, paga como todas las personas', null, x.personalPagaCuota == true, () => x.personalPagaCuota = true),
  ];
}

/// Ajustes de la liga › «Perfil de la liga»: las mismas preguntas, con las
/// respuestas de hoy, para rehacerlo cuando cambie algo.
class PerfilLigaScreen extends StatefulWidget {
  const PerfilLigaScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<PerfilLigaScreen> createState() => _PerfilLigaScreenState();
}

class _PerfilLigaScreenState extends State<PerfilLigaScreen> {
  final _x = PerfilLiga();
  Map<String, dynamic>? _regla;
  bool _cargando = true, _guardando = false;
  String? _error;

  Sesion get s => widget.sesion;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    final c = ConfigLiga.de(s);
    _x
      ..equipoTecnico = c.reglas['coachActivo'] != false
      ..finanzas = c.reglas['finanzasActiva'] != false
      ..personalPagaCuota = c.reglas['personalPagaCuota'] == true;
    try {
      final r = await s.api.post('adminPagoCoaches', {'adminToken': s.adminToken, 'accion': 'ver'});
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo cargar.'}');
      final regla = Map<String, dynamic>.from((r['regla'] as Map?) ?? const {});
      final liga = Map<String, dynamic>.from((regla['liga'] as Map?) ?? const {});
      _regla = regla;
      _x
        ..pagoTecnico = regla['activa'] == false ? 'no' : (liga['modo'] == 'fijo' ? 'fijo' : 'porcentaje')
        ..porcentaje = ((liga['porcentaje'] as num?) ?? 25).round().clamp(5, 100);
      final m = (liga['monto'] as num?) ?? 0;
      if (m > 0) _x.monto.text = m % 1 == 0 ? '${m.toInt()}' : '$m';
    } catch (e) {
      // Sin acceso a Finanzas: el pago no se muestra ni se cambia.
      _regla = null;
      _x.pagoTecnico ??= 'no';
    }
    if (mounted) setState(() => _cargando = false);
  }

  Future<void> _guardar() async {
    final f = _x.falta();
    if (f != null) return setState(() => _error = f);
    setState(() {
      _guardando = true;
      _error = null;
    });
    final m = ScaffoldMessenger.of(context);
    try {
      await ConfigLiga.de(s).guardarReglas({'coachActivo': _x.equipoTecnico, 'finanzasActiva': _x.finanzas, 'personalPagaCuota': _x.personalPagaCuota});
      final regla = _regla;
      if (regla != null) {
        final nueva = {
          ...regla,
          'activa': _x.equipoTecnico == true && _x.pagoTecnico != 'no',
          'liga': {
            ...((regla['liga'] as Map?) ?? const {}),
            'modo': _x.pagoTecnico == 'fijo' ? 'fijo' : 'porcentaje',
            'porcentaje': _x.porcentaje,
            'monto': _x.montoNumero ?? 0,
          },
        };
        final r = await s.api.post('adminPagoCoaches', {'adminToken': s.adminToken, 'accion': 'guardarRegla', 'regla': jsonEncode(nueva)});
        if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo guardar el pago al equipo técnico.'}');
      }
      m.showSnackBar(const SnackBar(content: Text('Perfil de la liga guardado.')));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final preguntas = preguntasPerfilLiga(_x, simbolo: ConfigLiga.de(s).moneda, alCambiar: () => setState(() => _error = null));
    return Scaffold(
      appBar: AppBar(title: const Text('Perfil de la liga')),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: duracionAsistente,
          child: _cargando
              ? const Esqueleto(arriba: 8)
              : ListView(
                  key: const ValueKey('l'),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    const BannerAyuda(
                      titulo: '¿Para qué sirve?',
                      texto: 'Tus respuestas prenden o apagan partes de Pivot. Puedes rehacerlo cuando cambie algo en tu liga.',
                    ),
                    // Sin acceso a Finanzas no se muestra la pregunta del pago.
                    for (final w in preguntas)
                      if (_regla != null || w is! AnimatedSize) w,
                    AnimatedSize(
                      duration: duracionAsistente,
                      child: _error == null
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                _error!,
                                style: TextStyle(color: p.marcaTexto, fontWeight: FontWeight.w600),
                              ),
                            ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      onPressed: _guardando ? null : _guardar,
                      child: _guardando
                          ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: p.sobreMarca))
                          : const Text('Guardar'),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
