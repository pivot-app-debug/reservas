import '../core/xlsx.dart';

import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/sincroniza.dart';

import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../ajustes/componentes.dart';
import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/campo_busqueda.dart';
import '../core/config_liga.dart';
import '../core/encabezado_seccion.dart' show TarjetaCrear;
import '../core/fechas.dart';
import '../ajustes/herramientas_liga.dart' show FuncionesLiga, TarjetaFuncionActiva;
import '../core/tema.dart';
import '../pivots/buscador_liga.dart';
import '../equipo/equipo_modelos.dart';
import '../equipo/equipo_repo.dart';
import '../eventos/widgets_comunes.dart';
import '../sesion/sesion.dart';
import '../pivots/categorias_screen.dart' show cambiarFondosViaje;
import 'cierre_anual_screen.dart';
import 'cierres_anteriores_screen.dart';
import 'cobros_screen.dart';
import 'revision_screen.dart';
import 'cobros_programados_screen.dart';
import 'pago_coaches_screen.dart';
import 'tesoreria_repo.dart';
import '../core/vidrio.dart';
import '../core/moneda.dart';
import '../core/esqueleto.dart';
import '../core/movimiento.dart';
import '../core/filtros.dart';
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

IconData _iconoCuenta(String t) => switch (t) {
  'efectivo' => Symbols.payments_rounded,
  'deuna' => Symbols.account_balance_wallet_rounded,
  'banco' => Symbols.account_balance_rounded,
  _ => Symbols.savings_rounded,
};

void _aviso(BuildContext context, String t, {bool error = false}) => Avisos(context).mostrar(t, error: error);

String _error(Object e) => e is ApiException ? e.message : 'No se pudo completar. Revisa tu conexión.';

/// Elegir una persona del equipo. Devuelve la persona o null.
/// El buscador va en la barra superior, como en el resto de la app, y la
/// lista de personas se desplaza en el contenido (Victor, 2026-12-16).
Future<Integrante?> elegirPersona(BuildContext context, Sesion s, {String? titulo}) {
  return Navigator.of(context, rootNavigator: true).push<Integrante>(
    RutaPivot<Integrante>(
      fullscreenDialog: true,
      builder: (_) => _ElegirPersonaScreen(sesion: s, titulo: titulo),
    ),
  );
}

class _ElegirPersonaScreen extends StatefulWidget {
  const _ElegirPersonaScreen({required this.sesion, this.titulo});
  final Sesion sesion;
  final String? titulo;

  @override
  State<_ElegirPersonaScreen> createState() => _ElegirPersonaScreenState();
}

class _ElegirPersonaScreenState extends State<_ElegirPersonaScreen> {
  late final EquipoRepo _equipo;
  final _buscar = TextEditingController();
  String _q = '';

