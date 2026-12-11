import 'package:flutter/material.dart';

import 'editores_liga.dart' show repasarCambio;

import '../core/asistente.dart';

import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/config_liga.dart';
import '../core/tema.dart';
import '../sesion/sesion.dart';
import '../core/moneda.dart';
import '../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/dialogo.dart';

/// Recompensas automáticas (Victor, 2026-11-15): reglas que un Pivot arma
/// para premiar la asistencia. Se otorgan solas y avisan a la persona.
class ReglaRecompensa {
  ReglaRecompensa(this.d);
  final Map<String, dynamic> d;
  String? get id => d['id'] as String?;
  String get nombre => '${d['nombre'] ?? 'Recompensa'}';
  bool get activa => d['activa'] != false;
  String? get equipo => (d['equipo'] as String?)?.isEmpty == true ? null : d['equipo'] as String?;
  Map<String, dynamic> get condicion => (d['condicion'] as Map?)?.cast<String, dynamic>() ?? const {};
  Map<String, dynamic> get premio => (d['premio'] as Map?)?.cast<String, dynamic>() ?? const {};
  int get otorgadas => (d['otorgadas'] as num?)?.toInt() ?? 0;
  String get resumen => 'Por ${d['condicionTexto'] ?? ''}: ${d['premioTexto'] ?? ''}';
}

class RecompensasRepo {
  RecompensasRepo(this.s);
  final Sesion s;

  Future<List<ReglaRecompensa>> _llamar(Map<String, Object?> extra) async {
    final r = await s.api.post('adminRecompensas', {'adminToken': s.adminToken, ...extra});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo completar.'}');
    return [
      for (final x in (r['reglas'] as List? ?? const []))
        if (x is Map<String, dynamic>) ReglaRecompensa(x),
    ];
  }

  Future<List<ReglaRecompensa>> listar() => _llamar({'op': 'listar'});
  Future<List<ReglaRecompensa>> guardar(Map<String, Object?> regla) => _llamar({'op': 'guardar', 'regla': regla});
  Future<List<ReglaRecompensa>> eliminar(String id) => _llamar({'op': 'eliminar', 'id': id});
}

/// Asistente por pasos: qué se premia, cuánto, para quién, qué se recibe y
/// resumen. Con [regla] edita una existente (rige desde que se guarda).
class RecompensaAsistenteScreen extends StatefulWidget {
  const RecompensaAsistenteScreen({super.key, required this.repo, required this.equipos, this.regla});
  final RecompensasRepo repo;
  final List<String> equipos;
  final ReglaRecompensa? regla;

  @override
  State<RecompensaAsistenteScreen> createState() => _RecompensaAsistenteScreenState();
}

class _Tipo {
  const _Tipo(this.clave, this.icono, this.titulo, this.texto, this.opciones, this.unidad);
  final String clave, titulo, texto;
  final IconData icono;
  final List<int> opciones;
  final String Function(int) unidad;
}

const _tipos = [
  _Tipo('racha', Symbols.local_fire_department_rounded, 'Asistir seguido', 'Cada vez que alguien llega a N asistencias seguidas sin faltar.', [
    3,
    5,
    8,
    10,
    15,
    20,
  ], _veces),
  _Tipo(
    'asistencias_mes',
    Symbols.event_available_rounded,
    'Venir muchas veces en el mes',
    'Al cerrar el mes, a quien asistió N veces o más a entrenamientos.',
    [4, 6, 8, 10, 12, 16],
    _veces,
  ),
  _Tipo(
    'porcentaje_mes',
    Symbols.percent_rounded,
    'Porcentaje de asistencia del mes',
    'Al cerrar el mes, a quien asistió a ese porcentaje de los entrenamientos o más.',
    [50, 75, 80, 90, 100],
    _porc,
  ),
  // Victor, 2026-12-04.
  _Tipo('tareas_mes', Symbols.task_alt_rounded, 'Cumplir tareas en el mes', 'Al cerrar el mes, a quien tuvo N tareas aprobadas o más.', [
    1,
    2,
    3,
    5,
    8,
    10,
  ], _tareas),
];
String _tareas(int n) => '$n ${n == 1 ? 'tarea' : 'tareas'}';
String _veces(int n) => '$n ${n == 1 ? 'vez' : 'veces'}';
String _porc(int n) => '$n %';

