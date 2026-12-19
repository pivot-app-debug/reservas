import '../core/plan_pro.dart';
import '../ajustes/herramientas_liga.dart' show FuncionesLiga;
import '../core/selector_hora.dart';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/asistente.dart';
import '../core/banner_ayuda.dart';
import '../core/config_liga.dart';

import '../core/fechas.dart';
import '../core/tema.dart';
import 'eventos_repo.dart';
import 'modelos.dart';
import 'lista_lugares.dart';
import 'nuevo_lugar_screen.dart';
import 'selector_fechas.dart';
import 'social/crear_social_screen.dart';
import 'tipos_evento.dart';
import '../core/deporte.dart';
import 'encuentro.dart' show AyudaEncuentro;
import '../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/grupo_conectado.dart';
import '../core/dialogo.dart';
import '../core/toast.dart';

enum _Paso { tipo, lugar, detalles, frecuencia, fecha, hora, descanso, descansoReglas }

/// "Nuevo evento" (solo admins). Mismos pasos que el asistente de la web
/// (`irEvCrear()`): Tipo → Lugar → Detalles → Frecuencia → Fecha → Horario.
/// "Temporada de descanso": nombre + fechas; el servidor elimina los
/// eventos de ese período y avisa al equipo (`adminGuardarTemporadaDescanso`).
class CrearEventoScreen extends StatefulWidget {
  const CrearEventoScreen({super.key, required this.repo, this.temporada, this.tipoInicial});
  final EventosRepo repo;

  /// Empieza en «Lugar» con este tipo y como evento que se repite (crear
  /// liga → «Armar los entrenamientos al terminar», 2026-12-04).
  final String? tipoInicial;

  static const _clavePendiente = 'liga.armar_entrenamientos';

  /// Al terminar de crear la liga: el calendario abre el asistente la primera vez.
  static Future<void> pedirEntrenamientos() async => (await SharedPreferences.getInstance()).setBool(_clavePendiente, true);

  /// true una sola vez si quedó pedido.
  static Future<bool> tomarPedidoEntrenamientos() async {
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_clavePendiente) != true) return false;
    await p.remove(_clavePendiente);
    return true;
  }

  /// Editar una temporada de descanso existente (solo ese paso).
  final Temporada? temporada;

  @override
  State<CrearEventoScreen> createState() => _CrearEventoScreenState();
}

class _CrearEventoScreenState extends State<CrearEventoScreen> {
  _Paso _paso = _Paso.tipo;
  bool _adelante = true;

  bool? _recurrente;
  bool _descanso = false;

  /// Reglas de la temporada de descanso (Victor, 2026-11-15).
  bool _descSinCuota = false;

  /// Equipos durante el descanso (Victor, 2026-12-15): 'pausa', 'sigue' o
  /// 'reiniciar'. Por defecto "pausa", como el interruptor de antes.
  String _descModoEquipos = 'pausa';

  /// "Reiniciar al terminar" (Victor, 2026-12-15): al terminar, todos pasan
  /// al equipo por defecto y se arranca de 0.
  bool _descReinicia = false;

  /// Se deriva del modo: en "pausa" y "reiniciar" nadie sube ni baja durante
  /// el descanso; en "sigue contando" se cuenta normal.
  bool get _descCongela => _descModoEquipos != 'sigue';

  /// "Cuota durante el descanso" (Victor, 2026-11-19). null = temporada de
  /// antes: sigue con el interruptor "Sin cuota".
  String? _descCuota = 'entera';
  final _nombreDescanso = TextEditingController();
  DateTime? _descDesde;
  DateTime? _descHasta;
  List<Map<String, dynamic>>? _venues;
  String? _errorVenues;
  Map<String, dynamic>? _venue;
  String? _categoria;
  final _otro = TextEditingController();
  final _descripcion = TextEditingController();
  String _unidad = 'semanas';
  int _cantidad = 1;
  final Set<int> _dias = {1};
  DateTime? _fecha;
  TimeOfDay _inicio = const TimeOfDay(hour: 19, minute: 0);
  TimeOfDay? _fin;
  bool _guardando = false;

  // Ya no se crean tipos propios (Victor, 2026-12-07): sin Personalizado.
  // Partido y Torneo solo si la liga usa Partidos (interruptor, 17-12-2026).
  List<String> get _categorias => [
    for (final t in kTiposEventoBase)
      if (t != 'Otro' && ((t != 'Partido' && t != 'Torneo') || FuncionesLiga.partidos(widget.repo.sesion))) t,
  ];
  static const _diasCortos = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
  static const _diasPlural = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábados', 'domingos'];

  @override
  void initState() {
    super.initState();
    // La configuración de la liga dice si hay cuota mensual (Victor, 2026-12-15).
    ConfigLiga.de(widget.repo.sesion);
    final t = widget.temporada;
    if (t != null) {
      _descanso = true;
      _paso = _Paso.descanso;
      _nombreDescanso.text = t.nombre;
      _descDesde = t.desde;
      _descHasta = t.hasta;
      _descModoEquipos = t.reinicia ? 'reiniciar' : (t.congela ? 'pausa' : 'sigue');
      _descReinicia = t.reinicia;
      _descSinCuota = t.sinCuota;
      _descCuota = t.cuota;
      return;
    }
    if (widget.tipoInicial != null) {
      _recurrente = true;
      _categoria = widget.tipoInicial;
      _paso = _Paso.lugar;
    }
    _cargarVenues();
  }

