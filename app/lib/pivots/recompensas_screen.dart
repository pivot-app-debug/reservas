import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ajustes/componentes.dart' show SubAjustes;
import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/config_liga.dart';
import '../core/encabezado_seccion.dart' show BotonCrear, TarjetaCrear;
import '../core/esqueleto.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import 'editores_liga.dart' show plataLiga;
import '../core/moneda.dart';
import '../core/movimiento.dart';
import '../sesion/sesion.dart';
import 'recompensas_asistencia.dart' show RecompensaAsistenteScreen, RecompensasRepo, ReglaRecompensa;

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

/// "a" y "b" / "a, b y c".
String _unir(List<String> p) => p.length > 1 ? '${p.sublist(0, p.length - 1).join(', ')} y ${p.last}' : (p.isEmpty ? '' : p.first);

/// Qué recibe quien paga a tiempo, en una frase ("un punto extra y una clase gratis").
String textoRecompensa(Map<String, dynamic> r) {
  final pts = (r['puntos'] as num?)?.toInt() ?? 0, saldo = (r['saldo'] as num?) ?? 0;
  return _unir([
    if (pts > 0) pts == 1 ? 'un punto extra' : '$pts puntos extra',
    if (r['claseGratis'] == true) 'una clase gratis',
    if (saldo > 0) '${plataLiga(saldo)} de saldo a favor',
  ]);
}

/// Resumen para la fila de Reglas.
String resumenRecompensa(ConfigLiga c) {
  final r = c.recompensaPago, t = textoRecompensa(r);
  if (r['activa'] == false || t.isEmpty) return 'Sin recompensa';
  return 'Quien paga hasta el día ${c.diaFechaLimite} recibe $t';
}

/// Todas las recompensas de la liga en una sola pantalla (Victor, 2026-12-16):
/// la de pagar a tiempo y las de asistencia, tareas y metas. Cada una abre su
/// editor: RecompensasPagoScreen o RecompensaAsistenteScreen.
class RecompensasScreen extends StatefulWidget {
  const RecompensasScreen({super.key, required this.sesion, required this.config, required this.equipos});
  final Sesion sesion;
  final ConfigLiga config;
  final List<String> equipos;

  @override
  State<RecompensasScreen> createState() => _RecompensasScreenState();
}

class _RecompensasScreenState extends State<RecompensasScreen> {
  late final _repo = RecompensasRepo(widget.sesion);
  List<ReglaRecompensa>? _reglas;
  String? _error;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final l = await _repo.listar();
      if (!mounted) return;
      setState(() {
        _reglas = l;
        _error = null;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'No se pudieron cargar las recompensas. Revisa tu conexión.';
        _cargando = false;
      });
    }
  }

  void _reintentar() {
    setState(() {
      _error = null;
      _cargando = true;
    });
    _cargar();
  }

  Future<void> _abrirPago() async {
    await SubAjustes.abrir<void>(context, RecompensasPagoScreen(config: widget.config));
    if (mounted) setState(() {});
  }

  Future<void> _abrirRegla([ReglaRecompensa? regla]) async {
    await SubAjustes.abrir<bool>(context, RecompensaAsistenteScreen(repo: _repo, equipos: widget.equipos, regla: regla));
    if (mounted) await _cargar();
  }

  Widget _fila(BuildContext context, ReglaRecompensa regla) {
    final p = context.pivot;
    final donde = regla.equipo == null ? 'Toda la liga' : 'En ${regla.equipo}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
          leading: Icon(Symbols.emoji_events_rounded, color: p.marcaTexto),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  regla.nombre,
                  style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                ),
              ),
              const SizedBox(width: 8),
              _EstadoRecompensa(activa: regla.activa),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('$donde · ${regla.resumen}', style: TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario)),
          ),
          trailing: const Icon(Symbols.chevron_right_rounded),
          onTap: () => _abrirRegla(regla),
        ),
      ),
    );
  }

  Widget _bloqueReglas(BuildContext context) {
    final p = context.pivot;
    final reglas = _reglas;
    if (_cargando && reglas == null) {
      return const SizedBox(
        key: ValueKey('cargando'),
        height: 190,
        child: Esqueleto(forma: FormaEsqueleto.tarjetas),
      );
    }
    if (_error != null) {
      return KeyedSubtree(
        key: const ValueKey('error'),
        child: _Tarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_error!, style: TextStyle(color: p.textoSecundario)),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(onPressed: _reintentar, child: const Text('Reintentar')),
              ),
            ],
          ),
        ),
      );
    }
    if (reglas == null || reglas.isEmpty) {
      return KeyedSubtree(
        key: const ValueKey('vacio'),
        child: TarjetaCrear(
          icono: Symbols.emoji_events_rounded,
          titulo: 'No hay recompensas por asistencia',
          texto: 'Agrega una para premiar asistir seguido, venir muchas veces en el mes, cumplir tareas o un porcentaje de asistencia.',
          boton: 'Agregar recompensa',
          alTocar: _abrirRegla,
        ),
      );
    }
    return Column(
      key: const ValueKey('lista'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in reglas) _fila(context, r),
        const SizedBox(height: 6),
        BotonCrear(texto: 'Agregar recompensa', alTocar: _abrirRegla),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final r = widget.config.recompensaPago;
    final activa = r['activa'] != false && textoRecompensa(r).isNotEmpty;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Recompensas', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
        children: [
          const BannerAyuda(
            clave: 'reglas_recompensas',
            titulo: '¿Cómo funcionan las recompensas?',
            texto: 'Puedes dar una recompensa por pagar a tiempo y otras por asistencia, tareas o metas del mes.',
            pasos: [
              (Symbols.event_busy_rounded, 'Pagar a tiempo: quien paga la cuota hasta el día límite recibe lo que elijas.'),
              (Symbols.emoji_events_rounded, 'Asistencia, tareas y metas: se dan solas al cumplir la condición y le llega un aviso a la persona.'),
              (Symbols.history_rounded, 'Un cambio rige desde que lo guardas; lo que ya se dio no cambia.'),
            ],
          ),
          const SizedBox(height: 4),
          const _Titulo('POR PAGAR A TIEMPO'),
          Material(
            color: p.tarjeta,
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
              leading: Icon(Symbols.event_busy_rounded, color: p.marcaTexto),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pagar a tiempo',
                      style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _EstadoRecompensa(activa: activa),
                ],
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(resumenRecompensa(widget.config), style: TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario)),
              ),
              trailing: const Icon(Symbols.chevron_right_rounded),
              onTap: _abrirPago,
            ),
          ),
          const SizedBox(height: 18),
          const _Titulo('POR ASISTENCIA, TAREAS Y OTRAS METAS'),
          AnimatedSwitcher(duration: Movimiento.medio, transitionBuilder: Movimiento.fundido, child: _bloqueReglas(context)),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// Pastilla Activa / Desactivada de una recompensa (Victor, 2026-12-16).
