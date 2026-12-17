import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../ajustes/componentes.dart';
import '../core/api.dart';
import '../core/encabezado_seccion.dart' show TarjetaCrear;
import '../core/esqueleto.dart';
import '../core/tema.dart';
import '../core/xlsx.dart';
import 'pago_coaches_screen.dart';
import 'tesoreria_repo.dart';
import 'tesoreria_screen.dart' show SaldosScreen;
import '../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/asistente.dart';
import '../core/vidrio.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

/// Cierre anual de cuentas (Victor, 2026-11-27). En enero, cualquier Pivot de
/// Finanzas revisa el año anterior en cuatro pasos y lo cierra con candado:
/// después no se pueden registrar, anular ni corregir movimientos de ese año.
/// Lo que se le debe al equipo técnico y los saldos de las personas siguen
/// al año nuevo. No se puede reabrir.
class CierreAnualScreen extends StatefulWidget {
  const CierreAnualScreen({super.key, required this.repo, required this.anio});
  final TesoreriaRepo repo;
  final int anio;

  @override
  State<CierreAnualScreen> createState() => _CierreAnualScreenState();
}

class _CierreAnualScreenState extends State<CierreAnualScreen> {
  Map<String, dynamic>? _r;
  String? _error;
  int _paso = 0;
  bool _cerrando = false;

