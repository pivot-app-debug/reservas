import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/campo_busqueda.dart';
import '../core/encabezado_seccion.dart' show TarjetaCrear;
import '../core/esqueleto.dart';
import '../core/moneda.dart';
import '../core/selector_plazo.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../sesion/sesion.dart';
import '../core/movimiento.dart';
import 'tesoreria_repo.dart' show plata;
import 'package:material_symbols_icons/symbols.dart';
import '../core/grupo_conectado.dart';

/// Planes de pago (Victor, 2026-11-16): N meses o N clases con precio
/// propio, para todos, algunos equipos o algunas personas. Quitar un plan lo
/// desactiva: lo ya comprado sigue valiendo.
class PlanesScreen extends StatefulWidget {
  const PlanesScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<PlanesScreen> createState() => _PlanesScreenState();
}

class _PlanesScreenState extends State<PlanesScreen> {
  List<Map<String, dynamic>>? _planes;
  List<String> _equipos = const [];

  /// Personas de la liga (usuario → nombre), para planes de algunas personas.
  Map<String, String> _gente = const {};
  String? _error;

  Sesion get s => widget.sesion;

  /// Pedidos de plan que llegan desde Asistiré (Victor, 2026-12-06).
  List<Map<String, dynamic>> _pedidos = const [];