class _RecompensaAsistenteScreenState extends State<RecompensaAsistenteScreen> {
  int _paso = 0;
  bool _adelante = true;
  late String _tipo = '${widget.regla?.condicion['tipo'] ?? ''}';
  late int _valor = (widget.regla?.condicion['valor'] as num?)?.toInt() ?? 0;
  late String? _equipo = widget.regla?.equipo;
  late int _puntos = (widget.regla?.premio['puntos'] as num?)?.toInt() ?? 0;
  late bool _conPuntos = widget.regla == null || _puntos > 0;
  late bool _clase = widget.regla?.premio['claseGratis'] == true;
  late bool _mensualidad = widget.regla?.premio['mensualidadGratis'] == true;
  late int _descuento = (widget.regla?.premio['descuentoPct'] as num?)?.toInt() ?? 0;
  late bool _conDescuento = _descuento > 0;
  late bool _conSaldo = ((widget.regla?.premio['saldo'] as num?) ?? 0) > 0;
  late final _saldo = TextEditingController(text: _conSaldo ? '${widget.regla!.premio['saldo']}' : '');
  late final _nombre = TextEditingController(text: widget.regla?.nombre ?? '');
  bool _nombreTocado = false, _guardando = false;

  @override
  void initState() {
    super.initState();
    if (_puntos == 0) _puntos = 2;
    _nombreTocado = widget.regla != null;
  }

  @override
  void dispose() {
    _saldo.dispose();
    _nombre.dispose();
    super.dispose();
  }

  _Tipo? get _t => _tipos.where((t) => t.clave == _tipo).firstOrNull;

  /// Premios según cómo paga el equipo elegido, o algún equipo si es toda la
  /// liga (Victor, 2026-12-10): clase gratis solo con cobro por clase;
  /// mensualidad gratis solo si paga por mes. Si ya estaba elegido, se ve
  /// para poder quitarlo.
  List<String> get _destino => _equipo == null ? widget.equipos : [_equipo!];
  String _modo(String e) => '${ConfigLiga.de(widget.repo.s).cobroEquipo(e)['modo']}';
  bool get _ofreceClase => widget.regla?.premio['claseGratis'] == true || _destino.any((e) => _modo(e) == 'clase');
  bool get _ofreceMes =>
      widget.regla?.premio['mensualidadGratis'] == true || _destino.any((e) => const {'mes', 'elige', 'segun_equipamiento'}.contains(_modo(e)));

  /// Al cambiar el equipo, se quita lo que ya no se ofrece (Victor, 2026-12-10).
  void _elegirEquipo(String? e) => setState(() {
    _equipo = e;
    if (!_ofreceClase) _clase = false;
    if (!_ofreceMes) _mensualidad = false;
  });
  num get _montoSaldo => num.tryParse(_saldo.text.replaceAll(',', '.')) ?? 0;

  String get _textoPremio {
    final p = [
      if (_conPuntos) _puntos == 1 ? 'un punto extra' : '$_puntos puntos extra',
      if (_clase) 'una clase gratis',
      if (_mensualidad) 'la mensualidad del mes siguiente gratis',
      if (_conDescuento) '$_descuento % de descuento en su próximo pago',
      if (_conSaldo && _montoSaldo > 0) '${Moneda.s}${_montoSaldo % 1 == 0 ? _montoSaldo.toInt() : _montoSaldo} de saldo a favor',
    ];
    return p.length > 1 ? '${p.sublist(0, p.length - 1).join(', ')} y ${p.last}' : (p.isEmpty ? '' : p.first);
  }

  String get _textoCondicion {
    final t = _t;
    if (t == null) return '';
    return switch (t.clave) {
      'racha' => 'asistir $_valor veces seguidas',
      'asistencias_mes' => 'asistir ${_veces(_valor)} en el mes',
      'tareas_mes' => 'cumplir ${_tareas(_valor)} en el mes',
      _ => 'asistir al $_valor % de los entrenamientos del mes',
    };
  }

  String get _nombreSugerido => switch (_tipo) {
    'racha' => 'Racha de $_valor',
    'asistencias_mes' => '$_valor asistencias en el mes',
    'tareas_mes' => '${_tareas(_valor)} en el mes',
    _ => _valor == 100 ? 'Asistencia perfecta' : '$_valor % de asistencia',
  };

  bool get _pasoListo => switch (_paso) {
    0 => _t != null,
    1 => _valor > 0,
    2 => true,
    3 => _textoPremio.isNotEmpty,
    _ => _nombre.text.trim().isNotEmpty,
  };