  @override
  void initState() {
    super.initState();
    _equipo = EquipoRepo.de(widget.sesion)..cargar();
  }

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final titulo = widget.titulo;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: CampoBusquedaBarra(controller: _buscar, hint: 'Buscar en personas', autofocus: true, onChanged: (v) => setState(() => _q = v.trim())),
      ),
      body: ListenableBuilder(
        listenable: _equipo,
        builder: (context, _) {
          final gente = [
            for (final x in _equipo.personas ?? const <Integrante>[])
              if (_q.isEmpty || x.nombreMostrar.toLowerCase().contains(_q.toLowerCase())) x,
          ]..sort((a, b) => a.nombreMostrar.toLowerCase().compareTo(b.nombreMostrar.toLowerCase()));
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (titulo != null)
                Padding(
                  padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 8),
                  child: Text(titulo, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                ),
              Expanded(
                child: _equipo.personas == null
                    ? Esqueleto(forma: FormaEsqueleto.lista, arriba: titulo == null ? aireArriba(context) : 8)
                    : ListView(
                        padding: EdgeInsets.fromLTRB(16, titulo == null ? aireArriba(context) : 0, 16, 16),
                        children: [
                          for (final x in gente)
                            ListTile(
                              leading: AvatarPersona(nombre: x.nombreMostrar, foto: x.foto, tamano: 36),
                              title: Text(x.nombreMostrar),
                              onTap: () => Navigator.of(context).pop(x),
                            ),
                          if (gente.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'No hay resultados con esa búsqueda',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: p.textoSecundario),
                                  ),
                                  // Con búsqueda activa, se puede quitar y volver a ver a todos (Victor, 2026-12-17).
                                  if (_q.isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    OutlinedButton(
                                      onPressed: () {
                                        _buscar.clear();
                                        setState(() => _q = '');
                                      },
                                      child: const Text('Quitar búsqueda'),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Mi perfil → Tesorería (Pivots con Finanzas).
class TesoreriaScreen extends StatefulWidget {
  const TesoreriaScreen({super.key, required this.sesion, this.resaltar, this.embebida = false});
  final Sesion sesion;

  /// Dentro de la pestaña Finanzas de Liga: sin barra propia.
  final bool embebida;

  /// Fila a resaltar al abrir (desde el buscador de Mi Liga).
  final String? resaltar;

  @override
  State<TesoreriaScreen> createState() => _TesoreriaScreenState();
}

class _TesoreriaScreenState extends State<TesoreriaScreen> {
  final _resaltado = ValueNotifier<String?>(null);
  bool _resaltadoHecho = false;

  @override
  void dispose() {
    _resaltado.dispose();
    super.dispose();
  }

  late final repo = TesoreriaRepo(widget.sesion);
  Map<String, dynamic>? _r;
  String? _error_;

  /// Año pasado más reciente que quedó sin cerrar (Victor, 2026-12-16):
  /// mientras exista, la tarjeta de cierre aparece todo el año.
  int? _anioCierre;

  /// Personas con saldo (debe o a favor) para las tarjetas del inicio.
  List<Map<String, dynamic>> _saldos = const [];

  List<Map<String, dynamic>> get _todas => [for (final c in (_r?['cuentas'] as List? ?? const [])) c as Map<String, dynamic>];
  List<Map<String, dynamic>> get _cuentas => _todas.where((c) => c['archivada'] != true).toList();

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final rF = repo.accion('resumen');
      final sF = repo.accion('saldos').then<Map<String, dynamic>?>((x) => x).catchError((Object _) => null);
      final cF = _anioPendiente();
      final r = await rF;
      final s = await sF;
      final anioCierre = await cF;
      if (mounted) {
        setState(() {
          _r = r;
          _anioCierre = anioCierre;
          if (s != null) _saldos = [for (final x in (s['personas'] as List? ?? const [])) x as Map<String, dynamic>];
          _error_ = null;
        });
        final x = widget.resaltar;
        if (x != null && !_resaltadoHecho) {
          _resaltadoHecho = true;
          WidgetsBinding.instance.addPostFrameCallback((_) => _resaltado.value = x);
        }
      }
    } catch (e) {
      if (mounted) setState(() => _error_ = _error(e));
    }
  }

  /// Año pasado más reciente sin cerrar (Victor, 2026-12-16). Se saca de los
  /// años de `cierres`; si esa acción no está, se usa `disponible` de `cierre`.
  Future<int?> _anioPendiente() async {
    final h = Fechas.hoy().year;
    try {
      final x = await repo.accion('cierres');
      final anios = [
        for (final a in (x['anios'] as List? ?? const []))
          if (a is Map) Map<String, dynamic>.from(a),
      ]..sort((a, b) => ((b['anio'] as num?) ?? 0).compareTo((a['anio'] as num?) ?? 0));
      for (final a in anios) {
        final anio = (a['anio'] as num?)?.toInt();
        if (anio != null && anio < h && !anioCerrado(a)) return anio;
      }
      return null;
    } catch (_) {
      try {
        final c = await repo.accion('cierre');
        final anio = (c['anio'] as num?)?.toInt() ?? h - 1;
        if (c['cerrado'] == null && c['disponible'] == true && anio < h) return anio;
      } catch (_) {}
      return null;
    }
  }

  Future<void> _hacer(Future<Object?> Function() f, String ok) async {
    try {
      await f();
      if (mounted) _aviso(context, ok);
      await _cargar();
    } catch (e) {
      if (mounted) _aviso(context, _error(e), error: true);
    }
  }

  Future<void> _cuenta([Map<String, dynamic>? c]) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CuentaEdicionScreen(repo: repo, cuenta: c),
      ),
    );
    if (ok != true) return;
    await _cargar();
  }

  Future<void> _conciliar(Map<String, dynamic> c) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ConciliarCuentaScreen(repo: repo, cuenta: c),
      ),
    );
    if (ok == true) await _cargar();
  }

  Future<void> _opcionesCuenta(Map<String, dynamic> c) async {
    final a = await abrirHoja<String>(
      context,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Symbols.balance_rounded),
              title: const Text('Conciliar'),
              subtitle: const Text('Comparar con el saldo real'),
              onTap: () => Navigator.of(h).pop('c'),
            ),
            ListTile(leading: const Icon(Symbols.list_alt_rounded), title: const Text('Ver movimientos'), onTap: () => Navigator.of(h).pop('m')),
            if (c['activa'] != false && _cuentas.length > 1)
              ListTile(
                leading: const Icon(Symbols.swap_horiz_rounded),
                title: const Text('Transferir entre cuentas'),
                subtitle: const Text('Pasar de esta cuenta a otra'),
                onTap: () => Navigator.of(h).pop('t'),
              ),
            ListTile(leading: const Icon(Symbols.edit_rounded), title: const Text('Editar cuenta'), onTap: () => Navigator.of(h).pop('e')),
            ListTile(
              leading: const Icon(Symbols.delete_outline_rounded),
              title: const Text('Borrar cuenta'),
              subtitle: const Text('Si tiene movimientos, se archiva y el historial queda'),
              onTap: () => Navigator.of(h).pop('b'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (a) {
      case 'c':
        await _conciliar(c);
      case 'm':
        await _abrir(MovimientosScreen(repo: repo, cuentas: _cuentas, cuentaId: c['id'] as String?));
      case 't':
        await _registrar('transferencia', desde: '${c['id']}');
      case 'e':
        await _cuenta(c);
      case 'b':
        await _borrarCuenta(c);
    }
  }

  /// Borrar una cuenta creada por error; con movimientos se archiva (Victor, 2026-11-13).
  Future<void> _borrarCuenta(Map<String, dynamic> c) async {
    final saldo = (c['saldo'] as num?) ?? 0;
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Borrar ${c['nombre']}?'),
        content: Text(
          [
            'Si la creaste por error y no tiene movimientos, se borra.',
            'Si ya tiene movimientos, se archiva: deja de aparecer y de sumar al total, pero su historial queda y la puedes recuperar.',
            if (saldo != 0) 'Ojo: todavía tiene ${plata(saldo)}. Si el dinero está en otra cuenta, regístralo antes con una transferencia.',
          ].join('\n\n'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final r = await repo.accion('borrarCuenta', {'id': c['id']});
      if (mounted) _aviso(context, r['archivada'] == true ? '${c['nombre']} quedó archivada con su historial.' : '${c['nombre']} borrada.');
      await _cargar();
    } catch (e) {
      if (mounted) _aviso(context, _error(e), error: true);
    }
  }

  Future<void> _archivadas() async {
    final l = _todas.where((c) => c['archivada'] == true).toList();
    final r = await abrirHoja<String>(
      context,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('Cuentas archivadas', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
            for (final c in l)
              ListTile(
                leading: Icon(_iconoCuenta('${c['tipo']}')),
                title: Text('${c['nombre']}'),
                subtitle: Text('Saldo ${plata(c['saldo'] as num)}'),
                trailing: TextButton(onPressed: () => Navigator.of(h).pop('${c['id']}'), child: const Text('Recuperar')),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (r == null) return;
    try {
      await repo.accion('restaurarCuenta', {'id': r});
      if (mounted) _aviso(context, 'Cuenta recuperada');
      await _cargar();
    } catch (e) {
      if (mounted) _aviso(context, _error(e), error: true);
    }
  }

  Future<void> _abrir(Widget w) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => w));
    await _cargar();
  }

  Future<void> _registrar(String tipo, {Map<String, dynamic>? corregir, String? desde}) async {
    final ok = await abrirFormularioMovimiento(context, repo: repo, cuentas: _cuentas, tipo: tipo, corregir: corregir, desdeCuenta: desde);
    if (ok == true) {
      if (mounted) _aviso(context, corregir != null ? 'Corregido: el original queda anulado en el historial.' : 'Registrado');
      await _cargar();
    }
  }

  /// Registro rápido (Victor, 2026-11-14): alguien pagó algo propio con una
  /// cuenta del equipo, o lo devuelve. Sale (o entra) de la cuenta y queda
  /// como deuda (o abono) de cada persona; entre varias se divide en partes iguales.
  Future<void> _plataDelEquipo({required bool devolver}) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PlataDelEquipoScreen(repo: repo, cuentas: _cuentas, devolver: devolver),
      ),
    );
    if (ok == true) {
      if (mounted) _aviso(context, devolver ? 'Registrado: baja lo que deben.' : 'Registrado: queda como deuda con el equipo.');
      await _cargar();
    }
  }

  /// Ingreso/Egreso y los dos registros rápidos, debajo de la tarjeta roja.
  Widget _acciones(BuildContext context) {
    final p = context.pivot;
    Widget chico(IconData i, String t, VoidCallback f) => Expanded(
      child: OutlinedButton.icon(
        onPressed: f,
        icon: Icon(i, size: 18),
        label: Text(t, maxLines: 2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10), foregroundColor: p.texto),
      ),
    );
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => _registrar('ingreso'),
                icon: const Icon(Symbols.add_circle_outline_rounded),
                label: const Text('Ingreso'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => _registrar('egreso'),
                icon: const Icon(Symbols.remove_circle_outline_rounded),
                label: const Text('Gasto'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            chico(Symbols.shopping_bag_rounded, 'Usé del equipo', () => _plataDelEquipo(devolver: false)),
            const SizedBox(width: 10),
            chico(Symbols.undo_rounded, 'Devolví al equipo', () => _plataDelEquipo(devolver: true)),
          ],
        ),
      ],
    );
  }

  /// Tarjetas de quién debe o tiene a favor; la última abre la lista completa.
  Widget _tarjetasSaldos(BuildContext context, PivotPaleta p) {
    final l = _saldos;
    Future<void> abrirPersona(Map<String, dynamic> x) async {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SaldoPersonaScreen(repo: repo, cuentas: _cuentas, username: '${x['username']}', nombre: '${x['nombre']}'),
        ),
      );
      await _cargar();
    }

    Widget tarjeta({required Widget child, required VoidCallback alTocar}) => Material(
      color: p.tarjeta,
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
      child: InkWell(
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        onTap: alTocar,
        child: Container(width: 132, padding: const EdgeInsets.all(12), child: child),
      ),
    );

    return SizedBox(
      height: 132,
      // Se desvanece en los bordes y llega al borde de la pantalla (Victor, 2026-12-09).
      child: BordesDifuminados(
        sangria: 16,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: l.length + 1,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (_, i) {
            if (i == l.length) {
              return tarjeta(
                alTocar: () async {
                  await _abrir(SaldosScreen(repo: repo, cuentas: _cuentas));
                },
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(l.isEmpty ? Symbols.person_add_alt_rounded : Symbols.people_alt_rounded, color: p.marcaTexto),
                    const SizedBox(height: 8),
                    Text(
                      l.isEmpty ? 'Nadie debe. Registrar un saldo' : 'Ver todas',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                    ),
                  ],
                ),
              );
            }
            final x = l[i];
            final s = (x['saldo'] as num?) ?? 0;
            return tarjeta(
              alTocar: () => abrirPersona(x),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AvatarPersona(nombre: '${x['nombre']}', foto: '${x['foto'] ?? ''}', tamano: 34),
                  const Spacer(),
                  Text(
                    '${x['nombre']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                  ),
                  Text(
                    s < 0 ? 'Debe ${plata(-s)}' : 'A favor ${plata(s)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: s < 0 ? p.marcaTexto : p.textoSecundario),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _titulo(String t, PivotPaleta p) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
    child: Text(t, style: PivotEstilos.tituloSeccion(p)),
  );

  bool get _pivotFunciones => !widget.embebida && widget.sesion.esAdmin && widget.sesion.adminToken != null;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final r = _r;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: widget.embebida
          ? null
          : BarraPivot(
              title: const Text('Finanzas', style: TextStyle(fontWeight: FontWeight.w700)),
              actions: [
                LupaSeccion(seccion: 'tesoreria', donde: 'finanzas', resaltado: _resaltado),
                IconButton(
                  tooltip: 'Cierres anteriores',
                  iconSize: 27,
                  icon: const Icon(Symbols.history_rounded),
                  onPressed: () => _abrir(CierresAnterioresScreen(sesion: widget.sesion)),
                ),
              ],
            ),
      body: AnimatedSwitcher(
        duration: Movimiento.medio,
        child: r == null
            ? _error_ == null
                  ? const Esqueleto(forma: FormaEsqueleto.tarjetas, key: ValueKey('c'))
                  : Center(key: const ValueKey('e'), child: Text(_error_!))
            : Sincroniza(
                key: const ValueKey('l'),
                onRefresh: _cargar,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
                  children: [
                    // Interruptor de Finanzas aquí dentro (Victor, 19-12-2026).
                    if (_pivotFunciones)
                      TarjetaFuncionActiva(
                        sesion: widget.sesion,
                        clave: 'finanzasActiva',
                        nombre: 'Finanzas',
                        texto: 'Cuotas, cobros y reglas con dinero visibles para la liga.',
                        alCambiar: () => setState(() {}),
                      ),
                    if (FuncionesLiga.finanzas(widget.sesion)) ...(_cuentas.isEmpty ? _vacio(context) : _contenido(context, r, p)),
                  ],
                ),
              ),
      ),
    );
  }

  List<Widget> _vacio(BuildContext context) {
    return [
      // Sin cuentas: misma tarjeta que el resto de vacíos (Victor, 2026-12-17).
      TarjetaCrear(
        icono: Symbols.account_balance_wallet_rounded,
        seccion: 'recaudacion',
        titulo: 'Empieza creando las cuentas de la liga',
        texto:
            'Efectivo, billeteras virtuales y cuentas bancarias. El saldo inicial es lo que la liga ya tenía. Desde ahí, cada pago aprobado entra a su cuenta.',
        boton: 'Crear cuenta',
        alTocar: () => _cuenta(),
      ),
    ];
  }

  List<Widget> _contenido(BuildContext context, Map<String, dynamic> r, PivotPaleta p) {
    final mes = (r['mes'] as Map?) ?? const {};
    final saldos = (r['saldos'] as Map?) ?? const {};
    return [
      // Cierre anual: aparece todo el año mientras haya un año pasado sin
      // cerrar; en enero es más grande y el resto del año, discreto (Victor, 2026-12-16).
      AnimatedSize(
        duration: Movimiento.medio,
        child: _anioCierre == null
            ? const SizedBox(width: double.infinity)
            : Padding(padding: const EdgeInsets.only(bottom: 12), child: _tarjetaCierre(context, p, _anioCierre!)),
      ),
      // Los movimientos se abren desde aquí (Victor, 2026-11-18): ya no hay
      // lista de últimos movimientos en la portada.
      Resaltable(
        id: 'movimientos',
        resaltado: _resaltado,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(gradient: PivotPaleta.degradadoMarca, borderRadius: BorderRadius.circular(PivotRadios.grande)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Total en cuentas', style: TextStyle(color: PivotPaleta.sobreSeccion.withValues(alpha: 0.85))),
              Text(
                plata((r['total'] as num?) ?? 0),
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, color: PivotPaleta.sobreSeccion),
              ),
              const SizedBox(height: 4),
              Text(
                'Este mes: +${plata((mes['ingresos'] as num?) ?? 0)} · −${plata((mes['egresos'] as num?) ?? 0)}',
                style: TextStyle(color: PivotPaleta.sobreSeccion.withValues(alpha: 0.9)),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _abrir(MovimientosScreen(repo: repo, cuentas: _todas)),
                icon: const Icon(Symbols.list_alt_rounded, size: 18),
                label: const Text('Ver movimientos'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: PivotPaleta.sobreSeccion,
                  side: BorderSide.none,
                  backgroundColor: PivotPaleta.sobreSeccion.withValues(alpha: 0.16),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      _acciones(context),
      _titulo('CUENTAS', p),
      SizedBox(
        height: 148,
        // Se desvanece en los bordes y llega al borde de la pantalla (Victor, 2026-12-09).
        child: BordesDifuminados(
          sangria: 16,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _cuentas.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              // Agregar cuenta al final, como "Nuevo equipo" en Mi Liga (Victor, 2026-11-18).
              if (i == _cuentas.length) return _tarjetaNuevaCuenta(context, p);
              final c = _cuentas[i];
              final conc = c['conciliacion'] as Map?;
              return Material(
                color: c['activa'] == false ? PivotExpresivo.secundaria(p) : p.tarjeta,
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                child: InkWell(
                  borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                  onTap: () => _opcionesCuenta(c),
                  child: Container(
                    width: 190,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(_iconoCuenta('${c['tipo']}'), size: 20, color: p.marcaTexto),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${c['nombre']}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          plata(c['saldo'] as num),
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: p.texto),
                        ),
                        Text(
                          conc == null
                              ? 'Sin conciliar'
                              : ((conc['diferencia'] as num) == 0
                                    ? 'Cuadró el ${_corta('${conc['fecha']}')}'
                                    : 'Diferencia ${plata(conc['diferencia'] as num)}'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: p.textoSecundario),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
      Resaltable(
        id: 'saldos',
        resaltado: _resaltado,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _titulo(
              (saldos['personasDeben'] as num? ?? 0) == 0
                  ? 'SALDOS DE PERSONAS'
                  : 'SALDOS DE PERSONAS · ${saldos['personasDeben']} ${saldos['personasDeben'] == 1 ? 'DEBE' : 'DEBEN'} ${plata((saldos['totalDeben'] as num?) ?? 0)}',
              p,
            ),
            _tarjetasSaldos(context, p),
          ],
        ),
      ),
      _titulo('ADMINISTRAR', p),
      // Formas de pago viven en Tesorería (Victor, 2026-11-14): cada medio es una cuenta.
      Resaltable(
        id: 'formasTesoreria',
        resaltado: _resaltado,
        child: _fila(
          context,
          Symbols.payments_rounded,
          'Cobros',
          'Mensualidad, valor por clase, formas de pago y fecha límite',
          () => _abrir(CobrosScreen(sesion: widget.sesion)),
        ),
      ),
      Resaltable(
        id: 'cuotas',
        resaltado: _resaltado,
        child: _fila(
          context,
          Symbols.receipt_long_rounded,
          'Registro de pago de cuotas',
          'Quién pagó, cuánto, cuándo y con qué medio',
          () => _abrir(CuotasMesScreen(repo: repo)),
        ),
      ),
      Resaltable(
        id: 'pagoCoaches',
        resaltado: _resaltado,
        child: _fila(
          context,
          Symbols.sports_rounded,
          'Pago al equipo técnico',
          'Regla de la liga y de cada equipo, y lo que se le debe a cada persona del equipo técnico',
          () => _abrir(PagoCoachesScreen(sesion: widget.sesion)),
        ),
      ),
      // Cobros que el banco descuenta solo (Victor, 2026-11-26).
      Resaltable(
        id: 'cobrosBanco',
        resaltado: _resaltado,
        child: _fila(
          context,
          Symbols.account_balance_rounded,
          'Cobros del banco',
          'Cobros de mantenimiento del banco, recurrentes o de una vez',
          () => _abrir(
            CobrosProgramadosScreen(
              repo: repo,
              cuentas: [
                for (final c in _todas)
                  if (c['archivada'] != true) c,
              ],
            ),
          ),
        ),
      ),
      Resaltable(
        id: 'revisionTesoreria',
        resaltado: _resaltado,
        child: _fila(
          context,
          Symbols.fact_check_rounded,
          'Revisar cuentas',
          'Pagos sin registrar, duplicados y deudas con Asistiré',
          () => _abrir(RevisionTesoreriaScreen(repo: repo)),
        ),
      ),
      if (_todas.any((c) => c['archivada'] == true))
        _fila(context, Symbols.inventory_rounded, 'Cuentas archivadas', '${_todas.where((c) => c['archivada'] == true).length} con su historial', _archivadas),
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: p.tarjeta,
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          clipBehavior: Clip.antiAlias,
          child: SwitchListTile(
            secondary: Icon(Symbols.visibility_rounded, color: p.marcaTexto),
            title: const Text('Transparencia', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text(
              'Al activarla, todo el equipo puede ver los movimientos de la liga. Los datos personales ligados a personas nunca se muestran; esos solo los ven Pivots.',
            ),
            value: r['transparencia'] == true,
            onChanged: (v) => _hacer(() => repo.accion('transparencia', {'activa': v}), v ? 'El equipo ya ve los totales' : 'Solo Pivots ven Finanzas'),
          ),
        ),
      ),
    ];
  }

  /// Última tarjeta de CUENTAS: crear una cuenta nueva.
  Widget _tarjetaNuevaCuenta(BuildContext context, PivotPaleta p) {
    final (degradado, sobre) = PivotPaleta.seccion('cuota', Theme.of(context).brightness);
    return Material(
      color: p.tarjeta,
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
      child: InkWell(
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        onTap: () => _cuenta(),
        child: Container(
          width: 132,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(gradient: degradado, shape: BoxShape.circle),
                child: Icon(Symbols.add_rounded, color: sobre),
              ),
              const Spacer(),
              Text(
                'Nueva cuenta',
                style: TextStyle(fontWeight: FontWeight.w700, height: 1.2, color: p.texto),
              ),
              Text('Efectivo, billetera o banco', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
            ],
          ),
        ),
      ),
    );
  }

  /// Tarjeta del cierre anual pendiente (Victor, 2026-12-16): en enero se ve
  /// más grande y el resto del año queda discreta.
  Widget _tarjetaCierre(BuildContext context, PivotPaleta p, int anio) {
    final enero = Fechas.hoy().month == 1;
    Future<void> abrir() async {
      await SubAjustes.abrir<void>(context, CierreAnualScreen(repo: repo, anio: anio));
      await _cargar();
    }

    if (enero) {
      return Card(
        child: ListTile(
          leading: Icon(Symbols.lock_clock_rounded, color: p.marcaTexto),
          title: Text('Cerrar las cuentas de $anio', style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(
            anio == Fechas.hoy().year - 1 ? 'Revisa el año en cuatro pasos y ciérralo. Tienes todo enero.' : 'Revisa el año en cuatro pasos y ciérralo.',
          ),
          trailing: const Icon(Symbols.chevron_right_rounded),
          onTap: abrir,
        ),
      );
    }
    return Material(
      color: p.tarjeta,
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        visualDensity: VisualDensity.compact,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        leading: Icon(Symbols.lock_clock_rounded, color: p.marcaTexto, size: 20),
        title: Text(
          'Cerrar las cuentas de $anio',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: p.texto),
        ),
        subtitle: Text('Quedó sin cerrar. Revísalo y ciérralo cuando quieras.', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
        trailing: const Icon(Symbols.chevron_right_rounded),
        onTap: abrir,
      ),
    );
  }

  Widget _fila(BuildContext context, IconData i, String t, String s, VoidCallback f) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(i, color: p.marcaTexto),
          title: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(s),
          trailing: const Icon(Symbols.chevron_right_rounded),
          onTap: f,
        ),
      ),
    );
  }
}

String _corta(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? iso : Fechas.corta(d);
}

class FilaMovimiento extends StatelessWidget {
  const FilaMovimiento({super.key, required this.m, required this.alTocar});
  final Map<String, dynamic> m;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final tipo = '${m['tipo']}';
    final anulado = m['anulado'] == true;
    final signo = tipo == 'ingreso' ? '+' : (tipo == 'egreso' ? '−' : '');
    final titulo = '${m['descripcion'] ?? ''}'.isNotEmpty
        ? '${m['descripcion']}'
        : (tipo == 'transferencia' ? 'Transferencia' : (categoriasTesoreria['${m['categoria']}'] ?? 'Movimiento'));
    final cuenta = '${m['cuenta'] ?? ''}';
    final persona = '${m['personaNombre'] ?? ''}';
    // Un movimiento sin cuenta es un gasto pagado de bolsillo (Victor, 2026-12-17):
    // se lee por quién pagó, sin repetir la persona.
    final sinCuenta = m.containsKey('cuentaId') && m['cuentaId'] == null;
    final textoCuenta = tipo == 'transferencia'
        ? 'De $cuenta a ${m['cuentaDestino']}'
        : (cuenta.isNotEmpty ? cuenta : (sinCuenta ? (persona.isNotEmpty ? 'Pagado por $persona' : 'De su bolsillo') : ''));
    final sub = [
      _corta('${m['fecha']}'),
      if (textoCuenta.isNotEmpty) textoCuenta,
      if (!sinCuenta && m['personaNombre'] != null) persona,
      // Etiqueta del evento (caja del encuentro, 2026-11-28).
      if ('${m['etiqueta'] ?? ''}'.isNotEmpty) '#${m['etiqueta']}',
      if (anulado) 'Anulado${m['motivoAnulacion'] != null ? ': ${m['motivoAnulacion']}' : ''}',
    ].join(' · ');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: CircleAvatar(
        backgroundColor: p.suave,
        child: Icon(
          tipo == 'ingreso' ? Symbols.south_west_rounded : (tipo == 'egreso' ? Symbols.north_east_rounded : Symbols.swap_horiz_rounded),
          color: p.sobreSuave,
          size: 20,
        ),
      ),
      title: Text(
        titulo,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: FontWeight.w600, color: anulado ? p.apagado : p.texto, decoration: anulado ? TextDecoration.lineThrough : null),
      ),
      subtitle: Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: Text(
        '$signo${plata(m['monto'] as num)}',
        style: TextStyle(fontWeight: FontWeight.w800, color: anulado ? p.apagado : (tipo == 'egreso' ? p.marcaTexto : p.texto)),
      ),
      onTap: alTocar,
    );
  }
}