  Future<void> _cargarPedidos() async {
    try {
      final r = await s.api.post('pedidosPlanPago', {'adminToken': s.adminToken});
      if (r['exito'] == false || !mounted) return;
      setState(() => _pedidos = [for (final x in (r['pedidos'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)]);
    } catch (_) {}
  }

  Future<void> _cerrarPedido(Map<String, dynamic> x, {required bool avisar}) async {
    try {
      await s.api.post('cerrarPedidoPlan', {'adminToken': s.adminToken, 'id': x['id'], 'avisar': avisar});
    } catch (_) {}
    await _cargarPedidos();
  }

  /// Arma el plan con lo que pidió la persona; al guardarlo, se le avisa.
  Future<void> _armarDesdePedido(Map<String, dynamic> x) async {
    final meses = (x['meses'] as num?)?.toInt() ?? 1;
    final monto = (x['monto'] as num?) ?? 0;
    final ok = await Navigator.of(context).push<Map<String, Object?>>(
      MaterialPageRoute(
        builder: (_) => _EditorPlan(
          plan: {
            'nombre': 'Plan de ${x['nombre']}',
            'tipo': 'meses',
            'cantidad': meses,
            'precio': monto * meses,
            'personas': ['${x['username']}'],
          },
          equipos: _equipos,
          gente: _gente,
        ),
      ),
    );
    if (ok == null) return;
    if (await _llamar({'accion': 'guardar', 'plan': ok})) {
      await _cerrarPedido(x, avisar: true);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Plan guardado. Le avisamos a ${x['nombre']}.')));
    }
  }

  Widget _pedido(BuildContext context, Map<String, dynamic> x) {
    final p = context.pivot;
    final meses = (x['meses'] as num?)?.toInt() ?? 1;
    final nota = '${x['nota'] ?? ''}'.trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: p.suave,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${x['nombre']} pide un plan',
                style: TextStyle(fontWeight: FontWeight.w800, color: p.sobreSuave),
              ),
              const SizedBox(height: 4),
              Text(
                'Puede pagar ${plata((x['monto'] as num?) ?? 0)} por mes durante $meses ${meses == 1 ? 'mes' : 'meses'}.',
                style: TextStyle(height: 1.4, color: p.sobreSuave),
              ),
              if (nota.isNotEmpty) Text(nota, style: TextStyle(height: 1.4, color: p.sobreSuave)),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => _cerrarPedido(x, avisar: false), child: const Text('Descartar')),
                  FilledButton.tonal(onPressed: () => _armarDesdePedido(x), child: const Text('Armar su plan')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _llamar({'accion': 'listar'});
    _cargarPedidos();
    s.api.get('getTiers', {'adminToken': s.adminToken}).then((r) {
      if (mounted) setState(() => _equipos = [for (final t in (r['tiers'] as List? ?? const [])) '${(t as Map)['nombre']}']);
    }, onError: (_) {});
    s.api.get('adminGetRosterEquipo', {'adminToken': s.adminToken}).then((r) {
      if (!mounted) return;
      setState(() {
        _gente = {
          for (final x in (r['personas'] as List? ?? const []))
            if (x is Map) '${x['nombre']}': '${(x['nombreDerby'] ?? '').toString().isEmpty ? x['nombre'] : x['nombreDerby']}',
        };
      });
    }, onError: (_) {});
  }

  Future<bool> _llamar(Map<String, Object?> p) async {
    try {
      final r = await s.api.post('adminPlanes', {'adminToken': s.adminToken, ...p});
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo guardar.'}');
      if (mounted) {
        setState(
          () => _planes = [
            for (final x in (r['planes'] as List? ?? const []))
              if (x is Map<String, dynamic> && x['activo'] != false) x,
          ],
        );
      }
      return true;
    } catch (e) {
      if (!mounted) return false;
      if (_planes == null) {
        setState(() => _error = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.')));
      }
      return false;
    }
  }

  Future<void> _editar([Map<String, dynamic>? x]) async {
    final ok = await Navigator.of(context).push<Map<String, Object?>>(
      MaterialPageRoute(
        builder: (_) => _EditorPlan(plan: x, equipos: _equipos, gente: _gente),
      ),
    );
    if (ok == null) return;
    if (await _llamar({'accion': 'guardar', 'plan': ok}) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Plan guardado')));
    }
  }

  Future<void> _quitar(Map<String, dynamic> x) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Quitar "${x['nombre']}"?'),
        content: const Text('Ya no se podrá comprar. Quien ya lo compró lo sigue usando.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Quitar')),
        ],
      ),
    );
    if (si == true) await _llamar({'accion': 'borrar', 'id': x['id']});
  }

  String _detalle(Map<String, dynamic> x) {
    final n = (x['cantidad'] as num?)?.toInt() ?? 1;
    final precio = (x['precio'] as num?) ?? 0;
    final clases = x['tipo'] == 'clases';
    final para = [...((x['equipos'] as List?) ?? const []), for (final u in ((x['personas'] as List?) ?? const [])) _gente['$u'] ?? '$u'];
    return [
      clases ? '$n ${n == 1 ? 'clase' : 'clases'}' : '$n ${n == 1 ? 'mes' : 'meses'}',
      '${Moneda.s}${precio % 1 == 0 ? precio.toInt() : precio}',
      if (clases) 'vence en ${x['venceMeses']} meses',
      para.isEmpty ? 'para todos' : 'para ${para.join(', ')}',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _planes;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: const Text('Planes de pago', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      // El FAB solo cuando ya hay planes; sin planes, la tarjeta de crear (Victor, 2026-12-05).
      floatingActionButton: l == null || l.isEmpty
          ? null
          : FloatingActionButton.extended(onPressed: _editar, icon: const Icon(Symbols.add_rounded), label: const Text('Nuevo plan')),
      body: AnimatedSwitcher(
        duration: Movimiento.medio,
        child: l == null
            ? (_error == null ? const Esqueleto(key: ValueKey('c')) : Center(key: const ValueKey('e'), child: Text(_error!)))
            : ListView(
                key: const ValueKey('l'),
                padding: EdgeInsets.fromLTRB(16, 8 + altoBarra(context), 16, 96 + MediaQuery.paddingOf(context).bottom),
                children: [
                  const BannerAyuda(clave: 'ayuda_planes_pago', 
                    titulo: '¿Qué es un plan de pago?',
                    texto: 'Un paquete con precio propio para pagar un periodo más largo, normalmente con descuento. Las personas lo ven como una opción más al reservar o al pagar su cuota.',
                    pasos: [
                      (Symbols.lightbulb_outline_rounded, 'Ejemplo: 3 meses de cuota por el precio de 2 y medio, o un paquete de 10 clases sueltas.'),
                      (Symbols.groups_rounded, 'Puede ser para todo el equipo, para algunos equipos o para personas específicas.'),
                      (
                        Symbols.compare_arrows_rounded,
                        'No es lo mismo que una excepción de cuota: la excepción quita o rebaja la cuota de una persona; el plan es un precio para pagar varios meses o clases juntas.',
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final x in _pedidos) _pedido(context, x),
                  if (l.isEmpty)
                    TarjetaCrear(
                      icono: Symbols.calendar_month_rounded,
                      seccion: 'recaudacion',
                      titulo: 'Todavía no hay planes de pago',
                      texto: 'Crea uno para que tu gente pueda pagar varios meses o clases juntas con un precio especial.',
                      boton: 'Crear un plan de pago',
                      alTocar: _editar,
                    ),
                  for (final x in l)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: p.tarjeta,
                        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          leading: Icon(x['tipo'] == 'clases' ? Symbols.confirmation_number_rounded : Symbols.calendar_month_rounded, color: p.marcaTexto),
                          title: Text('${x['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(_detalle(x)),
                          onTap: () => _editar(x),
                          trailing: IconButton(tooltip: 'Quitar', icon: const Icon(Symbols.delete_outline_rounded), onPressed: () => _quitar(x)),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _EditorPlan extends StatefulWidget {
  const _EditorPlan({this.plan, required this.equipos, this.gente = const {}});
  final Map<String, dynamic>? plan;
  final List<String> equipos;
  final Map<String, String> gente;

  @override
  State<_EditorPlan> createState() => _EditorPlanState();
}

class _EditorPlanState extends State<_EditorPlan> {
  late final Map<String, dynamic> o = widget.plan ?? const {};
  late final _nombre = TextEditingController(text: '${o['nombre'] ?? ''}');
  late final _precio = TextEditingController(text: o['precio'] == null ? '' : '${o['precio']}');
  late String _tipo = '${o['tipo'] ?? 'meses'}';
  late int _cantidad = (o['cantidad'] as num?)?.toInt() ?? 3, _vence = (o['venceMeses'] as num?)?.toInt() ?? 3;
  late final Set<String> _equipos = {...((o['equipos'] as List?) ?? const []).map((e) => '$e')};
  late final Set<String> _personas = {...((o['personas'] as List?) ?? const []).map((e) => '$e')};

  /// Elegir personas con buscador (Victor, 2026-11-17).
  Future<void> _elegirPersonas() async {
    final sel = await Navigator.of(context).push<Set<String>>(
      MaterialPageRoute(
        builder: (_) => ElegirPersonasScreen(gente: widget.gente, seleccionadas: _personas, alGuardar: (s) => Navigator.of(context).pop(s)),
      ),
    );
    if (sel != null) {
      setState(() {
        _personas
          ..clear()
          ..addAll(sel);
      });
    }
  }

  @override
  void dispose() {
    _nombre.dispose();
    _precio.dispose();
    super.dispose();
  }

  num? get _monto => num.tryParse(_precio.text.replaceAll(',', '.'));

  String get _ejemplo {
    final m = _monto;
    if (m == null) return 'Escribe el precio para ver cómo queda.';
    final s = '${Moneda.s}${m % 1 == 0 ? m.toInt() : m}';
    if (_tipo == 'clases') {
      return 'Paga $s una vez y tiene $_cantidad ${_cantidad == 1 ? 'clase' : 'clases'} para reservar sin pagar cada una, durante $_vence ${_vence == 1 ? 'mes' : 'meses'} desde que se aprueba el pago.';
    }
    final mes = m / _cantidad;
    return 'Paga $s y quedan pagados $_cantidad ${_cantidad == 1 ? 'mes' : 'meses'} seguidos (${Moneda.s}${mes.toStringAsFixed(2)} por mes, sin recargo).';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final valido = _nombre.text.trim().isNotEmpty && _monto != null;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: Text(widget.plan == null ? 'Nuevo plan' : 'Editar plan', style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 8 + altoBarra(context), 16, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          TextField(
            controller: _nombre,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej. Trimestral o Pack de 10 clases'),
          ),
          const SizedBox(height: 14),
          GrupoConectado<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'meses', label: Text('Meses')),
              ButtonSegment(value: 'clases', label: Text('Clases')),
            ],
            selected: {_tipo},
            onSelectionChanged: (x) => setState(() {
              _tipo = x.first;
              if (_tipo == 'meses' && _cantidad > 12) _cantidad = 12;
            }),
          ),
          const SizedBox(height: 10),
          SelectorNumero(
            valor: _cantidad,
            min: 1,
            max: _tipo == 'meses' ? 12 : 100,
            etiqueta: _tipo == 'meses' ? (_cantidad == 1 ? 'mes' : 'meses') : (_cantidad == 1 ? 'clase' : 'clases'),
            alCambiar: (v) => setState(() => _cantidad = v.toInt()),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _precio,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            decoration: InputDecoration(labelText: 'Precio total', prefixText: '${Moneda.s} '),
          ),
          if (_tipo == 'clases') ...[
            const SizedBox(height: 14),
            Text(
              'Las clases vencen a los',
              style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
            ),
            SelectorNumero(valor: _vence, min: 1, max: 24, etiqueta: _vence == 1 ? 'mes' : 'meses', alCambiar: (v) => setState(() => _vence = v.toInt())),
          ],
          const SizedBox(height: 14),
          Text(
            'Para quién',
            style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
          ),
          const SizedBox(height: 2),
          Text('Sin elegir nada, es para todos. Puedes combinar equipos y personas.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Todos'),
                selected: _equipos.isEmpty && _personas.isEmpty,
                onSelected: (_) => setState(() {
                  _equipos.clear();
                  _personas.clear();
                }),
              ),
              for (final e in widget.equipos)
                FilterChip(label: Text(e), selected: _equipos.contains(e), onSelected: (v) => setState(() => v ? _equipos.add(e) : _equipos.remove(e))),
            ],
          ),
          const SizedBox(height: 4),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Symbols.person_search_rounded),
            title: Text(_personas.isEmpty ? 'Personas específicas' : '${_personas.length} ${_personas.length == 1 ? 'persona' : 'personas'}'),
            subtitle: _personas.isEmpty
                ? const Text('Para darle este plan solo a algunas personas')
                : Text([for (final u in _personas) widget.gente[u] ?? u].join(', '), maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Symbols.chevron_right_rounded),
            onTap: widget.gente.isEmpty ? null : _elegirPersonas,
          ),
          const SizedBox(height: 16),
          AnimatedSwitcher(
            duration: Movimiento.corto,
            child: Container(
              key: ValueKey(_ejemplo),
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
              child: Text(_ejemplo, style: TextStyle(height: 1.4, color: p.sobreSuave)),
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: valido
                ? () => Navigator.of(context).pop(<String, Object?>{
                    'id': o['id'],
                    'nombre': _nombre.text.trim(),
                    'tipo': _tipo,
                    'cantidad': _cantidad,
                    'precio': _monto,
                    'venceMeses': _vence,
                    'equipos': _equipos.toList(),
                    'personas': _personas.toList(),
                  })
                : null,
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}

/// Subsección para elegir personas con buscador.
/// Reemplaza el bottom sheet con campo de búsqueda para evitar cierres accidentales al escribir.
class ElegirPersonasScreen extends StatefulWidget {
  const ElegirPersonasScreen({super.key, required this.gente, required this.seleccionadas, required this.alGuardar});
  final Map<String, String> gente;
  final Set<String> seleccionadas;
  final void Function(Set<String>) alGuardar;

  @override
  State<ElegirPersonasScreen> createState() => _ElegirPersonasScreenState();
}

class _ElegirPersonasScreenState extends State<ElegirPersonasScreen> {
  final sel = <String>{};
  final _buscar = TextEditingController();
  var q = '';

  @override
  void initState() {
    super.initState();
    sel.addAll(widget.seleccionadas);
  }

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.gente.entries.where((e) => '${e.value} ${e.key}'.toLowerCase().contains(q.toLowerCase())).toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: const Text('Elegir personas', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: CampoBusqueda(
                controller: _buscar,
                hint: 'Buscar persona',
                onChanged: (v) => setState(() => q = v),
              ),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (final e in l)
                    CheckboxListTile(
                      value: sel.contains(e.key),
                      title: Text(e.value),
                      subtitle: e.value == e.key ? null : Text('@${e.key}'),
                      onChanged: (v) => setState(() => v == true ? sel.add(e.key) : sel.remove(e.key)),
                    ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: () => widget.alGuardar(sel), child: Text(sel.isEmpty ? 'Sin personas' : 'Listo (${sel.length})')),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
