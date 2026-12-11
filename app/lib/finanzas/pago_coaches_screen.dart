import 'dart:convert';

import 'package:flutter/material.dart';

import '../ajustes/componentes.dart';
import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/esqueleto.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../sesion/sesion.dart';
import 'tesoreria_repo.dart' show plata;
import 'package:material_symbols_icons/symbols.dart';
import '../core/grupo_conectado.dart';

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
      if (mounted) _aviso(e is ApiException ? e.message : 'No se pudo completar. Revisa tu conexión.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _aviso(String t) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(t)));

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
    var propia = equipo == null || porEquipo.containsKey(equipo);
    var modo = '${actual['modo'] ?? 'porcentaje'}';
    final pct = TextEditingController(text: '${actual['porcentaje'] ?? 25}');
    final monto = TextEditingController(text: '${actual['monto'] ?? 0}');
    // Qué cuenta para el porcentaje, dentro del mismo editor (Victor, 2026-12-06).
    final incluye = Map<String, dynamic>.from(regla['incluye'] as Map? ?? const {});
    var cuotas = incluye['cuotas'] != false, clases = incluye['clases'] != false;
    final ok = await abrirFormulario<bool>(
      context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(c).bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                equipo == null ? 'Pago al equipo técnico de la liga' : 'Pago al equipo técnico de $equipo',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                equipo == null
                    ? 'Vale para toda la liga y para los equipos que no tienen una regla propia.'
                    : 'Vale para lo que pagan las personas de $equipo y para los entrenamientos marcados solo con ese equipo.',
                style: TextStyle(color: c.pivot.textoSecundario),
              ),
              if (equipo != null) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Regla propia para este equipo'),
                  value: propia,
                  onChanged: (v) => set(() => propia = v),
                ),
              ],
              if (propia) ...[
                const SizedBox(height: 12),
                GrupoConectado<String>(
                  segments: const [
                    ButtonSegment(value: 'porcentaje', label: Text('Porcentaje')),
                    ButtonSegment(value: 'fijo', label: Text('Monto fijo')),
                  ],
                  selected: {modo},
                  onSelectionChanged: (v) => set(() => modo = v.first),
                ),
                const SizedBox(height: 12),
                if (modo == 'porcentaje')
                  TextField(
                    controller: pct,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Porcentaje de lo cobrado',
                      suffixText: '%',
                      helperText: 'De lo que se cobra, esta parte va al equipo técnico.',
                    ),
                  ),
                if (modo == 'porcentaje' && equipo == null) ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cuenta las cuotas'),
                    subtitle: const Text('Para toda la liga y cada equipo.'),
                    value: cuotas,
                    onChanged: (v) => set(() => cuotas = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cuenta las clases sueltas'),
                    subtitle: const Text('Para toda la liga y cada equipo.'),
                    value: clases,
                    onChanged: (v) => set(() => clases = v),
                  ),
                ],
                if (modo != 'porcentaje')
                  TextField(
                    controller: monto,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Monto por entrenamiento',
                      helperText: 'Lo que cobra cada persona del equipo técnico por entrenamiento dado a horario.',
                    ),
                  ),
              ],
              const SizedBox(height: 20),
              FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Guardar')),
            ],
          ),
        ),
      ),
    );
    final p = num.tryParse(pct.text.trim().replaceAll(',', '.')) ?? 0, m = num.tryParse(monto.text.trim().replaceAll(',', '.')) ?? 0;
    pct.dispose();
    monto.dispose();
    if (ok != true) return;
    final nueva = {'modo': modo, 'porcentaje': p, 'monto': m};
    if (equipo == null) {
      regla['liga'] = nueva;
      if (modo == 'porcentaje') regla['incluye'] = {...incluye, 'cuotas': cuotas, 'clases': clases};
    } else if (propia) {
      porEquipo[equipo] = nueva;
    } else {
      porEquipo.remove(equipo);
    }
    regla['porEquipo'] = porEquipo;
    await _llamar('guardarRegla', regla);
  }

  /// Pagarle a un coach lo que se le debe, todo o una parte (Victor, 2026-11-26):
  /// sale de una cuenta y baja lo que el equipo le debe.
  Future<void> _pagar(Map<String, dynamic> d) async {
    final cuentas = [for (final c in (_r?['cuentas'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)];
    if (cuentas.isEmpty) {
      _aviso('Primero crea una cuenta en Finanzas.');
      return;
    }
    final debe = (d['seLeDebe'] as num?) ?? 0;
    final monto = TextEditingController(text: debe.toStringAsFixed(2));
    final nota = TextEditingController(text: 'Pago al equipo técnico');
    String cuenta = '${cuentas.first['id']}';
    final ok = await abrirFormulario<bool>(
      context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(c).bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Pagarle a ${d['nombre']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                'Hoy el equipo le debe ${plata(debe)}. Puedes pagarle todo o una parte; lo que quede se sigue acumulando.',
                style: TextStyle(color: c.pivot.textoSecundario),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: monto,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Monto que se le paga'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: cuenta,
                decoration: const InputDecoration(labelText: 'Sale de la cuenta'),
                items: [for (final x in cuentas) DropdownMenuItem(value: '${x['id']}', child: Text('${x['nombre']} · ${plata((x['saldo'] as num?) ?? 0)}'))],
                onChanged: (v) => set(() => cuenta = v ?? cuenta),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nota,
                decoration: const InputDecoration(labelText: 'Concepto'),
              ),
              const SizedBox(height: 20),
              FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Registrar el pago')),
            ],
          ),
        ),
      ),
    );
    final m = num.tryParse(monto.text.trim().replaceAll(',', '.')) ?? 0, concepto = nota.text.trim();
    monto.dispose();
    nota.dispose();
    if (ok != true) return;
    if (!(m > 0) || m > debe + 0.001) {
      _aviso(m > debe ? 'No puede ser más de lo que se le debe (${plata(debe)}).' : 'Indica el monto.');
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
      if (mounted) _aviso(e is ApiException ? e.message : 'No se pudo completar. Revisa tu conexión.');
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
    final actual = DateTime.tryParse('${(coaches[username] as Map?)?['desde'] ?? ''}') ?? DateTime.now();
    final d = await showDatePicker(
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
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: const Text('Pago al equipo técnico', style: TextStyle(fontWeight: FontWeight.w700)),
        bottom: _ocupado ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator(minHeight: 2)) : null,
      ),
      body: r == null
          ? const Esqueleto(forma: FormaEsqueleto.ajustes)
          : AbsorbPointer(
              absorbing: _ocupado,
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, 8 + altoBarra(context), 16, 40 + MediaQuery.paddingOf(context).bottom),
                children: [
                  const BannerAyuda(
                    clave: 'pago_coaches',
                    titulo: 'Cómo se calcula',
                    texto: 'Cada mes se junta la parte del equipo técnico de lo que pagaron las personas (cuotas del mes y clases) y se reparte por entrenamiento dado.',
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
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: const Text('Estadísticas', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8 + altoBarra(context), 16, 40 + MediaQuery.paddingOf(context).bottom),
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
                              decoration: BoxDecoration(color: m['cerrado'] == true ? p.marca : p.suave, borderRadius: BorderRadius.circular(4)),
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
