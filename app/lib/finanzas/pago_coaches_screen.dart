import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/hoja_vidrio.dart';

import '../ajustes/componentes.dart';
import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/dialogo.dart';
import '../core/esqueleto.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../sesion/sesion.dart';
import 'tesoreria_repo.dart' show plata;

import 'package:material_symbols_icons/symbols.dart';

import '../core/grupo_conectado.dart';
import '../core/flotante.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

/// Pago a coaches (Victor, 2026-11-26): regla editable de la liga y por
/// equipo, y el cálculo del año mes por mes. Todo lo calcula el servidor
/// (`adminPagoCoaches`); lo de cada mes cerrado queda en Saldos como "El
/// equipo le debe". Si se abre desde un equipo, [equipo] lleva a su regla.
class PagoCoachesScreen extends StatefulWidget {
  const PagoCoachesScreen({super.key, required this.sesion, this.equipo});
  final Sesion sesion;
  final String? equipo;

  @override
  State<PagoCoachesScreen> createState() => _PagoCoachesScreenState();
}

class _PagoCoachesScreenState extends State<PagoCoachesScreen> {
  Map<String, dynamic>? _r;
  bool _ocupado = false;

  Sesion get s => widget.sesion;

  @override
  void initState() {
    super.initState();
    _llamar('ver');
  }

