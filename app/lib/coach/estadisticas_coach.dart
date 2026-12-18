import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../ajustes/componentes.dart' show SubAjustes;
import '../core/campo_busqueda.dart';
import '../core/esqueleto.dart';
import '../core/espacio_barra.dart';
import '../core/filtros.dart';
import '../core/flotante.dart';
import '../core/hoja_vidrio.dart';
import '../core/movimiento.dart';
import '../core/vidrio.dart';
import '../eventos/widgets_comunes.dart' show AvatarPersona;
import '../core/tema.dart';
import '../sesion/sesion.dart';

/// Rendimiento de una persona del equipo técnico (Victor, 2026-12-06): en el
/// último año, cuánto evaluó, dio feedback, escribió notas y armó planes, mes
/// a mes, y a cuántos entrenamientos llegó a tiempo o tarde. Para Pivots de
/// Finanzas, un acceso a lo que cobró.
class EstadisticasCoach extends StatefulWidget {
  const EstadisticasCoach({super.key, required this.sesion, required this.username, this.anio, this.meses});
  final Sesion sesion;
  final String username;

  /// En Progreso (Victor, 18-12-2026): el año elegido y, si se mira por mes,
  /// los meses elegidos. Sin año, los últimos 12 meses.
  final int? anio;
  final Set<int>? meses;

  @override
  State<EstadisticasCoach> createState() => _EstadisticasCoachState();
}

class _EstadisticasCoachState extends State<EstadisticasCoach> {
  Map<String, dynamic>? _d;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void didUpdateWidget(EstadisticasCoach old) {
    super.didUpdateWidget(old);
    if (old.anio != widget.anio || old.username != widget.username) _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.sesion.api.post('estadisticasCoach', {'username': widget.username, 'adminToken': ?widget.sesion.adminToken, 'anio': ?widget.anio});
      if (mounted && r['exito'] != false) setState(() => _d = r);
    } catch (_) {}
  }

  static const _nombres = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final d = _d;
    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: d == null ? const SizedBox(width: double.infinity) : _contenido(context, p, d),
    );
  }

  Widget _contenido(BuildContext context, PivotPaleta p, Map<String, dynamic> d) {
    int n(Map m, String k) => (m[k] as num?)?.toInt() ?? 0;
    final elegidos = widget.meses;
    final meses = [
      for (final m in (d['porMes'] as List? ?? const []))
        if (elegidos == null || elegidos.contains(int.tryParse('${(m as Map)['mes']}'.split('-').last))) Map<String, dynamic>.from(m as Map),
    ];
    // El total del período elegido.
    final t = <String, dynamic>{
      for (final k in const ['evaluaciones', 'feedback', 'notas', 'planes', 'aTiempo', 'tarde', 'sinVenir', 'cancelados'])
        k: meses.fold<int>(0, (a, m) => a + n(m, k)),
    };
    final periodo = widget.anio == null ? 'en el último año' : (elegidos == null ? 'en ${widget.anio}' : 'en el período');
    final fueron = n(t, 'aTiempo') + n(t, 'tarde');
    final porc = fueron == 0 ? null : (n(t, 'aTiempo') * 100 / fueron).round();
    final actividad = [for (final m in meses) n(m, 'evaluaciones') + n(m, 'feedback') + n(m, 'notas') + n(m, 'planes')];
    final tope = actividad.fold<int>(1, (a, x) => x > a ? x : a);
    final (degradado, _) = PivotPaleta.seccion('entrenamientos', Theme.of(context).brightness);
    // Cada número se toca y abre su lista (Victor, 18-12-2026).
    Widget dato(String valor, String texto) => Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        onTap: () => SubAjustes.abrir<void>(
          context,
          DetalleCoachScreen(sesion: widget.sesion, username: widget.username, anio: widget.anio ?? DateTime.now().year, meses: widget.meses, tipo: texto),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              Text(
                valor,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: p.texto),
              ),
              Text(
                texto,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: p.textoSecundario),
              ),
              Icon(Symbols.chevron_right_rounded, size: 16, color: p.textoSecundario),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text('RENDIMIENTO ${periodo.toUpperCase()}', style: PivotEstilos.tituloSeccion(p)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  dato('${n(t, 'evaluaciones')}', 'evaluaciones'),
                  dato('${n(t, 'feedback')}', 'feedback'),
                  dato('${n(t, 'notas')}', 'notas'),
                  dato('${n(t, 'planes')}', 'planes'),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Actividad por mes',
                style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 96,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (i, m) in meses.indexed)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: actividad[i] / tope),
                                duration: Movimiento.largo,
                                curve: Movimiento.curva,
                                builder: (_, v, _) => Container(
                                  height: 4 + 64 * v,
                                  decoration: BoxDecoration(
                                    gradient: actividad[i] == 0 ? null : degradado,
                                    color: actividad[i] == 0 ? p.suave : null,
                                    borderRadius: BorderRadius.circular(PivotRadios.chip / 2),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(_nombres[(int.tryParse('${m['mes']}'.split('-').last) ?? 1) - 1], style: TextStyle(fontSize: 10, color: p.textoSecundario)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Puntualidad',
                style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
              ),
              const SizedBox(height: 4),
              Text(
                porc == null
                    ? 'Todavía no hay entrenamientos con su asistencia.'
                    : 'Llegó a tiempo a ${n(t, 'aTiempo')} de $fueron entrenamientos ($porc %). Tarde: ${n(t, 'tarde')}.',
                style: TextStyle(height: 1.4, color: p.textoSecundario),
              ),
              if (porc != null) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(PivotRadios.chip),
                  child: LinearProgressIndicator(value: porc / 100, minHeight: 8, backgroundColor: PivotExpresivo.secundaria(p), color: p.marca),
                ),
              ],
              if (n(t, 'cancelados') > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    n(t, 'cancelados') == 1 ? 'Se canceló 1 entrenamiento $periodo.' : 'Se cancelaron ${n(t, 'cancelados')} entrenamientos $periodo.',
                    style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                  ),
                ),
            ],
          ),
        ),
        // Lo que cobra va en Finanzas, no aquí (Victor, 18-12-2026).
      ],
    );
  }
}

