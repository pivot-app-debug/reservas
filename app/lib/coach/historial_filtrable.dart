import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../core/campo_busqueda.dart';
import '../core/dialogo.dart';
import '../core/espacio_barra.dart' show aireAbajo;
import '../core/fechas.dart';
import '../core/filtros.dart';
import '../core/flotante.dart';
import '../core/hoja_vidrio.dart';
import '../core/movimiento.dart';
import '../core/tema.dart';
import '../core/vidrio.dart' show aireArriba;

/// Un registro de un historial: qué, el detalle, cuándo y a qué grupo
/// pertenece (un rol o un tema).
typedef ItemHistorial = ({String titulo, String detalle, DateTime? fecha, String grupo, Widget? cuerpo});

/// Historial con buscador, fechas y filtro por grupo (Victor, 18-12-2026),
/// como el resto de la app: Historial por rol e Historial de feedback.
class HistorialFiltrable extends StatefulWidget {
  const HistorialFiltrable({super.key, required this.titulo, required this.items, required this.etiquetaGrupo, this.vacio = 'Todavía no hay nada aquí'});
  final String titulo;
  final List<ItemHistorial> items;

  /// «Rol» o «Tema»: el título del filtro por grupo.
  final String etiquetaGrupo;
  final String vacio;

  @override
  State<HistorialFiltrable> createState() => _HistorialFiltrableState();
}

class _HistorialFiltrableState extends State<HistorialFiltrable> {
  final _busca = TextEditingController();
  String _q = '';
  DateTimeRange? _rango;
  final Set<String> _grupos = {};

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  List<String> get _todosLosGrupos {
    final l = <String>[];
    for (final i in widget.items) {
      if (i.grupo.isNotEmpty && !l.contains(i.grupo)) l.add(i.grupo);
    }
    return l;
  }

  bool _pasa(ItemHistorial i) {
    final q = _q.trim().toLowerCase();
    if (q.isNotEmpty && !'${i.titulo} ${i.detalle} ${i.grupo}'.toLowerCase().contains(q)) return false;
    if (_grupos.isNotEmpty && !_grupos.contains(i.grupo)) return false;
    final r = _rango;
    if (r != null) {
      final f = i.fecha;
      if (f == null) return false;
      final dia = DateTime(f.year, f.month, f.day);
      if (dia.isBefore(r.start) || dia.isAfter(r.end)) return false;
    }
    return true;
  }

  Future<void> _elegirFechas() async {
    final hoy = Fechas.hoy();
    final fechas = [for (final i in widget.items) i.fecha].whereType<DateTime>().toList()..sort();
    final primera = fechas.isEmpty || fechas.first.isAfter(hoy) ? DateTime(hoy.year - 1, hoy.month, hoy.day) : fechas.first;
    final r = await elegirRangoFechas(
      context: context,
      firstDate: DateTime(primera.year, primera.month, primera.day),
      lastDate: hoy,
      initialDateRange: _rango,
      helpText: 'Elige un día o un rango',
      saveText: 'Aplicar',
    );
    if (r != null && mounted) setState(() => _rango = DateTimeRange(start: r.start, end: r.end));
  }

  Future<void> _abrirFiltros() async {
    await abrirHoja<void>(
      context,
      builder: (h) => StatefulBuilder(
        builder: (h, set) {
          void cambiar(VoidCallback f) {
            setState(f);
            set(() {});
          }

          return HojaFiltros(
            hayFiltros: _grupos.isNotEmpty || _rango != null,
            alQuitar: () => cambiar(() {
              _grupos.clear();
              _rango = null;
            }),
            alListo: () => Navigator.of(h).pop(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const TituloFiltro('FECHA'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: ChipsFiltro(
                    children: [
                      ChipFiltro(
                        texto: _textoRango,
                        elegido: _rango != null,
                        alTocar: (_) async {
                          await _elegirFechas();
                          set(() {});
                        },
                        alQuitar: _rango == null ? null : () => cambiar(() => _rango = null),
                      ),
                    ],
                  ),
                ),
                if (_todosLosGrupos.length > 1) ...[
                  TituloFiltro(widget.etiquetaGrupo.toUpperCase()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: ChipsFiltro(
                      children: [
                        for (final g in _todosLosGrupos)
                          ChipFiltro(texto: g, elegido: _grupos.contains(g), alTocar: (v) => cambiar(() => v ? _grupos.add(g) : _grupos.remove(g))),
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

  String get _textoRango {
    final r = _rango;
    if (r == null) return 'Fechas';
    if (r.start == r.end) return Fechas.corta(r.start);
    return '${Fechas.corta(r.start)} – ${Fechas.corta(r.end)}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = widget.items.where(_pasa).toList();
    final hayFiltros = _grupos.isNotEmpty || _rango != null;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: CampoBusqueda(
          controller: _busca,
          hint: 'Buscar en ${widget.titulo.toLowerCase()}',
          onChanged: (v) => setState(() => _q = v),
          onLimpiar: () => setState(() => _q = ''),
          accion: BotonFiltros(activos: hayFiltros, alTocar: _abrirFiltros),
        ),
        actions: [IconButton(tooltip: 'Elegir fechas', onPressed: _elegirFechas, icon: const Icon(Symbols.calendar_month_rounded))],
      ),
      body: AnimatedSwitcher(
        duration: Movimiento.medio,
        transitionBuilder: Movimiento.fundido,
        child: l.isEmpty
            ? Padding(
                key: const ValueKey('vacio'),
                padding: EdgeInsets.fromLTRB(24, aireArriba(context) + 32, 24, 24),
                child: Column(
                  children: [
                    Text(
                      widget.items.isEmpty ? widget.vacio : 'No hay resultados con esos filtros',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: p.textoSecundario),
                    ),
                    if (widget.items.isNotEmpty && (hayFiltros || _q.isNotEmpty)) ...[
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => setState(() {
                          _grupos.clear();
                          _rango = null;
                          _busca.clear();
                          _q = '';
                        }),
                        child: const Text('Quitar filtros'),
                      ),
                    ],
                  ],
                ),
              )
            : ListView(
                key: ValueKey('l-${l.length}-$_q-${_grupos.join()}-$_rango'),
                padding: EdgeInsets.fromLTRB(16, aireArriba(context) + 4, 16, aireAbajo(context)),
                children: [
                  for (final i in l)
                    i.cuerpo ??
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            i.titulo,
                            style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                          ),
                          subtitle: Text(i.detalle, style: TextStyle(color: p.textoSecundario)),
                        ),
                ],
              ),
      ),
    );
  }
}
