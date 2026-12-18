import 'package:flutter/material.dart';

import '../ajustes/componentes.dart';
import '../core/api.dart';
import '../core/campo_busqueda.dart';
import '../core/fechas.dart';
import '../core/selector_personas.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../equipo/equipo_repo.dart';
import '../eventos/widgets_comunes.dart' show AvatarPersona, TextoDeslizante;
import 'crear_tarea_screen.dart';
import 'tareas_modelos.dart';
import 'tareas_repo.dart';
import 'tareas_widgets.dart';
import '../core/esqueleto.dart';
import '../core/filtros.dart';
import '../core/hoja_vidrio.dart';
import '../core/movimiento.dart';
import '../core/encabezado_seccion.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/toast.dart';

/// Tareas archivadas (Pivots): quién las hizo y cómo quedó. Se pueden
/// borrar como último recurso; eso quita los puntos que dieron. Buscador y
/// filtros por área y fechas (día o rango) sobre la lista ya cargada.
/// (Victor, 2026-12-17): tocando una tarjeta se abre su detalle para editar
/// título, notas, área, puntos o las personas que la hicieron.
class TareasArchivadasScreen extends StatefulWidget {
  const TareasArchivadasScreen({super.key, required this.repo});
  final TareasRepo repo;

  @override
  State<TareasArchivadasScreen> createState() => _TareasArchivadasScreenState();
}

class _TareasArchivadasScreenState extends State<TareasArchivadasScreen> {
  List<Map<String, dynamic>>? _l;
  String? _error;

  // Filtros (Victor, QA 2026-11-18): se combinan entre sí.
  String _q = '';
  final Set<String> _areasFiltro = {};
  final Set<String> _personasFiltro = {};
  DateTimeRange? _rango;
  final _buscar = TextEditingController();

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  bool get _hayFiltros => _areasFiltro.isNotEmpty || _personasFiltro.isNotEmpty || _rango != null;
  bool get _hayBusquedaOFiltros => _hayFiltros || _q.trim().isNotEmpty;

  static DateTime? _dia(Object? iso) {
    final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
    return d == null ? null : DateTime(d.year, d.month, d.day);
  }

  static List<PersonaTarea> _personas(Map<String, dynamic> t) => [
    for (final x in (t['personas'] as List? ?? const []))
      if (x is Map) PersonaTarea(Map<String, dynamic>.from(x)),
  ];

  bool _pasa(Map<String, dynamic> t) {
    final areas = AreaTarea.separar('${t['area'] ?? ''}');
    if (_areasFiltro.isNotEmpty && !areas.any(_areasFiltro.contains)) return false;
    // Personas (Victor, 2026-12-15): como en los filtros de Tareas.
    if (_personasFiltro.isNotEmpty && !_personas(t).any((x) => _personasFiltro.contains(x.username))) return false;
    final r = _rango;
    if (r != null) {
      final d = _dia(t['fechaArchivado']);
      if (d == null || d.isBefore(r.start) || d.isAfter(r.end)) return false;
    }
    final q = _q.trim().toLowerCase();
    if (q.isEmpty) return true;
    final texto = [
      '${t['titulo'] ?? ''}',
      '${t['notas'] ?? ''}',
      ...areas,
      for (final x in _personas(t)) ...[x.nombreMostrar, x.username],
    ].join(' ').toLowerCase();
    return texto.contains(q);
  }

  Future<void> _elegirFechas() async {
    final hoy = Fechas.hoy();
    final fechas = [for (final t in _l ?? const <Map<String, dynamic>>[]) _dia(t['fechaArchivado'])].whereType<DateTime>().toList()..sort();
    final primera = fechas.isEmpty || fechas.first.isAfter(hoy) ? DateTime(hoy.year - 1, hoy.month, hoy.day) : fechas.first;
    final r = await elegirRangoFechas(
      context: context,
      firstDate: primera,
      lastDate: hoy,
      initialDateRange: _rango,
      helpText: 'Elige un día o un rango',
      saveText: 'Aplicar',
    );
    if (r != null && mounted) setState(() => _rango = DateTimeRange(start: r.start, end: r.end));
  }

