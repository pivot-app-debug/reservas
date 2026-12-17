import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/encabezado_seccion.dart' show TarjetaCrear;
import '../core/esqueleto.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import 'tesoreria_repo.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/grupo_conectado.dart';
import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

/// Cobros del banco (Victor, 2026-11-26): mantenimiento, notificaciones SMS y
/// otras comisiones que el banco descuenta solo. Cada mes (o cada año) la app
/// registra el egreso en su cuenta, así el saldo coincide con el estado de
/// cuenta. Si el cobro empezó antes, se registran también los meses pasados.
class CobrosProgramadosScreen extends StatefulWidget {
  const CobrosProgramadosScreen({super.key, required this.repo, required this.cuentas});
  final TesoreriaRepo repo;

  /// Cuentas activas {id, nombre}.
  final List<Map<String, dynamic>> cuentas;

  @override
  State<CobrosProgramadosScreen> createState() => _CobrosProgramadosScreenState();
}

class _CobrosProgramadosScreenState extends State<CobrosProgramadosScreen> {
  List<Map<String, dynamic>>? _cobros;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.repo.accion('cobros');
      if (mounted) setState(() => _cobros = [for (final c in (r['cobros'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)]);
    } catch (e) {
      if (!mounted) return;
      setState(() => _cobros ??= const []);
      _aviso(e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.', error: true);
    }
  }

  void _aviso(String t, {bool error = false}) => Avisos(context).mostrar(t, error: error);

  String _cuenta(Object? id) => '${widget.cuentas.where((c) => '${c['id']}' == '$id').firstOrNull?['nombre'] ?? 'Cuenta'}';

  Future<void> _editar([Map<String, dynamic>? c]) async {
    if (widget.cuentas.isEmpty) {
      _aviso('Primero crea una cuenta en Finanzas.', error: true);
      return;
    }
    final datos = await Navigator.of(context).push<Map<String, Object?>>(
      MaterialPageRoute(
        builder: (_) => _EditorCobroScreen(cuentas: widget.cuentas, cobro: c),
      ),
    );
    if (datos == null) return;
    setState(() => _ocupado = true);
    try {
      final r = await widget.repo.accion('guardarCobro', datos);
      final g = (r['generados'] as num?)?.toInt() ?? 0;
      _aviso(g == 0 ? 'Guardado' : (g == 1 ? 'Guardado: se registró 1 cobro' : 'Guardado: se registraron $g cobros'));
      await _cargar();
    } catch (e) {
      _aviso(e is ApiException ? e.message : 'No se pudo guardar.', error: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _quitar(Map<String, dynamic> c) async {
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Dejar de registrar "${c['nombre']}"?'),
        content: const Text('Desde hoy la app ya no lo registra. Lo que ya se registró queda en la cuenta.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Dejar de registrar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await widget.repo.accion('quitarCobro', {'id': c['id']});
      await _cargar();
    } catch (e) {
      _aviso(e is ApiException ? e.message : 'No se pudo completar.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _cobros;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Cobros del banco', style: TextStyle(fontWeight: FontWeight.w700)),
        ocupado: _ocupado,
      ),
      body: l == null
          ? const Esqueleto(forma: FormaEsqueleto.lista)
          : ListView(
              padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
              children: [
                const BannerAyuda(
                  clave: 'cobros_banco',
                  titulo: 'Para qué sirve',
                  texto: 'Sirve para que los saldos no se descuadren: registra los cobros de mantenimiento del banco, los que se repiten cada mes o uno que viste una sola vez. Pivot registra los que se repiten cada mes por su cuenta.',
                  pasos: [
                    (Symbols.receipt_long_rounded, 'Pon el monto total que aparece en el estado de cuenta, con IVA.'),
                    (Symbols.history_rounded, 'Si el cobro viene de antes, elige desde qué mes: se registran también esos meses.'),
                    (Symbols.block_rounded, 'Si el banco deja de cobrarlo, quítalo: lo ya registrado queda.'),
                  ],
                ),
                const SizedBox(height: 8),
                // Sin cobros: tarjeta para crear, como en Clases; con cobros, el FAB (Victor, 2026-12-05).
                if (l.isEmpty)
                  TarjetaCrear(
                    icono: Symbols.account_balance_rounded,
                    seccion: 'recaudacion',
                    titulo: 'Todavía no hay cobros del banco',
                    texto: 'Registra un cobro que se repite cada mes o uno que viste una sola vez en el estado de cuenta.',
                    boton: 'Agregar un cobro del banco',
                    alTocar: _ocupado ? null : () => _editar(),
                  ),
                for (final c in l)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: p.tarjeta,
                      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        onTap: () => _editar(c),
                        leading: Icon(Symbols.account_balance_rounded, color: p.marcaTexto),
                        title: Text('${c['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '${_cuenta(c['cuenta_id'])} · ${c['frecuencia'] == 'anual' ? 'cada año' : 'cada mes'}, el día ${c['dia']} · desde ${'${c['desde']}'.substring(5, 7)}/${'${c['desde']}'.substring(0, 4)}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(plata((c['monto'] as num?) ?? num.tryParse('${c['monto']}') ?? 0), style: const TextStyle(fontWeight: FontWeight.w800)),
                            IconButton(
                              tooltip: 'Dejar de registrar',
                              icon: Icon(Symbols.close_rounded, color: p.textoSecundario),
                              onPressed: () => _quitar(c),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
      floatingActionButton: l == null || l.isEmpty
          ? null
          : FloatingActionButton(tooltip: 'Agregar un cobro del banco', onPressed: _ocupado ? null : () => _editar(), child: const Icon(Symbols.add_rounded)),
    );
  }
}

class _EditorCobroScreen extends StatefulWidget {
  const _EditorCobroScreen({required this.cuentas, this.cobro});
  final List<Map<String, dynamic>> cuentas;
  final Map<String, dynamic>? cobro;

  @override
  State<_EditorCobroScreen> createState() => _EditorCobroScreenState();
}

class _EditorCobroScreenState extends State<_EditorCobroScreen> {
  static const _meses = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];

  late final _nombre = TextEditingController(text: '${widget.cobro?['nombre'] ?? ''}');
  late final _monto = TextEditingController(text: widget.cobro == null ? '' : '${widget.cobro!['monto']}');
  late String _cuenta = '${widget.cobro?['cuenta_id'] ?? widget.cuentas.first['id']}';
  late String _frecuencia = '${widget.cobro?['frecuencia'] ?? 'mensual'}';
  late int _dia = (widget.cobro?['dia'] as num?)?.toInt() ?? 1;
  late DateTime _desde = DateTime.tryParse('${widget.cobro?['desde'] ?? ''}') ?? DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void dispose() {
    _nombre.dispose();
    _monto.dispose();
    super.dispose();
  }

  void _guardar() {
    Navigator.of(context).pop(<String, Object?>{
      if (widget.cobro != null) 'id': widget.cobro!['id'],
      'nombre': _nombre.text.trim(),
      'monto': num.tryParse(_monto.text.trim().replaceAll(',', '.')) ?? 0,
      'cuentaId': _cuenta,
      'frecuencia': _frecuencia,
      'dia': _dia,
      'desde': '${_desde.year}-${_desde.month.toString().padLeft(2, '0')}-01',
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(widget.cobro == null ? 'Nuevo cobro del banco' : 'Editar cobro', style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, 16 + BarraAbajo.fundido),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('La app lo registra sola como gasto de la cuenta, con el IVA incluido en el monto.', style: TextStyle(color: p.textoSecundario)),
              const SizedBox(height: 16),
              TextField(
                controller: _nombre,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'Qué cobra el banco', hintText: 'Por ejemplo: mantenimiento de la cuenta'),
              ),
              TextField(
                controller: _monto,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Monto total (con IVA)'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _cuenta,
                decoration: const InputDecoration(labelText: 'De la cuenta'),
                items: [for (final x in widget.cuentas) DropdownMenuItem(value: '${x['id']}', child: Text('${x['nombre']}'))],
                onChanged: (v) => setState(() => _cuenta = v ?? _cuenta),
              ),
              const SizedBox(height: 12),
              GrupoConectado<String>(
                segments: const [
                  ButtonSegment(value: 'mensual', label: Text('Cada mes')),
                  ButtonSegment(value: 'anual', label: Text('Cada año')),
                ],
                selected: {_frecuencia},
                onSelectionChanged: (v) => setState(() => _frecuencia = v.first),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _dia,
                decoration: const InputDecoration(labelText: 'Día del mes en que cobra'),
                items: [for (var d = 1; d <= 28; d++) DropdownMenuItem(value: d, child: Text('Día $d'))],
                onChanged: (v) => setState(() => _dia = v ?? _dia),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                onPressed: () async {
                  final d = await elegirFecha(
                    context: context,
                    initialDate: _desde,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 366)),
                    helpText: '¿Desde cuándo cobra?',
                  );
                  if (d != null) setState(() => _desde = DateTime(d.year, d.month));
                },
                icon: const Icon(Symbols.event_rounded),
                label: Text('Desde ${_meses[_desde.month - 1]} de ${_desde.year}'),
              ),
              const SizedBox(height: 6),
              Text(
                'Si eliges un mes pasado, se registran también los cobros de esos meses. Después revisa que la cuenta siga igual al estado de cuenta.',
                style: TextStyle(fontSize: 13, color: p.textoSecundario),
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
            child: FilledButton(onPressed: _guardar, child: const Text('Guardar')),
          ),
        ),
      ),
    );
  }
}