class _EstadoRecompensa extends StatelessWidget {
  const _EstadoRecompensa({required this.activa});
  final bool activa;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: activa ? PivotExpresivo.activo(p) : PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.chip)),
      child: Text(
        activa ? 'Activa' : 'Desactivada',
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: activa ? PivotExpresivo.sobreActivo(p) : p.textoSecundario),
      ),
    );
  }
}

/// Recompensas por pagar a tiempo (Victor, 2026-11-15): encender o apagar y
/// qué se recibe (puntos extra, clase gratis, saldo a favor; se combinan).
/// Rige para los pagos que se aprueben desde que se guarda.
class RecompensasPagoScreen extends StatefulWidget {
  const RecompensasPagoScreen({super.key, required this.config});
  final ConfigLiga config;

  @override
  State<RecompensasPagoScreen> createState() => _RecompensasPagoScreenState();
}

class _RecompensasPagoScreenState extends State<RecompensasPagoScreen> {
  static const _opcionesPuntos = [1, 2, 3, 5];
  late final Map<String, dynamic> _orig = widget.config.recompensaPago;
  late bool _activa = _orig['activa'] != false;
  late int _puntos = (_orig['puntos'] as num?)?.toInt() ?? 0;
  late bool _conPuntos = _puntos > 0, _clase = _orig['claseGratis'] == true;
  late bool _conSaldo = ((_orig['saldo'] as num?) ?? 0) > 0;
  late final _saldo = TextEditingController(text: _conSaldo ? '${_orig['saldo']}' : '');
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    if (_puntos == 0) _puntos = 1;
  }

  @override
  void dispose() {
    _saldo.dispose();
    super.dispose();
  }

  num get _montoSaldo => num.tryParse(_saldo.text.replaceAll(',', '.')) ?? 0;

  Map<String, dynamic> get _nueva => {'activa': _activa, 'puntos': _conPuntos ? _puntos : 0, 'claseGratis': _clase, 'saldo': _conSaldo ? _montoSaldo : 0};

  bool get _vacia => textoRecompensa(_nueva).isEmpty;

  /// Clase gratis solo si el equipo (o, para toda la liga, algún equipo) paga
  /// por clase; si ya estaba elegida, se ve para poder quitarla (Victor, 2026-12-10).
  bool get _ofreceClase {
    if (_orig['claseGratis'] == true || _clase) return true;
    final c = widget.config;
    if (c is ConfigEquipo) return c.base.cobroEquipo(c.equipo)['modo'] == 'clase';
    return ((c.reglas['cobroEquipos'] as Map?) ?? const {}).values.any((x) => x is Map && x['modo'] == 'clase');
  }

  bool get _cambio {
    final n = _nueva, o = _orig;
    return n['activa'] != (o['activa'] != false) ||
        n['puntos'] != ((o['puntos'] as num?)?.toInt() ?? 0) ||
        n['claseGratis'] != (o['claseGratis'] == true) ||
        n['saldo'] != ((o['saldo'] as num?) ?? 0);
  }

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    final m = Avisos(context);
    try {
      await widget.config.guardarReglas({'recompensaPago': _nueva});
      m.mostrar('Guardado. Rige para los pagos que se aprueben desde ahora.');
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dia = widget.config.diaFechaLimite, t = textoRecompensa(_nueva);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Pagar a tiempo', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 16 + BarraAbajo.fundido),
        children: [
          // Lo que antes eran tres párrafos sueltos, en una sola tarjeta
          // informativa arriba (Victor, 2026-12-11).
          BannerAyuda(
            clave: 'reglas_pagar_a_tiempo',
            titulo: '¿Cómo funciona pagar a tiempo?',
            texto: _activa
                ? 'Quien paga la cuota del mes hasta el día $dia recibe lo que elijas abajo. Puedes combinar puntos extra, clase gratis y saldo a favor.'
                : 'Ahora pagar a tiempo no da nada extra; los avisos de cuota siguen llegando.',
            pasos: [
              (Symbols.event_busy_rounded, 'La fecha límite es el día $dia de cada mes. Se cambia en Fecha límite de pago.'),
              (
                Symbols.verified_rounded,
                !_activa
                    ? 'Si vuelves a encender la recompensa, eliges qué recibe quien paga hasta la fecha límite.'
                    : t.isEmpty
                    ? 'Elige al menos una recompensa para poder guardar.'
                    : 'Se entrega $t cuando un Pivot aprueba el pago. Si después se cancela, se quita.',
              ),
              (Symbols.history_rounded, 'Un cambio rige para los pagos que se aprueben desde que lo guardas; lo que ya se dio no cambia.'),
            ],
          ),
          const SizedBox(height: 4),
          _Tarjeta(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dar recompensa', style: TextStyle(fontWeight: FontWeight.w700)),
              value: _activa,
              onChanged: (v) => setState(() => _activa = v),
            ),
          ),
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: !_activa
                ? const SizedBox(width: double.infinity)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 18),
                      const _Titulo('QUÉ SE RECIBE'),
                      _Tarjeta(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Opcion(
                              icono: Symbols.star_outline_rounded,
                              titulo: 'Puntos extra',
                              texto: 'Se suman a los puntos del mes que paga.',
                              valor: _conPuntos,
                              alCambiar: (v) => setState(() => _conPuntos = v),
                              extra: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final n in _opcionesPuntos)
                                    ChoiceChip(
                                      label: Text('$n ${n == 1 ? 'punto' : 'puntos'}'),
                                      selected: _puntos == n,
                                      onSelected: (_) => setState(() => _puntos = n),
                                    ),
                                ],
                              ),
                            ),
                            if (_ofreceClase) ...[
                              const SizedBox(height: 24),
                              _Opcion(
                                icono: Symbols.local_activity_rounded,
                                titulo: 'Clase gratis',
                                texto: 'Para reservar una clase suelta sin pagar. Si ya tiene una sin usar, no se acumula.',
                                valor: _clase,
                                alCambiar: (v) => setState(() => _clase = v),
                              ),
                            ],
                            const SizedBox(height: 24),
                            _Opcion(
                              icono: Symbols.savings_rounded,
                              titulo: 'Saldo a favor',
                              texto: 'Un monto que puede usar en su próximo pago, como un descuento.',
                              valor: _conSaldo,
                              alCambiar: (v) => setState(() => _conSaldo = v),
                              extra: TextField(
                                controller: _saldo,
                                onChanged: (_) => setState(() {}),
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                                decoration: InputDecoration(labelText: 'Monto', prefixText: '${Moneda.s} '),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: BarraAbajo(
          child: FilledButton(onPressed: _cambio && !_guardando && !(_activa && _vacia) ? _guardar : null, child: Text(_guardando ? 'Guardando…' : 'Guardar')),
        ),
      ),
    );
  }
}

class _Opcion extends StatelessWidget {
  const _Opcion({required this.icono, required this.titulo, required this.texto, required this.valor, required this.alCambiar, this.extra});
  final IconData icono;
  final String titulo, texto;
  final bool valor;
  final ValueChanged<bool> alCambiar;
  final Widget? extra;
  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icono, color: p.textoSecundario),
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
                  const SizedBox(height: 2),
                  Text(texto, style: TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario)),
                ],
              ),
            ),
            Switch(value: valor, onChanged: alCambiar),
          ],
        ),
        if (extra != null)
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: valor ? Padding(padding: const EdgeInsets.only(left: 36, top: 10), child: extra) : const SizedBox(width: double.infinity),
          ),
      ],
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.t);
  final String t;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
    child: Text(t, style: PivotEstilos.tituloSeccion(context.pivot)),
  );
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