/// La lista detrás de un número (Victor, 18-12-2026): evaluaciones, feedback,
/// notas o planes del período, con buscador y filtros por persona y por
/// grupo, habilidad o tema.
class DetalleCoachScreen extends StatefulWidget {
  const DetalleCoachScreen({super.key, required this.sesion, required this.username, required this.anio, this.meses, required this.tipo});
  final Sesion sesion;
  final String username;
  final int anio;
  final Set<int>? meses;
  final String tipo;

  @override
  State<DetalleCoachScreen> createState() => _DetalleCoachScreenState();
}

class _DetalleCoachScreenState extends State<DetalleCoachScreen> {
  List<Map<String, dynamic>>? _items;
  String? _error;
  final _q = TextEditingController();
  String _query = '';
  final Set<String> _personas = {};
  final Set<String> _temas = {};

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.sesion.api.post('estadisticasCoachDetalle', {
        'username': widget.username,
        'adminToken': ?widget.sesion.adminToken,
        'anio': widget.anio,
        if (widget.meses != null) 'meses': jsonEncode(widget.meses!.toList()),
        'tipo': widget.tipo,
      });
      if (r['exito'] == false) throw Exception('${r['error']}');
      if (mounted) setState(() => _items = [for (final x in (r['items'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)]);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo cargar. Revisa tu conexión.');
    }
  }

  /// Grupo, habilidad o tema de cada elemento, para el filtro.
  List<String> _temasDe(Map<String, dynamic> x) => switch (widget.tipo) {
    'evaluaciones' => [
      for (final h in (x['habilidades'] as List? ?? const [])) ...['${(h as Map)['grupo']}', '${h['nombre']}'],
    ].where((t) => t.isNotEmpty).toList(),
    'feedback' => ['${x['tema'] ?? ''}'].where((t) => t.isNotEmpty).toList(),
    'planes' => ['${x['equipo'] ?? ''}'].where((t) => t.isNotEmpty).toList(),
    _ => const [],
  };

  String _textoDe(Map<String, dynamic> x) =>
      ['${x['nombre'] ?? ''}', '${x['texto'] ?? ''}', '${x['tema'] ?? ''}', '${x['equipo'] ?? ''}', ..._temasDe(x)].join(' ').toLowerCase();

  static String _fecha(String f) {
    final d = DateTime.tryParse(f);
    if (d == null) return f;
    const m = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
    return '${d.day} ${m[d.month - 1]}';
  }

  String get _titulo => switch (widget.tipo) {
    'evaluaciones' => 'Evaluaciones',
    'feedback' => 'Feedback',
    'notas' => 'Notas',
    _ => 'Planes',
  };