/// Detalle de un movimiento: anular (con motivo) o corregir (anula y registra de nuevo).
Future<void> detalleMovimiento(
  BuildContext context,
  TesoreriaRepo repo,
  Map<String, dynamic> m, {
  required VoidCallback alCorregir,
  required Future<void> Function() alCambiar,
}) async {
  if (m['anulado'] == true) {
    _aviso(context, 'Este movimiento está anulado: se conserva en el historial.');
    return;
  }
  final a = await abrirHoja<String>(
    context,
    builder: (h) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(plata(m['monto'] as num), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            subtitle: Text(
              [
                categoriasTesoreria['${m['categoria']}'] ?? '',
                '${m['descripcion'] ?? ''}',
                if ('${m['etiqueta'] ?? ''}'.isNotEmpty) 'Evento: ${m['etiqueta']}',
                if (m['origen'] != 'manual') 'Registrado automáticamente',
              ].where((x) => x.isNotEmpty).join(' · '),
            ),
          ),
          ListTile(
            leading: const Icon(Symbols.edit_rounded),
            title: const Text('Corregir'),
            subtitle: const Text('Se anula y se registra de nuevo'),
            onTap: () => Navigator.of(h).pop('c'),
          ),
          ListTile(
            leading: const Icon(Symbols.block_rounded),
            title: const Text('Anular'),
            subtitle: const Text('Queda en el historial, no cuenta en los saldos'),
            onTap: () => Navigator.of(h).pop('a'),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  if (a == 'c') alCorregir();
  if (a == 'a') {
    final ctl = TextEditingController();
    final motivo = await mostrarDialogo<String>(
      barrierDismissible: false,
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: const Text('¿Anular el movimiento?'),
        content: TextField(
          controller: ctl,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Motivo'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(d).pop(ctl.text.trim()), child: const Text('Anular')),
        ],
      ),
    );
    if (motivo == null || !context.mounted) return;
    try {
      await repo.accion('anular', {'id': m['id'], 'motivo': motivo});
      if (context.mounted) _aviso(context, 'Anulado');
      await alCambiar();
    } catch (e) {
      if (context.mounted) _aviso(context, _error(e), error: true);
    }
  }
}

/// Ingreso, gasto o transferencia (también para corregir uno existente).
/// Subsección para registrar, corregir o transferir un movimiento de tesorería.
/// Reemplaza el bottom sheet con campos de texto para evitar cierres accidentales al escribir.
class MovimientoScreen extends StatefulWidget {
  const MovimientoScreen({super.key, required this.repo, required this.cuentas, required this.tipo, this.corregir, this.desdeCuenta});
  final TesoreriaRepo repo;
  final List<Map<String, dynamic>> cuentas;
  final String tipo;
  final Map<String, dynamic>? corregir;
  final String? desdeCuenta;

  @override
  State<MovimientoScreen> createState() => _MovimientoScreenState();
}

class _MovimientoScreenState extends State<MovimientoScreen> {
  late List<Map<String, dynamic>> activas;
  late final _monto = TextEditingController();
  late final _desc = TextEditingController();
  String? _cuenta;
  String? _destino;
  String _categoria = 'otro';
  late DateTime _fecha;
  String? _persona;
  String? _personaNombre;
  // Gasto pagado de bolsillo (Victor, 2026-12-17): en vez de una cuenta, la
  // persona que pagó.
  var _deBolsillo = false;
  String? _pagador;
  String? _pagadorNombre;
  var _ocupado = false;

  String get _titulo {
    switch (widget.tipo) {
      case 'ingreso':
        return widget.corregir == null ? 'Ingreso' : 'Corregir ingreso';
      case 'egreso':
        return widget.corregir == null ? 'Gasto' : 'Corregir gasto';
      default:
        return 'Transferencia entre cuentas';
    }
  }

  @override
  void initState() {
    super.initState();
    activas = widget.cuentas.where((c) => c['activa'] != false).toList();
    _monto.text = widget.corregir == null ? '' : '${widget.corregir!['monto']}';
    _desc.text = widget.corregir?['descripcion'] as String? ?? '';
    _cuenta = widget.corregir?['cuentaId'] as String? ?? widget.desdeCuenta ?? (activas.isEmpty ? null : activas.first['id'] as String);
    _categoria = widget.corregir?['categoria'] as String? ?? (widget.tipo == 'ingreso' ? 'cuota' : 'otro');
    _fecha = DateTime.tryParse('${widget.corregir?['fecha'] ?? ''}') ?? Fechas.hoy();
    _persona = widget.corregir?['persona'] as String?;
    _personaNombre = widget.corregir?['personaNombre'] as String?;
    // Un gasto que se guardó sin cuenta se pagó de bolsillo (Victor, 2026-12-17).
    if (widget.tipo == 'egreso' && widget.corregir != null && (widget.corregir!['cuentaId'] == null || '${widget.corregir!['cuentaId']}'.isEmpty)) {
      _deBolsillo = true;
      _cuenta = null;
      _pagador = widget.corregir!['persona'] as String?;
      _pagadorNombre = widget.corregir!['personaNombre'] as String?;
      _persona = null;
      _personaNombre = null;
    }
  }

  @override
  void dispose() {
    _monto.dispose();
    _desc.dispose();
    super.dispose();
  }

  /// Monto válido (> 0) para habilitar el botón de guardar (Victor, 2026-12-17).
  bool get _montoValido {
    final n = num.tryParse(_monto.text.replaceAll(',', '.'));
    return n != null && n > 0;
  }

  Future<void> _guardar() async {
    final n = num.tryParse(_monto.text.replaceAll(',', '.'));
    // El botón queda deshabilitado sin monto válido (Victor, 2026-12-17);
    // este chequeo es solo defensa por si se invoca por otro camino.
    if (n == null || n <= 0) return;
    final deBolsillo = widget.tipo == 'egreso' && _deBolsillo;
    if (deBolsillo && _pagador == null) {
      _aviso(context, 'Elige quién pagó.');
      return;
    }
    if (!deBolsillo && _cuenta == null) {
      _aviso(context, 'Elige la cuenta.');
      return;
    }
    setState(() => _ocupado = true);
    final datos = <String, Object?>{
      'tipo': widget.tipo,
      'monto': n,
      if (!deBolsillo) 'cuentaId': _cuenta,
      'cuentaDestinoId': _destino,
      'categoria': _categoria,
      'descripcion': _desc.text.trim(),
      'fecha': isoFecha(_fecha),
      if (deBolsillo) 'pagadoPor': _pagador else 'persona': _persona,
    };
    try {
      if (widget.corregir != null) {
        await widget.repo.accion('corregir', {'id': widget.corregir!['id'], 'motivo': 'Corrección', 'nuevo': datos});
      } else {
        await widget.repo.accion('registrar', datos);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _ocupado = false);
      if (mounted) _aviso(context, _error(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    Widget etiqueta(String t) => Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 6),
      child: Text(
        t,
        style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
      ),
    );
    final deBolsillo = widget.tipo == 'egreso' && _deBolsillo;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(_titulo, style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, 16 + BarraAbajo.fundido),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _monto,
                autofocus: widget.corregir == null,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                decoration: InputDecoration(prefixText: '${Moneda.s} ', hintText: '0,00'),
              ),
              if (widget.tipo == 'egreso') ...[
                etiqueta('¿Quién pagó?'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Una cuenta del equipo'),
                      selected: !_deBolsillo,
                      onSelected: (_) => setState(() {
                        _deBolsillo = false;
                        _cuenta ??= activas.isEmpty ? null : activas.first['id'] as String;
                      }),
                    ),
                    ChoiceChip(
                      label: const Text('Alguien del equipo (de su bolsillo)'),
                      selected: _deBolsillo,
                      onSelected: (_) => setState(() => _deBolsillo = true),
                    ),
                  ],
                ),
                Plegable(
                  abierto: _deBolsillo,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Symbols.person_outline_rounded),
                    title: Text(_pagadorNombre ?? 'Elegir persona'),
                    trailing: _pagador == null
                        ? null
                        : IconButton(
                            tooltip: 'Quitar',
                            icon: const Icon(Symbols.close_rounded),
                            onPressed: () => setState(() {
                              _pagador = null;
                              _pagadorNombre = null;
                            }),
                          ),
                    onTap: () async {
                      final x = await elegirPersona(context, widget.repo.sesion);
                      if (x != null) {
                        setState(() {
                          _pagador = x.username;
                          _pagadorNombre = x.nombreMostrar;
                        });
                      }
                    },
                  ),
                ),
              ],
              Plegable(
                abierto: !deBolsillo,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    etiqueta(widget.tipo == 'transferencia' ? 'Desde' : (widget.tipo == 'ingreso' ? '¿A qué cuenta entró?' : '¿De qué cuenta salió?')),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in activas)
                          ChoiceChip(
                            showCheckmark: false,
                            avatar: Icon(_iconoCuenta('${c['tipo']}'), size: 18),
                            label: Text('${c['nombre']}'),
                            selected: _cuenta == c['id'],
                            onSelected: (_) => setState(() => _cuenta = c['id'] as String),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (widget.tipo == 'transferencia') ...[
                etiqueta('Hacia'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in activas)
                      if (c['id'] != _cuenta)
                        ChoiceChip(
                          showCheckmark: false,
                          avatar: Icon(_iconoCuenta('${c['tipo']}'), size: 18),
                          label: Text('${c['nombre']}'),
                          selected: _destino == c['id'],
                          onSelected: (_) => setState(() => _destino = c['id'] as String),
                        ),
                  ],
                ),
              ] else ...[
                etiqueta('Categoría'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in categoriasTesoreria.entries)
                      if (widget.tipo == 'ingreso'
                          ? categoriasIngreso.contains(e.key)
                          : (widget.tipo == 'egreso' ? categoriasGasto.contains(e.key) : true) || e.key == _categoria)
                        ChoiceChip(label: Text(e.value), selected: _categoria == e.key, onSelected: (_) => setState(() => _categoria = e.key)),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _desc,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Descripción (opcional)'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Symbols.event_rounded),
                title: Text(Fechas.corta(_fecha)),
                onTap: () async {
                  final f = await elegirFecha(context: context, firstDate: DateTime(2020), lastDate: Fechas.hoy(), initialDate: _fecha);
                  if (f != null) setState(() => _fecha = f);
                },
              ),
              Plegable(
                abierto: widget.tipo != 'transferencia' && !deBolsillo,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Symbols.person_outline_rounded),
                  title: Text(_personaNombre ?? 'Persona (opcional)'),
                  trailing: _persona == null
                      ? null
                      : IconButton(
                          tooltip: 'Quitar',
                          icon: const Icon(Symbols.close_rounded),
                          onPressed: () => setState(() {
                            _persona = null;
                            _personaNombre = null;
                          }),
                        ),
                  onTap: () async {
                    final x = await elegirPersona(context, widget.repo.sesion);
                    if (x != null) {
                      setState(() {
                        _persona = x.username;
                        _personaNombre = x.nombreMostrar;
                      });
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      // El botón va fijo abajo y sube con el teclado (Victor, 2026-12-16),
      // como en los formularios de la app.
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: BarraAbajo(
          // Se deshabilita sin monto válido (> 0), mirando el campo en vivo
          // (Victor, 2026-12-17); en transferencia también exige origen y destino.
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: _monto,
            builder: (context, _, _) {
              return FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56), shape: const StadiumBorder()),
                onPressed:
                    _ocupado || !_montoValido || (deBolsillo ? _pagador == null : _cuenta == null) || (widget.tipo == 'transferencia' && _destino == null)
                    ? null
                    : _guardar,
                child: Text(widget.corregir != null ? 'Corregir' : 'Registrar'),
              );
            },
          ),
        ),
      ),
    );
  }
}

Future<bool?> abrirFormularioMovimiento(
  BuildContext context, {
  required TesoreriaRepo repo,
  required List<Map<String, dynamic>> cuentas,
  required String tipo,
  Map<String, dynamic>? corregir,
  String? desdeCuenta,
}) {
  return Navigator.of(context).push<bool>(
    MaterialPageRoute(
      builder: (_) => MovimientoScreen(repo: repo, cuentas: cuentas, tipo: tipo, corregir: corregir, desdeCuenta: desdeCuenta),
    ),
  );
}

/// Movimientos (desde "Total en cuentas"): los últimos 10 y "Ver más", con
/// filtros y exportación a CSV, que Excel abre (Victor, 2026-11-18).
class MovimientosScreen extends StatefulWidget {
  const MovimientosScreen({super.key, required this.repo, required this.cuentas, this.cuentaId});
  final TesoreriaRepo repo;
  final List<Map<String, dynamic>> cuentas;
  final String? cuentaId;

  @override
  State<MovimientosScreen> createState() => _MovimientosScreenState();
}

class _MovimientosScreenState extends State<MovimientosScreen> {
  late _FiltrosMov _elegidos = _FiltrosMov(cuenta: widget.cuentaId);
  final _buscar = TextEditingController();
  final _focoBusqueda = FocusNode();
  bool _buscando = false;
  String _q = '';
  List<Map<String, dynamic>>? _movs;
  Map<String, dynamic> _totales = const {};

  /// Cuántos se ven; "Ver más" suma otros tantos. Vuelve a 10 al cambiar un filtro.
  static const _porPagina = 10;
  int _visibles = _porPagina;

  /// Alto del pill con Ingresos y Gastos y aire debajo (Victor, 2026-12-15).
  static const _altoResumen = 48.0;
  static const _aireResumen = 8.0;

  bool get _hayFiltros => _elegidos.hayAlgo;

  /// Quita los filtros y vuelve a pedir los movimientos, sin tocar el texto
  /// del buscador (Victor, 2026-12-17).
  void _quitarFiltros() {
    setState(() => _elegidos = const _FiltrosMov());
    _cargar();
  }

