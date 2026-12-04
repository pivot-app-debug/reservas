import 'package:flutter/material.dart';

import '../ajustes/componentes.dart' show SubAjustes;
import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/tema.dart';
import '../sesion/sesion.dart';
import 'reglas_screen.dart';

/// Reglas de la liga en tarjetas (Victor, 2026-12-04; claude/reglas-en-tarjetas.md):
/// seis temas en frases completas. El servidor (`reglasLiga`) arma los textos:
/// quien gestiona reglas ve ejemplos de la liga; quien consulta, su caso solo
/// si la regla le aplica, o «No te aplica» y por qué.
class ReglasLigaScreen extends StatefulWidget {
  const ReglasLigaScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<ReglasLigaScreen> createState() => _ReglasLigaScreenState();
}

class _ReglasLigaScreenState extends State<ReglasLigaScreen> {
  List<Map<String, dynamic>>? _t;
  List<Map<String, dynamic>> _sugerencias = const [];
  List<Map<String, dynamic>> _usadas = const [];
  String _mesPasado = '';
  String _busca = '';
  final _buscador = TextEditingController();

  @override
  void dispose() {
    _buscador.dispose();
    super.dispose();
  }

  /// Sin tildes ni mayúsculas, para buscar «cuota» o «ponerse al dia».
  static String _plano(String s) {
    const de = 'áéíóúüñÁÉÍÓÚÜÑ', a = 'aeiouunAEIOUUN';
    final b = StringBuffer();
    for (final c in s.split('')) {
      final i = de.indexOf(c);
      b.write(i < 0 ? c : a[i]);
    }
    return b.toString().toLowerCase();
  }

  bool _coincide(Map<String, dynamic> t) {
    final q = _plano(_busca.trim());
    if (q.isEmpty) return true;
    final texto = _plano(t.values.map((v) => v is List ? v.join(' ') : '$v').join(' '));
    return q.split(RegExp(r'\s+')).every(texto.contains);
  }

  bool _gestiona = false;
  String? _error;
  final _abiertas = <String>{};

