import 'package:flutter/material.dart';

import 'editores_liga.dart' show repasarCambio;

import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/config_liga.dart';
import '../core/tema.dart';
import '../core/moneda.dart';
import 'recompensas_screen.dart' show textoRecompensa;
import '../core/movimiento.dart';
import '../core/grupo_conectado.dart';
import '../core/asistente.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/espacio_barra.dart';

/// Fecha límite de pago de la cuota (Victor, 2026-11-15): se elige el día
/// en un calendario (sin + y -), y el mes de ejemplo se arma con ese día:
/// el punto extra, los avisos y el recargo siguen la fecha límite, igual
/// que el servidor (`_diaPuntoExtra`). Sin fecha guardada, se usa el 15.
class VencimientoScreen extends StatefulWidget {
  const VencimientoScreen({super.key, required this.config});
  final ConfigLiga config;

  @override
  State<VencimientoScreen> createState() => _VencimientoScreenState();
}

class _VencimientoScreenState extends State<VencimientoScreen> {
  static const _porDefecto = 15; // igual que el servidor cuando no hay fecha guardada
  ConfigLiga get c => widget.config;
  late final bool _sinGuardar = c.cuotaVenceDia < 1 || c.cuotaVenceDia > 28;
  late int _dia = _sinGuardar ? _porDefecto : c.cuotaVenceDia;

  /// Sin días de margen: el recargo se aplica apenas pasa la fecha límite (Victor, 2026-12-05).
  static const _gracia = 0;
  late bool _conRecargo = c.cuotaRecargo > 0;
  // Recargo nuevo en porcentaje por defecto (Victor, 2026-11-16); el guardado se respeta.
  late bool _porcentaje = c.cuotaRecargo > 0 ? c.recargoPorcentaje : true, _mensual = c.recargoMensual;
  late final _recargo = TextEditingController(text: c.cuotaRecargo > 0 ? '${c.cuotaRecargo}' : '');
  bool _guardando = false;
  int _paso = 0;
  bool _adelante = true;

  @override
  void dispose() {
    _recargo.dispose();
    super.dispose();
  }

  num get _valor => num.tryParse(_recargo.text.replaceAll(',', '.')) ?? 0;
  String _plata(num v) => '${Moneda.s}${v % 1 == 0 ? v.toInt() : v.toStringAsFixed(2)}';
  bool get _recargoActivo => _conRecargo && _valor > 0 && (!_porcentaje || _valor <= 100);

  /// Qué recibe quien paga a tiempo, o null si las recompensas están apagadas.
  String? get _recompensa {
    final r = c.recompensaPago, t = textoRecompensa(r);
    return r['activa'] == false || t.isEmpty ? null : t;
  }

  /// Recargo de una vez, en texto ("10 % de la mensualidad ($3)" o "$5").
  String get _uno {
    if (!_porcentaje) return _plata(_valor);
    final m = c.precioMensual;
    return '${_valor % 1 == 0 ? _valor.toInt() : _valor} %${m != null && m > 0 ? ' de la mensualidad (${_plata(m * _valor / 100)})' : ' de la mensualidad'}';
  }

  bool get _cambio =>
      _sinGuardar ||
      _dia != c.cuotaVenceDia ||
      (_conRecargo ? _gracia : 0) != c.cuotaGraciaDias ||
      (_conRecargo ? _valor : 0) != c.cuotaRecargo ||
      (_conRecargo && (_porcentaje != c.recargoPorcentaje || _mensual != c.recargoMensual));

  /// Frases del repaso (sin flechas, con lo de antes).
  List<String> get _repaso {
    final l = <String>[];
    if (_dia != c.cuotaVenceDia) l.add('Desde hoy, la cuota vence el día $_dia de cada mes. Antes vencía el día ${c.cuotaVenceDia}.');
    final antes = c.cuotaRecargo;
    final ahora = _conRecargo ? _valor : 0;
    if (ahora != antes || (_conRecargo && _porcentaje != c.recargoPorcentaje)) {
      l.add(
        ahora == 0
            ? 'Desde hoy, pagar después del vencimiento ya no tiene recargo.'
            : 'Sin recargo hasta el día $_dia. Desde el día ${_dia + (_conRecargo ? _gracia : 0) + 1} se suma $_uno de recargo${antes == 0 ? '. Antes no había recargo.' : '.'}',
      );
    }
    if (l.isEmpty) l.add('Se ajustan los días de gracia o cómo se cobra el recargo.');
    return l;
  }