  /// Limpia el buscador sin tocar los filtros (Victor, 2026-12-17).
  void _limpiarBusqueda() {
    _buscar.clear();
    setState(() => _q = '');
  }

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _buscar.dispose();
    _focoBusqueda.dispose();
    super.dispose();
  }

  Map<String, Object?> get _params => _elegidos.params;

  /// Sin tildes ni mayúsculas, para buscar «cuota» o «paseo».
  static String _plano(String s) {
    const de = 'áéíóúüñÁÉÍÓÚÜÑ', a = 'aeiouunAEIOUUN';
    final b = StringBuffer();
    for (final c in s.split('')) {
      final i = de.indexOf(c);
      b.write(i < 0 ? c : a[i]);
    }
    return b.toString().toLowerCase();
  }

  /// El buscador mira la descripción, la persona, la cuenta y la categoría
  /// (Victor, 2026-12-11).
  bool _coincide(Map<String, dynamic> m) {
    final q = _plano(_q.trim());
    if (q.isEmpty) return true;
    final texto = _plano(
      [
        '${m['descripcion'] ?? ''}',
        '${m['personaNombre'] ?? ''}',
        '${m['cuenta'] ?? ''}',
        '${m['cuentaDestino'] ?? ''}',
        '${m['categoria'] ?? ''}',
        categoriasTesoreria['${m['categoria']}'] ?? '',
      ].join(' '),
    );
    return q.split(RegExp(r'\s+')).every(texto.contains);
  }

  /// El buscador se abre desde la lupa de la barra y ocupa el lugar del
  /// título (Victor, 2026-12-15; como en Calendario).
  void _abrirBusqueda() {
    setState(() => _buscando = true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focoBusqueda.requestFocus());
  }

  void _cerrarBusqueda() {
    FocusScope.of(context).unfocus();
    setState(() => _buscando = false);
  }

  /// Todos los filtros en una hoja (Victor, 2026-12-11): antes eran chips en
  /// una fila debajo de la barra.
  Future<void> _abrirFiltros() async {
    final r = await abrirHoja<_FiltrosMov>(
      context,
      builder: (_) => _HojaFiltrosMovimientos(filtros: _elegidos, sesion: widget.repo.sesion, cuentas: widget.cuentas),
    );
    if (r == null || !mounted) return;
    setState(() => _elegidos = r);
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _movs = null;
      _visibles = _porPagina;
    });
    try {
      final r = await widget.repo.accion('movimientos', _params);
      if (!mounted) return;
      setState(() {
        _movs = [for (final m in (r['movimientos'] as List? ?? const [])) m as Map<String, dynamic>];
        _totales = (r['totales'] as Map<String, dynamic>?) ?? const {};
      });
    } catch (e) {
      if (mounted) {
        setState(() => _movs = const []);
        _aviso(context, _error(e), error: true);
      }
    }
  }

  Future<void> _exportar() async {
    try {
      final r = await widget.repo.accion('exportar', _params);
      // Excel de verdad (.xlsx) con números como números (Victor, 2026-11-26).
      final filas = r['filas'] as List?;
      if (filas == null) {
        final bytes = utf8.encode('${r['csv'] ?? ''}');
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(bytes, mimeType: 'text/csv', name: 'tesoreria.csv')],
            fileNameOverrides: ['movimientos-${isoFecha(Fechas.hoy())}.csv'],
            subject: 'Movimientos de Finanzas',
          ),
        );
        return;
      }
      final t = (r['totales'] as Map?) ?? const {};
      final bytes = crearXlsx([
        HojaXlsx(
          'Movimientos',
          [
            const ['Fecha', 'Tipo', 'Monto', 'Cuenta', 'Cuenta destino', 'Categoría', 'Descripción', 'Persona', 'Anulado', 'Motivo anulación'],
            for (final f in filas) [for (final x in (f as List)) x],
          ],
          anchos: const [12, 12, 12, 22, 22, 22, 40, 22, 10, 30],
        ),
        HojaXlsx(
          'Totales',
          [
            const ['Concepto', 'Monto'],
            ['Ingresos', (t['ingresos'] as num?) ?? 0],
            ['Gastos', (t['egresos'] as num?) ?? 0],
            ['Diferencia', ((t['ingresos'] as num?) ?? 0) - ((t['egresos'] as num?) ?? 0)],
          ],
          anchos: const [20, 14],
        ),
      ]);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', name: 'finanzas.xlsx')],
          fileNameOverrides: ['movimientos-${isoFecha(Fechas.hoy())}.xlsx'],
          subject: 'Movimientos de Finanzas',
        ),
      );
    } catch (e) {
      if (mounted) _aviso(context, _error(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final movs = _q.trim().isEmpty ? _movs : _movs?.where(_coincide).toList();
    final vacioConFiltros = _hayFiltros || _q.trim().isNotEmpty;
    final arribaResumen = aireArriba(context) + _altoResumen + _aireResumen;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        // El título va en su pill y, al tocar la lupa, el buscador ocupa su
        // lugar (Victor, 2026-12-15). El filtro sigue accesible en el mismo
        // pill de íconos mientras se busca.
        title: AnimatedSwitcher(
          duration: Movimiento.corto,
          switchInCurve: Movimiento.curva,
          switchOutCurve: Movimiento.curvaSalida,
          transitionBuilder: Movimiento.fundido,
          layoutBuilder: (actual, previos) => Stack(alignment: AlignmentDirectional.centerStart, children: [...previos, ?actual]),
          child: _buscando
              ? KeyedSubtree(
                  key: const ValueKey('buscar'),
                  child: SizedBox(
                    width: double.infinity,
                    child: CampoBusquedaBarra(
                      controller: _buscar,
                      focusNode: _focoBusqueda,
                      hint: 'Buscar en movimientos',
                      onChanged: (v) => setState(() => _q = v.trim()),
                      onCerrar: _cerrarBusqueda,
                    ),
                  ),
                )
              : const KeyedSubtree(
                  key: ValueKey('titulo'),
                  child: TituloFlotante(child: Text('Movimientos')),
                ),
        ),
        actions: [
          AnimatedSize(
            duration: Movimiento.corto,
            curve: Movimiento.curva,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                BotonFiltros(activos: _hayFiltros, alTocar: _abrirFiltros),
                if (!_buscando) IconoFlotante(tooltip: 'Buscar', icono: const Icon(Symbols.search_rounded), alTocar: _abrirBusqueda),
              ],
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: Movimiento.corto,
              child: movs == null
                  ? Esqueleto(key: const ValueKey('carga'), forma: FormaEsqueleto.lista, arriba: arribaResumen + 8)
                  : movs.isEmpty
                  ? Padding(
                      key: const ValueKey('vacio'),
                      padding: EdgeInsets.only(top: arribaResumen),
                      child: vacioConFiltros
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'No hay resultados con esos filtros',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: p.textoSecundario),
                                    ),
                                    const SizedBox(height: 12),
                                    // Con filtros o búsqueda: volver a ver todo (Victor, 2026-12-17).
                                    if (_q.trim().isNotEmpty && _hayFiltros)
                                      FilledButton.tonal(onPressed: _quitarFiltros, child: const Text('Buscar en todo'))
                                    else if (_hayFiltros)
                                      OutlinedButton(onPressed: _quitarFiltros, child: const Text('Quitar filtros'))
                                    else
                                      OutlinedButton(onPressed: _limpiarBusqueda, child: const Text('Quitar búsqueda')),
                                  ],
                                ),
                              ),
                            )
                          : ListView(
                              padding: EdgeInsets.fromLTRB(16, 0, 16, aireAbajo(context)),
                              children: const [
                                TarjetaCrear(
                                  icono: Symbols.receipt_long_rounded,
                                  seccion: 'recaudacion',
                                  titulo: 'Sin movimientos',
                                  texto: 'No hay movimientos aún registrados.',
                                ),
                              ],
                            ),
                    )
                  : ListView(
                      key: const ValueKey('lista'),
                      padding: EdgeInsets.fromLTRB(12, arribaResumen, 12, aireAbajo(context)),
                      children: [
                        for (final m in movs.take(_visibles))
                          FilaMovimiento(
                            m: m,
                            alTocar: () => detalleMovimiento(
                              context,
                              widget.repo,
                              m,
                              alCambiar: _cargar,
                              alCorregir: () async {
                                final ok = await abrirFormularioMovimiento(
                                  context,
                                  repo: widget.repo,
                                  cuentas: widget.cuentas,
                                  tipo: '${m['tipo']}',
                                  corregir: m,
                                );
                                if (ok == true) _cargar();
                              },
                            ),
                          ),
                        if (movs.length > _visibles)
                          Center(
                            child: TextButton.icon(
                              onPressed: () => setState(() => _visibles += _porPagina),
                              icon: const Icon(Symbols.expand_more_rounded),
                              label: Text('Ver más (${movs.length - _visibles})'),
                            ),
                          ),
                        const SizedBox(height: 12),
                        Center(
                          child: OutlinedButton.icon(
                            onPressed: _exportar,
                            icon: const Icon(Symbols.file_download_rounded, size: 18),
                            label: Text('Exportar a Excel · ${movs.length} ${movs.length == 1 ? 'movimiento' : 'movimientos'}'),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          // Ingresos y gastos de lo que se está viendo: el contenido pasa por
          // debajo y se oculta a la mitad del pill con la definición global
          // (`MascaraFija` / `FondoCopia`, Victor, 2026-12-15).
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: MascaraFija(
              fundido: _altoResumen / 2,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 0),
                child: PillFlotante(
                  alto: _altoResumen,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Ingresos ${plata((_totales['ingresos'] as num?) ?? 0)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.texto),
                        ),
                      ),
                      Container(width: 1, height: 18, margin: const EdgeInsets.symmetric(horizontal: 8), color: p.textoSecundario.withValues(alpha: 0.3)),
                      Expanded(
                        child: Text(
                          'Gastos ${plata((_totales['egresos'] as num?) ?? 0)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.marcaTexto),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Filtros de Ver movimientos (Victor, 2026-12-11): fechas, cuenta, persona,
/// categoría, tipo y ver anulados. Antes eran chips en una fila debajo de la
/// barra; ahora se eligen en una hoja y se aplican al tocar Listo.
class _FiltrosMov {
  const _FiltrosMov({this.rango, this.cuenta, this.tipo, this.categoria, this.persona, this.personaNombre, this.anulados = false});
  final DateTimeRange? rango;

  /// Cuenta de la que sale o entra (o cuenta destino de una transferencia).
  final String? cuenta;
  final String? tipo, categoria;

  /// Persona (username) y su nombre, para mostrarla.
  final String? persona, personaNombre;
  final bool anulados;

  bool get hayAlgo => rango != null || cuenta != null || tipo != null || categoria != null || persona != null || anulados;

  Map<String, Object?> get params => {
    if (rango != null) 'desde': isoFecha(rango!.start),
    if (rango != null) 'hasta': isoFecha(rango!.end),
    'cuentaId': ?cuenta,
    'tipo': ?tipo,
    'categoria': ?categoria,
    'persona': ?persona,
    'incluirAnulados': anulados,
  };
}

class _HojaFiltrosMovimientos extends StatefulWidget {
  const _HojaFiltrosMovimientos({required this.filtros, required this.sesion, required this.cuentas});
  final _FiltrosMov filtros;
  final Sesion sesion;
  final List<Map<String, dynamic>> cuentas;

  @override
  State<_HojaFiltrosMovimientos> createState() => _HojaFiltrosMovimientosState();
}

class _HojaFiltrosMovimientosState extends State<_HojaFiltrosMovimientos> {
  late DateTimeRange? _rango = widget.filtros.rango;
  late String? _cuenta = widget.filtros.cuenta;
  late String? _tipo = widget.filtros.tipo;
  late String? _categoria = widget.filtros.categoria;
  late String? _persona = widget.filtros.persona;
  late String? _personaNombre = widget.filtros.personaNombre;
  late bool _anulados = widget.filtros.anulados;

  /// 0 = la lista de filtros; si no, cuál se está eligiendo.
  int _paso = 0;

  static const _tipos = {null: 'Todos los tipos', 'ingreso': 'Ingresos', 'egreso': 'Gastos', 'transferencia': 'Transferencias'};

  _FiltrosMov get _resultado =>
      _FiltrosMov(rango: _rango, cuenta: _cuenta, tipo: _tipo, categoria: _categoria, persona: _persona, personaNombre: _personaNombre, anulados: _anulados);

  bool get _hay => _resultado.hayAlgo;

  String _textoRango() {
    final r = _rango;
    if (r == null) return 'Todas las fechas';
    return '${Fechas.corta(r.start)} – ${Fechas.corta(r.end)}';
  }

  /// Qué opción de fechas corresponde al rango elegido; 'rango' es el rango
  /// de días exactos que se elige a mano (Victor, 2026-12-16).
  String? _claveRango() {
    final r = _rango;
    if (r == null) return null;
    final h = Fechas.hoy();
    bool igual(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
    if (igual(r.start, DateTime(h.year, h.month, 1)) && igual(r.end, h)) return 'mes';
    if (igual(r.start, DateTime(h.year, h.month - 1, 1)) && igual(r.end, DateTime(h.year, h.month, 0))) return 'mesPasado';
    if (igual(r.start, DateTime(h.year, 1, 1)) && igual(r.end, h)) return 'anio';
    return 'rango';
  }

  String get _textoCuenta => widget.cuentas.where((c) => '${c['id']}' == _cuenta).map((c) => '${c['nombre']}').firstOrNull ?? 'Todas las cuentas';

  String get _textoCategoria => _categoria == null ? 'Todas las categorías' : (categoriasTesoreria[_categoria] ?? '');

  void _limpiar() => setState(() {
    _rango = null;
    _cuenta = _tipo = _categoria = _persona = _personaNombre = null;
    _anulados = false;
    _paso = 0;
  });

  Future<void> _elegirFechas() async {
    final h = Fechas.hoy();
    final r = await elegirRangoFechas(context: context, firstDate: DateTime(2020), lastDate: h, initialDateRange: _rango);
    if (r == null || !mounted) return;
    setState(() {
      _rango = r;
      _paso = 0;
    });
  }

  Future<void> _elegirPersona() async {
    final x = await elegirPersona(context, widget.sesion);
    if (x == null || !mounted) return;
    setState(() {
      _persona = x.username;
      _personaNombre = x.nombreMostrar;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    Widget fila({required IconData icono, required String texto, required String valor, required VoidCallback alTocar, Widget? extra}) => ListTile(
      leading: Icon(icono, color: p.marcaTexto),
      title: Text(texto),
      subtitle: Text(valor, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [?extra, const Icon(Symbols.chevron_right_rounded)]),
      onTap: alTocar,
    );

    /// Las opciones de un filtro, en el mismo lugar de la hoja. [extra] va al
    /// final con la misma forma de fila que las demás opciones.
    Widget opciones(String t, List<(String?, String)> ops, String? actual, void Function(String?) alElegir, {Widget? extra}) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 20, 4),
          child: Row(
            children: [
              IconButton(tooltip: 'Volver', onPressed: () => setState(() => _paso = 0), icon: const Icon(Symbols.arrow_back_rounded)),
              Expanded(
                child: Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 320),
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final (clave, nombre) in ops)
                ListTile(
                  title: Text(nombre),
                  selected: clave == actual,
                  trailing: clave == actual ? const Icon(Symbols.check_rounded) : null,
                  onTap: () {
                    setState(() {
                      alElegir(clave);
                      _paso = 0;
                    });
                  },
                ),
              ?extra,
            ],
          ),
        ),
      ],
    );

    final fechaElegida = _claveRango();
    final Widget cuerpo = switch (_paso) {
      1 => opciones(
        'Fechas',
        [(null, 'Todas las fechas'), ('mes', 'Este mes'), ('mesPasado', 'Mes pasado'), ('anio', 'Este año')],
        fechaElegida,
        (v) {
          final h = Fechas.hoy();
          _rango = switch (v) {
            'mes' => DateTimeRange(start: DateTime(h.year, h.month, 1), end: h),
            'mesPasado' => DateTimeRange(start: DateTime(h.year, h.month - 1, 1), end: DateTime(h.year, h.month, 0)),
            'anio' => DateTimeRange(start: DateTime(h.year, 1, 1), end: h),
            _ => null,
          };
        },
        // Los días exactos son una opción más de Fechas, no un botón aparte
        // (Victor, 2026-12-16).
        extra: ListTile(
          title: Text(fechaElegida == 'rango' ? 'Cambiar los días exactos' : 'Elegir días exactos'),
          selected: fechaElegida == 'rango',
          trailing: fechaElegida == 'rango' ? const Icon(Symbols.check_rounded) : null,
          onTap: _elegirFechas,
        ),
      ),
      2 => opciones('Cuenta', [(null, 'Todas las cuentas'), for (final c in widget.cuentas) ('${c['id']}', '${c['nombre']}')], _cuenta, (v) => _cuenta = v),
      3 => opciones(
        'Categoría',
        [(null, 'Todas las categorías'), for (final c in categoriasTesoreria.entries) (c.key, c.value)],
        _categoria,
        (v) => _categoria = v,
      ),
      4 => opciones('Tipo', [for (final t in _tipos.entries) (t.key, t.value)], _tipo, (v) => _tipo = v),
      _ => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TituloFiltro('De qué movimiento'),
          fila(
            icono: Symbols.date_range_rounded,
            texto: 'Fechas',
            valor: _textoRango(),
            alTocar: () => setState(() => _paso = 1),
            extra: _rango == null
                ? null
                : IconButton(tooltip: 'Quitar las fechas', onPressed: () => setState(() => _rango = null), icon: const Icon(Symbols.close_rounded, size: 20)),
          ),
          fila(icono: Symbols.account_balance_wallet_rounded, texto: 'Cuenta', valor: _textoCuenta, alTocar: () => setState(() => _paso = 2)),
          fila(
            icono: Symbols.person_outline_rounded,
            texto: 'Persona',
            valor: _personaNombre ?? 'Cualquier persona',
            alTocar: _elegirPersona,
            extra: _persona == null
                ? null
                : IconButton(
                    tooltip: 'Quitar la persona',
                    onPressed: () => setState(() {
                      _persona = null;
                      _personaNombre = null;
                    }),
                    icon: const Icon(Symbols.close_rounded, size: 20),
                  ),
          ),
          fila(icono: Symbols.sell_rounded, texto: 'Categoría', valor: _textoCategoria, alTocar: () => setState(() => _paso = 3)),
          fila(icono: Symbols.swap_vert_rounded, texto: 'Tipo', valor: _tipos[_tipo] ?? 'Todos los tipos', alTocar: () => setState(() => _paso = 4)),
          SwitchListTile(
            secondary: Icon(Symbols.restore_from_trash_rounded, color: p.marcaTexto),
            title: const Text('Ver anulados'),
            subtitle: const Text('Los movimientos que se anularon, con su motivo.'),
            value: _anulados,
            onChanged: (v) => setState(() => _anulados = v),
          ),
        ],
      ),
    };

    return HojaFiltros(
      encabezado: _paso == 0,
      hayFiltros: _hay,
      alQuitar: _limpiar,
      alListo: _paso == 0 ? () => Navigator.of(context).pop(_resultado) : null,
      // La clave hace que la hoja anime el cambio entre la lista y cada
      // subpantalla (Victor, 2026-12-16).
      child: KeyedSubtree(key: ValueKey(_paso), child: cuerpo),
    );
  }
}

/// Saldos con el equipo: quién debe (préstamos, merch…) y quién tiene a favor.
class SaldosScreen extends StatefulWidget {
  const SaldosScreen({super.key, required this.repo, required this.cuentas});
  final TesoreriaRepo repo;
  final List<Map<String, dynamic>> cuentas;

  @override
  State<SaldosScreen> createState() => _SaldosScreenState();
}

class _SaldosScreenState extends State<SaldosScreen> {
  List<Map<String, dynamic>>? _personas;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.repo.accion('saldos');
      if (mounted) setState(() => _personas = [for (final x in (r['personas'] as List? ?? const [])) x as Map<String, dynamic>]);
    } catch (e) {
      if (mounted) {
        setState(() => _personas = const []);
        _aviso(context, _error(e), error: true);
      }
    }
  }

  Future<void> _abrir(String username, String nombre) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SaldoPersonaScreen(repo: widget.repo, cuentas: widget.cuentas, username: username, nombre: nombre),
      ),
    );
    _cargar();
  }

  /// El botón + va directo al formulario (Victor, 2026-12-17): elige a la
  /// persona y registra el saldo, sin pasar por su historial.
  Future<void> _registrar() async {
    final x = await elegirPersona(context, widget.repo.sesion);
    if (x == null || !mounted) return;
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RegistrarSaldoScreen(repo: widget.repo, username: x.username, nombre: x.nombreMostrar, cuentas: widget.cuentas, alGuardar: _cargar),
      ),
    );
    if (ok == true && mounted) _aviso(context, 'Registrado');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _personas;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Saldos de personas', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: l == null
          ? const Esqueleto(forma: FormaEsqueleto.lista)
          : ListView(
              padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
              children: [
                // Párrafo introductorio en tarjeta informativa (Victor, 2026-12-17).
                const BannerAyuda(
                  clave: 'saldos.ayuda',
                  titulo: '¿Cómo funcionan los saldos?',
                  texto: 'Préstamos, merch o pagos de más: aparte de la cuota. Al cobrar la cuota se avisa y se elige cómo aplicarlo.',
                ),
                if (l.isEmpty)
                  // Mismo recuadro que el resto de vacíos; el FAB de arriba sigue registrando (Victor, 2026-12-17).
                  const TarjetaCrear(
                    icono: Symbols.account_balance_wallet_rounded,
                    seccion: 'recaudacion',
                    titulo: 'Sin saldos pendientes',
                    texto: 'Nadie tiene saldo pendiente.',
                  ),
                for (final x in l)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: AvatarPersona(nombre: '${x['nombre']}', foto: '${x['foto'] ?? ''}', tamano: 40),
                    title: Text('${x['nombre']}${x['sinCuenta'] == true ? ' (cuenta eliminada)' : ''}'),
                    subtitle: Text((x['saldo'] as num) < 0 ? 'Debe al equipo' : 'Tiene a favor'),
                    trailing: Text(
                      plata((x['saldo'] as num).abs()),
                      style: TextStyle(fontWeight: FontWeight.w800, color: (x['saldo'] as num) < 0 ? p.marcaTexto : p.texto),
                    ),
                    onTap: () => _abrir('${x['username']}', '${x['nombre']}'),
                  ),
              ],
            ),
      floatingActionButton: FloatingActionButton(tooltip: 'Registrar saldo', onPressed: _registrar, child: const Icon(Symbols.add_rounded)),
    );
  }
}