  @override
  void dispose() {
    _otro.dispose();
    _nombreDescanso.dispose();
    _descripcion.dispose();
    super.dispose();
  }

  Future<void> _cargarVenues() async {
    setState(() => _errorVenues = null);
    try {
      final v = await widget.repo.venues();
      if (mounted) setState(() => _venues = v);
    } catch (_) {
      if (mounted) setState(() => _errorVenues = 'No se pudieron cargar los lugares.');
    }
  }

  // ─── Flujo ──────────────────────────────────────────────────────────────

  bool get _porSemana => _recurrente == true && _unidad == 'semanas';

  List<_Paso> get _pasos => widget.temporada != null
      ? const [_Paso.descanso, _Paso.descansoReglas]
      : _descanso
      ? const [_Paso.tipo, _Paso.descanso, _Paso.descansoReglas]
      : [_Paso.tipo, _Paso.lugar, _Paso.detalles, if (_recurrente == true) _Paso.frecuencia, if (!_porSemana) _Paso.fecha, _Paso.hora];

  String get _tipoEvento {
    final c = _categoria ?? 'Entrenamiento';
    if (c == 'Otro') return _otro.text.trim().isEmpty ? 'Otro' : _otro.text.trim();
    return c;
  }

  bool _valido(_Paso p) => switch (p) {
    _Paso.tipo => _recurrente != null,
    _Paso.lugar => _venue != null,
    _Paso.detalles => _categoria != 'Otro' || _otro.text.trim().isNotEmpty,
    _Paso.frecuencia => _unidad != 'semanas' || _dias.isNotEmpty,
    _Paso.fecha => _fecha != null,
    _Paso.hora => true,
    _Paso.descanso => _descDesde != null && _descHasta != null,
    _Paso.descansoReglas => true,
  };