  Future<void> _guardar() async {
    if (!_sinGuardar) {
      final seguir = await repasarCambio(context, cambia: _repaso, efecto: 'Rige desde el próximo vencimiento. Lo que ya se pagó no cambia.');
      if (!seguir || !mounted) return;
    }
    setState(() => _guardando = true);
    final m = ScaffoldMessenger.of(context);
    try {
      await c.guardarReglas({
        'cuotaVenceDia': _dia,
        'cuotaGraciaDias': _conRecargo ? _gracia : 0,
        'cuotaRecargo': _conRecargo ? _valor : 0,
        'cuotaRecargoTipo': _porcentaje ? 'porcentaje' : 'fijo',
        'cuotaRecargoModo': _mensual ? 'mensual' : 'unico',
      });
      m.showSnackBar(const SnackBar(content: Text('Guardado. Rige desde ahora; los pagos y puntos anteriores no cambian.')));
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.')));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  List<Widget> _mes() {
    final n = _dia, inicioRecargo = n + _gracia + 1;
    final premio = _recompensa != null ? ' y recibir la recompensa' : '';
    return [
      if (n > 1) const _Paso(dia: '1', titulo: 'Recordatorio de cuota', texto: 'Se avisa a todas las personas que ya pueden pagar.'),
      if (n > 2) _Paso(dia: '${n - 1}', titulo: 'Último aviso', texto: 'Solo a quien todavía no pagó: mañana es la fecha límite.'),
      _Paso(
        dia: '$n',
        titulo: 'Fecha límite',
        texto: n == 1 ? 'Recordatorio y último día para pagar a tiempo$premio.' : 'Último día para pagar a tiempo$premio.',
        fuerte: true,
      ),
      if (n < 28) _Paso(dia: '${n + 1}', titulo: 'Aviso de cuota pendiente', texto: 'A quien todavía no pagó.'),
      if (_recargoActivo && inicioRecargo <= 31)
        _Paso(
          dia: '$inicioRecargo',
          titulo: 'Empieza el recargo',
          texto: 'Desde hoy, al pagar se suma $_uno${_mensual ? ', y otra vez cada mes que pase sin pagar' : ''}.',
        ),
    ];
  }

  /// Una sola tarjeta informativa arriba (Victor, 2026-12-11): lo que antes
  /// eran párrafos sueltos y la recomendación.
  Widget _ayuda(String? premio) => BannerAyuda(
    clave: 'reglas_fecha_limite_pago',
    titulo: '¿Cómo funciona la fecha límite de pago?',
    texto: 'Elige hasta qué día de cada mes se puede pagar la cuota a tiempo y, si quieres, un recargo para quien paga después.',
    pasos: [
      (Symbols.event_busy_rounded, 'El día va del 1 al 28 para que exista en todos los meses.'),
      (
        Symbols.notifications_rounded,
        'Los avisos siguen esa fecha: uno cuando ya se puede pagar, otro el último día y otro al día siguiente si falta el pago.',
      ),
      if (premio != null) (Symbols.emoji_events_rounded, 'Quien paga hasta ese día recibe $premio.'),
      (Symbols.payments_rounded, 'El recargo se suma a quien paga después de la fecha límite; cuenta el día en que envía el pago.'),
      (
        Symbols.lightbulb_rounded,
        'Recomendación: déjalo apagado. Los avisos${premio != null ? ' y la recompensa' : ''} ya motivan a pagar a tiempo. Actívalo solo si muchas personas pagan tarde varios meses seguidos, y avísalo al equipo antes.',
      ),
      (Symbols.history_rounded, 'Un cambio rige desde que lo guardas; los pagos y puntos anteriores no cambian.'),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final premio = _recompensa;
    final inicio = _dia + _gracia + 1;
    final ejemploRecargo = !_recargoActivo
        ? 'Sin recargo, pagar tarde no cuesta más${premio != null ? ': solo se pierde la recompensa por pagar a tiempo' : ''}.'
        : _mensual
        ? 'Si alguien paga la cuota de noviembre el $inicio de noviembre, se suma $_uno. Si la paga el $inicio de diciembre, se suma dos veces, y así cada mes. '
              'Cuenta el día en que la persona envía el pago.'
        : 'Desde el día $inicio, al pagar se ve "Mensualidad + $_uno de recargo", una sola vez aunque pase más tiempo. Cuenta el día en que la persona envía el pago.';
    final ultimo = _paso == 1;
    // Por pasos, con el marco de todos los asistentes (mockup «Asistente», Victor 2026-12-11).
    return Asistente(
      titulo: 'Fecha límite de pago',
      indice: _paso,
      total: 2,
      tituloPaso: ultimo ? 'Recargo' : 'Fecha límite',
      ayuda: ultimo
          ? null
          : premio != null
          ? 'Elige hasta qué día de cada mes se puede pagar la cuota a tiempo. Quien paga hasta ese día recibe $premio.'
          : 'Elige hasta qué día de cada mes se puede pagar la cuota a tiempo.',
      clavePaso: _paso,
      adelante: _adelante,
      alAtras: () => setState(() {
        _adelante = false;
        _paso = 0;
      }),
      textoBoton: ultimo ? 'Guardar' : 'Siguiente',
      ocupado: _guardando,
      alContinuar: !ultimo
          ? () => setState(() {
              _adelante = true;
              _paso = 1;
            })
          : _cambio && (!_conRecargo || _recargoActivo)
          ? _guardar
          : null,
      cuerpo: ListView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, aireAbajo(context)),
        children: ultimo
            ? [
                _ayuda(premio),
                const SizedBox(height: 4),
                _Tarjeta(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Cobrar recargo', style: TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: const Text('Se suma a la cuota de quien paga después de la fecha límite.'),
                        value: _conRecargo,
                        onChanged: (v) => setState(() => _conRecargo = v),
                      ),
                      AnimatedSize(
                        duration: Movimiento.medio,
                        curve: Movimiento.curva,
                        alignment: Alignment.topCenter,
                        child: !_conRecargo
                            ? const SizedBox(width: double.infinity)
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const SizedBox(height: 8),
                                  _Etiqueta('Cuánto'),
                                  GrupoConectado<bool>(
                                    showSelectedIcon: false,
                                    segments: const [
                                      ButtonSegment(value: true, label: Text('Porcentaje')),
                                      ButtonSegment(value: false, label: Text('Monto fijo')),
                                    ],
                                    selected: {_porcentaje},
                                    onSelectionChanged: (x) => setState(() => _porcentaje = x.first),
                                  ),
                                  const SizedBox(height: 10),
                                  TextField(
                                    controller: _recargo,
                                    onChanged: (_) => setState(() {}),
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                                    decoration: InputDecoration(
                                      labelText: _porcentaje ? 'Porcentaje de la mensualidad' : 'Monto del recargo',
                                      prefixText: _porcentaje ? null : '${Moneda.s} ',
                                      suffixText: _porcentaje ? '%' : null,
                                      errorText: _porcentaje && _valor > 100 ? 'Hasta 100 %' : null,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  _Etiqueta('Cuántas veces'),
                                  GrupoConectado<bool>(
                                    showSelectedIcon: false,
                                    segments: const [
                                      ButtonSegment(value: false, label: Text('Una sola vez')),
                                      ButtonSegment(value: true, label: Text('Cada mes de atraso')),
                                    ],
                                    selected: {_mensual},
                                    onSelectionChanged: (x) => setState(() => _mensual = x.first),
                                  ),
                                  // Qué significa cada opción, justo debajo (Victor, 2026-12-05).
                                  Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: AnimatedSwitcher(
                                      duration: Movimiento.medio,
                                      transitionBuilder: Movimiento.fundido,
                                      child: Text(
                                        _mensual
                                            ? 'El recargo se suma otra vez por cada mes que pasa sin pagar.'
                                            : 'El recargo se cobra una vez en cada pago atrasado. Si otro mes vuelve a pagar tarde, se cobra de nuevo.',
                                        key: ValueKey(_mensual),
                                        style: TextStyle(fontSize: 13, height: 1.35, color: context.pivot.textoSecundario),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                ],
                              ),
                      ),
                      _Ejemplo(ejemploRecargo),
                    ],
                  ),
                ),
              ]
            : [
                _ayuda(premio),
                const SizedBox(height: 4),
                if (premio == null) ...[
                  const SizedBox(height: 10),
                  const _Ejemplo('La recompensa por pagar a tiempo está apagada. Se enciende en Reglas, en Recompensas, Por pagar a tiempo.'),
                ],
                if (_sinGuardar) ...[
                  const SizedBox(height: 10),
                  _Ejemplo('Todavía no hay una fecha guardada: hoy se usa el día $_porDefecto. Guarda para dejarla fija.'),
                ],
                const SizedBox(height: 16),
                _Tarjeta(
                  child: _Calendario(dia: _dia, alElegir: (d) => setState(() => _dia = d)),
                ),
                const SizedBox(height: 12),
                _Tarjeta(
                  child: AnimatedSize(
                    duration: Movimiento.medio,
                    curve: Movimiento.curva,
                    alignment: Alignment.topCenter,
                    child: AnimatedSwitcher(
                      duration: Movimiento.corto,
                      child: Column(key: ValueKey('$_dia-$_gracia-$_recargoActivo-$_valor-$_porcentaje-$_mensual'), children: _mes()),
                    ),
                  ),
                ),
              ],
      ),
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.t);
  final String t;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      t,
      style: TextStyle(fontWeight: FontWeight.w700, color: context.pivot.texto),
    ),
  );
}