  String get _textoRango {
    final r = _rango;
    if (r == null) return 'Fechas';
    if (r.start == r.end) return Fechas.corta(r.start);
    return '${Fechas.corta(r.start)} – ${Fechas.corta(r.end)}';
  }

  /// Opciones de filtro (áreas y personas) de la lista cargada.
  ({List<String> areas, Map<String, String> personas, List<MapEntry<String, String>> gente}) _opcionesFiltro(List<Map<String, dynamic>> l) {
    final areas = {for (final t in l) ...AreaTarea.separar('${t['area'] ?? ''}')}.toList()
      ..sort((a, b) => AreaTarea.lista.indexOf(AreaTarea.de(a)).compareTo(AreaTarea.lista.indexOf(AreaTarea.de(b))));
    final personas = <String, String>{};
    for (final t in l) {
      for (final x in _personas(t)) {
        personas[x.username] = x.nombreMostrar;
      }
    }
    final gente = personas.entries.toList()..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));
    return (areas: areas, personas: personas, gente: gente);
  }

  /// Hoja de filtros como el resto de la app (Victor, 2026-12-17): fecha,
  /// personas y áreas, que se aplican al instante.
  Future<void> _abrirFiltros() async {
    FocusScope.of(context).unfocus();
    final l = _l;
    if (l == null || l.isEmpty) return;
    final op = _opcionesFiltro(l);
    await abrirHoja<void>(
      context,
      builder: (hoja) => StatefulBuilder(
        builder: (hoja, refrescar) {
          void cambiar(VoidCallback cambio) {
            setState(cambio);
            refrescar(() {});
          }

          return HojaFiltros(
            hayFiltros: _hayFiltros,
            alQuitar: () => cambiar(_limpiarFiltros),
            alListo: () => Navigator.of(hoja).pop(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const TituloFiltro('Fecha'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ChipsFiltro(
                    children: [
                      ChipFiltro(
                        texto: _textoRango,
                        elegido: _rango != null,
                        alTocar: (_) async {
                          await _elegirFechas();
                          refrescar(() {});
                        },
                        alQuitar: _rango == null ? null : () => cambiar(() => _rango = null),
                      ),
                    ],
                  ),
                ),
                if (op.personas.isNotEmpty) ...[
                  const TituloFiltro('Personas'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ChipsFiltro(
                      children: [
                        if (op.gente.length > 8)
                          ChipFiltro(
                            texto: _personasFiltro.isEmpty
                                ? 'Personas'
                                : _personasFiltro.length == 1
                                ? (op.personas[_personasFiltro.first] ?? '1 persona')
                                : '${_personasFiltro.length} personas',
                            elegido: _personasFiltro.isNotEmpty,
                            alTocar: (_) async {
                              final r = await elegirVariasPersonas(hoja, opciones: op.personas, elegidas: _personasFiltro, titulo: 'Filtrar por persona');
                              if (r == null) return;
                              cambiar(() {
                                _personasFiltro
                                  ..clear()
                                  ..addAll(r);
                              });
                            },
                            alQuitar: _personasFiltro.isEmpty ? null : () => cambiar(_personasFiltro.clear),
                          )
                        else
                          for (final x in op.gente)
                            ChipFiltro(
                              texto: x.value,
                              elegido: _personasFiltro.contains(x.key),
                              alTocar: (si) => cambiar(() => si ? _personasFiltro.add(x.key) : _personasFiltro.remove(x.key)),
                            ),
                      ],
                    ),
                  ),
                ],
                if (op.areas.isNotEmpty) ...[
                  const TituloFiltro('Áreas'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ChipsFiltro(
                      children: [
                        for (final a in op.areas)
                          ChipFiltro(
                            texto: a,
                            elegido: _areasFiltro.contains(a),
                            alTocar: (si) => cambiar(() => si ? _areasFiltro.add(a) : _areasFiltro.remove(a)),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
              ],
            ),
          );
        },
      ),
    );
  }

  void _limpiarFiltros() {
    setState(() {
      _areasFiltro.clear();
      _personasFiltro.clear();
      _rango = null;
    });
  }

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  // (Victor, 2026-12-17): la lista se recarga al volver de editar, cambiar
  // personas o borrar. Si ya había datos y falla, se queda lo cargado y se
  // avisa, en vez de vaciar la pantalla.
  Future<void> _cargar({bool avisar = false}) async {
    try {
      final l = await widget.repo.archivadas();
      if (!mounted) return;
      setState(() {
        _l = l;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      final mensaje = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.';
      if (_l == null) {
        setState(() => _error = mensaje);
      } else if (avisar) {
        Avisos(context).mostrar(mensaje, error: true);
      }
    }
  }

  /// Ver, editar, cambiar personas y borrar (lo comparte el desplegable de
  /// Tareas, Victor 18-12-2026).
  late final _acciones = AccionesArchivada(
    context,
    widget.repo,
    recargar: () => _cargar(avisar: true),
    alBorrar: (t) {
      if (mounted) setState(() => _l = [...?_l]..remove(t));
    },
  );

  Future<void> _abrirDetalle(Map<String, dynamic> t) => _acciones.abrir(t);

  String _fecha(Object? iso) => AccionesArchivada.fecha(iso);

  @override
  Widget build(BuildContext context) {
    final l = _l;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        // El buscador va en la barra (Victor, 2026-12-15), como en Reglas, y
        // el botón de filtros abre una hoja como el resto (Victor, 2026-12-17).
        title: CampoBusquedaBarra(controller: _buscar, hint: 'Buscar en tareas archivadas', autofocus: false, onChanged: (v) => setState(() => _q = v)),
        actions: [
          // Sin tareas cargadas no hay nada que filtrar.
          if (l?.isNotEmpty ?? false) BotonFiltros(activos: _hayFiltros, alTocar: _abrirFiltros),
        ],
      ),
      body: AnimatedSwitcher(
        duration: Movimiento.medio,
        child: l == null
            ? Center(
                key: const ValueKey('c'),
                child: _error == null ? const Esqueleto(forma: FormaEsqueleto.lista) : Text(_error!),
              )
            : _lista(context, l),
      ),
    );
  }

  Widget _lista(BuildContext context, List<Map<String, dynamic>> l) {
    final p = context.pivot;
    final filtradas = l.where(_pasa).toList();
    return ListView(
      key: const ValueKey('l'),
      padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 32 + MediaQuery.paddingOf(context).bottom),
      children: [
        if (l.isEmpty)
          TarjetaCrear(icono: Symbols.archive_rounded, titulo: 'No hay tareas archivadas', texto: 'Cuando se terminen o archiven tareas, van a aparecer aquí.')
        else ...[
          AnimatedSize(
            duration: Movimiento.corto,
            curve: Curves.easeOut,
            alignment: Alignment.topLeft,
            child: _hayBusquedaOFiltros
                ? Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(filtradas.length == 1 ? '1 tarea' : '${filtradas.length} tareas', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                  )
                : const SizedBox(width: double.infinity, height: 8),
          ),
          const SizedBox(height: 6),
          // Al filtrar, la lista cambia con fundido y el alto se ajusta suave.
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Curves.easeOut,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: Movimiento.corto,
              layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
              child: filtradas.isEmpty
                  ? Padding(
                      key: const ValueKey('sin'),
                      padding: const EdgeInsets.only(top: 24),
                      child: Column(
                        children: [
                          Text(
                            'No hay resultados con esos filtros',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: p.textoSecundario),
                          ),
                          const SizedBox(height: 12),
                          if (_q.trim().isNotEmpty && _hayFiltros)
                            FilledButton.tonal(onPressed: _limpiarFiltros, child: const Text('Buscar en todo'))
                          else if (_hayFiltros)
                            OutlinedButton(onPressed: _limpiarFiltros, child: const Text('Quitar filtros'))
                          else
                            OutlinedButton(
                              onPressed: () {
                                _buscar.clear();
                                setState(() => _q = '');
                              },
                              child: const Text('Quitar búsqueda'),
                            ),
                        ],
                      ),
                    )
                  : Column(
                      key: ValueKey(filtradas.map((t) => '${t['idTarea']}').join(',')),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [for (final t in filtradas) _tarjeta(context, t)],
                    ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _tarjeta(BuildContext context, Map<String, dynamic> t) {
    final p = context.pivot;
    final personas = _personas(t);
    final archivada = _fecha(t['fechaArchivado']);
    return Padding(
      key: ValueKey('t-${t['idTarea']}'),
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          // (Victor, 2026-12-17): tocar la tarjeta abre su detalle y sus
          // acciones (editar, personas y borrar).
          onTap: () => _abrirDetalle(t),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconosAreas(areas: AreaTarea.separar('${t['area'] ?? ''}'), tamano: 24),
                    const Spacer(),
                    PillPuntos(puntos: (t['puntos'] as num?)?.toInt() ?? 0, completo: true),
                    IconButton(
                      tooltip: 'Borrar',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Symbols.delete_outline_rounded, color: p.textoSecundario),
                      onPressed: () => _acciones.eliminar(t),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TextoDeslizante(
                    texto: '${t['titulo']}',
                    alineacion: TextAlign.start,
                    estilo: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: p.texto),
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(archivada.isEmpty ? 'Archivada' : 'Archivada el $archivada', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                      ),
                      if (personas.isEmpty)
                        Text('Sin personas', style: TextStyle(fontSize: 13, color: p.textoSecundario))
                      else
                        PilaAvatares(personas: personas, siempreAbre: true),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Acciones de una tarea archivada (Victor, 17 y 18-12-2026): el detalle en
/// una hoja con editar, personas (con los puntos de cada una) y borrar. La usan
/// la pantalla de Archivadas y el desplegable de Tareas.
class AccionesArchivada {
  AccionesArchivada(this.context, this.repo, {required this.recargar, required this.alBorrar});
  final BuildContext context;
  final TareasRepo repo;
  final Future<void> Function() recargar;
  final void Function(Map<String, dynamic> t) alBorrar;

  static List<PersonaTarea> _personas(Map<String, dynamic> t) => [
    for (final x in (t['personas'] as List? ?? const []))
      if (x is Map) PersonaTarea(Map<String, dynamic>.from(x)),
  ];

  static num _creditado(Map<String, dynamic> t, PersonaTarea x) => x.m['puntosCreditados'] is num ? x.puntosCreditados : ((t['puntos'] as num?) ?? 0);

  static num _creditoConPuntos(PersonaTarea x, int puntos) {
    // (Victor, 2026-12-17): solo para el aviso del diálogo; el ajuste real lo
    // hace el servidor con `_puntosTareaCreditados()`, con la misma fórmula.
    final atraso = puntos - x.diasTarde;
    final mitad = puntos / 2;
    return atraso > mitad ? atraso : mitad;
  }

  static String _cantidad(num n) {
    if (n == n.roundToDouble()) return n.round().toString();
    final s = n.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
    return s.replaceAll('.', ',');
  }

  static String _textoPuntosNum(num n) => n == 1 ? '1 punto' : '${_cantidad(n)} puntos';

  String _nombreDe(String username, List<PersonaTarea> actuales) {
    for (final x in actuales) {
      if (x.username == username) return x.nombreMostrar;
    }
    return EquipoRepo.de(repo.sesion).persona(username)?.nombreMostrar ?? username;
  }

  String _avisoPuntosEdit(Map<String, dynamic> t, int puntosNuevos) {
    final puntosViejos = (t['puntos'] as num?)?.toInt() ?? 0;
    if (puntosViejos == puntosNuevos) return 'No se ajustan puntos porque los puntos no cambiaron.';
    final aprobadas = _personas(t).where((x) => x.estado == 'aprobada').toList();
    if (aprobadas.isEmpty) return 'Nadie tiene esta tarea aprobada, así que no se ajustan puntos ya dados.';
    final partes = <String>[];
    for (final x in aprobadas) {
      final antes = _creditado(t, x);
      final despues = _creditoConPuntos(x, puntosNuevos);
      if (antes == despues) continue;
      partes.add('a ${x.nombreMostrar} se le restan ${_textoPuntosNum(antes)} y se le suman ${_textoPuntosNum(despues)}');
    }
    if (partes.isEmpty) return 'Los puntos ya dados no cambian.';
    return 'Se ajustan los puntos ya dados: ${partes.join('; ')}.';
  }

  // (Victor, 2026-12-17): edita título, notas, área y puntos de una tarea
  // archivada. Los textos van con `editarTexto` y el área con `elegirOpciones`
  // (nada con teclado en una hoja de abajo). Si cambian los puntos, el
  // diálogo explica exactamente qué se ajusta a cada persona.
  Future<void> _editar(Map<String, dynamic> t) async {
    final tituloActual = '${t['titulo'] ?? ''}'.trim();
    final notasActual = '${t['notas'] ?? ''}'.trim();
    final areaActual = AreaTarea.unir(AreaTarea.separar('${t['area'] ?? ''}'));
    final puntosActual = (t['puntos'] as num?)?.toInt() ?? 0;

    final titulo = await editarTexto(
      context,
      titulo: 'Título',
      valor: tituloActual,
      maxLength: maxTituloTarea,
      validar: (v) => v.length < 3 ? 'Escribe al menos 3 caracteres.' : (v.length > maxTituloTarea ? 'Usa hasta $maxTituloTarea caracteres.' : null),
    );
    if (titulo == null || !context.mounted) return;
    final notas = await editarTexto(context, titulo: 'Detalles', valor: notasActual, lineas: 6, maxLength: 1000);
    if (notas == null || !context.mounted) return;
    final area = await elegirOpciones(
      context,
      titulo: 'Áreas',
      ayuda: 'Puedes elegir una o varias.',
      multi: true,
      opciones: [for (final a in AreaTarea.lista) a.nombre],
      valor: areaActual,
    );
    if (area == null || !context.mounted) return;
    final textoPuntos = await editarTexto(
      context,
      titulo: 'Puntos',
      valor: '$puntosActual',
      teclado: TextInputType.number,
      maxLength: 3,
      validar: (v) {
        final n = int.tryParse(v);
        if (n == null) return 'Escribe un número.';
        if (n < 0 || n > 100) return 'Usa un número entre 0 y 100.';
        return null;
      },
    );
    if (textoPuntos == null || !context.mounted) return;
    final puntos = int.parse(textoPuntos);
    final areaFinal = area.trim().isEmpty ? areaActual : AreaTarea.unir(AreaTarea.separar(area));
    if (titulo == tituloActual && notas == notasActual && areaFinal == areaActual && puntos == puntosActual) return;
    final aviso = _avisoPuntosEdit(t, puntos);
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Guardar cambios?'),
        content: Text('$aviso La tarea sigue archivada.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Guardar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final m = Avisos(context);
    try {
      await repo.editarArchivada(t['idTarea'] as Object, titulo: titulo, notas: notas, area: areaFinal, puntos: puntos);
      m.mostrar('Tarea actualizada.');
      await recargar();
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
    }
  }

  // (Victor, 2026-12-17): cambia quiénes hicieron la tarea archivada, con
  // `elegirPersonas` como en el detalle de una tarea normal. El diálogo dice
  // cuántos puntos se restan a quien sale y se suman a quien entra.
  Future<void> _cambiarPersonas(Map<String, dynamic> t) async {
    final actuales = _personas(t);
    final cupos = (t['cuposTotales'] as num?)?.toInt() ?? (actuales.isEmpty ? 1 : actuales.length);
    final elegidas = await elegirPersonas(context, repo: repo, iniciales: {for (final x in actuales) x.username}, maximo: cupos);
    if (elegidas == null || !context.mounted) return;
    final antes = {for (final x in actuales) x.username};
    if (elegidas.length == antes.length && elegidas.containsAll(antes)) return;
    final aprobadas = {
      for (final x in actuales)
        if (x.estado == 'aprobada') x.username,
    };
    final quitadas = actuales.where((x) => x.estado == 'aprobada' && !elegidas.contains(x.username)).toList();
    final agregadas = elegidas.where((n) => !aprobadas.contains(n)).toList();
    final creditoNuevo = (t['puntosNuevoIntegrante'] as num?) ?? ((t['puntos'] as num?) ?? 0);
    final partes = <String>[];
    for (final x in quitadas) {
      final puntos = _creditado(t, x);
      if (puntos > 0) partes.add('a ${x.nombreMostrar} se le restan ${_textoPuntosNum(puntos)}');
    }
    for (final n in agregadas) {
      if (creditoNuevo > 0) partes.add('a ${_nombreDe(n, actuales)} se le suman ${_textoPuntosNum(creditoNuevo)}');
    }
    final aviso = partes.isEmpty ? 'Se actualizan las personas de la tarea. No se ajustan puntos.' : 'Se ajustan los puntos ya dados: ${partes.join('; ')}.';
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Cambiar las personas?'),
        content: Text('$aviso\nLa tarea sigue archivada.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Guardar')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final m = Avisos(context);
    try {
      await repo.personasArchivada(t['idTarea'] as Object, elegidas.toList());
      m.mostrar('Personas actualizadas.');
      await recargar();
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
    }
  }

  // (Victor, 2026-12-17): detalle de una tarea archivada al tocar su tarjeta.
  // Solo muestra datos y opciones (sin teclado); editar abre sus formularios.
  Future<void> abrir(Map<String, dynamic> t) async {
    FocusScope.of(context).unfocus();
    final accion = await abrirHoja<String>(
      context,
      builder: (c) {
        final p = c.pivot;
        final personas = _personas(t);
        final areas = AreaTarea.separar('${t['area'] ?? ''}');
        final titulo = '${t['titulo'] ?? ''}'.trim();
        final notas = '${t['notas'] ?? ''}'.trim();
        final archivada = fecha(t['fechaArchivado']);
        return HojaBase(
          titulo: 'Tarea archivada',
          ayuda: '${areas.join(', ')} · ${textoPuntos((t['puntos'] as num?)?.toInt() ?? 0)}${archivada.isEmpty ? '' : ' · Archivada el $archivada'}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                titulo,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.texto),
              ),
              if (notas.isNotEmpty) ...[const SizedBox(height: 8), Text(notas, style: TextStyle(fontSize: 14.5, height: 1.4, color: p.texto))],
              const SizedBox(height: 14),
              // Personas en una sola sección (Victor, 18-12-2026): quién la
              // hizo, cuántos puntos recibió cada una y Cambiar ahí mismo.
              Row(
                children: [
                  Expanded(child: Text('PERSONAS', style: PivotEstilos.tituloSeccion(p))),
                  TextButton.icon(
                    onPressed: () => Navigator.pop(c, 'personas'),
                    icon: const Icon(Symbols.group_rounded, size: 18),
                    label: Text(personas.isEmpty ? 'Agregar' : 'Cambiar'),
                  ),
                ],
              ),
              if (personas.isEmpty)
                Text('Sin personas', style: TextStyle(fontSize: 14, color: p.textoSecundario))
              else
                // Pill de puntos al lado del nombre y el estado debajo; al
                // tocar, el Pivot dice si la terminó o no (Victor, 18-12-2026).
                for (final x in personas)
                  InkWell(
                    borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                    onTap: () => Navigator.pop(c, 'decidir:${x.idAsignacion}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          AvatarPersona(nombre: x.nombreMostrar, foto: x.foto, tamano: 34),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        x.nombreMostrar,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: p.texto),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    PillPuntos(puntos: x.estado == 'aprobada' ? _creditado(t, x).round() : 0, completo: true),
                                  ],
                                ),
                                Text(x.estado == 'aprobada' ? 'Aprobada' : 'No la terminó', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                              ],
                            ),
                          ),
                          Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
                        ],
                      ),
                    ),
                  ),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(Symbols.edit_rounded),
                title: const Text('Editar'),
                subtitle: const Text('Título, notas, área y puntos'),
                onTap: () => Navigator.pop(c, 'editar'),
              ),
              ListTile(
                leading: Icon(Symbols.delete_outline_rounded, color: p.marcaTexto),
                title: Text('Borrar', style: TextStyle(color: p.marcaTexto)),
                subtitle: const Text('Quita la tarea y los puntos que dio'),
                onTap: () => Navigator.pop(c, 'borrar'),
              ),
            ],
          ),
        );
      },
    );
    if (accion == null || !context.mounted) return;
    if (accion == 'editar') await _editar(t);
    if (accion == 'personas') await _cambiarPersonas(t);
    if (accion == 'borrar') await eliminar(t);
    if (accion.startsWith('decidir:')) await _decidir(t, accion.substring(8));
  }

  /// ¿La terminó o no? (Victor, 18-12-2026). Ajusta los puntos.
  Future<void> _decidir(Map<String, dynamic> t, String idAsignacion) async {
    final x = _personas(t).where((y) => y.idAsignacion == idAsignacion).firstOrNull;
    if (x == null) return;
    final puntos = (t['puntos'] as num?)?.round() ?? 0;
    final terminada = await abrirHoja<bool>(
      context,
      builder: (h) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                x.nombreMostrar,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: h.pivot.texto),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: const Icon(Symbols.task_alt_rounded),
                title: const Text('La terminó'),
                subtitle: Text('Recibe ${textoPuntos(puntos)}.'),
                selected: x.estado == 'aprobada',
                onTap: () => Navigator.pop(h, true),
              ),
              ListTile(
                leading: const Icon(Symbols.do_not_disturb_on_rounded),
                title: const Text('No la terminó'),
                subtitle: const Text('Queda con 0 puntos.'),
                selected: x.estado != 'aprobada',
                onTap: () => Navigator.pop(h, false),
              ),
            ],
          ),
        ),
      ),
    );
    if (terminada == null || !context.mounted) return;
    if (terminada == (x.estado == 'aprobada')) return;
    try {
      await repo.decidirArchivada(idAsignacion, terminada);
      await recargar();
    } catch (e) {
      if (context.mounted) Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
    }
  }

  Future<void> eliminar(Map<String, dynamic> t) async {
    final p = context.pivot;
    final aprobadas = (t['personas'] as List? ?? const []).where((x) => x is Map && x['estado'] == 'aprobada').length;
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Borrar esta tarea?'),
        content: Text(
          aprobadas == 0
              ? 'Será como si nunca hubiera existido. No se puede deshacer.'
              : 'Será como si nunca hubiera existido: se quitarán los ${t['puntos'] ?? 0} puntos a ${aprobadas == 1 ? 'la persona que la hizo' : 'las $aprobadas personas que la hicieron'}. No se puede deshacer. Si solo quieres que no se vea, déjala archivada.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text('Borrar', style: TextStyle(color: p.marcaTexto)),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final m = Avisos(context);
    try {
      await repo.eliminarArchivada(t['idTarea'] as Object);
      alBorrar(t);
      m.mostrar('Tarea borrada.');
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo borrar. Revisa tu conexión.', error: true);
    }
  }

  static String fecha(Object? iso) {
    final d = DateTime.tryParse('${iso ?? ''}');
    return d == null ? '' : Fechas.corta(d.toLocal());
  }
}
