import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/config_liga.dart';
import '../core/esqueleto.dart';
import '../core/fechas.dart';
import '../core/moneda.dart';
import '../core/tema.dart';
import '../eventos/widgets_comunes.dart';
import 'equipo_repo.dart';
import 'equipo_modelos.dart';
import 'inventario_screen.dart' show tieneEquipoPropio;
import '../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/espacio_barra.dart';
import '../core/vidrio.dart';
import '../core/toast.dart';
import '../core/dialogo.dart';

/// Registrar un pago a mano (Victor, 2026-11-21). Subsección (antes era un
/// panel que tardaba en abrir): se abre al instante y carga precios y meses
/// detrás.
/// Sin pills (Victor, 2026-12-12): la pantalla registra la mensualidad de uno o
/// varios meses de una vez y no muestra los meses que ya están pagados o no
/// paga. El saldo a favor no se carga a mano: se genera solo cuando alguien paga
/// de más o cuando en Finanzas se registra un pago.
class RegistrarPagoScreen extends StatefulWidget {
  const RegistrarPagoScreen({super.key, required this.repo, required this.persona});
  final EquipoRepo repo;
  final Integrante persona;

  /// Últimos 6 meses, este y los próximos 6.
  static List<DateTime> meses() {
    final h = Fechas.hoy();
    return [for (var i = -6; i <= 6; i++) DateTime(h.year, h.month + i)];
  }

  /// 'AAAA-MM', la misma clave que devuelve `adminMesesCuota`.
  static String clave(DateTime m) => '${m.year}-${m.month.toString().padLeft(2, '0')}';

  @override
  State<RegistrarPagoScreen> createState() => _RegistrarPagoScreenState();
}

class _RegistrarPagoScreenState extends State<RegistrarPagoScreen> {
  /// Cómo paga su equipo (Victor, 2026-12-10): la pantalla registra lo que su
  /// equipo cobra. Sin pills (Victor, 2026-12-12): mensualidad cuando el equipo
  /// cobra por mes, y clase solo cuando cobra por clase o por equipamiento.
  String get _modo => '${ConfigLiga.de(widget.repo.sesion).cobroEquipo(widget.persona.categoria)['modo']}';
  bool get _conMensual =>
      const {'mes', 'elige', 'segun_equipamiento'}.contains(_modo) && !(_modo == 'segun_equipamiento' && !tieneEquipoPropio(widget.persona.m));
  bool get _conClase => const {'clase', 'elige', 'segun_equipamiento'}.contains(_modo);
  late var _tipo = _conMensual ? 'mensual' : (_conClase ? 'clase' : 'mensual');

  ConfigLiga get _config => ConfigLiga.de(widget.repo.sesion);

  /// Medios activos que configuró la liga; si no hay ninguno, solo efectivo
  /// (Victor, 2026-12-17).
  List<String> get _formas {
    final l = _config.mediosActivos.map((m) => m.nombre).toList();
    return l.isEmpty ? const ['Efectivo'] : l;
  }

  /// Meses elegidos, por clave 'AAAA-MM': se pueden cargar varios adelantados.
  final Set<String> _meses = {};
  late String _forma;
  String? _clase;
  final _monto = TextEditingController();
  final _notas = TextEditingController();
  Map<String, dynamic>? _datos;

  /// Estado de cada mes ('pagado', 'no_paga', 'en_revision' o ''). Vacío si no
  /// se pudo leer: ahí se muestran todos y el servidor igual no deja registrar
  /// un mes que ya está pagado.
  Map<String, String>? _estadosMes;
  bool _sinEstadoMeses = false;
  String? _error;
  bool _guardando = false, _montoTocado = false;

  @override
  void initState() {
    super.initState();
    _forma = _formas.first;
    _cargar();
  }

  @override
  void dispose() {
    _monto.dispose();
    _notas.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    final clasesF = widget.repo.clasesParaPago(widget.persona);
    final mesesF = _cargarMeses();
    try {
      final d = await clasesF;
      if (!mounted) return;
      setState(() => _datos = d);
      _sugerirMonto();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    }
    await mesesF;
  }

  Future<void> _cargarMeses() async {
    try {
      final m = await widget.repo.mesesCuota(widget.persona);
      if (!mounted) return;
      setState(() {
        _estadosMes = m;
        _elegirMesInicial();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _estadosMes = const {};
        _sinEstadoMeses = true;
        _elegirMesInicial();
      });
    }
  }