  Sesion get s => widget.sesion;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await s.api.post('reglasLiga', {'adminToken': ?s.adminToken});
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudieron cargar las reglas.'}');
      if (!mounted) return;
      setState(() {
        _gestiona = r['gestiona'] == true;
        _t = [for (final x in (r['tarjetas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
        _sugerencias = [for (final x in (r['sugerencias'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
        _usadas = [for (final x in (r['usadas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
        _mesPasado = '${r['mesPasado'] ?? ''}';
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudieron cargar las reglas. Revisa tu conexión.');
    }
  }

  static IconData _icono(String id) => switch (id) {
    'cuota' => Icons.payments_outlined,
    'clases' => Icons.confirmation_number_outlined,
    'puntos' => Icons.star_outline_rounded,
    'equipos' => Icons.groups_outlined,
    'premios' => Icons.emoji_events_outlined,
    _ => Icons.flight_takeoff_rounded,
  };

  List<String> _lineas(Object? v) => [for (final x in (v as List? ?? const [])) '$x'];

  Widget _bloque(BuildContext context, String titulo, List<String> lineas, {bool destacado = false}) {
    final p = context.pivot;
    if (lineas.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: destacado ? p.suave : p.fondo, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: destacado ? p.sobreSuave : p.textoSecundario),
          ),
          const SizedBox(height: 4),
          for (final l in lineas)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(l, style: TextStyle(height: 1.4, color: destacado ? p.sobreSuave : p.texto)),
            ),
        ],
      ),
    );
  }

  Widget _tarjeta(BuildContext context, Map<String, dynamic> t) {
    final p = context.pivot;
    final id = '${t['id']}';
    final abierta = _abiertas.contains(id);
    final regla = _lineas(t['regla']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => abierta ? _abiertas.remove(id) : _abiertas.add(id)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(_icono(id), color: p.marcaTexto),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${t['titulo']}',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                      ),
                    ),
                    AnimatedRotation(
                      turns: abierta ? 0.5 : 0,
                      duration: const Duration(milliseconds: 220),
                      child: Icon(Icons.expand_more_rounded, color: p.textoSecundario),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Qué dice: siempre a la vista.
                for (final l in regla)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(l, style: TextStyle(height: 1.4, color: p.texto)),
                  ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: !abierta
                      ? const SizedBox(width: double.infinity)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_gestiona) _bloque(context, 'EN LA LIGA', _lineas(t['liga']), destacado: true),
                            _bloque(context, 'EN CADA EQUIPO', _lineas(t['equipos'])),
                            if (t['noAplica'] != null) _bloque(context, 'TU CASO', ['${t['noAplica']}']) else _bloque(context, 'TU CASO', _lineas(t['tuyo'])),
                            if (_gestiona)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: TextButton.icon(
                                    onPressed: () => SubAjustes.abrir<void>(context, ReglasScreen(sesion: s)).then((_) => _cargar()),
                                    icon: const Icon(Icons.edit_outlined),
                                    label: const Text('Cambiar'),
                                  ),
                                ),
                              ),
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

  @override
  Widget build(BuildContext context) {
    final l = _t;
    return Scaffold(
      appBar: AppBar(title: const Text('Reglas de la liga')),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: l == null
              ? Center(
                  key: const ValueKey('c'),
                  child: _error == null
                      ? const CircularProgressIndicator()
                      : Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(_error!, textAlign: TextAlign.center),
                        ),
                )
              : RefreshIndicator(
                  key: const ValueKey('l'),
                  onRefresh: _cargar,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    children: [
                      BannerAyuda(
                        titulo: _gestiona ? 'Así funciona tu liga' : '¿Qué reglas tiene la liga?',
                        texto: _gestiona
                            ? 'Cada tarjeta dice la regla, cómo está la liga hoy y cómo le afecta a cada persona. Toca una para ver el detalle o cambiarla.'
                            : 'Cada tarjeta dice la regla y cómo te afecta. Toca una para ver tu caso.',
                      ),
                      // Buscador de reglas (Victor, 2026-12-04): «cuota», «ponerse al día»…
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TextField(
                          controller: _buscador,
                          onChanged: (v) => setState(() => _busca = v),
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Busca una regla: cuota, recargo, equipo…',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _busca.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Borrar',
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () => setState(() {
                                      _buscador.clear();
                                      _busca = '';
                                    }),
                                  ),
                          ),
                        ),
                      ),
                      if (_busca.trim().isNotEmpty && !l.any(_coincide))
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'No hay reglas que digan «${_busca.trim()}». Prueba con otra palabra.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: context.pivot.textoSecundario),
                          ),
                        ),
                      // Reglas más usadas el mes pasado y a quién (2026-12-04).
                      if (_gestiona && _busca.trim().isEmpty && _usadas.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                          child: Text(
                            'REGLAS MÁS USADAS EN ${_mesPasado.toUpperCase()}',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: context.pivot.textoSecundario),
                          ),
                        ),
                        Material(
                          color: context.pivot.tarjeta,
                          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                              for (final u in _usadas.take(5))
                                ExpansionTile(
                                  shape: const Border(),
                                  collapsedShape: const Border(),
                                  title: Text('${u['regla']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                                  subtitle: Text('${u['veces']} ${u['veces'] == 1 ? 'vez' : 'veces'}'),
                                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Se aplicó a: ${(u['quienes'] as List? ?? const []).join(', ')}',
                                      style: TextStyle(height: 1.4, color: context.pivot.textoSecundario),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      // Sugerencias según cómo está armada la liga (2026-12-04).
                      if (_gestiona && _busca.trim().isEmpty && _sugerencias.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                          child: Text(
                            'SUGERENCIAS PARA TU LIGA',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: context.pivot.textoSecundario),
                          ),
                        ),
                        for (final x in _sugerencias)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Material(
                              color: context.pivot.suave,
                              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                                leading: Icon(Icons.lightbulb_outline_rounded, color: context.pivot.sobreSuave),
                                title: Text('${x['texto']}', style: TextStyle(height: 1.4, color: context.pivot.sobreSuave)),
                                trailing: Icon(Icons.chevron_right_rounded, color: context.pivot.sobreSuave),
                                onTap: () => SubAjustes.abrir<void>(context, ReglasScreen(sesion: s)).then((_) => _cargar()),
                              ),
                            ),
                          ),
                        const SizedBox(height: 6),
                      ],
                      for (final t in l.where(_coincide)) _tarjeta(context, t),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