  static const _titulos = ['Revisión', 'Equipo técnico', 'Saldos', 'Resumen'];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.repo.accion('cierre', {'anio': widget.anio});
      if (mounted) setState(() => _r = r);
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.');
    }
  }

  Map<String, dynamic> get _res => (_r?['resumen'] as Map?)?.cast<String, dynamic>() ?? const {};
  List<Map<String, dynamic>> _lista(String k) => [for (final x in (_res[k] as List? ?? const [])) (x as Map).cast<String, dynamic>()];
  bool get _cerrado => _r?['cerrado'] != null;

  Future<void> _cerrar() async {
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('¿Cerrar las cuentas de ${widget.anio}?'),
        content: Text(
          'Después no se podrán registrar, anular ni corregir movimientos de ${widget.anio}, y no se puede reabrir. '
          'Lo que se le debe al equipo técnico y los saldos de cada persona pasan a ${widget.anio + 1}.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Cerrar el año')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _cerrando = true);
    try {
      final r = await widget.repo.accion('cerrarAnio', {'anio': widget.anio});
      if (!mounted) return;
      setState(() => _r = r);
      Avisos(context).mostrar('Listo: las cuentas de ${widget.anio} quedaron cerradas.');
    } catch (e) {
      if (mounted) Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo cerrar.', error: true);
    } finally {
      if (mounted) setState(() => _cerrando = false);
    }
  }

  Future<void> _exportar() async {
    final r = _res;
    final meses = ((r['meses'] as Map?) ?? const {}).cast<String, dynamic>();
    final cats = ((r['categorias'] as Map?) ?? const {}).cast<String, dynamic>();
    final bytes = crearXlsx([
      HojaXlsx(
        'Resumen',
        [
          const ['Concepto', 'Monto'],
          ['Ingresos', (r['ingresos'] as num?) ?? 0],
          ['Gastos', (r['egresos'] as num?) ?? 0],
          ['Resultado del año', (r['resultado'] as num?) ?? 0],
          ['Saldo al 31 de diciembre', (r['saldoFinal'] as num?) ?? 0],
          for (final c in _lista('cuentas')) ['Cuenta: ${c['nombre']}', (c['saldo'] as num?) ?? 0],
        ],
        anchos: const [34, 14],
      ),
      HojaXlsx(
        'Por mes',
        [
          const ['Mes', 'Ingresos', 'Gastos'],
          for (final k in meses.keys.toList()..sort()) [k, (meses[k]['ingresos'] as num?) ?? 0, (meses[k]['egresos'] as num?) ?? 0],
        ],
        anchos: const [12, 14, 14],
      ),
      HojaXlsx(
        'Por categoría',
        [
          const ['Categoría', 'Ingresos', 'Gastos'],
          for (final k in cats.keys) [k, (cats[k]['ingresos'] as num?) ?? 0, (cats[k]['egresos'] as num?) ?? 0],
        ],
        anchos: const [24, 14, 14],
      ),
      HojaXlsx(
        'Pasan al año nuevo',
        [
          const ['Persona', 'Qué', 'Monto'],
          for (final x in _lista('tecnico')) [x['nombre'], 'Se le debe (equipo técnico)', (x['monto'] as num?) ?? 0],
          for (final x in _lista('deben')) [x['nombre'], 'Debe', (x['saldo'] as num?) ?? 0],
          for (final x in _lista('aFavor')) [x['nombre'], 'Tiene a favor', (x['saldo'] as num?) ?? 0],
        ],
        anchos: const [26, 28, 14],
      ),
    ]);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', name: 'cierre.xlsx')],
        fileNameOverrides: ['cierre-${widget.anio}.xlsx'],
        subject: 'Cierre de cuentas ${widget.anio}',
      ),
    );
  }

  /// Escapa un campo de CSV con comillas si hace falta (Victor, 2026-12-16).
  static String _campoCsv(Object? v) {
    final s = '${v ?? ''}';
    return s.contains(RegExp(r'[",\n\r]')) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  /// CSV de reemplazo por si el servidor no manda el texto (Victor, 2026-12-16).
  static String _csvDesdeFilas(Object? filas) {
    const cabecera = ['Fecha', 'Tipo', 'Monto', 'Cuenta', 'Cuenta destino', 'Categoría', 'Descripción', 'Persona', 'Anulado', 'Motivo anulación'];
    final lineas = [cabecera.join(',')];
    if (filas is List) {
      for (final f in filas) {
        if (f is List) lineas.add(f.map(_campoCsv).join(','));
      }
    }
    return '\uFEFF${lineas.join('\n')}';
  }

  /// Movimientos del año en CSV (Victor, 2026-12-16), con la misma
  /// exportación de Ver movimientos y el rango del año.
  Future<void> _exportarMovimientosCsv() async {
    try {
      final r = await widget.repo.accion('exportar', {'desde': '${widget.anio}-01-01', 'hasta': '${widget.anio}-12-31'});
      final csv = '${r['csv'] ?? ''}';
      final bytes = utf8.encode(csv.isNotEmpty ? csv : _csvDesdeFilas(r['filas']));
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'text/csv', name: 'movimientos-${widget.anio}.csv')],
          fileNameOverrides: ['movimientos-${widget.anio}.csv'],
          subject: 'Movimientos de ${widget.anio}',
        ),
      );
    } catch (e) {
      if (mounted) Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo descargar. Revisa tu conexión.', error: true);
    }
  }

  /// Saldos y deudas al 31/12 en CSV (Victor, 2026-12-16), armado con el
  /// resumen del cierre: quién debe, quién tiene a favor y la deuda al equipo
  /// técnico. No hace cuentas nuevas: usa los montos tal cual vienen.
  Future<void> _exportarSaldosCsv() async {
    final lineas = <String>['Tipo,Persona,Monto'];
    for (final x in _lista('deben')) {
      final s = ((x['saldo'] as num?) ?? 0).abs();
      lineas.add([_campoCsv('Debe'), _campoCsv('${x['nombre'] ?? ''}'), _campoCsv(s.toStringAsFixed(2))].join(','));
    }
    for (final x in _lista('aFavor')) {
      final s = (x['saldo'] as num?) ?? 0;
      lineas.add([_campoCsv('A favor'), _campoCsv('${x['nombre'] ?? ''}'), _campoCsv(s.toStringAsFixed(2))].join(','));
    }
    for (final x in _lista('tecnico')) {
      final s = (x['monto'] as num?) ?? 0;
      lineas.add([_campoCsv('Se le debe (equipo técnico)'), _campoCsv('${x['nombre'] ?? ''}'), _campoCsv(s.toStringAsFixed(2))].join(','));
    }
    try {
      final bytes = utf8.encode('\uFEFF${lineas.join('\n')}');
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'text/csv', name: 'saldos-${widget.anio}.csv')],
          fileNameOverrides: ['saldos-${widget.anio}.csv'],
          subject: 'Saldos y deudas al 31/12/${widget.anio}',
        ),
      );
    } catch (e) {
      if (mounted) Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo descargar. Revisa tu conexión.', error: true);
    }
  }

  /// Abre el pago al equipo técnico y recarga el cierre al volver (Victor, 2026-12-16).
  Future<void> _abrirPagoCoaches() async {
    await SubAjustes.abrir<void>(context, PagoCoachesScreen(sesion: widget.repo.sesion));
    if (mounted) await _cargar();
  }

  /// Abre Saldos de personas y recarga el cierre al volver (Victor, 2026-12-16).
  Future<void> _abrirSaldos() async {
    await SubAjustes.abrir<void>(context, SaldosScreen(repo: widget.repo, cuentas: _lista('cuentas')));
    if (mounted) await _cargar();
  }

  /// Descargas del cierre (Victor, 2026-12-16). Están en el paso final y
  /// también cuando el año ya está cerrado.
  Widget _descargas() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      OutlinedButton.icon(onPressed: _exportar, icon: const Icon(Symbols.download_rounded), label: const Text('Descargar Excel')),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: _exportarMovimientosCsv,
        icon: const Icon(Symbols.description_rounded),
        label: const Text('Descargar movimientos del año (CSV)'),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: _exportarSaldosCsv, icon: const Icon(Symbols.description_rounded), label: const Text('Descargar saldos y deudas (CSV)')),
    ],
  );

  bool _adelante = true;

  void _ir(int d) => setState(() {
    _adelante = d > 0;
    _paso += d;
  });

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    // Los cuatro pasos con el marco de todos los asistentes (mockup «Asistente», Victor 2026-12-11).
    return AnimatedSwitcher(
      duration: Movimiento.medio,
      child: _r != null && !_cerrado
          ? KeyedSubtree(key: const ValueKey('pasos'), child: _pasos(context, p))
          : Scaffold(
              key: const ValueKey('marco'),
              // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
              extendBodyBehindAppBar: true,
              appBar: BarraPivot(title: Text('Cierre de ${widget.anio}')),
              body: AnimatedSwitcher(
                duration: Movimiento.medio,
                child: _r == null
                    ? (_error == null
                          ? const Esqueleto(forma: FormaEsqueleto.tarjetas, key: ValueKey('c'))
                          : Center(key: const ValueKey('e'), child: Text(_error!)))
                    : _vistaCerrada(context, p),
              ),
            ),
    );
  }

  Widget _vistaCerrada(BuildContext context, PivotPaleta p) => ListView(
    key: const ValueKey('cerrado'),
    padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
    children: [
      Icon(Symbols.lock_outline_rounded, size: 48, color: p.marcaTexto),
      const SizedBox(height: 8),
      Text(
        'Las cuentas de ${widget.anio} están cerradas',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.texto),
      ),
      const SizedBox(height: 16),
      ..._resumen(p),
      const SizedBox(height: 16),
      _descargas(),
    ],
  );

  Widget _pasos(BuildContext context, PivotPaleta p) {
    final ultimo = _paso == _titulos.length - 1;
    return Asistente(
      titulo: 'Cierre de ${widget.anio}',
      indice: _paso,
      total: _titulos.length,
      tituloPaso: _titulos[_paso],
      clavePaso: _paso,
      adelante: _adelante,
      alAtras: () => _ir(-1),
      textoBoton: ultimo ? 'Cerrar ${widget.anio}' : 'Siguiente',
      ocupado: _cerrando,
      alContinuar: ultimo ? _cerrar : () => _ir(1),
      cuerpo: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: switch (_paso) {
          0 => _revision(p),
          1 => _tecnico(p),
          2 => _saldos(p),
          _ => [
            ..._resumen(p),
            const SizedBox(height: 4),
            _texto(
              p,
              'Después de cerrar no se pueden registrar, anular ni corregir movimientos de ${widget.anio}, y el año no se reabre. '
              'Lo que no se cobre o pague queda para ${widget.anio + 1}.',
            ),
            _descargas(),
          ],
        },
      ),
    );
  }

  Widget _texto(PivotPaleta p, String t) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(t, style: TextStyle(color: p.textoSecundario)),
  );

  Widget _fila(PivotPaleta p, IconData i, String titulo, String valor, {String? sub}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: p.tarjeta,
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
      child: ListTile(
        leading: Icon(i, color: p.marcaTexto),
        title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: sub == null ? null : Text(sub),
        trailing: Text(valor, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
    ),
  );

  List<Widget> _revision(PivotPaleta p) {
    final cuentas = _lista('cuentas');
    final faltan = cuentas.where((c) => c['conciliada'] != true).length;
    return [
      _texto(p, 'Aquí solo se revisa y se cierra el año: nada se cobra ni se paga solo.'),
      _texto(
        p,
        faltan == 0
            ? 'Todas las cuentas están conciliadas. Revisa que los saldos al 31 de diciembre coincidan con lo que hay en cada cuenta.'
            : 'Te recomendamos conciliar las cuentas antes de cerrar: compara cada saldo con lo que de verdad hay en la cuenta. Falta${faltan == 1 ? '' : 'n'} $faltan.',
      ),
      for (final c in cuentas)
        _fila(
          p,
          c['conciliada'] == true ? Symbols.check_circle_outline_rounded : Symbols.error_outline_rounded,
          '${c['nombre']}',
          plata((c['saldo'] as num?) ?? 0),
          sub: c['conciliada'] == true ? 'Conciliada · saldo al 31 de diciembre' : 'Sin conciliar · saldo al 31 de diciembre',
        ),
    ];
  }

  List<Widget> _tecnico(PivotPaleta p) {
    final l = _lista('tecnico');
    return [
      if (l.isEmpty)
        // Mismo recuadro que el resto de vacíos (Victor, 2026-12-17).
        const TarjetaCrear(
          icono: Symbols.sports_rounded,
          seccion: 'recaudacion',
          titulo: 'Equipo técnico al día',
          texto: 'No se le debe nada al equipo técnico.',
        )
      else
        _texto(p, 'Esto es lo que todavía se le debe al equipo técnico. Si no se paga antes de cerrar, la deuda pasa a ${widget.anio + 1}.'),
      for (final x in l) _fila(p, Symbols.sports_rounded, '${x['nombre']}', plata((x['monto'] as num?) ?? 0)),
      if (l.isNotEmpty) ...[
        const SizedBox(height: 4),
        OutlinedButton.icon(onPressed: _abrirPagoCoaches, icon: const Icon(Symbols.sports_rounded), label: const Text('Pagar al equipo técnico')),
      ],
    ];
  }

  List<Widget> _saldos(PivotPaleta p) {
    final deben = _lista('deben'), aFavor = _lista('aFavor');
    return [
      _texto(p, 'Los saldos de cada persona no se borran: pasan tal cual a ${widget.anio + 1}.'),
      if (deben.isEmpty && aFavor.isEmpty)
        // Mismo recuadro que el resto de vacíos (Victor, 2026-12-17).
        const TarjetaCrear(
          icono: Symbols.account_balance_wallet_rounded,
          seccion: 'recaudacion',
          titulo: 'Sin saldos pendientes',
          texto: 'Nadie tiene saldo pendiente.',
        ),
      for (final x in deben) _fila(p, Symbols.trending_down_rounded, '${x['nombre']}', plata(((x['saldo'] as num?) ?? 0).abs()), sub: 'Debe'),
      for (final x in aFavor) _fila(p, Symbols.trending_up_rounded, '${x['nombre']}', plata((x['saldo'] as num?) ?? 0), sub: 'Tiene a favor'),
      const SizedBox(height: 4),
      OutlinedButton.icon(onPressed: _abrirSaldos, icon: const Icon(Symbols.account_balance_wallet_rounded), label: const Text('Ir a saldos de personas')),
    ];
  }

  List<Widget> _resumen(PivotPaleta p) {
    final r = _res;
    num n(String k) => (r[k] as num?) ?? 0;
    return [
      _fila(p, Symbols.south_west_rounded, 'Ingresos', plata(n('ingresos'))),
      _fila(p, Symbols.north_east_rounded, 'Gastos', plata(n('egresos'))),
      _fila(p, Symbols.equalizer_rounded, 'Resultado del año', plata(n('resultado'))),
      _fila(p, Symbols.account_balance_wallet_rounded, 'Saldo al 31 de diciembre', plata(n('saldoFinal'))),
      _texto(p, 'Si las cuentas de la liga son visibles para todo el equipo, este resumen también lo será (solo totales, sin datos de personas).'),
    ];
  }
}