  /// Meses que se pueden elegir: sin los pagados y sin los que no paga.
  List<DateTime> get _mesesVisibles {
    final e = _estadosMes;
    if (e == null) return RegistrarPagoScreen.meses();
    return [
      for (final m in RegistrarPagoScreen.meses())
        if (e[RegistrarPagoScreen.clave(m)] != 'pagado' && e[RegistrarPagoScreen.clave(m)] != 'no_paga') m,
    ];
  }

  /// Primer mes para pagar: el de hoy si se debe, si no el siguiente que se deba.
  void _elegirMesInicial() {
    final visibles = _mesesVisibles;
    if (visibles.isEmpty || _meses.isNotEmpty) return;
    final h = Fechas.hoy();
    final hoy = DateTime(h.year, h.month);
    // Un mes en revisión no viene elegido: ya tiene un comprobante (QA-061).
    final libres = [
      for (final m in visibles)
        if (!_enRevision(m)) m,
    ];
    if (libres.isEmpty) return;
    _meses.add(RegistrarPagoScreen.clave(libres.firstWhere((m) => !m.isBefore(hoy), orElse: () => libres.last)));
  }

  bool _enRevision(DateTime m) => _estadosMes?[RegistrarPagoScreen.clave(m)] == 'en_revision';

  List<DateTime> get _mesesEnOrden => [
    for (final m in RegistrarPagoScreen.meses())
      if (_meses.contains(RegistrarPagoScreen.clave(m))) m,
  ];

  List<Map<String, dynamic>> get _clases => [for (final c in (_datos?['clases'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)];

  /// Precio de un mes (mensualidad) o de la clase elegida.
  double get _precio => switch (_tipo) {
    'mensual' => ((_datos?['precioMensual'] as num?) ?? 0).toDouble(),
    'clase' => ((_clases.where((c) => c['idEvento'] == _clase).firstOrNull?['monto'] as num?) ?? (_datos?['precioPorClase'] as num?) ?? 0).toDouble(),
    _ => 0,
  };

  void _sugerirMonto() {
    if (_montoTocado) return;
    final v = _precio;
    _monto.text = v > 0 ? v.toStringAsFixed(2) : '';
    setState(() {});
  }

  double get _valor => double.tryParse(_monto.text.replaceAll(',', '.')) ?? 0;

  /// Lo que se va a registrar: el monto por el número de meses elegidos.
  double get _total => _tipo == 'mensual' ? _valor * _meses.length : _valor;

  void _alternarMes(DateTime m) {
    final k = RegistrarPagoScreen.clave(m);
    setState(() {
      if (_meses.contains(k)) {
        _meses.remove(k);
      } else {
        _meses.add(k);
      }
    });
  }

  /// Un equipo que cobra por mes y por clase: la clase se registra desde acá,
  /// sin volver a las pills (Victor, 2026-12-12).
  void _cambiarTipo() {
    setState(() {
      _tipo = _tipo == 'mensual' ? 'clase' : 'mensual';
      _montoTocado = false;
      _error = null;
    });
    _sugerirMonto();
  }

  String get _textoBoton {
    if (_guardando) return 'Guardando…';
    final total = '${Moneda.s}${_total.toStringAsFixed(2)}';
    if (_tipo != 'mensual' || _meses.isEmpty) return 'Registrar $total';
    // Con el año si no es el de hoy (QA-063: junio de 2026 y de 2027 se leían igual).
    final m = _mesesEnOrden.first;
    final nombreMes = m.year == Fechas.hoy().year ? Fechas.mes(m) : '${Fechas.mes(m)} de ${m.year}';
    if (_meses.length == 1) return 'Registrar $total de $nombreMes';
    return 'Registrar $total de ${_meses.length} meses';
  }

  /// null = no hacer nada; 'aprobar' = aprobar la pendiente; 'manual' = registrar este y anular la pendiente.
  Future<String?> _preguntarPendiente(String mensaje) => mostrarDialogo<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Ya hay un pago pendiente'),
      content: Text(
        '$mensaje Para que no quede cobrado dos veces, aprueba ese pago o registra este y la solicitud pendiente se anula. A la persona le llega un aviso.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('Volver')),
        TextButton(onPressed: () => Navigator.of(c).pop('manual'), child: const Text('Registrar este')),
        FilledButton(onPressed: () => Navigator.of(c).pop('aprobar'), child: const Text('Aprobar el pendiente')),
      ],
    ),
  );

