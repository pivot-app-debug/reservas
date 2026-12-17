import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/campo_busqueda.dart';
import '../core/fechas.dart';
import '../core/selector_personas.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../eventos/widgets_comunes.dart' show TextoDeslizante;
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
    widget.repo
        .archivadas()
        .then((l) {
          if (mounted) setState(() => _l = l);
        })
        .catchError((Object e) {
          if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.');
        });
  }

  Future<void> _eliminar(Map<String, dynamic> t) async {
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
    if (ok != true || !mounted) return;
    final m = Avisos(context);
    try {
      await widget.repo.eliminarArchivada(t['idTarea'] as Object);
      if (mounted) setState(() => _l = [...?_l]..remove(t));
      m.mostrar('Tarea borrada.');
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo borrar. Revisa tu conexión.', error: true);
    }
  }

  String _fecha(Object? iso) {
    final d = DateTime.tryParse('${iso ?? ''}');
    return d == null ? '' : Fechas.corta(d.toLocal());
  }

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
                    onPressed: () => _eliminar(t),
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
    );
  }
}