  Future<void> _filtros(List<Map<String, dynamic>> l) async {
    final personas = <String, String>{
      for (final x in l)
        if ('${x['usuario'] ?? ''}'.isNotEmpty) '${x['usuario']}': '${x['nombre'] ?? x['usuario']}',
    };
    final temas = <String>{for (final x in l) ..._temasDe(x)}.toList()..sort();
    await abrirHoja<void>(
      context,
      builder: (h) => StatefulBuilder(
        builder: (h, set) {
          void cambiar(VoidCallback f) {
            set(f);
            setState(() {});
          }

          return HojaFiltros(
            hayFiltros: _personas.isNotEmpty || _temas.isNotEmpty,
            alQuitar: () => cambiar(() {
              _personas.clear();
              _temas.clear();
            }),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (personas.isNotEmpty) ...[
                  const TituloFiltro('Persona'),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ChipsFiltro(
                      children: [
                        for (final e in personas.entries)
                          ChipFiltro(
                            texto: e.value,
                            elegido: _personas.contains(e.key),
                            alTocar: (si) => cambiar(() => si ? _personas.add(e.key) : _personas.remove(e.key)),
                          ),
                      ],
                    ),
                  ),
                ],
                if (temas.isNotEmpty) ...[
                  TituloFiltro(widget.tipo == 'evaluaciones' ? 'Grupo o habilidad' : (widget.tipo == 'planes' ? 'Equipo' : 'Tema')),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ChipsFiltro(
                      children: [
                        for (final t in temas)
                          ChipFiltro(texto: t, elegido: _temas.contains(t), alTocar: (si) => cambiar(() => si ? _temas.add(t) : _temas.remove(t))),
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

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _items;
    final q = _query.trim().toLowerCase();
    final lista = [
      for (final x in l ?? const <Map<String, dynamic>>[])
        if ((q.isEmpty || _textoDe(x).contains(q)) &&
            (_personas.isEmpty || _personas.contains('${x['usuario']}')) &&
            (_temas.isEmpty || _temasDe(x).any(_temas.contains)))
          x,
    ];
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: CampoBusqueda(
          controller: _q,
          hint: 'Buscar en ${_titulo.toLowerCase()}',
          onChanged: (v) => setState(() => _query = v),
          onLimpiar: () => setState(() => _query = ''),
        ),
        actions: [if (l != null && l.isNotEmpty) BotonFiltros(activos: _personas.isNotEmpty || _temas.isNotEmpty, alTocar: () => _filtros(l))],
      ),
      body: AnimatedSwitcher(
        duration: Movimiento.medio,
        transitionBuilder: Movimiento.fundido,
        child: l == null
            ? (_error != null
                  ? Center(key: const ValueKey('e'), child: Text(_error!))
                  : Esqueleto(key: const ValueKey('c'), forma: FormaEsqueleto.lista, arriba: aireArriba(context)))
            : ListView(
                key: const ValueKey('l'),
                padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Text('${_titulo.toUpperCase()} · ${lista.length}', style: PivotEstilos.tituloSeccion(p)),
                  ),
                  if (lista.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Text(
                        l.isEmpty ? 'No hay ${_titulo.toLowerCase()} en este período.' : 'No hay resultados con esos filtros',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.textoSecundario),
                      ),
                    ),
                  for (final x in lista) _fila(p, x),
                ],
              ),
      ),
    );
  }

  Widget _fila(PivotPaleta p, Map<String, dynamic> x) {
    final secundario = TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario);
    final List<Widget> cuerpo = switch (widget.tipo) {
      'evaluaciones' => [
        for (final h in (x['habilidades'] as List? ?? const []))
          Text('${(h as Map)['nombre']}${'${h['nivel']}'.isEmpty ? '' : ': ${h['nivel']}'}', style: secundario),
      ],
      'feedback' => [
        if ('${x['tema'] ?? ''}'.isNotEmpty || x['nota'] != null)
          Text([if ('${x['tema'] ?? ''}'.isNotEmpty) '${x['tema']}', if (x['nota'] != null) '${x['nota']}/10'].join(' · '), style: secundario),
        if ('${x['texto'] ?? ''}'.isNotEmpty) Text('${x['texto']}', style: TextStyle(height: 1.35, color: p.texto)),
      ],
      'notas' => [Text('${x['texto'] ?? ''}', style: TextStyle(height: 1.35, color: p.texto))],
      _ => [
        Text(
          [
            if ('${x['equipo'] ?? ''}'.isNotEmpty) '${x['equipo']}',
            '${x['bloques']} ${x['bloques'] == 1 ? 'bloque' : 'bloques'}',
            if (x['compartido'] == true) 'compartido',
          ].join(' · '),
          style: secundario,
        ),
      ],
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if ('${x['usuario'] ?? ''}'.isNotEmpty) ...[
            AvatarPersona(nombre: '${x['nombre']}', foto: '${x['foto'] ?? ''}', tamano: 36),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${x['nombre'] ?? 'Plan de entrenamiento'}',
                        style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                      ),
                    ),
                    Text(_fecha('${x['fecha']}'), style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                  ],
                ),
                const SizedBox(height: 2),
                ...cuerpo,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
