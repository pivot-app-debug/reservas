import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../ajustes/componentes.dart' show SubAjustes;
import '../core/api.dart';
import '../core/dialogo.dart';
import '../core/esqueleto.dart';
import '../core/espacio_barra.dart';
import '../core/fechas.dart';
import '../core/flotante.dart';
import '../core/hoja_vidrio.dart';
import '../core/movimiento.dart';
import '../core/tema.dart';
import '../core/toast.dart';
import '../core/vidrio.dart';
import '../sesion/sesion.dart';

const _mesesNombre = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

String _plata(num n) => '\$${n.toStringAsFixed(2).replaceFirst(RegExp(r'\.00$'), '')}';

String _fechaCorta(String f) {
  final d = DateTime.tryParse(f);
  if (d == null) return f;
  return '${d.day} de ${_mesesNombre[d.month - 1]}';
}

/// Tus ingresos (Victor, 18-12-2026): tarjeta de vista previa en Progreso,
/// Resumen, solo para quien cobra como equipo técnico.
class TusIngresosTarjeta extends StatefulWidget {
  const TusIngresosTarjeta({super.key, required this.sesion});
  final Sesion sesion;

  static Map<String, dynamic>? _ultimo;
  static String? _de;
  static Future<Map<String, dynamic>?>? _enCurso;

  /// Pide Tus ingresos (Victor, 18-12-2026): el Resumen lo pide junto con la
  /// ficha y espera a ambos, para que la tarjeta no aparezca después.
  static Future<Map<String, dynamic>?> precargar(Sesion s, {bool nueva = false}) {
    if (_de != s.nombre) {
      _ultimo = null;
      _enCurso = null;
      _de = s.nombre;
    }
    final actual = _enCurso;
    if (actual != null && !nueva) return actual;
    if (actual != null && _ultimo == null) return actual;
    final f = () async {
      try {
        final r = await s.api.get('getMisIngresos', {});
        if (r['exito'] == false) return null;
        return _ultimo = Map<String, dynamic>.from(r);
      } catch (_) {
        return null;
      }
    }();
    _enCurso = f;
    f.whenComplete(() {
      if (identical(_enCurso, f)) _enCurso = null;
    });
    return f;
  }

  @override
  State<TusIngresosTarjeta> createState() => _TusIngresosTarjetaState();
}

class _TusIngresosTarjetaState extends State<TusIngresosTarjeta> {
  // Lo precargado junto con el Resumen: así aparece con el resto.
  late Map<String, dynamic>? _d = TusIngresosTarjeta._de == widget.sesion.nombre ? TusIngresosTarjeta._ultimo : null;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final r = await TusIngresosTarjeta.precargar(widget.sesion, nueva: true);
    if (mounted && r != null) setState(() => _d = r);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final d = _d;
    final meses = [for (final m in (d?['meses'] as List? ?? const [])) Map<String, dynamic>.from(m as Map)];
    final mio = meses.isEmpty ? null : meses.last;
    // Solo si la liga paga al equipo técnico y la persona ganó algo este año.
    final visible = d != null && d['activa'] == true && ((d['total'] as num? ?? 0) > 0 || (d['seLeDebe'] as num? ?? 0) > 0);
    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: !visible
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Material(
                color: p.tarjeta,
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () async {
                    await SubAjustes.abrir<void>(context, TusIngresosScreen(sesion: widget.sesion));
                    _cargar();
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Symbols.payments_rounded, color: p.marcaTexto),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Tus ingresos',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                              ),
                            ),
                            Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _numero(p, _plata(mio?['monto'] as num? ?? 0), 'Este mes'),
                            _numero(p, _plata(d['total'] as num? ?? 0), 'En el año'),
                            _numero(p, _plata(d['seLeDebe'] as num? ?? 0), 'Se te debe', resalto: (d['seLeDebe'] as num? ?? 0) > 0),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _numero(PivotPaleta p, String valor, String texto, {bool resalto = false}) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          valor,
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: resalto ? p.marcaTexto : p.texto),
        ),
        Text(texto, style: TextStyle(fontSize: 12, color: p.textoSecundario)),
      ],
    ),
  );
}