class SaldoPersonaScreen extends StatefulWidget {
  const SaldoPersonaScreen({super.key, required this.repo, required this.cuentas, required this.username, required this.nombre});
  final TesoreriaRepo repo;
  final List<Map<String, dynamic>> cuentas;
  final String username, nombre;

  @override
  State<SaldoPersonaScreen> createState() => _SaldoPersonaScreenState();
}

class _SaldoPersonaScreenState extends State<SaldoPersonaScreen> {
  Map<String, dynamic>? _r;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.repo.accion('saldoPersona', {'username': widget.username});
      if (mounted) setState(() => _r = r);
    } catch (e) {
      if (mounted) _aviso(context, _error(e), error: true);
    }
  }

  static const _tipos = {
    'a_favor': ('Puso plata por el equipo', 'El equipo se lo debe. No sale de ninguna cuenta.', Symbols.savings_rounded),
    'cargo': ('Se llevó algo del equipo y lo tiene que pagar', 'Queda como deuda. No sale de ninguna cuenta.', Symbols.call_made_rounded),
    'abono': ('Nos está pagando lo que debe', 'Entra a una cuenta y baja lo que debe.', Symbols.call_received_rounded),
    // Victor, 2026-11-21.
    'devolucion': ('Le devolvemos lo que le debemos', 'Sale de una cuenta y baja lo que le debemos.', Symbols.undo_rounded),
    'prestamo': ('Le prestamos plata del equipo', 'Sale de una cuenta y queda debiéndola.', Symbols.handshake_rounded),
  };

  Future<void> _registrar() async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RegistrarSaldoScreen(repo: widget.repo, username: widget.username, nombre: widget.nombre, cuentas: widget.cuentas, alGuardar: _cargar),
      ),
    );
    if (ok == true && mounted) _aviso(context, 'Registrado');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final r = _r;
    final saldo = (r?['saldo'] as num?) ?? 0;
    final movs = [for (final m in (r?['movimientos'] as List? ?? const [])) m as Map<String, dynamic>];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(widget.nombre, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: r == null
          ? const Esqueleto(forma: FormaEsqueleto.lista)
          : ListView(
              padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
              children: [
                Center(
                  child: Text(
                    saldo == 0 ? 'Sin saldo' : (saldo < 0 ? 'Debe ${plata(-saldo)}' : 'Tiene ${plata(saldo)} a favor'),
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: saldo < 0 ? p.marcaTexto : p.texto),
                  ),
                ),
                const SizedBox(height: 16),
                for (final m in movs)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${m['concepto']}',
                      style: TextStyle(decoration: m['anulado'] == true ? TextDecoration.lineThrough : null, color: m['anulado'] == true ? p.apagado : p.texto),
                    ),
                    subtitle: Text(
                      [
                        _corta('${m['fecha']}'),
                        _tipos['${m['tipo']}']?.$1 ?? '',
                        if (m['aplicar'] == 'con_cuota') 'junto con la cuota',
                        if (m['aplicar'] == 'cuotas') 'en cuotas de ${plata((m['monto_por_cuota'] as num?) ?? 0)}',
                        if (m['anulado'] == true) 'anulado',
                      ].where((x) => x.isNotEmpty).join(' · '),
                    ),
                    trailing: Text(plata((m['monto'] as num?) ?? 0), style: const TextStyle(fontWeight: FontWeight.w800)),
                    onLongPress: m['anulado'] == true
                        ? null
                        : () async {
                            final ok = await mostrarDialogo<bool>(
                              context: context,
                              builder: (d) => AlertDialog(
                                title: const Text('¿Anular este movimiento?'),
                                content: const Text('Queda en el historial y deja de contar en el saldo.'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
                                  FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Anular')),
                                ],
                              ),
                            );
                            if (ok != true) return;
                            try {
                              await widget.repo.accion('anularSaldo', {'id': m['id']});
                              await _cargar();
                            } catch (e) {
                              if (context.mounted) _aviso(context, _error(e), error: true);
                            }
                          },
                  ),
                if (movs.isNotEmpty) Text('Mantén presionado un movimiento para anularlo.', style: TextStyle(fontSize: 12, color: p.textoSecundario)),
              ],
            ),
      floatingActionButton: FloatingActionButton(tooltip: 'Registrar', onPressed: _registrar, child: const Icon(Symbols.add_rounded)),
    );
  }
}

/// Fondos de viaje: monto, ventana de asistencia y tramos por %; vista previa
/// de quién recibe cuánto.
/// Desglose de cuotas de un mes (Victor, 2026-11-14): quién pagó qué mes,
/// cuánto, cuándo y con qué medio, quién está en revisión y quién debe.
class CuotasMesScreen extends StatefulWidget {
  const CuotasMesScreen({super.key, required this.repo});
  final TesoreriaRepo repo;

  @override
  State<CuotasMesScreen> createState() => _CuotasMesScreenState();
}