/// Días 1 a 28 en una grilla de 7 columnas, como un calendario. Se llega
/// hasta el 28 para que la fecha exista en todos los meses.
class _Calendario extends StatelessWidget {
  const _Calendario({required this.dia, required this.alElegir});
  final int dia;
  final ValueChanged<int> alElegir;
  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Column(
      children: [
        for (var fila = 0; fila < 4; fila++)
          Row(
            children: [
              for (var c = 1; c <= 7; c++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Builder(
                        builder: (_) {
                          final d = fila * 7 + c, sel = d == dia;
                          return Material(
                            color: sel ? p.marca : PivotExpresivo.secundaria(p),
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => alElegir(d),
                              child: Center(
                                child: AnimatedDefaultTextStyle(
                                  duration: Movimiento.corto,
                                  style: TextStyle(fontWeight: sel ? FontWeight.w900 : FontWeight.w600, color: sel ? p.sobreMarca : p.texto),
                                  child: Text('$d'),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 6),
      ],
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: context.pivot.tarjeta,
    borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
    child: Padding(padding: const EdgeInsets.all(14), child: child),
  );
}

class _Ejemplo extends StatelessWidget {
  const _Ejemplo(this.t);
  final String t;
  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return AnimatedSwitcher(
      duration: Movimiento.corto,
      child: Container(
        key: ValueKey(t),
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.contador)),
        child: Text(t, style: TextStyle(fontSize: 13, height: 1.4, color: p.textoSecundario)),
      ),
    );
  }
}

class _Paso extends StatelessWidget {
  const _Paso({required this.dia, required this.titulo, required this.texto, this.fuerte = false});
  final String dia, titulo, texto;
  final bool fuerte;
  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: fuerte ? p.marca : p.suave, shape: BoxShape.circle),
            child: Text(
              dia,
              style: TextStyle(fontWeight: FontWeight.w900, color: fuerte ? p.sobreMarca : p.sobreSuave),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                ),
                Text(texto, style: TextStyle(fontSize: 13, color: p.textoSecundario)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