  Future<void> _llamar(String accion, [Map<String, dynamic>? regla]) async {
    setState(() => _ocupado = true);
    try {
      final r = await s.api.post('adminPagoCoaches', {'adminToken': s.adminToken, 'accion': accion, 'regla': ?(regla == null ? null : jsonEncode(regla))});
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo completar.'}');
      if (!mounted) return;
      setState(() => _r = r);
      if (accion != 'ver') _aviso(accion == 'recalcular' ? 'Recalculado' : 'Guardado y recalculado');
    } catch (e) {
      if (mounted) _aviso(e is ApiException ? e.message : 'No se pudo completar. Revisa tu conexión.', error: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _aviso(String t, {bool error = false}) => Avisos(context).mostrar(t, error: error);

  Map<String, dynamic> get _regla => Map<String, dynamic>.from(_r?['regla'] as Map? ?? const {});

  static String textoRegla(Map? x) {
    if (x == null) return 'Igual que la liga';
    return x['modo'] == 'fijo' ? '${plata((x['monto'] as num?) ?? 0)} por entrenamiento' : '${x['porcentaje']} % de lo cobrado';
  }

  /// Editar una regla (de la liga o de un equipo) en una subsección.
  Future<void> _editar({String? equipo}) async {
    final regla = _regla;
    final porEquipo = Map<String, dynamic>.from(regla['porEquipo'] as Map? ?? const {});
    final actual = Map<String, dynamic>.from((equipo == null ? regla['liga'] : porEquipo[equipo]) as Map? ?? (regla['liga'] as Map? ?? const {}));
    final propia = equipo == null || porEquipo.containsKey(equipo);
    final incluye = Map<String, dynamic>.from(regla['incluye'] as Map? ?? const {});
    final r = await Navigator.of(context).push<_ReglaPagoEditada>(
      MaterialPageRoute(
        builder: (_) => _EditorReglaPago(equipo: equipo, actual: actual, propia: propia, incluye: incluye),
      ),
    );
    if (r == null) return;
    final nueva = {'modo': r.modo, 'porcentaje': r.porcentaje, 'monto': r.monto};
    if (equipo == null) {
      regla['liga'] = nueva;
      if (r.modo == 'porcentaje') regla['incluye'] = {...incluye, 'cuotas': r.cuotas, 'clases': r.clases};
    } else if (r.propia) {
      porEquipo[equipo] = nueva;
    } else {
      porEquipo.remove(equipo);
    }
    regla['porEquipo'] = porEquipo;
    await _llamar('guardarRegla', regla);
  }

  /// Pedidos de Tus ingresos (Victor, 18-12-2026): pagar (eligiendo la
  /// cuenta) o rechazar. Lo pagado espera que la persona confirme; recién ahí
  /// (o a los 7 días) sale de la cuenta.
  List<Widget> _pedidos(PivotPaleta p, List<Map<String, dynamic>> l) {
    if (l.isEmpty) return const [];
    final secundario = TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text('PEDIDOS DE PAGO', style: PivotEstilos.tituloSeccion(p)),
      ),
      for (final x in l)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${x['nombre']} · ${plata((x['monto'] as num?) ?? 0)}',
                style: TextStyle(fontWeight: FontWeight.w800, color: p.texto),
              ),
              Text(switch ('${x['estado']}') {
                'pendiente' => 'Pide que se le pague.',
                'pagado' => 'Pagado: esperando que confirme que le llegó.',
                _ => 'Avisó que no le llegó el pago.',
              }, style: secundario),
              for (final n in (x['notas'] as List? ?? const [])) Text('${(n as Map)['pivot'] == true ? 'Pivot' : 'Nota'}: ${n['texto']}', style: secundario),
              if ('${x['estado']}' != 'pagado') ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(onPressed: _ocupado ? null : () => _resolverPedido(x, true), child: const Text('Pagar')),
                    ),
                    if ('${x['estado']}' == 'pendiente') ...[
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(onPressed: _ocupado ? null : () => _resolverPedido(x, false), child: const Text('Rechazar')),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      const SizedBox(height: 8),
    ];
  }

  Future<void> _resolverPedido(Map<String, dynamic> x, bool pagar) async {
    final cuentas = [for (final c in (_r?['cuentas'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)];
    String? cuenta;
    if (pagar) {
      cuenta = await abrirHoja<String>(
        context,
        builder: (h) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '¿De qué cuenta sale?',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: h.pivot.texto),
                ),
                const SizedBox(height: 4),
                Text(
                  'Haz la transferencia de ${plata((x['monto'] as num?) ?? 0)}. Se descuenta de la cuenta cuando ${x['nombre']} confirme que le llegó (o a los 7 días).',
                  style: TextStyle(height: 1.35, color: h.pivot.textoSecundario),
                ),
                const SizedBox(height: 8),
                for (final c in cuentas)
                  ListTile(
                    leading: const Icon(Symbols.account_balance_rounded),
                    title: Text('${c['nombre']}'),
                    subtitle: Text('Saldo ${plata((c['saldo'] as num?) ?? 0)}'),
                    onTap: () => Navigator.pop(h, '${c['id']}'),
                  ),
              ],
            ),
          ),
        ),
      );
      if (cuenta == null) return;
    } else {
      final ok = await mostrarDialogo<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: const Text('¿Rechazar el pedido?'),
          content: Text('Se le avisa a ${x['nombre']}.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Rechazar')),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _ocupado = true);
    try {
      final r = await s.api.post('adminSolicitudPagoCoach', {
        'adminToken': s.adminToken,
        'id': x['id'],
        'accion': pagar ? 'pagar' : 'rechazar',
        'cuentaId': ?cuenta,
      });
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo completar.'}');
      if (mounted) _aviso(pagar ? 'Listo. Se le pidió que confirme.' : 'Pedido rechazado');
    } catch (e) {
      if (mounted) _aviso(e is ApiException ? e.message : 'No se pudo completar. Revisa tu conexión.', error: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
    await _llamar('ver');
  }

  /// Pagarle a un coach lo que se le debe, todo o una parte (Victor, 2026-11-26):
  /// sale de una cuenta y baja lo que el equipo le debe.
  Future<void> _pagar(Map<String, dynamic> d) async {
    final cuentas = [for (final c in (_r?['cuentas'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)];
    if (cuentas.isEmpty) {
      _aviso('Primero crea una cuenta en Finanzas.', error: true);
      return;
    }
    final debe = (d['seLeDebe'] as num?) ?? 0;
    final r = await Navigator.of(context).push<_PagoCoachDatos>(
      MaterialPageRoute(
        builder: (_) => _PagarCoachScreen(nombre: '${d['nombre']}', debe: debe, cuentas: cuentas),
      ),
    );
    if (r == null) return;
    final m = r.monto, cuenta = r.cuenta, concepto = r.concepto;
    if (!(m > 0) || m > debe + 0.001) {
      _aviso(m > debe ? 'No puede ser más de lo que se le debe (${plata(debe)}).' : 'Indica el monto.', error: true);
      return;
    }
    setState(() => _ocupado = true);
    try {
      final r = await s.api.post('adminTesoreria', {
        'adminToken': s.adminToken,
        'accion': 'registrarSaldo',
        'datos': jsonEncode({
          'username': d['username'],
          'tipo': 'devolucion',
          'monto': m,
          'cuentaId': cuenta,
          'concepto': concepto.isEmpty ? 'Pago al equipo técnico' : concepto,
          'pagoCoach': true,
        }),
      });
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo registrar.'}');
      if (mounted) _aviso('Pago registrado');
    } catch (e) {
      if (mounted) _aviso(e is ApiException ? e.message : 'No se pudo completar. Revisa tu conexión.', error: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
    await _llamar('ver');
  }

  Future<void> _cambiar(void Function(Map<String, dynamic> r) f) async {
    final r = _regla;
    f(r);
    await _llamar('guardarRegla', r);
  }

  Future<void> _desdeCoach(String username, String nombre) async {
    final coaches = Map<String, dynamic>.from(_regla['coaches'] as Map? ?? const {});
    final actual = DateTime.tryParse('${(coaches[username] as Map?)?['desde'] ?? ''}');
    final d = await elegirFecha(
      context: context,
      initialDate: actual,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      helpText: '¿Desde cuándo cobra $nombre?',
    );
    if (d == null) return;
    final iso = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    await _cambiar(
      (r) => r['coaches'] = {
        ...coaches,
        username: {'desde': iso},
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final r = _r;
    final regla = _regla;
    final meses = [for (final m in (r?['meses'] as List? ?? const [])) Map<String, dynamic>.from(m as Map)];
    final totales = [for (final t in (r?['totales'] as List? ?? const [])) Map<String, dynamic>.from(t as Map)];
    final equipos = [for (final e in (r?['equipos'] as List? ?? const [])) '$e'];
    final porEquipo = Map<String, dynamic>.from(regla['porEquipo'] as Map? ?? const {});
    final coachesRegla = Map<String, dynamic>.from(regla['coaches'] as Map? ?? const {});
    final nombres = {
      for (final m in meses)
        for (final c in (m['coaches'] as List? ?? const [])) '${c['username']}': '${c['nombre']}',
    };
    for (final t in totales) {
      nombres['${t['username']}'] = '${t['nombre']}';
    }
    return Scaffold(
      extendBodyBehindAppBar: true,
      // Sin la ruedita de carga al lado del título: el esqueleto alcanza
      // (Victor, 2026-12-11).
      appBar: BarraPivot(
        title: const Text('Pago al equipo técnico', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: r == null
          ? const Esqueleto(forma: FormaEsqueleto.ajustes)
          : AbsorbPointer(
              absorbing: _ocupado,
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
                children: [
                  // Pedidos de pago del equipo técnico, arriba de todo (Victor, 18-12-2026).
                  ..._pedidos(p, [for (final x in (r['solicitudes'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)]),
                  // Una sola tarjeta informativa arriba, con título en
                  // pregunta (Victor, 2026-12-11).
                  const BannerAyuda(
                    clave: 'reglas_pago_tecnico',
                    titulo: '¿Cómo se calcula el pago al equipo técnico?',
                    texto: 'Cada mes se junta la parte del equipo técnico de lo que se cobró en cuotas y clases, y se reparte entre quienes dieron los entrenamientos.',
                    pasos: [
                      (
                        Symbols.check_circle_outline_rounded,
                        'Cada entrenamiento se divide entre quienes del equipo técnico estuvieron a horario. Quien llegó tarde cobra la mitad de su parte.',
                      ),
                      (
                        Symbols.balance_rounded,
                        'Un entrenamiento que alguien del equipo técnico no da, no se le paga. Así las cuentas son justas para el equipo.',
                      ),
                      (
                        Symbols.event_busy_rounded,
                        'Entrenamientos cancelados o sin nadie del equipo técnico en la lista no se pagan: esa parte queda para el equipo.',
                      ),
                      (
                        Symbols.person_add_alt_rounded,
                        'Cada persona del equipo técnico cobra desde la fecha en que empezó; si entra a mitad de mes, cobra solo los entrenamientos que dio.',
                      ),
                      (
                        Symbols.account_balance_wallet_rounded,
                        'Al cerrar cada mes, lo de cada persona del equipo técnico queda en Saldos como "El equipo le debe". Nada sale de una cuenta hasta que se registra el pago.',
                      ),
                    ],
                  ),
                  // Una sola sección con la regla de la liga, cada equipo y qué cuenta (Victor, 2026-12-05).
                  GrupoAjustes(
                    titulo: 'CÓMO SE PAGA',
                    filas: [
                      FilaAjuste(
                        icono: Symbols.toggle_on_rounded,
                        seccion: 'entrenamientos',
                        titulo: 'Pagar al equipo técnico',
                        valor: regla['activa'] == false ? 'Desactivado' : 'Activado',
                        derecha: Switch(value: regla['activa'] != false, onChanged: (v) => _cambiar((r) => r['activa'] = v)),
                      ),
                      FilaAjuste(
                        icono: Symbols.percent_rounded,
                        seccion: 'recaudacion',
                        titulo: 'Toda la liga',
                        valor: textoRegla(regla['liga'] as Map?),
                        alTocar: () => _editar(),
                      ),
                      for (final e in equipos)
                        FilaAjuste(
                          icono: Symbols.groups_rounded,
                          seccion: 'roles',
                          titulo: e,
                          valor: porEquipo.containsKey(e) ? textoRegla(porEquipo[e] as Map?) : 'Igual que la liga',
                          alTocar: () => _editar(equipo: e),
                        ),
                      FilaAjuste(
                        icono: Symbols.schedule_rounded,
                        seccion: 'entrenamientos',
                        // Nombre y explicación más claros (Victor, 2026-12-05).
                        titulo: 'Cobrar la mitad al llegar tarde',
                        valor: 'Quien del equipo técnico llega tarde recibe la mitad de su parte de ese entrenamiento. Puedes cambiarlo cuando quieras.',
                        derecha: Switch(value: ((regla['tarde'] as num?) ?? 0.5) == 0.5, onChanged: (v) => _cambiar((r) => r['tarde'] = v ? 0.5 : 0)),
                      ),
                    ],
                  ),
                  // Cada persona con desde cuándo cobra, cuánto se le debe, lo del año
                  // y Pagarle; las estadísticas van aparte (Victor, 2026-12-05).
                  if (coachesRegla.isNotEmpty || nombres.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
                      child: Text('EQUIPO TÉCNICO', style: PivotEstilos.tituloSeccion(p)),
                    ),
                    for (final u in {...coachesRegla.keys, ...nombres.keys})
                      Builder(
                        builder: (context) {
                          final deuda = [for (final x in (r['deuda'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)]
                              .where((d) => '${d['username'] ?? ''}' == u || '${d['nombre']}' == (nombres[u] ?? u))
                              .firstOrNull;
                          final debe = (deuda?['seLeDebe'] as num?) ?? 0;
                          final anio = (totales.where((t) => '${t['username']}' == u).firstOrNull?['monto'] as num?) ?? 0;
                          final desde = (coachesRegla[u] as Map?)?['desde'];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Material(
                              color: p.tarjeta,
                              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => _desdeCoach(u, nombres[u] ?? u),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              nombres[u] ?? u,
                                              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.texto),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              desde == null ? 'Cobra desde que se sumó' : 'Cobra desde el ${_fecha('$desde')}',
                                              style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                                            ),
                                            Text(
                                              'Se le debe ${plata(debe)} · en ${r['anio']}: ${plata(anio)}',
                                              style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (deuda != null && debe > 0) FilledButton.tonal(onPressed: () => _pagar(deuda), child: const Text('Pagarle')),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                  const SizedBox(height: 8),
                  GrupoAjustes(
                    filas: [
                      FilaAjuste(
                        icono: Symbols.bar_chart_rounded,
                        seccion: 'recaudacion',
                        titulo: 'Estadísticas del equipo técnico',
                        valor: 'Mes a mes, cuánto ganó cada persona y cómo se calculó',
                        alTocar: () => SubAjustes.abrir<void>(
                          context,
                          _EstadisticasPago(meses: meses, totales: totales, anio: '${r['anio']}', alRecalcular: () => _llamar('recalcular')),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  static String _fecha(String iso) => iso.length >= 10 ? '${iso.substring(8, 10)}/${iso.substring(5, 7)}/${iso.substring(0, 4)}' : iso;
}

typedef _ReglaPagoEditada = ({bool propia, String modo, num porcentaje, num monto, bool cuotas, bool clases});

class _EditorReglaPago extends StatefulWidget {
  const _EditorReglaPago({this.equipo, required this.actual, required this.propia, required this.incluye});
  final String? equipo;
  final Map<String, dynamic> actual;
  final bool propia;
  final Map<String, dynamic> incluye;

  @override
  State<_EditorReglaPago> createState() => _EditorReglaPagoState();
}

class _EditorReglaPagoState extends State<_EditorReglaPago> {
  late bool _propia = widget.propia;
  late String _modo = '${widget.actual['modo'] ?? 'porcentaje'}';
  late final _pct = TextEditingController(text: '${widget.actual['porcentaje'] ?? 25}');
  late final _monto = TextEditingController(text: '${widget.actual['monto'] ?? 0}');
  late bool _cuotas = widget.incluye['cuotas'] != false;
  late bool _clases = widget.incluye['clases'] != false;

  @override
  void dispose() {
    _pct.dispose();
    _monto.dispose();
    super.dispose();
  }

  void _guardar() {
    Navigator.of(context).pop((
      propia: _propia,
      modo: _modo,
      porcentaje: num.tryParse(_pct.text.trim().replaceAll(',', '.')) ?? 0,
      monto: num.tryParse(_monto.text.trim().replaceAll(',', '.')) ?? 0,
      cuotas: _cuotas,
      clases: _clases,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final equipo = widget.equipo;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(
          equipo == null ? 'Pago al equipo técnico de la liga' : 'Pago al equipo técnico de $equipo',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, 16 + BarraAbajo.fundido),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                equipo == null
                    ? 'Vale para toda la liga y para los equipos que no tienen una regla propia.'
                    : 'Vale para lo que pagan las personas de $equipo y para los entrenamientos marcados solo con ese equipo.',
                style: TextStyle(color: p.textoSecundario),
              ),
              if (equipo != null) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Regla propia para este equipo'),
                  value: _propia,
                  onChanged: (v) => setState(() => _propia = v),
                ),
              ],
              if (_propia) ...[
                const SizedBox(height: 12),
                GrupoConectado<String>(
                  segments: const [
                    ButtonSegment(value: 'porcentaje', label: Text('Porcentaje')),
                    ButtonSegment(value: 'fijo', label: Text('Monto fijo')),
                  ],
                  selected: {_modo},
                  onSelectionChanged: (v) => setState(() => _modo = v.first),
                ),
                const SizedBox(height: 12),
                if (_modo == 'porcentaje')
                  TextField(
                    controller: _pct,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Porcentaje de lo cobrado',
                      suffixText: '%',
                      helperText: 'De lo que se cobra, esta parte va al equipo técnico.',
                    ),
                  ),
                if (_modo == 'porcentaje' && equipo == null) ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cuenta las cuotas'),
                    subtitle: const Text('Para toda la liga y cada equipo.'),
                    value: _cuotas,
                    onChanged: (v) => setState(() => _cuotas = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cuenta las clases sueltas'),
                    subtitle: const Text('Para toda la liga y cada equipo.'),
                    value: _clases,
                    onChanged: (v) => setState(() => _clases = v),
                  ),
                ],
                if (_modo != 'porcentaje')
                  TextField(
                    controller: _monto,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Monto por entrenamiento',
                      helperText: 'Lo que cobra cada persona del equipo técnico por entrenamiento dado a horario.',
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: BarraAbajo(
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: _guardar, child: const Text('Guardar')),
          ),
        ),
      ),
    );
  }
}

typedef _PagoCoachDatos = ({num monto, String cuenta, String concepto});

class _PagarCoachScreen extends StatefulWidget {
  const _PagarCoachScreen({required this.nombre, required this.debe, required this.cuentas});
  final String nombre;
  final num debe;
  final List<Map<String, dynamic>> cuentas;

  @override
  State<_PagarCoachScreen> createState() => _PagarCoachScreenState();
}

class _PagarCoachScreenState extends State<_PagarCoachScreen> {
  late final _monto = TextEditingController(text: widget.debe.toStringAsFixed(2));
  late final _nota = TextEditingController(text: 'Pago al equipo técnico');
  late String _cuenta = '${widget.cuentas.first['id']}';

  @override
  void dispose() {
    _monto.dispose();
    _nota.dispose();
    super.dispose();
  }

  void _guardar() {
    Navigator.of(context).pop((monto: num.tryParse(_monto.text.trim().replaceAll(',', '.')) ?? 0, cuenta: _cuenta, concepto: _nota.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text('Pagarle a ${widget.nombre}', style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, 16 + BarraAbajo.fundido),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Hoy el equipo le debe ${plata(widget.debe)}. Puedes pagarle todo o una parte; lo que quede se sigue acumulando.',
                style: TextStyle(color: p.textoSecundario),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _monto,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Monto que se le paga'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _cuenta,
                decoration: const InputDecoration(labelText: 'Sale de la cuenta'),
                items: [
                  for (final x in widget.cuentas) DropdownMenuItem(value: '${x['id']}', child: Text('${x['nombre']} · ${plata((x['saldo'] as num?) ?? 0)}')),
                ],
                onChanged: (v) => setState(() => _cuenta = v ?? _cuenta),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nota,
                decoration: const InputDecoration(labelText: 'Concepto'),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: BarraAbajo(
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: _guardar, child: const Text('Registrar el pago')),
          ),
        ),
      ),
    );
  }
}

class _Mes extends StatelessWidget {
  const _Mes({required this.m});
  final Map<String, dynamic> m;

  static const _meses = ['Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', 'Julio', 'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre'];

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final mes = '${m['mes']}';
    final n = int.tryParse(mes.length >= 7 ? mes.substring(5, 7) : '') ?? 1;
    final coaches = [for (final c in (m['coaches'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)];
    final cerrado = m['cerrado'] == true;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          shape: const Border(),
          title: Text('${_meses[n - 1]}${cerrado ? '' : ' (en curso)'}', style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(
            '${m['entrenamientos']} entrenamientos · ${m['cancelados']} cancelados · para el equipo técnico ${plata((m['paraCoaches'] as num?) ?? 0)}',
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            for (final d in (m['detalle'] as List? ?? const []))
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  d['modo'] == 'fijo'
                      ? 'Monto fijo: ${d['entrenamientos']} entrenamientos, ${plata((d['repartido'] as num?) ?? 0)}'
                      : '${d['equipo']}: cobrado ${plata((d['cobrado'] as num?) ?? 0)} × ${d['porcentaje']} % = ${plata((d['bolsa'] as num?) ?? 0)}',
                  style: TextStyle(fontSize: 13, color: p.textoSecundario),
                ),
              ),
            for (final c in coaches)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${c['nombre']} · ${c['horario']} a horario${(c['tarde'] as num? ?? 0) > 0 ? ', ${c['tarde']} tarde' : ''}${(c['sinLista'] as num? ?? 0) > 0 ? ' (en partes iguales)' : ''}',
                    ),
                  ),
                  Text(plata((c['monto'] as num?) ?? 0), style: const TextStyle(fontWeight: FontWeight.w700)),
                ],
              ),
            if ((m['quedaEquipo'] as num? ?? 0) > 0)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Queda para el equipo: ${plata(m['quedaEquipo'] as num)}', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Estadísticas del pago al equipo técnico (Victor, 2026-12-05): barras por
/// mes, lo del año por persona y el detalle de cada mes.
class _EstadisticasPago extends StatelessWidget {
  const _EstadisticasPago({required this.meses, required this.totales, required this.anio, required this.alRecalcular});
  final List<Map<String, dynamic>> meses, totales;
  final String anio;
  final VoidCallback alRecalcular;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final maximo = meses.fold<num>(0, (a, m) => ((m['paraCoaches'] as num?) ?? 0) > a ? (m['paraCoaches'] as num) : a);
    const nombres = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Estadísticas', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
        children: [
          Text('PARA EL EQUIPO TÉCNICO, MES A MES', style: PivotEstilos.tituloSeccion(p)),
          const SizedBox(height: 10),
          Container(
            height: 150,
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
            decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final m in meses)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: maximo <= 0 ? 0 : (((m['paraCoaches'] as num?) ?? 0) / maximo).toDouble()),
                            duration: const Duration(milliseconds: 600),
                            curve: Curves.easeOutCubic,
                            builder: (_, v, _) => Container(
                              height: 100 * v + 2,
                              decoration: BoxDecoration(
                                color: m['cerrado'] == true ? p.marca : p.suave,
                                borderRadius: BorderRadius.circular(PivotRadios.interior),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            nombres[((int.tryParse('${m['mes']}'.length >= 7 ? '${m['mes']}'.substring(5, 7) : '') ?? 1) - 1).clamp(0, 11)],
                            style: TextStyle(fontSize: 11, color: p.textoSecundario),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('EN $anio, POR PERSONA', style: PivotEstilos.tituloSeccion(p)),
          const SizedBox(height: 6),
          for (final t in totales)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Symbols.sports_rounded, color: p.marcaTexto),
              title: Text('${t['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Con el mes en curso estimado'),
              trailing: Text(plata((t['monto'] as num?) ?? 0), style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          const SizedBox(height: 12),
          Text('CÓMO SE CALCULÓ CADA MES', style: PivotEstilos.tituloSeccion(p)),
          const SizedBox(height: 8),
          for (final m in meses.reversed) _Mes(m: m),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: alRecalcular,
            icon: const Icon(Symbols.refresh_rounded),
            label: const Text('Recalcular los meses cerrados'),
          ),
        ],
      ),
    );
  }
}