class _CuotasMesScreenState extends State<CuotasMesScreen> {
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);
  Map<String, dynamic>? _r;
  String? _error;
  final _buscar = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  String get _clave => '${_mes.year}-${_mes.month.toString().padLeft(2, '0')}';

  Future<void> _cargar() async {
    setState(() {
      _r = null;
      _error = null;
    });
    try {
      final r = await widget.repo.accion('cuotasMes', {'mes': _clave});
      if (mounted) setState(() => _r = r);
    } catch (e) {
      if (mounted) setState(() => _error = _error2(e));
    }
  }

  String _error2(Object e) => e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.';

  /// Elegir el mes en una hoja de abajo (Victor, 2026-12-11): el año con sus
  /// flechas y los meses de ese año.
  Future<void> _elegirMes() async {
    var anio = _mes.year;
    final elegido = await abrirHoja<DateTime>(
      context,
      builder: (h) => StatefulBuilder(
        builder: (h, set) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                child: Row(
                  children: [
                    IconButton(tooltip: 'Año anterior', onPressed: () => set(() => anio--), icon: const Icon(Symbols.chevron_left_rounded)),
                    Expanded(
                      child: Text(
                        '$anio',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(tooltip: 'Año siguiente', onPressed: () => set(() => anio++), icon: const Icon(Symbols.chevron_right_rounded)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var m = 1; m <= 12; m++)
                      ChoiceChip(
                        showCheckmark: false,
                        label: Text(Fechas.mesNombre(DateTime(anio, m))),
                        selected: _mes.year == anio && _mes.month == m,
                        onSelected: (_) => Navigator.pop(h, DateTime(anio, m)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (elegido == null || !mounted) return;
    _mes = elegido;
    _cargar();
  }

  static const _grupos = [
    ('pagado', 'Pagaron'),
    ('en_revision', 'En revisión'),
    ('debe', 'Deben'),
    ('no_vino', 'No vino / dentro de la gracia'),
    ('sin_cobro', 'Mes sin cobro'),
    ('exenta', 'Exentas o con excepción'),
  ];

  /// Un mes que todavía no empieza: se puede ver quién pagó por adelantado,
  /// pero nadie aparece debiendo (Victor, 2026-11-18). Solo cambia lo que se muestra.
  bool get _futuro {
    final h = Fechas.hoy();
    return _mes.year * 12 + _mes.month > h.year * 12 + h.month;
  }

  /// Explicación de cada grupo, con la regla que usa el servidor (Victor, 2026-11-19:
  /// debe solo quien paga por mes y vino a más entrenamientos que sus clases de gracia).
  static const _explicacion = {
    'debe': 'Su equipo paga por mes y vino a más entrenamientos que sus clases de gracia, sin pago registrado.',
    'no_vino': 'Su equipo paga por mes, pero no vino a entrenar o está dentro de sus clases de gracia. Todavía no debe.',
    'sin_cobro': 'Este mes no se cobra para su equipo (Reglas de la liga, Descuentos o periodos sin cobro).',
  };
  static const _porQueDebeAntes = 'Está activx, paga cuota y no tiene pago, exención ni excepción registrada este mes.';

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final r = _r;
    final gente = [
      for (final x in (r?['personas'] as List? ?? const []).cast<Map>())
        if (_q.isEmpty || '${x['nombre']}'.toLowerCase().contains(_q.toLowerCase())) x,
    ];
    return Scaffold(
      extendBodyBehindAppBar: true,
      // Sin título en la barra (Victor, 2026-12-11): el buscador y, al lado,
      // el calendario que elige el mes.
      appBar: BarraPivot(
        title: Row(
          children: [
            Expanded(
              child: CampoBusqueda(controller: _buscar, hint: 'Buscar en personas', onChanged: (v) => setState(() => _q = v.trim())),
            ),
            const SizedBox(width: 8),
            PillFlotante(
              alto: CampoBusqueda.alto,
              circulo: true,
              child: IconoFlotante(
                tooltip: 'Elegir mes y año',
                icono: Badge(
                  isLabelVisible: _mes.year != Fechas.hoy().year,
                  smallSize: 8,
                  backgroundColor: p.marca,
                  child: const Icon(Symbols.calendar_month_rounded),
                ),
                alTocar: _elegirMes,
              ),
            ),
          ],
        ),
      ),
      body: AnimatedSwitcher(
        duration: Movimiento.corto,
        child: _error != null
            ? Center(key: const ValueKey('e'), child: Text(_error!))
            : r == null
            ? const Esqueleto(forma: FormaEsqueleto.lista, key: ValueKey('c'))
            : Sincroniza(
                key: ValueKey(_clave),
                onRefresh: _cargar,
                child: ListView(
                  padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 32 + MediaQuery.paddingOf(context).bottom),
                  children: [
                    if (_futuro) ...[
                      Material(
                        color: p.tarjeta,
                        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Icon(Symbols.schedule_rounded, color: p.marcaTexto),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Este mes todavía no empieza',
                                      style: TextStyle(fontWeight: FontWeight.w800, color: p.texto),
                                    ),
                                    const SizedBox(height: 2),
                                    Text('Nadie debe todavía. Aquí verás quién pagó por adelantado.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Text(
                      _futuro
                          ? 'Entró ${plata(r['total'] as num? ?? 0)} por adelantado para este mes.'
                          : 'Entró ${plata(r['total'] as num? ?? 0)} por cuotas de este mes.',
                      style: TextStyle(color: p.textoSecundario),
                    ),
                    for (final (clave, titulo) in _grupos)
                      if (!(_futuro && clave == 'debe') && gente.any((x) => x['estado'] == clave)) ...[
                        const SizedBox(height: 16),
                        Text(
                          '$titulo (${gente.where((x) => x['estado'] == clave).length})',
                          style: TextStyle(fontWeight: FontWeight.w800, color: clave == 'debe' ? p.marcaTexto : p.texto),
                        ),
                        if (_explicacion[clave] != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              clave == 'debe' && r['reglaAsistencia'] != true ? _porQueDebeAntes : _explicacion[clave]!,
                              style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                            ),
                          ),
                        if (clave == 'debe' && (r['totalDeben'] as num? ?? 0) > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'Por cobrar: ${plata(r['totalDeben'] as num)}',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.marcaTexto),
                            ),
                          ),
                        const SizedBox(height: 6),
                        for (final x in gente.where((x) => x['estado'] == clave)) _persona(context, x),
                      ],
                    ..._clases(context, r),
                    ..._clases(context, r, cursos: true),
                  ],
                ),
              ),
      ),
    );
  }

  /// Ver la foto del comprobante a pantalla completa, con zoom (como en la Bandeja).
  void _verComprobante(BuildContext context, String url) {
    final p = context.pivot;
    Navigator.of(context).push(
      PageRouteBuilder(
        opaque: false,
        barrierColor: p.texto.withValues(alpha: 0.85),
        transitionDuration: Movimiento.corto,
        pageBuilder: (c, _, _) => GestureDetector(
          onTap: () => Navigator.of(c).pop(),
          child: SafeArea(
            child: InteractiveViewer(
              child: Center(child: Image.network(url, fit: BoxFit.contain)),
            ),
          ),
        ),
        transitionsBuilder: (_, a, _, c) => FadeTransition(opacity: a, child: c),
      ),
    );
  }

  Widget _botonComprobante(BuildContext context, Map g) {
    final url = '${g['comprobante'] ?? ''}';
    if (url.isEmpty) return const SizedBox.shrink();
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32), visualDensity: VisualDensity.compact),
        onPressed: () => _verComprobante(context, url),
        icon: const Icon(Symbols.receipt_long_rounded, size: 18),
        label: const Text('Ver comprobante'),
      ),
    );
  }

  /// Pagos de clases del mes (Victor, 2026-12-07): cuánto, cómo, de qué clase
  /// y el comprobante, como los de las cuotas.
  /// Con [cursos], los pagos de cursos del mes, aparte de las clases sueltas (QA-051).
  List<Widget> _clases(BuildContext context, Map r, {bool cursos = false}) {
    final p = context.pivot;
    final l = [
      for (final x in (r[cursos ? 'cursos' : 'clases'] as List? ?? const []).cast<Map>())
        if (_q.isEmpty || '${x['nombre']}'.toLowerCase().contains(_q.toLowerCase())) x,
    ];
    if (l.isEmpty) return const [];
    return [
      const SizedBox(height: 22),
      Text(
        cursos ? 'Pagos de cursos (${l.length})' : 'Pagos de clases (${l.length})',
        style: TextStyle(fontWeight: FontWeight.w800, color: p.texto),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 6),
        child: Text(
          cursos
              ? 'Entró ${plata(r['totalCursos'] as num? ?? 0)} por cursos este mes.'
              : 'Entró ${plata(r['totalClases'] as num? ?? 0)} por clases sueltas este mes.',
          style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
        ),
      ),
      for (final x in l)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: p.tarjeta,
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AvatarPersona(nombre: '${x['nombre']}', foto: '${x['foto'] ?? ''}', tamano: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${x['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                        if (cursos && '${x['cursoNombre'] ?? ''}'.isNotEmpty)
                          Text('${x['cursoNombre']}', style: TextStyle(fontSize: 12, color: p.textoSecundario)),
                        if ('${x['clase'] ?? ''}'.isNotEmpty)
                          Text(
                            '${'${x['tipoEvento'] ?? ''}'.isEmpty ? 'Clase' : x['tipoEvento']} del ${_corta('${x['clase']}')}',
                            style: TextStyle(fontSize: 12, color: p.textoSecundario),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            [
                              if (x['cupon'] == true) 'Clase gratis de bienvenida' else plata(x['monto'] as num? ?? 0),
                              if ((x['saldo'] as num? ?? 0) > 0) '${plata(x['saldo'] as num)} con saldo a favor',
                              if ('${x['medio'] ?? ''}'.isNotEmpty) '${x['medio']}',
                              if ('${x['fecha'] ?? ''}'.isNotEmpty) 'el ${_corta('${x['fecha']}')}',
                              if (x['enRevision'] == true) 'en revisión',
                            ].join(' · '),
                            style: TextStyle(fontSize: 13, color: p.textoSecundario),
                          ),
                        ),
                        _botonComprobante(context, x),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    ];
  }

  Widget _persona(BuildContext context, Map x) {
    final p = context.pivot;
    final pagos = (x['pagos'] as List? ?? const []).cast<Map>();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarPersona(nombre: '${x['nombre']}', foto: '${x['foto'] ?? ''}', tamano: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${x['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                    if ('${x['equipo'] ?? ''}'.isNotEmpty) Text('${x['equipo']}', style: TextStyle(fontSize: 12, color: p.textoSecundario)),
                    for (final g in pagos)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          [
                            plata(g['monto'] as num? ?? 0),
                            if ('${g['medio'] ?? ''}'.isNotEmpty) '${g['medio']}',
                            if ('${g['fecha'] ?? ''}'.isNotEmpty) 'el ${_corta('${g['fecha']}')}',
                            if ((g['saldo'] as num? ?? 0) > 0) '${plata(g['saldo'] as num)} con saldo a favor',
                            if (g['enRevision'] == true) 'en revisión',
                            if (g['origen'] == 'manual') 'anotado a mano',
                          ].join(' · '),
                          style: TextStyle(fontSize: 13, color: p.textoSecundario),
                        ),
                      ),
                    for (final g in pagos) _botonComprobante(context, g),
                    if (pagos.isEmpty && x['estado'] == 'debe')
                      Text(
                        x['monto'] is num ? 'Debe ${plata(x['monto'] as num)}' : 'Sin pago registrado este mes',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.marcaTexto),
                      ),
                    if ('${x['motivo'] ?? ''}'.isNotEmpty && (x['estado'] == 'debe' || x['estado'] == 'no_vino' || x['estado'] == 'sin_cobro'))
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text('${x['motivo']}', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                      ),
                    if (x['estado'] == 'exenta') Text('Exentx de cuota o con excepción este mes', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class FondosViajeScreen extends StatefulWidget {
  const FondosViajeScreen({super.key, required this.repo});
  final TesoreriaRepo repo;

  @override
  State<FondosViajeScreen> createState() => _FondosViajeScreenState();
}

class _FondosViajeScreenState extends State<FondosViajeScreen> {
  List<Map<String, dynamic>>? _fondos;

  /// Equipos y si reciben fondos (antes un interruptor en cada equipo).
  List<Map<String, dynamic>> _equipos = const [];

  @override
  void initState() {
    super.initState();
    _cargar();
    _cargarEquipos();
  }

  Future<void> _cargarEquipos() async {
    try {
      final s = widget.repo.sesion;
      final r = await s.api.get('getTiers', {'adminToken': s.adminToken});
      if (mounted) {
        setState(
          () => _equipos = [
            for (final t in (r['tiers'] as List? ?? const []))
              if (t is Map<String, dynamic>) t,
          ]..sort((a, b) => ((a['orden'] as num?) ?? 0).compareTo((b['orden'] as num?) ?? 0)),
        );
      }
    } catch (_) {}
  }

  Future<void> _cambiarEquipo(Map<String, dynamic> t, bool v) async {
    setState(() => t['califica_fondos_viaje'] = v);
    try {
      await cambiarFondosViaje(widget.repo.sesion, t, v);
    } catch (e) {
      if (mounted) {
        setState(() => t['califica_fondos_viaje'] = !v);
        _aviso(context, _error(e), error: true);
      }
    }
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.repo.accion('fondos');
      if (mounted) setState(() => _fondos = [for (final x in (r['fondos'] as List? ?? const [])) x as Map<String, dynamic>]);
    } catch (e) {
      if (mounted) {
        setState(() => _fondos = const []);
        _aviso(context, _error(e), error: true);
      }
    }
  }

  Future<void> _editar([Map<String, dynamic>? f]) async {
    final ok = await SubAjustes.abrir<bool>(context, _FondoScreen(repo: widget.repo, fondo: f));
    if (ok == true) _cargar();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _fondos;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Fondos de viaje', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: l == null
          ? const Esqueleto(forma: FormaEsqueleto.lista)
          : ListView(
              padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
              children: [
                // Una sola tarjeta informativa arriba, en vez del párrafo
                // suelto (Victor, 2026-12-11).
                BannerAyuda(
                  clave: 'reglas_fondos_viaje',
                  titulo: '¿Cómo funcionan los fondos de viaje?',
                  texto: 'Cada viaje reparte un monto entre los equipos que reciben fondos, según su % de asistencia en las fechas que elijas.',
                  pasos: [
                    (Symbols.groups_rounded, 'Los equipos que actives aquí participan con sus personas, según su asistencia.'),
                    (
                      Symbols.pie_chart_outline_rounded,
                      'Reparto por defecto: por ejemplo, de 90 a 100 % de asistencia recibe el 50 % del fondo. Cada viaje puede tener su propio reparto.',
                    ),
                    (Symbols.event_available_rounded, 'La asistencia se cuenta entre las fechas que elijas en cada viaje.'),
                    (Symbols.account_balance_wallet_rounded, 'Lo que no se reparte queda en la cuenta.'),
                  ],
                ),
                if (_equipos.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                    child: Text('QUIÉNES RECIBEN FONDOS', style: PivotEstilos.tituloSeccion(p)),
                  ),
                  GrupoAjustes(
                    filas: [
                      for (final t in _equipos)
                        SwitchListTile(
                          title: Text('${t['nombre']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                          value: t['califica_fondos_viaje'] == true,
                          onChanged: (v) => _cambiarEquipo(t, v),
                        ),
                    ],
                  ),
                ],
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                  child: Text('REGLAS DE REPARTO', style: PivotEstilos.tituloSeccion(p)),
                ),
                Material(
                  color: p.tarjeta,
                  borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: Icon(Symbols.pie_chart_outline_rounded, color: p.marcaTexto),
                    title: const Text('Reparto por defecto', style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(textoTramos(ConfigLiga.de(widget.repo.sesion).repartoViaje)),
                    trailing: const Icon(Symbols.chevron_right_rounded),
                    onTap: () async {
                      await SubAjustes.abrir<void>(context, RepartoViajeScreen(config: ConfigLiga.de(widget.repo.sesion)));
                      if (mounted) setState(() {});
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                  child: Text('VIAJES', style: PivotEstilos.tituloSeccion(p)),
                ),
                if (l.isEmpty)
                  // Mismo recuadro que el resto de vacíos; el FAB de arriba sigue creando (Victor, 2026-12-17).
                  const TarjetaCrear(
                    icono: Symbols.flight_takeoff_rounded,
                    seccion: 'recaudacion',
                    titulo: 'Sin viajes todavía',
                    texto: 'Todavía no hay viajes.',
                  ),
                for (final f in l)
                  Card(
                    child: ListTile(
                      leading: Icon(Symbols.flight_takeoff_rounded, color: p.marcaTexto),
                      title: Text('${f['nombre']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${plata((f['monto'] as num?) ?? 0)} · asistencia del ${_corta('${f['ventana_desde']}')} al ${_corta('${f['ventana_hasta']}')}',
                      ),
                      trailing: const Icon(Symbols.chevron_right_rounded),
                      onTap: () => _editar(f),
                    ),
                  ),
              ],
            ),
      floatingActionButton: FloatingActionButton(tooltip: 'Nuevo viaje', onPressed: _editar, child: const Icon(Symbols.add_rounded)),
    );
  }
}

class _FondoScreen extends StatefulWidget {
  const _FondoScreen({required this.repo, this.fondo});
  final TesoreriaRepo repo;
  final Map<String, dynamic>? fondo;

  @override
  State<_FondoScreen> createState() => _FondoScreenState();
}

class _FondoScreenState extends State<_FondoScreen> {
  late final _nombre = TextEditingController(text: widget.fondo?['nombre'] as String? ?? '');
  late final _monto = TextEditingController(text: widget.fondo == null ? '' : '${widget.fondo!['monto']}');
  late DateTime _desde = DateTime.tryParse('${widget.fondo?['ventana_desde'] ?? ''}') ?? DateTime(Fechas.hoy().year - 1, Fechas.hoy().month, Fechas.hoy().day);
  late DateTime _hasta = DateTime.tryParse('${widget.fondo?['ventana_hasta'] ?? ''}') ?? Fechas.hoy();
  // Un viaje nuevo empieza con el reparto por defecto de la liga (Viajes → Reglas de reparto).
  late List<Map<String, num>> _tramos = [
    for (final t in (widget.fondo?['tramos'] as List? ?? ConfigLiga.de(widget.repo.sesion).repartoViaje))
      {'min': (t['min'] as num?) ?? 0, 'pct': (t['pct'] as num?) ?? 0},
  ];
  Map<String, dynamic>? _vista;
  bool _ocupado = false;

  Map<String, Object?> get _datos => {
    if (widget.fondo != null) 'id': widget.fondo!['id'],
    'nombre': _nombre.text.trim(),
    'monto': num.tryParse(_monto.text.replaceAll(',', '.')) ?? 0,
    'ventanaDesde': isoFecha(_desde),
    'ventanaHasta': isoFecha(_hasta),
    'tramos': _tramos,
  };

  @override
  void initState() {
    super.initState();
    _previsualizar();
  }

  Future<void> _previsualizar() async {
    try {
      final r = await widget.repo.accion('previsualizarFondo', _datos);
      if (mounted) setState(() => _vista = r);
    } catch (e) {
      if (mounted) _aviso(context, _error(e), error: true);
    }
  }

  Future<void> _guardar() async {
    setState(() => _ocupado = true);
    try {
      await widget.repo.accion('guardarFondo', _datos);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _ocupado = false);
        _aviso(context, _error(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final v = _vista;
    final personas = [for (final x in (v?['personas'] as List? ?? const [])) x as Map<String, dynamic>];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(widget.fondo == null ? 'Nuevo viaje' : 'Viaje', style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
        children: [
          // Una sola tarjeta informativa arriba, en vez de explicar cada
          // control dentro del formulario (Victor, 2026-12-11).
          const BannerAyuda(
            clave: 'reglas_viaje_nuevo',
            titulo: '¿Cómo se reparte el fondo de un viaje?',
            texto: 'Eliges el monto y las fechas de asistencia, y el fondo se reparte entre las personas según su % de asistencia.',
            pasos: [
              (Symbols.percent_rounded, 'Cada tramo dice: quien asistió al X % o más recibe Y % del fondo.'),
              (Symbols.groups_rounded, 'Cada parte se divide en partes iguales entre quienes caen en ese rango, hasta la regla de arriba.'),
              (Symbols.account_balance_wallet_rounded, 'Lo que no se reparte queda en la cuenta.'),
              (Symbols.visibility_rounded, 'Con Ver reparto ves cuánto le toca a cada persona antes de guardar.'),
            ],
          ),
          TextField(
            controller: _nombre,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Viaje (ej. Torneo en Lima)'),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _monto,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Monto a repartir', prefixText: '${Moneda.s} '),
            onSubmitted: (_) => _previsualizar(),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Symbols.date_range_rounded),
            title: Text('Asistencia del ${Fechas.corta(_desde)} al ${Fechas.corta(_hasta)}'),
            onTap: () async {
              final r = await elegirRangoFechas(
                context: context,
                firstDate: DateTime(2020),
                lastDate: Fechas.hoy(),
                initialDateRange: DateTimeRange(start: _desde, end: _hasta),
              );
              if (r != null) {
                setState(() => (_desde = r.start, _hasta = r.end));
                _previsualizar();
              }
            },
          ),
          const SizedBox(height: 8),
          Text(
            'Reglas de reparto',
            style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
          ),
          const SizedBox(height: 8),
          EditorTramos(tramos: _tramos, alCambiar: (t) => setState(() => _tramos = t)),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(onPressed: _previsualizar, icon: const Icon(Symbols.visibility_rounded), label: const Text('Ver reparto')),
          const SizedBox(height: 12),
          if (v != null) ...[
            Text(
              '${v['eventosConLista']} clases con lista · se reparten ${plata((v['repartido'] as num?) ?? 0)}${((v['sobrante'] as num?) ?? 0) > 0 ? ' · sobran ${plata(v['sobrante'] as num)}' : ''}',
              style: TextStyle(color: p.textoSecundario),
            ),
            for (final x in personas)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: AvatarPersona(nombre: '${x['nombre']}', foto: '${x['foto'] ?? ''}', tamano: 36),
                title: Text('${x['nombre']}'),
                subtitle: Text('${numero(x['pct'] as num)} % · ${x['clases']} clases'),
                trailing: Text(
                  plata((x['recibe'] as num?) ?? 0),
                  style: TextStyle(fontWeight: FontWeight.w800, color: ((x['recibe'] as num?) ?? 0) > 0 ? p.texto : p.apagado),
                ),
              ),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _ocupado ? null : _guardar,
        icon: const Icon(Symbols.check_rounded),
        label: const Text('Guardar'),
      ),
    );
  }
}

/// "Desde 90 %: 50 % · desde 35 %: 50 %".
String textoTramos(List tramos) => tramos.isEmpty
    ? 'Sin reglas'
    : [for (final t in tramos) 'desde ${(t as Map)['min']} % de asistencia: ${t['pct']} % del fondo'].join(' · ').replaceFirst('d', 'D');

/// Reglas de reparto de un fondo de viaje (Victor, 2026-11-15), sin + y −:
/// "Quien asistió al X % o más recibe Y % del fondo", repartido en partes
/// iguales entre quienes caen en ese tramo.
class EditorTramos extends StatelessWidget {
  const EditorTramos({super.key, required this.tramos, required this.alCambiar});
  final List<Map<String, num>> tramos;
  final ValueChanged<List<Map<String, num>>> alCambiar;

  static const _minimos = [0, 10, 20, 25, 30, 35, 40, 50, 60, 70, 75, 80, 85, 90, 95, 100];

  List<Map<String, num>> _ordenar(List<Map<String, num>> l) => [...l]..sort((a, b) => (b['min'] ?? 0).compareTo(a['min'] ?? 0));

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final suma = tramos.fold<num>(0, (s, t) => s + (t['pct'] ?? 0));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, t) in tramos.indexed)
          Container(
            key: ValueKey('tramo_$i'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Text('Quien asistió al', style: TextStyle(color: p.texto)),
                      DropdownButton<int>(
                        value: _minimos.contains((t['min'] ?? 0).toInt()) ? (t['min'] ?? 0).toInt() : null,
                        hint: Text('${t['min']} %'),
                        isDense: true,
                        underline: const SizedBox.shrink(),
                        items: [for (final m in _minimos) DropdownMenuItem(value: m, child: Text('$m %'))],
                        onChanged: (m) => alCambiar(
                          _ordenar([
                            for (final (j, x) in tramos.indexed) j == i ? {...x, 'min': m ?? 0} : x,
                          ]),
                        ),
                      ),
                      Text('o más recibe', style: TextStyle(color: p.texto)),
                      SizedBox(
                        width: 76,
                        child: TextFormField(
                          key: ValueKey('pct_${i}_${t['min']}'),
                          initialValue: '${t['pct']}',
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          decoration: const InputDecoration(suffixText: '%', isDense: true),
                          onChanged: (x) => alCambiar([
                            for (final (j, y) in tramos.indexed) j == i ? {...y, 'pct': num.tryParse(x) ?? 0} : y,
                          ]),
                        ),
                      ),
                      Text('del fondo', style: TextStyle(color: p.texto)),
                    ],
                  ),
                ),
                if (tramos.length > 1)
                  IconButton(
                    tooltip: 'Quitar',
                    icon: Icon(Symbols.close_rounded, color: p.textoSecundario),
                    onPressed: () => alCambiar([
                      for (final (j, x) in tramos.indexed)
                        if (j != i) x,
                    ]),
                  ),
              ],
            ),
          ),
        Row(
          children: [
            if (tramos.length < 6)
              TextButton.icon(
                onPressed: () => alCambiar(
                  _ordenar([
                    ...tramos,
                    {'min': 0, 'pct': 0},
                  ]),
                ),
                icon: const Icon(Symbols.add_rounded),
                label: const Text('Agregar regla'),
              ),
            const Spacer(),
            Text(
              'Total: $suma %',
              style: TextStyle(fontWeight: FontWeight.w700, color: suma > 100 ? p.marcaTexto : p.textoSecundario),
            ),
          ],
        ),
      ],
    );
  }
}