  void _ir(int delta) {
    final i = _pasos.indexOf(_paso) + delta;
    if (i < 0) {
      Navigator.of(context).pop();
      return;
    }
    if (i >= _pasos.length) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _adelante = delta > 0;
      _paso = _pasos[i];
    });
  }

  String _hhmm(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  String get _textoFrecuencia {
    if (_unidad == 'semanas') {
      final d = (_dias.toList()..sort()).map((x) => _diasPlural[x - 1]).toList();
      if (d.isEmpty) return 'Elige al menos un día.';
      final lista = d.length == 1 ? d.first : '${d.sublist(0, d.length - 1).join(', ')} y ${d.last}';
      return 'El evento será los $lista de cada semana.';
    }
    if (_unidad == 'meses') return _cantidad == 1 ? 'El evento ocurrirá cada mes.' : 'El evento ocurrirá cada $_cantidad meses.';
    return _cantidad == 1 ? 'El evento ocurrirá todos los días.' : 'El evento ocurrirá cada $_cantidad días.';
  }

  /// Eventos que se cruzan (Victor, 2026-11-12): se permiten (dos equipos
  /// pueden entrenar a la vez), pero se pide confirmar por si es un error.
  Future<bool> _confirmarCruce() async {
    final f = _fecha;
    if (_recurrente != false || f == null) return true;
    int min(String hhmm) {
      final p = hhmm.split(':');
      return (int.tryParse(p.first) ?? 0) * 60 + (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
    }

    final ini = _inicio.hour * 60 + _inicio.minute;
    final fin = _fin == null ? ini + 120 : _fin!.hour * 60 + _fin!.minute;
    final cruces = widget.repo.eventos.where((e) {
      if (e.cancelado || Fechas.soloDia(e.fecha) != Fechas.soloDia(f)) return false;
      final a = min(e.horaInicio), b = e.horaFin.isEmpty ? a + 120 : min(e.horaFin);
      return a < fin && ini < b;
    }).toList();
    if (cruces.isEmpty) return true;
    final e = cruces.first;
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Ya hay un evento a esa hora'),
        content: Text('${e.tipo} · ${e.rangoHorario} · ${e.lugar}${cruces.length > 1 ? ' (y ${cruces.length - 1} más)' : ''}.\n¿Crear este evento igual?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Revisar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Crear igual')),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _guardar() async {
    if (!await _confirmarCruce()) return;
    if (!mounted) return;
    setState(() => _guardando = true);
    try {
      final primera = await widget.repo.crear(
        venue: _venue!,
        tipoEvento: _tipoEvento,
        descripcion: _descripcion.text,
        tipoRecurrencia: _recurrente == false ? 'unico' : (_porSemana ? 'dias_semana' : 'cada_tantos'),
        dias: _dias.toList(),
        frecuencia: _cantidad,
        unidad: _unidad,
        fecha: _fecha,
        horaInicio: _hhmm(_inicio),
        horaFin: _fin == null ? null : _hhmm(_fin!),
      );
      if (!mounted) return;
      Navigator.of(context).pop(primera ?? true);
    } catch (e) {
      if (mounted) {
        setState(() => _guardando = false);
        Avisos(context).mostrar('No se pudo crear el evento: $e', error: true);
      }
    }
  }

  /// Cursos y clínicas con clases en el descanso, y cómo se correrían (Victor,
  /// 2026-11-17: saberlo antes de crear la temporada). Mismo cálculo que el
  /// servidor (`_posponerCursos`).
  Future<List<String>> _cursosAfectados(DateTime desde, DateTime hasta) async {
    final s = widget.repo.sesion;
    final r = await s.api.get('adminCursos', {'adminToken': s.adminToken});
    final hoy = Fechas.iso(Fechas.hoy()), d = Fechas.iso(desde), h = Fechas.iso(hasta);
    final out = <String>[];
    for (final c in (r['cursos'] as List? ?? const [])) {
      if (c is! Map || !const ['abierto', 'cerrado'].contains(c['estado'])) continue;
      final f = [for (final x in (c['fechas'] as List? ?? const [])) '${(x as Map)['fecha']}']..sort();
      final i = f.indexWhere((x) => x.compareTo(hoy) >= 0 && x.compareTo(d) >= 0 && x.compareTo(h) <= 0);
      if (i < 0) continue;
      final primera = DateTime.parse(f[i]);
      final semanas = ((hasta.difference(primera).inDays + 1) / 7).ceil();
      final nueva = primera.add(Duration(days: semanas * 7));
      final n = f.length - i;
      out.add(
        '${c['tipo'] == 'clinica' ? 'Clínica' : 'Curso'} "${c['nombre']}": ${n == 1 ? 'su clase del ${Fechas.corta(primera)} pasa' : 'sus $n clases desde el ${Fechas.corta(primera)} pasan'} '
        'a ${n == 1 ? 'el' : 'empezar el'} ${Fechas.corta(nueva)} (${semanas == 1 ? '1 semana' : '$semanas semanas'} después).',
      );
    }
    return out;
  }

  Future<void> _guardarDescanso() async {
    // Antes de crear: qué eventos se eliminan y qué cursos o clínicas se mueven
    // (Victor, 2026-11-20). Las fiestas y festividades nunca se tocan.
    var eventos = <Map<String, dynamic>>[];
    var afectados = <String>[];
    List<String>? conservar;
    try {
      eventos = await widget.repo.eventosParaDescanso(_descDesde!, _descHasta!, id: widget.temporada?.id);
    } catch (_) {}
    try {
      afectados = await _cursosAfectados(_descDesde!, _descHasta!);
    } catch (_) {}
    if ((eventos.isNotEmpty || afectados.isNotEmpty) && mounted) {
      String fila(Map<String, dynamic> e) {
        final f = DateTime.tryParse('${e['fecha']}');
        final h = '${e['inicia'] ?? ''}';
        return '${f == null ? '' : Fechas.corta(f)}${h.length >= 5 ? ' · ${h.substring(0, 5)}' : ''}';
      }

      // Elegir qué se cancela (Victor, 2026-11-20): entrenamientos marcados por
      // defecto; partidos, reuniones y otros se preguntan (sin marcar).
      final cancelar = {
        for (final e in eventos)
          if (e['tipo'] == 'Entrenamiento' && e['conservado'] != true) '${e['id']}',
      };
      final p = context.pivot;
      final ok = await mostrarDialogo<bool>(
        context: context,
        builder: (d) => StatefulBuilder(
          builder: (d, set) => AlertDialog(
            title: Text(widget.temporada != null ? '¿Guardar los cambios?' : '¿Crear la temporada de descanso?'),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView(
                shrinkWrap: true,
                children: [
                  if (eventos.isNotEmpty) ...[
                    Text(
                      'Marca los eventos que se cancelan:',
                      style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                    ),
                    for (final e in eventos)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        value: cancelar.contains('${e['id']}'),
                        onChanged: (v) => set(() => v == true ? cancelar.add('${e['id']}') : cancelar.remove('${e['id']}')),
                        title: Text(
                          '${etiquetaTipoEvento('${e['tipo']}')}${'${e['lugar'] ?? ''}'.isEmpty ? '' : ' · ${e['lugar']}'}',
                          style: TextStyle(color: p.texto),
                        ),
                        subtitle: Text(fila(e)),
                      ),
                    Text(
                      'Los que cancelas vuelven si borras la temporada. Las fiestas y festividades no se tocan.',
                      style: TextStyle(fontSize: 13, color: p.textoSecundario),
                    ),
                  ],
                  if (afectados.isNotEmpty) ...[
                    if (eventos.isNotEmpty) const SizedBox(height: 12),
                    Text(
                      afectados.length == 1 ? 'Un curso tiene clases en el descanso:' : '${afectados.length} cursos tienen clases en el descanso:',
                      style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                    ),
                    for (final x in afectados) Text('• $x', style: TextStyle(color: p.texto)),
                    Text(
                      'Se pausan y siguen después del descanso, el mismo día de la semana. Se avisa a quienes están inscritxs.',
                      style: TextStyle(fontSize: 13, color: p.textoSecundario),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Volver')),
              FilledButton(onPressed: () => Navigator.of(d).pop(true), child: Text(widget.temporada != null ? 'Guardar' : 'Crear')),
            ],
          ),
        ),
      );
      if (ok != true || !mounted) return;
      conservar = [
        for (final e in eventos)
          if (!cancelar.contains('${e['id']}')) '${e['id']}',
      ];
    }
    if (!mounted) return;
    setState(() => _guardando = true);
    try {
      final n = await widget.repo.guardarDescanso(
        id: widget.temporada?.id,
        nombre: _nombreDescanso.text,
        desde: _descDesde!,
        hasta: _descHasta!,
        congela: _descCongela,
        reinicia: _descReinicia,
        sinCuota: _descCuota == null ? _descSinCuota : _descCuota == 'no',
        cuota: _descCuota,
        conservar: conservar,
      );
      if (!mounted) return;
      Avisos(context).mostrar(
        '${widget.temporada != null ? 'Temporada actualizada.' : 'Temporada creada. Se avisó al equipo.'} ${n == 0
            ? ''
            : n == 1
            ? 'Se eliminó 1 evento.'
            : 'Se eliminaron $n eventos.'}',
      );
      Navigator.of(context).pop({'descanso': _descDesde});
    } catch (e) {
      if (mounted) {
        setState(() => _guardando = false);
        Avisos(context).mostrar(e.toString(), error: true);
      }
    }
  }

  Future<void> _agregarLugar() async {
    final nuevo = await Navigator.of(context).push<Map<String, dynamic>>(MaterialPageRoute(builder: (_) => NuevoLugarScreen(repo: widget.repo)));
    if (nuevo == null || !mounted) return;
    await _cargarVenues();
    if (!mounted) return;
    setState(() => _venue = nuevo);
  }

  // ─── Construcción ───────────────────────────────────────────────────────

  static const _titulos = {
    _Paso.tipo: 'Tipo de evento',
    _Paso.lugar: 'Lugar',
    _Paso.detalles: 'Detalles',
    _Paso.frecuencia: 'Frecuencia',
    _Paso.fecha: 'Fecha',
    _Paso.hora: 'Horario',
    _Paso.descanso: 'Temporada de descanso',
    _Paso.descansoReglas: 'Reglas',
  };

  String? get _ayuda => switch (_paso) {
    _Paso.tipo => null,
    // Textos cortos aprobados por Victor (asistentes nuevos, 2026-12-12).
    _Paso.lugar => 'Dónde será',
    _Paso.detalles => 'Tipo de evento y una descripción opcional',
    _Paso.frecuencia => 'Cada cuánto se repite',
    _Paso.fecha => _recurrente == true ? 'Elige la fecha en la que comenzará el evento' : 'Elige el día del evento',
    _Paso.hora => null,
    // Corto, sin repetir el título (Victor, 2026-12-11 noche); el detalle va
    // en la tarjeta informativa del paso.
    _Paso.descanso => 'Periodos sin entrenamientos según las fechas que elijas',
    _Paso.descansoReglas => 'Cómo cuentan la cuota y los equipos',
  };

  @override
  Widget build(BuildContext context) {
    final pasos = _pasos;
    final idx = pasos.indexOf(_paso);
    final ultimo = idx == pasos.length - 1;
    return Asistente(
      titulo: widget.temporada != null ? 'Editar temporada' : (_descanso ? 'Nueva temporada de descanso' : 'Nuevo evento'),
      indice: idx,
      total: _paso == _Paso.tipo ? 4 : pasos.length,
      tituloPaso: _titulos[_paso]!,
      ayuda: _ayuda,
      clavePaso: _paso,
      adelante: _adelante,
      alAtras: () => _ir(-1),
      cuerpo: _contenido(context),
      textoBoton: _paso == _Paso.tipo
          ? null
          : (ultimo ? (_descanso ? (widget.temporada != null ? 'Guardar cambios' : 'Crear temporada') : 'Crear evento') : 'Siguiente'),
      alContinuar: !_valido(_paso) ? null : (ultimo ? (_descanso ? _guardarDescanso : _guardar) : () => _ir(1)),
      ocupado: _guardando,
    );
  }

  Widget _contenido(BuildContext context) => switch (_paso) {
    _Paso.tipo => _pasoTipo(context),
    _Paso.lugar => _pasoLugar(context),
    _Paso.detalles => _pasoDetalles(context),
    _Paso.frecuencia => _pasoFrecuencia(context),
    _Paso.fecha => _pasoFecha(context),
    _Paso.hora => _pasoHora(context),
    _Paso.descanso => _pasoDescanso(context),
    _Paso.descansoReglas => _pasoDescansoReglas(context),
  };

  Widget _pasoDescanso(BuildContext context) {
    final p = context.pivot;
    final hoy = Fechas.hoy();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Explicación en una tarjeta que no se oculta (asistentes, Victor
        // 2026-12-11 noche).
        const BannerAyuda(
          titulo: '¿Qué pasa con lo que ya está?',
          texto: 'Durante la temporada no hay entrenamientos.',
          pasos: [
            (Symbols.event_busy_rounded, 'Los eventos que ya existen en esas fechas se eliminan y se avisa al equipo.'),
            (
              Symbols.pause_circle_rounded,
              'Los cursos se pausan y se reanudan apenas termina la temporada, sin perder clases. Se avisa a quienes están inscritxs.',
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _nombreDescanso,
          maxLength: 40,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Nombre (opcional)', hintText: 'Ej.: Vacaciones de fin de año'),
        ),
        SelectorFechas(
          desde: _descDesde,
          hasta: _descHasta,
          rango: true,
          deshabilitado: (d) => d.isBefore(hoy),
          alCambiar: (d, h) => setState(() {
            _descDesde = d;
            _descHasta = h;
          }),
        ),
        const SizedBox(height: 8),
        AnimatedSwitcher(
          duration: Movimiento.corto,
          child: Text(
            _descDesde == null
                ? 'Toca el primer día y luego el último.'
                : _descHasta == null
                ? 'Desde el ${Fechas.corta(_descDesde!)}: ahora toca el último día.'
                : 'Del ${Fechas.corta(_descDesde!)} al ${Fechas.corta(_descHasta!)}',
            key: ValueKey('$_descDesde$_descHasta'),
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w600, color: p.marcaTexto),
          ),
        ),
      ],
    );
  }

  /// ¿La liga cobra una cuota mensual? (Victor, 2026-12-15): se mira cómo paga
  /// cada equipo (mismo criterio que `_cobroEquipo` del servidor). Si ningún
  /// equipo tiene un modo con cuota mensual, la temporada no toca la cuota.
  bool _ligaCobraCuotaMensual() {
    final cobros = ConfigLiga.de(widget.repo.sesion).reglas['cobroEquipos'];
    if (cobros is Map && cobros.isNotEmpty) {
      return cobros.values.any((x) => x is Map && const {'mes', 'elige', 'segun_equipamiento'}.contains('${x['modo']}'));
    }
    // Ligas anteriores a la configuración por equipo: Quindes paga por mes.
    return true;
  }

  /// Recuadro con formato para una explicación (Victor, 2026-12-15).
  Widget _recuadroTexto(BuildContext context, String texto, {Key? clave}) {
    final p = context.pivot;
    return Container(
      key: clave,
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: PivotExpresivo.informativa(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.info_rounded, size: 18, color: p.sobreSuave),
          const SizedBox(width: 8),
          Expanded(
            child: Text(texto, style: TextStyle(fontSize: 13, height: 1.35, color: p.sobreSuave)),
          ),
        ],
      ),
    );
  }

  /// Explicación de la opción elegida, en su recuadro y con fundido al cambiar (Victor, 2026-12-15).
  Widget _explicacionOpcion(BuildContext context, String texto, Object clave) => AnimatedSize(
    duration: Movimiento.medio,
    curve: Movimiento.curva,
    alignment: Alignment.topCenter,
    child: AnimatedSwitcher(
      duration: Movimiento.corto,
      transitionBuilder: Movimiento.fundido,
      layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
      child: _recuadroTexto(context, texto, clave: ValueKey(clave)),
    ),
  );

  /// Reglas de la temporada, en su propio paso (Victor, 2026-12-12: el
  /// calendario y los interruptores juntos no entraban en el teléfono).
  Widget _pasoDescansoReglas(BuildContext context) {
    final p = context.pivot;
    final config = ConfigLiga.de(widget.repo.sesion);
    return ListenableBuilder(
      listenable: config,
      builder: (context, _) {
        final cobraCuota = _ligaCobraCuotaMensual();
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (cobraCuota) ...[
              const BannerAyuda(
                titulo: '¿Y si empieza a mitad de mes?',
                texto: 'La cuota de un mes con descanso depende de lo que elijas:',
                pasos: [
                  (Symbols.payments_rounded, 'Completa: el mes se cobra entero aunque haya descanso.'),
                  (
                    Symbols.percent_rounded,
                    'Proporcional: se cobra lo que se entrena. Si el mes tenía 8 entrenamientos y el descanso quita 4, se cobra la mitad.',
                  ),
                  (
                    Symbols.money_off_rounded,
                    'No se cobra: los meses que quedan enteros dentro del descanso no se cobran; si empieza o termina a mitad de mes, ese mes se cobra completo.',
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ] else ...[
              // Sin cuota no hay nada que elegir sobre la cuota (Victor, 2026-12-15).
              _recuadroTexto(context, 'La cuota no aplica: esta liga no cobra cuota mensual.'),
              const SizedBox(height: 12),
            ],
            Material(
              color: p.tarjeta,
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              child: Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 12), child: _modoEquiposDescanso(context)),
            ),
            if (cobraCuota) ...[
              const SizedBox(height: 12),
              Material(
                color: p.tarjeta,
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  child: _descCuota == null
                      ? SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Sin cuota', style: TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: const Text('Los meses completos dentro del descanso no se cobran.'),
                          value: _descSinCuota,
                          onChanged: (v) => setState(() => _descSinCuota = v),
                        )
                      : _cuotaDescanso(context),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  static const _textosCuota = {
    'entera': 'El mes se cobra entero aunque haya descanso.',
    'proporcional': 'Se cobra lo que se entrena: mensualidad × entrenamientos que sí hay ÷ los que habría sin el descanso.',
    'no': 'Los meses enteros dentro del descanso no se cobran; uno que empieza o termina a mitad se cobra completo.',
  };

  /// Entera / proporcional / no se cobra, con su explicación en un recuadro (Victor, 2026-12-15).
  Widget _cuotaDescanso(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Cuota durante el descanso', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          GrupoConectado<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'entera', label: Text('Completa')),
              // Etiquetas en dos líneas: en un teléfono angosto no se leía
              // «Proporcional» ni «No se cobra» (Victor, 2026-12-15).
              ButtonSegment(
                value: 'proporcional',
                label: Text('Propor-\ncional', textAlign: TextAlign.center, maxLines: 2, style: TextStyle(height: 1.15)),
              ),
              ButtonSegment(
                value: 'no',
                label: Text('No se\ncobra', textAlign: TextAlign.center, maxLines: 2, style: TextStyle(height: 1.15)),
              ),
            ],
            selected: {_descCuota ?? 'entera'},
            onSelectionChanged: (s) => setState(() => _descCuota = s.first),
          ),
          const SizedBox(height: 10),
          _explicacionOpcion(context, _textosCuota[_descCuota] ?? '', _descCuota ?? ''),
        ],
      ),
    );
  }

  static const _textosModoEquipos = {
    'pausa': 'Nadie sube ni baja de equipo durante el descanso.',
    'sigue': 'Cuenta normal: se sube y se baja como cualquier otro mes.',
    'reiniciar': 'Pausa durante el descanso y, al terminar, todos pasan al equipo por defecto y se arranca de 0. El historial de puntos no se borra.',
  };

  /// Pausa / sigue contando / reiniciar al terminar, con su explicación.
  Widget _modoEquiposDescanso(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Equipos durante el descanso', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          GrupoConectado<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'pausa', label: Text('Pausa')),
              // Etiquetas en dos líneas: antes se cortaban (Victor, 2026-12-15).
              ButtonSegment(
                value: 'sigue',
                label: Text('Sigue\ncontando', textAlign: TextAlign.center, maxLines: 2, style: TextStyle(height: 1.15)),
              ),
              ButtonSegment(
                value: 'reiniciar',
                label: Text('Reiniciar\nal terminar', textAlign: TextAlign.center, maxLines: 2, style: TextStyle(height: 1.15)),
              ),
            ],
            selected: {_descModoEquipos},
            onSelectionChanged: (s) => setState(() {
              _descModoEquipos = s.first;
              _descReinicia = s.first == 'reiniciar';
            }),
          ),
          const SizedBox(height: 10),
          _explicacionOpcion(context, _textosModoEquipos[_descModoEquipos] ?? '', _descModoEquipos),
        ],
      ),
    );
  }

  Widget _tarjetaOpcion(
    BuildContext context, {
    required IconData icono,
    required String titulo,
    required String texto,
    required bool activa,
    required VoidCallback alTocar,
  }) => OpcionAsistente(icono: icono, titulo: titulo, texto: texto, activa: activa, alTocar: alTocar);

  /// "Único" desplegado con sus dos opciones.
  bool _unicoAbierto = false;

  Widget _pasoTipo(BuildContext context) {
    void elegir(bool? recurrente) {
      setState(() {
        _descanso = recurrente == null;
        _recurrente = recurrente;
      });
      Future.delayed(const Duration(milliseconds: 150), () {
        if (mounted) _ir(1);
      });
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _tarjetaOpcion(
          context,
          icono: Symbols.repeat_rounded,
          titulo: 'Recurrente',
          texto: 'Se repite cada semana, mes o días',
          activa: _recurrente == true,
          alTocar: () => elegir(true),
        ),
        _tarjetaOpcion(
          context,
          icono: Symbols.event_rounded,
          titulo: 'Único',
          texto: 'Ocurre una vez',
          activa: _recurrente == false || _unicoAbierto,
          // Único se abre con sus dos opciones (Victor, 2026-11-20): evento o Social o fiesta.
          alTocar: () => setState(() => _unicoAbierto = !_unicoAbierto),
        ),
        AnimatedSize(
          duration: Movimiento.medio,
          curve: Movimiento.curva,
          alignment: Alignment.topCenter,
          child: !_unicoAbierto
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(left: 24),
                  child: Column(
                    children: [
                      _tarjetaOpcion(
                        context,
                        icono: Symbols.event_note_rounded,
                        titulo: 'Entrenamiento, partido u otro',
                        texto: 'Eliges el lugar, la fecha y la hora',
                        activa: _recurrente == false,
                        alTocar: () => elegir(false),
                      ),
                      // Social o fiesta: su propio asistente por piezas (Victor, 2026-11-20).
                      // Solo Pivots con el área de fiestas y eventos sociales.
                      if (widget.repo.sesion.puedeCrearSocial)
                        _tarjetaOpcion(
                          context,
                          icono: Symbols.celebration_rounded,
                          titulo: 'Social o fiesta',
                          texto: 'Fiesta, festividad, cumpleaños, aniversario o despedida',
                          activa: false,
                          alTocar: () async {
                            if (await bloqueadoPro(context, widget.repo.sesion, FuncionPro.eventos)) return;
                            if (!context.mounted) return;
                            final nav = Navigator.of(context);
                            final r = await nav.push<Object>(MaterialPageRoute(builder: (_) => CrearSocialScreen(sesion: widget.repo.sesion)));
                            if (r is Map && mounted) nav.pop(r);
                          },
                        ),
                    ],
                  ),
                ),
        ),
        if (widget.repo.sesion.esAdmin)
          _tarjetaOpcion(
            context,
            icono: Symbols.bedtime_rounded,
            titulo: 'Temporada de descanso',
            texto: 'Fechas sin entrenamientos',
            activa: _descanso,
            alTocar: () => elegir(null),
          ),
        // Cursos: ya no desde Nuevo evento (Victor, 2026-11-17); están en ⋯ → Cursos y clínicas.
      ],
    );
  }

  // Mismo paso que Social o fiesta (Victor, 2026-11-20). El tipo de evento ya
  // no sale del lugar: un lugar sirve para cualquier tipo de evento.
  Widget _pasoLugar(BuildContext context) => ListaLugares(
    lugares: _venues,
    error: _errorVenues,
    alReintentar: _cargarVenues,
    elegido: _venue?['lugar']?.toString(),
    alElegir: (v) => setState(() => _venue = v),
    alAgregar: _agregarLugar,
  );

  Widget _pasoDetalles(BuildContext context) {
    final p = context.pivot;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Tipo de evento',
          style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            // Social o fiesta tiene su propio asistente (primer paso).
            for (final c in _categorias.where((c) => c != kTipoSocial))
              // Sin Pro, solo entrenamientos: el resto con candado (Victor, 19-12-2026).
              ChoiceChip(
                avatar: c != 'Entrenamiento' && !esPro(widget.repo.sesion) ? const Icon(Symbols.lock_rounded, size: 16) : null,
                label: Text(etiquetaOpcionTipo(c)),
                selected: (_categoria ?? 'Entrenamiento') == c,
                onSelected: (_) async {
                  if (c != 'Entrenamiento' && await bloqueadoPro(context, widget.repo.sesion, FuncionPro.eventos)) return;
                  if (mounted) setState(() => _categoria = c);
                },
              ),
          ],
        ),
        // Partido o torneo (solo roller derby): cómo sigue después de crearlo.
        AnimatedSize(
          duration: Movimiento.corto,
          child: Deporte.esDerby && (_categoria == 'Partido' || _categoria == 'Torneo')
              ? const Padding(padding: EdgeInsets.only(top: 12), child: AyudaEncuentro('crear'))
              : const SizedBox(width: double.infinity),
        ),
        AnimatedSize(
          duration: Movimiento.corto,
          child: _categoria == 'Otro'
              ? Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: TextField(
                    controller: _otro,
                    autofocus: true,
                    decoration: const InputDecoration(labelText: '¿Qué tipo de evento es?'),
                    onChanged: (_) => setState(() {}),
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
        const SizedBox(height: 20),
        Text(
          'Descripción',
          style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _descripcion,
          maxLength: 150,
          maxLines: null,
          decoration: const InputDecoration(hintText: 'Ej.: Traer botella de agua'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 20),
        _VistaPrevia(tipo: etiquetaTipoEvento(_tipoEvento), descripcion: _descripcion.text.trim(), lugar: '${_venue?['lugar'] ?? ''}'),
      ],
    );
  }

  Widget _pasoFrecuencia(BuildContext context) {
    final p = context.pivot;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        GrupoConectado<String>(
          segments: const [
            ButtonSegment(value: 'dias', label: Text('Días')),
            ButtonSegment(value: 'semanas', label: Text('Semanas')),
            ButtonSegment(value: 'meses', label: Text('Meses')),
          ],
          selected: {_unidad},
          onSelectionChanged: (s) => setState(() => _unidad = s.first),
        ),
        const SizedBox(height: 20),
        AnimatedSwitcher(
          duration: Movimiento.medio,
          child: _unidad == 'semanas'
              ? Row(key: const ValueKey('dias'), mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (var d = 1; d <= 7; d++) _circuloDia(p, d)])
              : Row(
                  key: const ValueKey('cantidad'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Cada', style: TextStyle(fontSize: 16, color: p.texto)),
                    IconButton(onPressed: _cantidad > 1 ? () => setState(() => _cantidad--) : null, icon: const Icon(Symbols.remove_circle_outline_rounded)),
                    Text(
                      '$_cantidad',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: p.texto),
                    ),
                    IconButton(onPressed: _cantidad < 30 ? () => setState(() => _cantidad++) : null, icon: const Icon(Symbols.add_circle_outline_rounded)),
                    Text(
                      _unidad == 'meses' ? (_cantidad == 1 ? 'mes' : 'meses') : (_cantidad == 1 ? 'día' : 'días'),
                      style: TextStyle(fontSize: 16, color: p.texto),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        _explicacionOpcion(context, _textoFrecuencia, _textoFrecuencia),
      ],
    );
  }

  Widget _circuloDia(PivotPaleta p, int d) {
    final activo = _dias.contains(d);
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: () => setState(() => activo ? _dias.remove(d) : _dias.add(d)),
      child: AnimatedContainer(
        duration: Movimiento.corto,
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: activo ? p.marca : PivotExpresivo.secundaria(p), shape: BoxShape.circle),
        child: Text(
          _diasCortos[d - 1],
          style: TextStyle(fontWeight: FontWeight.w700, color: activo ? p.sobreMarca : p.texto),
        ),
      ),
    );
  }

  /// ¿El evento se repite ese día? (para marcarlo en el calendario).
  bool _repiteEl(DateTime d) {
    final f = _fecha;
    if (f == null || _recurrente != true || !d.isAfter(f)) return false;
    if (_unidad == 'dias') return d.difference(f).inDays % _cantidad == 0;
    if (_unidad == 'meses') return d.day == f.day && ((d.year - f.year) * 12 + d.month - f.month) % _cantidad == 0;
    return false;
  }

  /// Qué pasará con la fecha elegida, en el pill de abajo (Victor, 2026-12-12).
  String? get _textoRepite {
    final f = _fecha;
    if (f == null) return null;
    if (_recurrente != true) return Fechas.encabezado(f);
    if (_unidad == 'meses') {
      return _cantidad == 1 ? 'El evento se repetirá el día ${f.day} de cada mes' : 'El evento se repetirá el día ${f.day} cada $_cantidad meses';
    }
    if (_unidad == 'dias') {
      return _cantidad == 1
          ? 'El evento se repetirá todos los días desde el ${Fechas.corta(f)}'
          : 'El evento se repetirá cada $_cantidad días desde el ${Fechas.corta(f)}';
    }
    return Fechas.encabezado(f);
  }

  Widget _pasoFecha(BuildContext context) {
    final p = context.pivot;
    final hoy = Fechas.hoy();
    final texto = _textoRepite;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SelectorFechas(
          desde: _fecha,
          deshabilitado: _recurrente == false ? (d) => d.isBefore(hoy) : null,
          repite: _recurrente == true ? _repiteEl : null,
          alCambiar: (d, _) => setState(() => _fecha = d),
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: Movimiento.corto,
          transitionBuilder: Movimiento.fundido,
          child: texto == null
              ? const SizedBox(key: ValueKey('sin'), height: 44)
              : Center(
                  key: ValueKey(texto),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(color: PivotExpresivo.activo(p), borderRadius: BorderRadius.circular(PivotRadios.chip)),
                    child: Text(
                      texto,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontWeight: FontWeight.w700, color: PivotExpresivo.sobreActivo(p)),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _pasoHora(BuildContext context) {
    final p = context.pivot;
    Future<void> elegir(bool inicio) async {
      final h = await elegirHora(
        context,
        inicial: inicio ? _inicio : (_fin ?? _inicio.replacing(hour: (_inicio.hour + 2) % 24)),
        titulo: inicio ? 'Empieza' : 'Termina',
      );
      if (h != null) setState(() => inicio ? _inicio = h : _fin = h);
    }

    Widget fila(String etiqueta, String valor, VoidCallback alTocar) => ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      tileColor: p.tarjeta,
      leading: Icon(Symbols.schedule_rounded, color: p.marcaTexto),
      title: Text(etiqueta),
      trailing: Text(
        valor,
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: p.texto),
      ),
      onTap: alTocar,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        fila('Hora de inicio', _hhmm(_inicio), () => elegir(true)),
        const SizedBox(height: 10),
        fila('Hora de finalización', _fin == null ? 'Opcional' : _hhmm(_fin!), () => elegir(false)),
        const SizedBox(height: 20),
        Text(
          '$_tipoEvento en ${_venue?['lugar'] ?? ''}'
          '${_recurrente == true ? '\n${_porSemana ? _textoFrecuencia : '$_textoFrecuencia Primero: ${_fecha == null ? '' : Fechas.corta(_fecha!)}.'}' : (_fecha == null ? '' : '\n${Fechas.encabezado(_fecha!)}')}',
          textAlign: TextAlign.center,
          style: TextStyle(color: p.textoSecundario, height: 1.5),
        ),
      ],
    );
  }
}

/// Cómo se verá el evento (Victor, 2026-12-15): la tarjeta del calendario y,
/// debajo, la descripción como en el detalle del evento. Mismo patrón que la
/// vista previa de Social o fiesta (`social/crear_social_screen.dart`).
class _VistaPrevia extends StatelessWidget {
  const _VistaPrevia({required this.tipo, required this.descripcion, required this.lugar});
  final String tipo, descripcion, lugar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Así se verá', style: PivotEstilos.tituloSeccion(p)),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: Movimiento.medio,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Día y hora',
                      style: TextStyle(fontWeight: FontWeight.w600, color: p.marcaTexto),
                    ),
                    if (lugar.isNotEmpty)
                      TextSpan(
                        text: ' · $lugar',
                        style: TextStyle(color: p.textoSecundario),
                      ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 3),
              Text(
                tipo,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.texto),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: Movimiento.medio,
          curve: Movimiento.curva,
          alignment: Alignment.topCenter,
          child: descripcion.isEmpty
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Material(
                    color: p.tarjeta,
                    borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'En el detalle del evento',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.textoSecundario),
                          ),
                          const SizedBox(height: 4),
                          Text(descripcion, style: TextStyle(fontSize: 14.5, height: 1.4, color: p.texto)),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