  void _ir(int d) {
    setState(() {
      _adelante = d > 0;
      _paso += d;
      if (_paso == 4 && !_nombreTocado) _nombre.text = _nombreSugerido;
    });
  }

  Future<void> _guardar() async {
    // Repaso antes de guardar (Victor, 2026-12-04).
    final seguir = await repasarCambio(
      context,
      cambia: [
        '${widget.regla == null ? 'Desde hoy' : 'Desde hoy, con el cambio'}, quien logra $_textoCondicion${_equipo == null ? '' : ' en $_equipo'} recibe $_textoPremio.',
      ],
      efecto: 'Cuenta lo que pase desde hoy: los premios ya entregados no cambian.',
    );
    if (!seguir || !mounted) return;
    setState(() => _guardando = true);
    final m = ScaffoldMessenger.of(context);
    try {
      await widget.repo.guardar({
        if (widget.regla?.id != null) 'id': widget.regla!.id,
        'nombre': _nombre.text.trim(),
        'activa': widget.regla?.activa ?? true,
        'equipo': _equipo,
        'condicion': {'tipo': _tipo, 'valor': _valor},
        'premio': {
          'puntos': _conPuntos ? _puntos : 0,
          'claseGratis': _clase,
          'mensualidadGratis': _mensualidad,
          'saldo': _conSaldo ? _montoSaldo : 0,
          'descuentoPct': _conDescuento ? _descuento : 0,
        },
      });
      m.showSnackBar(SnackBar(content: Text(widget.regla == null ? 'Recompensa creada. Rige desde hoy.' : 'Guardado. Rige desde ahora.')));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.')));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _borrar() async {
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('¿Borrar "${widget.regla!.nombre}"?'),
        content: const Text('Deja de darse desde ahora. Lo que ya se dio no cambia.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final m = ScaffoldMessenger.of(context);
    try {
      await widget.repo.eliminar(widget.regla!.id!);
      m.showSnackBar(const SnackBar(content: Text('Recompensa borrada.')));
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo borrar. Revisa tu conexión.')));
    }
  }

  Widget _tarjetaOpcion({required bool sel, required VoidCallback alTocar, required Widget child}) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: sel ? PivotExpresivo.activo(p) : p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        child: InkWell(
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          onTap: alTocar,
          child: AnimatedContainer(
            duration: Movimiento.corto,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              border: Border.all(color: sel ? p.marca : p.tarjetaBorde, width: sel ? 1.6 : 1),
            ),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _premio(IconData icono, String titulo, String texto, bool valor, ValueChanged<bool> alCambiar, {Widget? extra}) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icono, color: p.textoSecundario),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titulo,
                        style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                      ),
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
        ),
      ),
    );
  }

  Widget _contenido() {
    final p = context.pivot;
    final t = _t;
    switch (_paso) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final x in _tipos)
              _tarjetaOpcion(
                sel: _tipo == x.clave,
                alTocar: () => setState(() {
                  if (_tipo != x.clave) _valor = 0;
                  _tipo = x.clave;
                }),
                child: Row(
                  children: [
                    Icon(x.icono, color: _tipo == x.clave ? p.marcaTexto : p.textoSecundario),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            x.titulo,
                            style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                          ),
                          const SizedBox(height: 2),
                          Text(x.texto, style: TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final n in t!.opciones) ChoiceChip(label: Text(t.unidad(n)), selected: _valor == n, onSelected: (_) => setState(() => _valor = n)),
              ],
            ),
            const SizedBox(height: 14),
            if (_tipo == 'tareas_mes')
              Text(
                'Se cuentan las tareas que un Pivot aprobó durante el mes. Se revisa el primer día del mes siguiente.',
                style: TextStyle(fontSize: 13, height: 1.4, color: p.textoSecundario),
              )
            else if (_tipo == 'racha')
              Text(
                'Se cuentan las asistencias marcadas a horario o tarde, una detrás de otra. Faltar a un evento reinicia la cuenta.',
                style: TextStyle(fontSize: 13, height: 1.4, color: p.textoSecundario),
              )
            else
              Text(
                'Se cuentan los entrenamientos del mes no cancelados y las asistencias a horario o tarde. Se revisa el primer día del mes siguiente.',
                style: TextStyle(fontSize: 13, height: 1.4, color: p.textoSecundario),
              ),
          ],
        );
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final e in <String?>[null, ...widget.equipos])
              _tarjetaOpcion(
                sel: _equipo == e,
                alTocar: () => _elegirEquipo(e),
                child: Text(
                  e ?? 'Toda la liga',
                  style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                ),
              ),
          ],
        );
      case 3:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _premio(
              Symbols.star_outline_rounded,
              'Puntos extra',
              'Se suman a sus puntos del mes.',
              _conPuntos,
              (v) => setState(() => _conPuntos = v),
              extra: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in [1, 2, 3, 5, 10])
                    ChoiceChip(label: Text('$n ${n == 1 ? 'punto' : 'puntos'}'), selected: _puntos == n, onSelected: (_) => setState(() => _puntos = n)),
                ],
              ),
            ),
            if (_ofreceClase)
              _premio(
                Symbols.local_activity_rounded,
                'Clase gratis',
                'Para reservar una clase suelta sin pagar. No se acumula.',
                _clase,
                (v) => setState(() => _clase = v),
              ),
            if (_ofreceMes)
              _premio(
                Symbols.calendar_month_rounded,
                'Mensualidad gratis',
                'No paga la mensualidad del mes siguiente. Si ya la pagó, se le da como saldo a favor.',
                _mensualidad,
                (v) => setState(() => _mensualidad = v),
              ),
            _premio(
              Symbols.percent_rounded,
              'Descuento en porcentaje',
              'Un porcentaje menos en su próximo pago. Si ya tenía un descuento, queda el mayor.',
              _conDescuento,
              (v) => setState(() {
                _conDescuento = v;
                if (v && _descuento == 0) _descuento = 10;
              }),
              extra: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final n in [5, 10, 15, 20, 25, 50])
                    ChoiceChip(label: Text('$n %'), selected: _descuento == n, onSelected: (_) => setState(() => _descuento = n)),
                ],
              ),
            ),
            _premio(
              Symbols.savings_rounded,
              'Saldo a favor',
              'Un monto para su próximo pago, como un descuento.',
              _conSaldo,
              (v) => setState(() => _conSaldo = v),
              extra: TextField(
                controller: _saldo,
                onChanged: (_) => setState(() {}),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                decoration: InputDecoration(labelText: 'Monto', prefixText: '${Moneda.s} '),
              ),
            ),
          ],
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nombre,
              onChanged: (_) => setState(() => _nombreTocado = true),
              decoration: const InputDecoration(labelText: 'Nombre de la recompensa'),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
              child: Text(
                '${_equipo == null ? 'En toda la liga' : 'En $_equipo'}, quien logra $_textoCondicion recibe $_textoPremio. '
                'Se da sola y le llega un aviso.',
                style: TextStyle(height: 1.45, color: p.sobreSuave),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              _tipo == 'racha'
                  ? 'Rige desde que la guardas: cuenta para las asistencias que se marquen desde ahora.'
                  : 'Rige desde que la guardas: se revisa con los meses completos que empiecen después.',
              style: TextStyle(fontSize: 12.5, height: 1.4, color: p.textoSecundario),
            ),
          ],
        );
    }
  }

  static const _titulos = ['¿Qué quieres premiar?', '¿Cuánto?', '¿Para quién?', '¿Qué se recibe?', 'Revisa y guarda'];

  // Mismo marco que el resto de los asistentes (Victor, 2026-11-20).
  @override
  Widget build(BuildContext context) {
    final ultimo = _paso == _titulos.length - 1;
    return Asistente(
      titulo: widget.regla == null ? 'Nueva recompensa' : 'Editar recompensa',
      indice: _paso,
      total: _titulos.length,
      tituloPaso: _titulos[_paso],
      ayuda: _paso == 0 ? 'Se da sola cuando alguien cumple la condición, con un aviso.' : null,
      clavePaso: _paso,
      adelante: _adelante,
      alAtras: () => _paso == 0 ? Navigator.of(context).maybePop() : _ir(-1),
      acciones: [if (widget.regla?.id != null) IconButton(tooltip: 'Borrar', icon: const Icon(Symbols.delete_outline_rounded), onPressed: _borrar)],
      cuerpo: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 16), children: [_contenido()]),
      textoBoton: ultimo ? 'Guardar' : 'Siguiente',
      alContinuar: !_pasoListo ? null : (ultimo ? _guardar : () => _ir(1)),
      ocupado: _guardando,
    );
  }
}