/// Reparto por defecto de la liga: con lo que empieza cada viaje nuevo.
class RepartoViajeScreen extends StatefulWidget {
  const RepartoViajeScreen({super.key, required this.config});
  final ConfigLiga config;

  @override
  State<RepartoViajeScreen> createState() => _RepartoViajeScreenState();
}

class _RepartoViajeScreenState extends State<RepartoViajeScreen> {
  late List<Map<String, num>> _tramos = [
    for (final t in widget.config.repartoViaje) {'min': (t['min'] as num?) ?? 0, 'pct': (t['pct'] as num?) ?? 0},
  ];
  bool _guardando = false;

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    try {
      await widget.config.guardarReglas({'repartoViaje': _tramos});
      if (mounted) {
        _aviso(context, 'Guardado. Se usa en los viajes nuevos.');
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) _aviso(context, _error(e), error: true);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final suma = _tramos.fold<num>(0, (s, t) => s + (t['pct'] ?? 0));
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Reparto por defecto', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 16 + BarraAbajo.fundido),
        children: [
          // Una sola tarjeta informativa arriba, en vez del párrafo suelto
          // (Victor, 2026-12-11).
          const BannerAyuda(
            clave: 'reglas_viaje_reparto',
            titulo: '¿Cómo se reparte el fondo por defecto?',
            texto: 'Con estas reglas empieza cada viaje nuevo; en cada viaje se pueden cambiar.',
            pasos: [
              (Symbols.percent_rounded, 'Quien asistió al X % o más recibe Y % del fondo.'),
              (Symbols.groups_rounded, 'Cada parte se divide en partes iguales entre quienes caen en ese rango, hasta la regla de arriba.'),
              (Symbols.account_balance_wallet_rounded, 'Lo que no se reparte queda en la cuenta.'),
              (Symbols.history_rounded, 'Los viajes ya guardados no cambian.'),
            ],
          ),
          EditorTramos(tramos: _tramos, alCambiar: (t) => setState(() => _tramos = t)),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: BarraAbajo(
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: _guardando || suma > 100 ? null : _guardar, child: Text(_guardando ? 'Guardando…' : 'Guardar')),
          ),
        ),
      ),
    );
  }
}

/// Subsección para editar o crear una cuenta de tesorería.
/// Reemplaza el bottom sheet con campos de texto para evitar cierres accidentales al escribir.
class CuentaEdicionScreen extends StatefulWidget {
  const CuentaEdicionScreen({super.key, required this.repo, required this.cuenta});
  final TesoreriaRepo repo;
  final Map<String, dynamic>? cuenta;

  @override
  State<CuentaEdicionScreen> createState() => _CuentaEdicionScreenState();
}

class _CuentaEdicionScreenState extends State<CuentaEdicionScreen> {
  late final nombre = TextEditingController();
  late final saldo = TextEditingController();
  late String tipo = 'efectivo';
  late DateTime fecha = DateTime.now();
  late bool activa = true;

  @override
  void initState() {
    super.initState();
    nombre.text = widget.cuenta?['nombre'] as String? ?? '';
    saldo.text = widget.cuenta == null ? '' : '${widget.cuenta!['saldoInicial']}';
    tipo = widget.cuenta?['tipo'] as String? ?? 'efectivo';
    fecha = DateTime.tryParse('${widget.cuenta?['fechaInicial'] ?? ''}') ?? Fechas.hoy();
    activa = widget.cuenta?['activa'] != false;
  }

  @override
  void dispose() {
    nombre.dispose();
    saldo.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    await widget.repo.accion('guardarCuenta', {
      'id': widget.cuenta?['id'],
      'nombre': nombre.text.trim(),
      'tipo': tipo,
      'saldoInicial': num.tryParse(saldo.text.replaceAll(',', '.')) ?? 0,
      'fechaInicial': isoFecha(fecha),
      'activa': activa,
    });
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(widget.cuenta == null ? 'Nueva cuenta' : 'Editar cuenta', style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, 16 + BarraAbajo.fundido),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final e in tiposCuenta.entries)
                    ChoiceChip(
                      showCheckmark: false,
                      avatar: Icon(_iconoCuenta(e.key), size: 18),
                      label: Text(e.value),
                      selected: tipo == e.key,
                      onSelected: (_) {
                        setState(() {
                          tipo = e.key;
                          if (nombre.text.trim().isEmpty || tiposCuenta.values.contains(nombre.text.trim())) nombre.text = e.value;
                        });
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nombre,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Nombre'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: saldo,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[-0-9.,]'))],
                decoration: InputDecoration(
                  labelText: 'Saldo inicial',
                  prefixText: '${Moneda.s} ',
                  helperText: 'Lo que la liga ya tenía en esta cuenta antes de usar Pivot.',
                  helperMaxLines: 3,
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Desde el ${Fechas.corta(fecha)}'),
                subtitle: const Text('Los movimientos se cuentan desde esa fecha.'),
                trailing: const Icon(Symbols.edit_calendar_rounded),
                onTap: () async {
                  final f = await elegirFecha(context: context, firstDate: DateTime(2020), lastDate: Fechas.hoy(), initialDate: fecha);
                  if (f != null) setState(() => fecha = f);
                },
              ),
              if (widget.cuenta != null)
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Activa'), value: activa, onChanged: (v) => setState(() => activa = v)),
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