/// El detalle: por año, cada mes con sus clases y lo que dejó cada una, lo
/// que se te debe, los pagos recibidos y el pedido de pago.
class TusIngresosScreen extends StatefulWidget {
  const TusIngresosScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<TusIngresosScreen> createState() => _TusIngresosScreenState();
}

class _TusIngresosScreenState extends State<TusIngresosScreen> {
  Map<String, dynamic>? _d;
  String? _error;
  // Periodo en meses, elegido con el calendario de la barra (Victor,
  // 18-12-2026). Arranca en el año en curso.
  late DateTime _desde = DateTime(DateTime.now().year, 1);
  late DateTime _hasta = DateTime(DateTime.now().year, 12);

  String _mesIso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

  /// «2026», «Diciembre 2026» o «Enero 2026 a Marzo 2026».
  String get _periodo {
    if (_desde.month == 1 && _hasta.month == 12 && _desde.year == _hasta.year) return '${_desde.year}';
    if (_desde == _hasta) return Fechas.mesAnio(_desde);
    return '${Fechas.mesAnio(_desde)} a ${Fechas.mesAnio(_hasta)}';
  }

  bool _ocupado = false;
  final _abiertos = <String>{};

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.sesion.api.get('getMisIngresos', {'desde': _mesIso(_desde), 'hasta': _mesIso(_hasta)});
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo cargar.'}');
      if (mounted) setState(() => _d = Map<String, dynamic>.from(r));
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.');
    }
  }

  Future<String?> _pedirNota(String titulo, String accion, {String ayuda = ''}) async {
    final c = TextEditingController();
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(titulo),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (ayuda.isNotEmpty) ...[Text(ayuda), const SizedBox(height: 12)],
            TextField(
              controller: c,
              maxLength: 500,
              maxLines: 3,
              minLines: 1,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nota para el Pivot (opcional)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(accion)),
        ],
      ),
    );
    final t = c.text.trim();
    Future.delayed(const Duration(milliseconds: 400), c.dispose);
    return ok == true ? t : null;
  }

  Future<void> _hacer(String accion, Map<String, Object?> datos, String listo) async {
    setState(() => _ocupado = true);
    try {
      final r = await widget.sesion.api.post(accion, datos);
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo completar.'}');
      if (mounted) Avisos(context).mostrar(listo);
      await _cargar();
    } catch (e) {
      if (mounted) Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo completar. Revisa tu conexión.', error: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final d = _d;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Tus ingresos'),
        actions: [IconButton(tooltip: 'Elegir periodo', onPressed: _ocupado ? null : _elegirPeriodo, icon: const Icon(Symbols.calendar_month_rounded))],
      ),
      body: AnimatedSwitcher(
        duration: Movimiento.medio,
        transitionBuilder: Movimiento.fundido,
        child: d == null
            ? (_error != null
                  ? Center(key: const ValueKey('e'), child: Text(_error!))
                  : Esqueleto(key: const ValueKey('c'), forma: FormaEsqueleto.tarjetas, arriba: aireArriba(context)))
            : ListView(key: ValueKey('l-$_periodo'), padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)), children: _contenido(p, d)),
      ),
    );
  }

  List<Widget> _contenido(PivotPaleta p, Map<String, dynamic> d) {
    if (d['activa'] != true) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Text(
            'Tu liga no tiene pago al equipo técnico.',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textoSecundario),
          ),
        ),
      ];
    }
    final meses = [for (final m in (d['meses'] as List? ?? const [])) Map<String, dynamic>.from(m as Map)].reversed.toList();
    final debe = (d['seLeDebe'] as num? ?? 0);
    final sols = [for (final x in (d['solicitudes'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    final abierta = sols.where((x) => const {'pendiente', 'pagado', 'no_llego'}.contains(x['estado'])).firstOrNull;
    final pagos = [for (final x in (d['pagos'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    final tarde = ((d['tarde'] as num? ?? 0.5) * 100).round();
    final secundario = TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario);
    return [
      // Se te debe y el pedido de pago
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Se te debe', style: secundario),
            Text(
              _plata(debe),
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: debe > 0 ? p.marcaTexto : p.texto),
            ),
            Text('En $_periodo ganaste ${_plata(d['total'] as num? ?? 0)}.', style: secundario),
            const SizedBox(height: 12),
            if (abierta == null)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: debe <= 0 || _ocupado
                      ? null
                      : () async {
                          final nota = await _pedirNota(
                            'Solicitar pago',
                            'Solicitar',
                            ayuda: 'Se le avisa a un Pivot de Finanzas para que te pague ${_plata(debe)}.',
                          );
                          if (nota == null) return;
                          await _hacer('solicitarPagoCoach', {'nota': nota}, 'Pedido enviado');
                        },
                  icon: const Icon(Symbols.request_quote_rounded),
                  label: const Text('Solicitar pago'),
                ),
              )
            else
              _pedido(p, abierta),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text('POR MES', style: PivotEstilos.tituloSeccion(p)),
      ),
      for (final m in meses) _mes(p, m, tarde),
      if (pagos.isNotEmpty) ...[
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
          child: Text('PAGOS RECIBIDOS', style: PivotEstilos.tituloSeccion(p)),
        ),
        Container(
          decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
          child: Column(
            children: [
              for (final x in pagos)
                ListTile(
                  leading: Icon(Symbols.check_circle_rounded, color: p.marcaTexto),
                  title: Text(_plata(x['monto'] as num? ?? 0), style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(_fechaCorta('${x['fecha']}')),
                ),
            ],
          ),
        ),
      ],
    ];
  }

  void _usar(DateTime desde, DateTime hasta) {
    if (hasta.isBefore(desde)) (desde, hasta) = (hasta, desde);
    setState(() {
      _desde = DateTime(desde.year, desde.month);
      _hasta = DateTime(hasta.year, hasta.month);
      _d = null;
      _error = null;
    });
    _cargar();
  }

  Future<DateTime?> _unMes(String titulo, DateTime inicial) =>
      elegirFecha(context: context, initialDate: inicial, firstDate: DateTime(2024), lastDate: DateTime.now(), helpText: titulo);

  /// Calendario de la barra: año, mes o desde y hasta (Victor, 18-12-2026).
  Future<void> _elegirPeriodo() async {
    final hoy = DateTime.now();
    final op = await abrirHoja<String>(
      context,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('¿Qué periodo quieres ver?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            ),
            for (final (clave, icono, texto) in [
              ('esteMes', Symbols.today_rounded, 'Este mes'),
              ('esteAnio', Symbols.calendar_month_rounded, 'Este año (${hoy.year})'),
              ('anioPasado', Symbols.history_rounded, 'Año pasado (${hoy.year - 1})'),
              ('mes', Symbols.event_rounded, 'Un mes'),
              ('rango', Symbols.date_range_rounded, 'Desde y hasta'),
            ])
              ListTile(leading: Icon(icono), title: Text(texto), onTap: () => Navigator.of(h).pop(clave)),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || op == null) return;
    switch (op) {
      case 'esteMes':
        _usar(hoy, hoy);
      case 'esteAnio':
        _usar(DateTime(hoy.year, 1), DateTime(hoy.year, 12));
      case 'anioPasado':
        _usar(DateTime(hoy.year - 1, 1), DateTime(hoy.year - 1, 12));
      case 'mes':
        final m = await _unMes('Elige el mes', _hasta.isAfter(hoy) ? hoy : _hasta);
        if (m != null) _usar(m, m);
      case 'rango':
        final a = await _unMes('Desde', _desde);
        if (a == null || !mounted) return;
        final b = await _unMes('Hasta', _hasta.isAfter(hoy) ? hoy : _hasta);
        if (b != null) _usar(a, b);
    }
  }

  Widget _pedido(PivotPaleta p, Map<String, dynamic> s) {
    final monto = _plata(s['monto'] as num? ?? 0);
    final estado = '${s['estado']}';
    final secundario = TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario);
    final notas = [for (final n in (s['notas'] as List? ?? const [])) Map<String, dynamic>.from(n as Map)];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 6)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(switch (estado) {
            'pendiente' => 'Pediste $monto. Esperando a un Pivot de Finanzas.',
            'pagado' => 'Te pagaron $monto. ¿Te llegó?',
            _ => 'Avisaste que no te llegó el pago de $monto. Un Pivot lo está revisando.',
          }, style: TextStyle(fontWeight: FontWeight.w700, height: 1.35, color: p.texto)),
          if (estado == 'pagado') ...[
            const SizedBox(height: 4),
            Text('Si no respondes en 7 días, queda confirmado.', style: secundario),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: _ocupado ? null : () => _hacer('confirmarPagoCoach', {'id': s['id'], 'llego': true}, 'Pago confirmado'),
                    child: const Text('Me llegó'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _ocupado
                        ? null
                        : () async {
                            final nota = await _pedirNota('No me llegó', 'Avisar', ayuda: 'Se le avisa al Pivot de Finanzas.');
                            if (nota == null) return;
                            await _hacer('confirmarPagoCoach', {'id': s['id'], 'llego': false, 'nota': nota}, 'Le avisamos al Pivot');
                          },
                    child: const Text('No me llegó'),
                  ),
                ),
              ],
            ),
          ],
          if (notas.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final n in notas) Text('${n['pivot'] == true ? 'Pivot' : 'Tú'}: ${n['texto']}', style: secundario),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _ocupado
                  ? null
                  : () async {
                      final nota = await _pedirNota('Nota para el Pivot', 'Enviar');
                      if (nota == null || nota.isEmpty) return;
                      await _hacer('confirmarPagoCoach', {'id': s['id'], 'soloNota': true, 'nota': nota}, 'Nota enviada');
                    },
              icon: const Icon(Symbols.edit_note_rounded),
              label: const Text('Dejar una nota'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mes(PivotPaleta p, Map<String, dynamic> m, int tarde) {
    final clave = '${m['mes']}';
    final n = int.tryParse(clave.split('-').last) ?? 1;
    final clases = [for (final c in (m['clases'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)]
      ..sort((a, b) => '${b['fecha']}'.compareTo('${a['fecha']}'));
    final abierto = _abiertos.contains(clave);
    final secundario = TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            ListTile(
              title: Text(
                '${_mesesNombre[n - 1][0].toUpperCase()}${_mesesNombre[n - 1].substring(1)}${m['cerrado'] == true ? '' : ' (en curso)'}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                [
                  '${m['horario']} ${m['horario'] == 1 ? 'clase a tiempo' : 'clases a tiempo'}',
                  if ((m['tarde'] as num? ?? 0) > 0) '${m['tarde']} tarde',
                ].join(' · '),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _plata(m['monto'] as num? ?? 0),
                    style: TextStyle(fontWeight: FontWeight.w800, color: p.texto),
                  ),
                  Icon(abierto ? Symbols.expand_less_rounded : Symbols.expand_more_rounded, color: p.textoSecundario),
                ],
              ),
              onTap: clases.isEmpty ? null : () => setState(() => abierto ? _abiertos.remove(clave) : _abiertos.add(clave)),
            ),
            AnimatedSize(
              duration: Movimiento.medio,
              curve: Movimiento.curva,
              alignment: Alignment.topCenter,
              child: !abierto
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final c in clases)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${_fechaCorta('${c['fecha']}')}${c['tarde'] == true ? ' · llegaste tarde ($tarde %)' : ''}',
                                      style: secundario,
                                    ),
                                  ),
                                  Text(
                                    _plata(c['monto'] as num? ?? 0),
                                    style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