  Future<void> _guardar() async {
    if (_valor <= 0) return _aviso('Indica el monto.', error: true);
    if (_tipo == 'clase' && _clase == null) return _aviso('Elige la clase.', error: true);
    if (_tipo == 'mensual' && _meses.isEmpty) return _aviso('Elige al menos un mes.', error: true);
    setState(() {
      _guardando = true;
      _error = null;
    });
    final meses = _tipo == 'mensual' ? _mesesEnOrden : const <DateTime>[];
    final fallidos = <String>[];
    // Un registro por mes (Victor, 2026-12-12): cada uno con su movimiento en
    // Tesorería y, si paga de más, con lo que sobra a favor de ese mes.
    for (final m in _tipo == 'mensual' ? meses : <DateTime?>[null]) {
      Future<void> registrar({bool anular = false}) => widget.repo.registrarPago(
        widget.persona,
        mes: m ?? _mesDeLaClase,
        monto: _valor,
        forma: _forma,
        notas: _notas.text,
        tipo: _tipo,
        idEvento: _tipo == 'clase' ? _clase : null,
        anularPendiente: anular,
      );
      try {
        try {
          await registrar();
        } on PagoPendiente catch (x) {
          // Pagos dobles (Victor, 2026-12-15): aprobar la que mandó la persona
          // o registrar este pago y anular la pendiente, con aviso.
          final eleccion = await _preguntarPendiente(x.mensaje);
          if (eleccion == 'aprobar') {
            final r = await widget.repo.sesion.api.post('adminSetEstadoReserva', {
              'adminToken': widget.repo.sesion.adminToken,
              'id': x.idReserva,
              'estado': 'Confirmada',
            });
            if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo aprobar.'}');
          } else if (eleccion == 'manual') {
            await registrar(anular: true);
          } else {
            throw ApiException('No se registró: hay un pago pendiente de revisar.');
          }
        }
      } catch (e) {
        final texto = e is ApiException ? e.message : 'No se pudo registrar. Revisa tu conexión.';
        fallidos.add(m == null ? texto : '${Fechas.mesAnio(m)}: $texto');
      }
    }
    if (!mounted) return;
    setState(() => _guardando = false);
    if (fallidos.isEmpty) {
      Navigator.of(context).pop(true);
      return;
    }
    final total = meses.isEmpty ? 1 : meses.length;
    setState(() {
      _error = fallidos.length == 1 && total == 1 ? fallidos.single : 'Se registraron ${total - fallidos.length} de $total. ${fallidos.join(' ')}';
    });
    // Los meses que sí se registraron dejan de estar en la lista y en la elección.
    await _cargarMeses();
    if (!mounted) return;
    // Si no queda ninguno elegido, se vuelve a proponer el primero que se deba (QA-062).
    setState(() {
      _meses.removeWhere((c) => !_mesesVisibles.any((m) => RegistrarPagoScreen.clave(m) == c));
      _elegirMesInicial();
    });
  }

  /// Una clase se registra en el mes en que se dio, no en el de hoy (QA-060).
  DateTime get _mesDeLaClase {
    final f = DateTime.tryParse('${_clases.where((c) => c['idEvento'] == _clase).firstOrNull?['fecha'] ?? ''}');
    final d = f ?? Fechas.hoy();
    return DateTime(d.year, d.month);
  }

  void _aviso(String t, {bool error = false}) => Avisos(context).mostrar(t, error: error);

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final saldo = ((_datos?['saldo'] as num?) ?? 0).toDouble();
    // Lo que paga de más queda a favor, mes por mes (Victor, 2026-12-12).
    final porMes = _precio > 0 && _valor > _precio ? _valor - _precio : 0.0;
    final sobra = _tipo == 'mensual' ? porMes * _meses.length : porMes;
    Widget titulo(String t) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(
        t,
        style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
      ),
    );
    Widget ayuda(String t) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(t, style: TextStyle(fontSize: 12.5, height: 1.3, color: p.textoSecundario)),
    );
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(title: Text('Pago de ${widget.persona.nombreMostrar}')),
      body: SafeArea(
        top: false,
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, 16 + BarraAbajo.fundido),
          children: [
            if (saldo != 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Etiqueta(
                  icono: saldo > 0 ? Symbols.savings_rounded : Symbols.account_balance_wallet_rounded,
                  texto: saldo > 0 ? 'Tiene ${Moneda.s}${saldo.toStringAsFixed(2)} a favor' : 'Debe ${Moneda.s}${(-saldo).toStringAsFixed(2)}',
                ),
              ),
            AnimatedSize(
              duration: Movimiento.medio,
              curve: Movimiento.curva,
              alignment: Alignment.topCenter,
              child: _tipo == 'mensual' ? _bloqueMeses(titulo, ayuda) : _bloqueClase(titulo),
            ),
            if (_conMensual && _conClase)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 44), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  onPressed: _cambiarTipo,
                  child: Text(_tipo == 'mensual' ? 'Registrar una clase' : 'Volver a la mensualidad'),
                ),
              ),
            titulo('Medio de pago'),
            Wrap(
              spacing: 8,
              children: [for (final f in _formas) ChoiceChip(label: Text(f), selected: f == _forma, onSelected: (_) => setState(() => _forma = f))],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _monto,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: _tipo == 'mensual' && _meses.length > 1 ? 'Monto por mes' : 'Monto', prefixText: '${Moneda.s} '),
              onChanged: (_) => setState(() => _montoTocado = true),
            ),
            if (_tipo == 'mensual' && _meses.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '${_meses.length} meses de ${Moneda.s}${_valor.toStringAsFixed(2)}: ${Moneda.s}${_total.toStringAsFixed(2)}',
                  style: TextStyle(fontSize: 13, color: p.textoSecundario),
                ),
              ),
            if (sobra > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Quedan ${Moneda.s}${sobra.toStringAsFixed(2)} como saldo a favor.', style: TextStyle(fontSize: 13, color: p.marcaTexto)),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _notas,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Notas (opcional)'),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!, style: TextStyle(color: p.marcaTexto)),
              ),
          ],
        ),
      ),
      // El botón va fijo abajo y sube con el teclado (Victor, 2026-12-17),
      // como en Transferencia e Ingreso (Victor, 2026-12-16).
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: BarraAbajo(
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            onPressed: _guardando ? null : _guardar,
            child: Text(_textoBoton),
          ),
        ),
      ),
    );
  }

  /// Meses para elegir, sin los pagados (Victor, 2026-12-12): uno o varios.
  Widget _bloqueMeses(Widget Function(String) titulo, Widget Function(String) ayuda) {
    final p = context.pivot;
    final visibles = _mesesVisibles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        titulo('Meses'),
        ayuda('Elige uno o varios meses. Los que ya están pagados o marcados como no paga no aparecen en la lista.'),
        if (_estadosMes == null)
          const Padding(padding: EdgeInsets.all(8), child: EsqueletoFilas(filas: 2))
        else if (visibles.isEmpty)
          Text('No hay meses por pagar en la lista.', style: TextStyle(color: p.textoSecundario))
        else ...[
          if (_sinEstadoMeses)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text('No se pudo ver qué meses están pagados.', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in visibles)
                FilterChip(
                  // Un mes con comprobante por revisar lo dice (QA-061).
                  label: Text(_enRevision(m) ? '${Fechas.mesAnio(m)} · en revisión' : Fechas.mesAnio(m)),
                  selected: _meses.contains(RegistrarPagoScreen.clave(m)),
                  onSelected: (_) => _alternarMes(m),
                ),
            ],
          ),
          AnimatedSize(
            duration: Movimiento.corto,
            child: _mesesEnOrden.any(_enRevision)
                ? Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      'Ese mes tiene un comprobante subido desde Pivot que todavía no se revisó. Si registras el pago aquí, revisa también el comprobante en Novedades para no cobrarlo dos veces.',
                      style: TextStyle(fontSize: 12.5, height: 1.3, color: p.textoSecundario),
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ],
    );
  }

  /// Clase que quedó debiendo o que pagó sin reserva (equipos que cobran así).
  Widget _bloqueClase(Widget Function(String) titulo) {
    final p = context.pivot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        titulo('Clase'),
        if (_datos == null && _error == null)
          const Padding(padding: EdgeInsets.all(8), child: EsqueletoFilas(filas: 2))
        else if (_clases.isEmpty)
          Text('No hay clases en las últimas semanas.', style: TextStyle(color: p.textoSecundario))
        else
          RadioGroup<String>(
            groupValue: _clase,
            onChanged: (v) {
              setState(() => _clase = v);
              _montoTocado = false;
              _sugerirMonto();
            },
            child: Column(
              children: [
                for (final c in _clases)
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    value: '${c['idEvento']}',
                    enabled: c['estado'] != 'pagada' && c['estado'] != 'pendiente',
                    title: Text('${Fechas.corta(DateTime.parse('${c['fecha']}'))}${'${c['hora']}'.isEmpty ? '' : ' · ${c['hora']}'}'),
                    subtitle: Text('${c['lugar']}'),
                    secondary: switch (c['estado']) {
                      'debe' => Etiqueta(texto: 'Debe ${Moneda.s}${(c['monto'] as num).toStringAsFixed(2)}'),
                      'pagada' => const Etiqueta(texto: 'Pagada', apagada: true),
                      'pendiente' => const Etiqueta(texto: 'Por aprobar', apagada: true),
                      _ => null,
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