/// Subsección para registro rápido: alguien usó/devolvió plata del equipo.
/// Reemplaza el bottom sheet con campos de texto para evitar cierres accidentales al escribir.
class PlataDelEquipoScreen extends StatefulWidget {
  const PlataDelEquipoScreen({super.key, required this.repo, required this.cuentas, required this.devolver});
  final TesoreriaRepo repo;
  final List<Map<String, dynamic>> cuentas;
  final bool devolver;

  @override
  State<PlataDelEquipoScreen> createState() => _PlataDelEquipoScreenState();
}

class _PlataDelEquipoScreenState extends State<PlataDelEquipoScreen> {
  final gente = <Integrante>[];
  String? cuenta;
  late final monto = TextEditingController();
  late final concepto = TextEditingController();
  // Devolver (Victor, 2026-12-06): préstamos abiertos de la persona elegida,
  // para sugerir a cuál corresponde la devolución por persona y monto.
  var _prestamos = <Map<String, dynamic>>[];
  Map<String, dynamic>? _elegido;

  @override
  void initState() {
    super.initState();
    cuenta = widget.cuentas.isEmpty ? null : '${widget.cuentas.first['id']}';
    concepto.text = widget.devolver ? 'Devolución' : '';
  }

  Future<void> _cargarPrestamos() async {
    _prestamos = [];
    _elegido = null;
    if (!widget.devolver || gente.length != 1) return setState(() {});
    try {
      final r = await widget.repo.accion('saldoPersona', {'username': gente.first.username});
      final movs = [for (final m in (r['movimientos'] as List? ?? const [])) m as Map<String, dynamic>];
      if (!mounted) return;
      setState(
        () => _prestamos = [
          for (final m in movs)
            if (m['tipo'] == 'prestamo' && m['anulado'] != true) m,
        ],
      );
    } catch (_) {}
  }

  Map<String, dynamic>? get _coincide {
    final total = double.tryParse(monto.text.replaceAll(',', '.')) ?? 0;
    if (total <= 0 || _elegido != null) return null;
    for (final m in _prestamos) {
      if (((m['monto'] as num?) ?? 0).toDouble() == total) return m;
    }
    return null;
  }

  void _usarPrestamo(Map<String, dynamic> m) {
    setState(() {
      _elegido = m;
      concepto.text = 'Devolución: ${m['concepto']}';
    });
  }

  @override
  void dispose() {
    monto.dispose();
    concepto.dispose();
    super.dispose();
  }

  Future<void> _registrar() async {
    final total = double.tryParse(monto.text.replaceAll(',', '.')) ?? 0;
    if (gente.isEmpty || total <= 0 || cuenta == null || concepto.text.trim().isEmpty) return;
    // Partes iguales al centavo; el último se lleva el redondeo.
    final parte = (total / gente.length * 100).floorToDouble() / 100;
    try {
      for (var i = 0; i < gente.length; i++) {
        final m = i == gente.length - 1 ? double.parse((total - parte * (gente.length - 1)).toStringAsFixed(2)) : parte;
        await widget.repo.accion('registrarSaldo', {
          'username': gente[i].username,
          'tipo': widget.devolver ? 'abono' : 'prestamo',
          'monto': m,
          'concepto': concepto.text.trim(),
          'cuentaId': cuenta,
          'aplicar': 'aparte',
        });
      }
      if (!mounted) return;
      _aviso(context, widget.devolver ? 'Registrado: baja lo que deben.' : 'Registrado: queda como deuda con el equipo.');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _aviso(context, _error(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final total = double.tryParse(monto.text.replaceAll(',', '.')) ?? 0;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(widget.devolver ? 'Devolví plata al equipo' : 'Usé plata del equipo', style: const TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, 16 + BarraAbajo.fundido),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.devolver
                    ? 'Entra a la cuenta y baja lo que debe cada persona.'
                    : 'Sale de la cuenta del equipo y queda como deuda de cada persona. Si eliges a varias, se divide en partes iguales.',
                style: TextStyle(color: p.textoSecundario),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final x in gente)
                    InputChip(
                      label: Text(x.nombreMostrar),
                      onDeleted: () {
                        setState(() => gente.remove(x));
                        _cargarPrestamos();
                      },
                    ),
                  ActionChip(
                    avatar: const Icon(Symbols.person_add_alt_rounded, size: 18),
                    label: Text(gente.isEmpty ? '¿Quién?' : 'Agregar'),
                    onPressed: () async {
                      final x = await elegirPersona(context, widget.repo.sesion);
                      if (x != null && !gente.any((g) => g.username == x.username)) {
                        setState(() => gente.add(x));
                        _cargarPrestamos();
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: monto,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Monto total',
                  prefixText: '${Moneda.s} ',
                  helperText: gente.length > 1 && total > 0 ? '${plata(total / gente.length)} cada persona' : null,
                ),
              ),
              const SizedBox(height: 12),
              if (!widget.devolver)
                TextField(
                  controller: concepto,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: '¿Para qué fue?'),
                )
              else
                AnimatedSwitcher(
                  duration: Movimiento.medio,
                  child: _elegido != null
                      ? Card(
                          key: const ValueKey('elegido'),
                          child: ListTile(
                            leading: const Icon(Symbols.check_circle_rounded),
                            title: Text('Devuelve: ${_elegido!['concepto']}'),
                            subtitle: Text('${_corta('${_elegido!['fecha']}')} · ${plata((_elegido!['monto'] as num?) ?? 0)}'),
                            trailing: IconButton(
                              tooltip: 'Quitar',
                              icon: const Icon(Symbols.close_rounded),
                              onPressed: () => setState(() {
                                _elegido = null;
                                concepto.text = 'Devolución';
                              }),
                            ),
                          ),
                        )
                      : _coincide != null
                      ? Card(
                          key: ValueKey('sugiere${_coincide!['id']}'),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('¿Estás devolviendo esto?', style: TextStyle(fontWeight: FontWeight.w700)),
                                const SizedBox(height: 4),
                                Text(
                                  '${_coincide!['concepto']} · ${_corta('${_coincide!['fecha']}')} · ${plata((_coincide!['monto'] as num?) ?? 0)}',
                                  style: TextStyle(color: p.textoSecundario),
                                ),
                                const SizedBox(height: 8),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: FilledButton.tonal(onPressed: () => _usarPrestamo(_coincide!), child: const Text('Sí, es esto')),
                                ),
                              ],
                            ),
                          ),
                        )
                      : const SizedBox.shrink(key: ValueKey('nada')),
                ),
              const SizedBox(height: 14),
              Text(widget.devolver ? '¿A qué cuenta entra?' : '¿De qué cuenta salió?', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in widget.cuentas)
                    ChoiceChip(
                      showCheckmark: false,
                      label: Text('${c['nombre']}'),
                      selected: cuenta == '${c['id']}',
                      onSelected: (_) => setState(() => cuenta = '${c['id']}'),
                    ),
                ],
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
      // El botón va fijo abajo y sube con el teclado (Victor, 2026-12-16),
      // como en los formularios de la app.
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: BarraAbajo(
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56), shape: const StadiumBorder()),
            onPressed: gente.isEmpty || total <= 0 || cuenta == null || concepto.text.trim().isEmpty ? null : _registrar,
            child: const Text('Registrar'),
          ),
        ),
      ),
    );
  }
}

/// Subsección para registrar un saldo (ingreso/egreso) de una persona.
/// Reemplaza el bottom sheet con campos de texto para evitar cierres accidentales al escribir.
class RegistrarSaldoScreen extends StatefulWidget {
  const RegistrarSaldoScreen({super.key, required this.repo, required this.username, required this.nombre, required this.cuentas, required this.alGuardar});
  final TesoreriaRepo repo;
  final String username;
  final String nombre;
  final List<Map<String, dynamic>> cuentas;
  final VoidCallback alGuardar;

  @override
  State<RegistrarSaldoScreen> createState() => _RegistrarSaldoScreenState();
}

class _RegistrarSaldoScreenState extends State<RegistrarSaldoScreen> {
  late final monto = TextEditingController();
  late final concepto = TextEditingController();
  var tipo = 'cargo';
  String? cuenta;

  @override
  void dispose() {
    monto.dispose();
    concepto.dispose();
    super.dispose();
  }

  static const _tipos = {
    'a_favor': ('Puso plata por el equipo', 'El equipo se lo debe. No sale de ninguna cuenta.', Symbols.card_giftcard_rounded),
    'cargo': ('Se llevó algo del equipo y lo tiene que pagar', 'Queda como deuda. No sale de ninguna cuenta.', Symbols.add_circle_outline_rounded),
    'abono': ('Nos está pagando lo que debe', 'Entra a una cuenta y baja lo que debe.', Symbols.remove_circle_outline_rounded),
    'devolucion': ('Le devolvemos lo que le debemos', 'Sale de una cuenta y baja lo que le debemos.', Symbols.undo_rounded),
    'prestamo': ('Le prestamos plata del equipo', 'Sale de una cuenta y queda debiéndola.', Symbols.payment_rounded),
  };

  bool get mueveDinero => tipo == 'prestamo' || tipo == 'abono' || tipo == 'devolucion';

  /// Monto válido (> 0) para habilitar el botón de guardar (Victor, 2026-12-17).
  bool get _montoValido {
    final n = num.tryParse(monto.text.replaceAll(',', '.'));
    return n != null && n > 0;
  }

  Future<void> _registrar() async {
    final total = num.tryParse(monto.text.replaceAll(',', '.')) ?? 0;
    if (total <= 0 || cuenta == null && mueveDinero) return;
    if (concepto.text.trim().isEmpty) return;
    try {
      await widget.repo.accion('registrarSaldo', {
        'username': widget.username,
        'tipo': tipo,
        'monto': total,
        'concepto': concepto.text.trim(),
        'cuentaId': cuenta,
        'aplicar': 'aparte',
      });
      if (!mounted) return;
      widget.alGuardar();
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _aviso(context, _error(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activas = widget.cuentas.where((c) => c['archivada'] != true).toList();
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text('Saldo de ${widget.nombre}', style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, 16 + BarraAbajo.fundido),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final e in _tipos.entries)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  selected: tipo == e.key,
                  onTap: () => setState(() => tipo = e.key),
                  title: Text(e.value.$1),
                  subtitle: Text(e.value.$2),
                  leading: Icon(e.value.$3),
                  trailing: tipo == e.key ? const Icon(Symbols.check_rounded) : null,
                ),
              const SizedBox(height: 8),
              TextField(
                controller: monto,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Monto', prefixText: '${Moneda.s} '),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: concepto,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: tipo == 'devolucion' ? 'Motivo' : 'Concepto'),
              ),
              Plegable(
                abierto: mueveDinero || tipo == 'a_favor',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    Text(
                      tipo == 'prestamo' || tipo == 'devolucion'
                          ? '¿De qué cuenta salió?'
                          : (tipo == 'a_favor' ? '¿Entró el dinero a una cuenta del equipo? (opcional)' : '¿A qué cuenta entró?'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final c in activas)
                          ChoiceChip(
                            label: Text('${c['nombre']}'),
                            selected: cuenta == c['id'],
                            onSelected: (v) => setState(() => cuenta = v ? c['id'] as String : null),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: BarraAbajo(
          // Se deshabilita sin monto válido (> 0), mirando el campo en vivo
          // (Victor, 2026-12-17); en los tipos que mueven dinero también
          // exige cuenta elegida.
          child: SizedBox(
            width: double.infinity,
            child: ValueListenableBuilder<TextEditingValue>(
              valueListenable: monto,
              builder: (context, _, _) {
                return FilledButton(onPressed: (mueveDinero && cuenta == null) || !_montoValido ? null : _registrar, child: const Text('Registrar'));
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Subsección para conciliar una cuenta: compara el saldo de la app con el saldo real.
/// Reemplaza el showDialog con campo de texto para evitar cierres accidentales al escribir.
class ConciliarCuentaScreen extends StatefulWidget {
  const ConciliarCuentaScreen({super.key, required this.repo, required this.cuenta});
  final TesoreriaRepo repo;
  final Map<String, dynamic> cuenta;

  @override
  State<ConciliarCuentaScreen> createState() => _ConciliarCuentaScreenState();
}

class _ConciliarCuentaScreenState extends State<ConciliarCuentaScreen> {
  late final ctl = TextEditingController();
  var ocupado = false;

  @override
  void initState() {
    super.initState();
    ctl.text = '${widget.cuenta['saldo'] ?? ''}';
  }

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  Future<void> _comparar() async {
    final n = num.tryParse(ctl.text.replaceAll(',', '.'));
    if (n == null) {
      _aviso(context, 'Escribe el saldo real.');
      return;
    }
    setState(() => ocupado = true);
    try {
      final r = await widget.repo.accion('conciliar', {'cuentaId': widget.cuenta['id'], 'saldoReal': n});
      final dif = (r['diferencia'] as num?) ?? 0;
      if (!mounted) return;
      await mostrarDialogo<void>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(dif == 0 ? 'Cuadra' : 'Hay una diferencia'),
          content: Text(
            dif == 0
                ? 'El saldo real y el de la app coinciden.'
                : dif > 0
                ? 'Hay ${plata(dif)} más de lo registrado: puede faltar registrar un ingreso.'
                : 'Faltan ${plata(-dif)}: puede faltar registrar un gasto o hay un ingreso de más.',
          ),
          actions: [FilledButton(onPressed: () => Navigator.of(d).pop(), child: const Text('Entendido'))],
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) _aviso(context, _error(e), error: true);
    } finally {
      if (mounted) setState(() => ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Conciliar cuenta', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, 16 + BarraAbajo.fundido),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Según la app: ${plata(widget.cuenta['saldo'] as num? ?? 0)}. Escribe el saldo real (estado de cuenta, billetera virtual o lo que hay en la caja).',
                style: TextStyle(color: p.textoSecundario),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctl,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,-]'))],
                decoration: InputDecoration(labelText: 'Saldo real', prefixText: '${Moneda.s} '),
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
            child: FilledButton(onPressed: ocupado ? null : _comparar, child: const Text('Comparar')),
          ),
        ),
      ),
    );
  }
}
