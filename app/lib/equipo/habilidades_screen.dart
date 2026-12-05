import 'dart:convert';

import 'package:flutter/material.dart';

import '../ajustes/componentes.dart' show SubAjustes;

export '../coach/niveles_coach.dart' show nivelesCoach, nivelesCoachElegibles, NivelesCoach, NivelCoach;
import '../coach/coach_screen.dart' show barraCoach, errorCoach;
import '../core/api.dart';
import '../coach/niveles_coach.dart';
import '../core/esqueleto.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../sesion/sesion.dart';

/// Habilidades en Equipo (Victor, 2026-11-19): salieron de Coach. Una sola
/// sección con dos vistas: "Personas" (buscador con filtros por nivel, equipo
/// y asistencia, selección múltiple, asignar habilidades y comentar por
/// persona, escrito o dictado) y "Lista" (habilidades básicas y avanzadas en
/// desplegables). Solo para coaches aprobadxs.

/// Niveles en Coach (Victor, 2026-11-17).

class HabilidadesEquipoScreen extends StatefulWidget {
  const HabilidadesEquipoScreen({super.key, required this.sesion, this.lista = true, this.nueva = false});
  final Sesion sesion;

  /// Desde Progreso › Habilidades › «Agregar»: abre el editor apenas entra.
  final bool nueva;

  /// Se mantiene por compatibilidad: ahora siempre es la lista.
  final bool lista;
  @override
  State<HabilidadesEquipoScreen> createState() => _HabilidadesEquipoScreenState();
}

/// Habilidades (Victor, 2026-12-05): solo la lista, sin «Marcar habilidades»
/// (eso se hace desde Evaluar, persona por persona). Todo se gestiona aquí
/// mismo: grupos principales con flechas para ordenarlos, renombrar y borrar;
/// subgrupos y habilidades se agregan escribiendo dentro de cada grupo.
class _HabilidadesEquipoScreenState extends State<HabilidadesEquipoScreen> {
  final _lista = GlobalKey<_ListaHabilidadesState>();

  @override
  void initState() {
    super.initState();
    if (widget.nueva) {
      Future<void>.delayed(const Duration(milliseconds: 600), () async {
        if (!mounted) return;
        await _lista.currentState?.editar();
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: barraCoach('Habilidades'),
    body: _ListaHabilidades(key: _lista, sesion: widget.sesion),
  );
}

class _ListaHabilidades extends StatefulWidget {
  const _ListaHabilidades({super.key, required this.sesion});
  final Sesion sesion;
  @override
  State<_ListaHabilidades> createState() => _ListaHabilidadesState();
}

class _ListaHabilidadesState extends State<_ListaHabilidades> {
  List<Map<String, dynamic>>? _l;
  final Set<String> _abiertos = {};

  /// Campo abierto para escribir: «hab:nivel:subgrupo», «sub:nivel» o «nivel».
  String? _escribiendo;
  final _campo = TextEditingController();
  final _campo2 = TextEditingController();
  bool _ocupado = false;

  Sesion get s => widget.sesion;

  Map<String, List<String>> get _subgrupos {
    final m = <String, Set<String>>{};
    for (final h in _l ?? const <Map<String, dynamic>>[]) {
      (m['${h['nivel'] ?? NivelesCoach.primero}'] ??= {}).add('${h['categoria']}');
    }
    return {for (final e in m.entries) e.key: (e.value.toList()..sort())};
  }

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _campo.dispose();
    _campo2.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final r = await s.api.get('getHabilidades');
      NivelesCoach.actualizar(r['niveles']);
      if (mounted) setState(() => _l = [for (final h in (r['habilidades'] as List? ?? const [])) Map<String, dynamic>.from(h as Map)]);
    } catch (_) {
      if (mounted) setState(() => _l ??= const []);
    }
  }

  Future<bool> _hacer(Map<String, Object?> params, {String? ok}) async {
    setState(() => _ocupado = true);
    try {
      final r = await s.api.post('coachGuardar', params);
      if (r['exito'] == false) throw Exception('${r['error']}');
      await _cargar();
      if (ok != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(ok)));
      return true;
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorCoach(e))));
      return false;
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  /// Editar una habilidad (nombre, grupo, apagarla) en su subsección.
  Future<void> editar([Map<String, dynamic>? h, String? categoria, String? nivelInicial]) async {
    await SubAjustes.abrir<bool>(
      context,
      EditarHabilidadScreen(
        sesion: s,
        habilidad: h,
        categoria: categoria,
        nivelInicial: nivelInicial,
        subgrupos: _subgrupos,
        alGuardar: (resultado) async {
          if (mounted) setState(() => _abiertos.add('${resultado['nivel']}'));
          _cargar();
        },
      ),
    );
  }

  void _escribir(String? clave) => setState(() {
    _escribiendo = clave;
    _campo.clear();
    _campo2.clear();
  });

  Future<void> _guardarEscrito() async {
    final k = _escribiendo;
    final t = _campo.text.trim();
    if (k == null || t.isEmpty) return;
    if (k == 'nivel') {
      if (await _hacer({'accion': 'guardarNivel', 'clave': '', 'nombre': t}, ok: 'Grupo principal agregado')) _escribir(null);
    } else if (k.startsWith('sub:')) {
      final nivel = k.substring(4);
      final primera = _campo2.text.trim();
      if (primera.isEmpty) return;
      if (await _hacer({'accion': 'habilidad', 'id': '', 'categoria': t, 'nombre': primera, 'nivel': nivel}, ok: 'Subgrupo agregado')) _escribir(null);
    } else if (k.startsWith('hab:')) {
      final partes = k.substring(4).split('\u0001');
      if (await _hacer({'accion': 'habilidad', 'id': '', 'categoria': partes[1], 'nombre': t, 'nivel': partes[0]})) {
        // Queda abierto para seguir sumando.
        _campo.clear();
      }
    }
  }

  Future<String?> _pedirNombre(String titulo, String actual) async {
    final c = TextEditingController(text: actual);
    final r = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(titulo),
        content: TextField(controller: c, autofocus: true, textCapitalization: TextCapitalization.sentences, onSubmitted: (v) => Navigator.pop(d, v)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text), child: const Text('Guardar')),
        ],
      ),
    );
    c.dispose();
    final t = r?.trim() ?? '';
    return t.isEmpty || t == actual ? null : t;
  }

  Future<bool> _confirmar(String titulo, String texto, String boton) async =>
      await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(titulo),
          content: Text(texto),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(boton)),
          ],
        ),
      ) ==
      true;

  Future<void> _moverNivel(int i, int delta) async {
    final claves = [for (final n in NivelesCoach.lista) n.clave];
    final j = i + delta;
    if (j < 0 || j >= claves.length) return;
    final x = claves.removeAt(i);
    claves.insert(j, x);
    await _hacer({'accion': 'ordenNiveles', 'claves': jsonEncode(claves)});
  }

  Future<void> _menuNivel(NivelCoach nv, int n) async {
    final op = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Cambiar el nombre'), onTap: () => Navigator.pop(h, 'renombrar')),
            if (NivelesCoach.lista.length > 1)
              ListTile(leading: const Icon(Icons.delete_outline_rounded), title: const Text('Borrar este grupo'), onTap: () => Navigator.pop(h, 'borrar')),
          ],
        ),
      ),
    );
    if (op == 'renombrar') {
      final t = await _pedirNombre('Nombre del grupo', nv.nombre);
      if (t != null) await _hacer({'accion': 'guardarNivel', 'clave': nv.clave, 'nombre': t});
    } else if (op == 'borrar') {
      final ok = await _confirmar(
        '¿Borrar «${nv.nombre}»?',
        n == 0
            ? 'El grupo está vacío.'
            : 'Sus $n ${n == 1 ? 'habilidad se apaga' : 'habilidades se apagan'}: dejan de contar para los niveles, pero lo que cada persona ya logró queda en su historial.',
        'Borrar',
      );
      if (ok) await _hacer({'accion': 'quitarNivel', 'clave': nv.clave, 'forzar': true}, ok: 'Grupo borrado');
    }
  }

  Future<void> _menuSubgrupo(String nivel, String sub, int n) async {
    final op = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Cambiar el nombre'), onTap: () => Navigator.pop(h, 'renombrar')),
            ListTile(leading: const Icon(Icons.delete_outline_rounded), title: const Text('Borrar este subgrupo'), onTap: () => Navigator.pop(h, 'borrar')),
          ],
        ),
      ),
    );
    if (op == 'renombrar') {
      final t = await _pedirNombre('Nombre del subgrupo', sub);
      if (t != null) await _hacer({'accion': 'renombrarSubgrupo', 'nivel': nivel, 'de': sub, 'a': t});
    } else if (op == 'borrar') {
      final ok = await _confirmar(
        '¿Borrar «$sub»?',
        'Sus $n ${n == 1 ? 'habilidad se apaga' : 'habilidades se apagan'}: dejan de contar, pero lo ya logrado queda en el historial de cada persona.',
        'Borrar',
      );
      if (ok) await _hacer({'accion': 'quitarSubgrupo', 'nivel': nivel, 'de': sub}, ok: 'Subgrupo borrado');
    }
  }

  Widget _campoEscritura({required String pista, String? pista2, required String boton}) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _campo,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: pista2 == null ? TextInputAction.done : TextInputAction.next,
            onSubmitted: pista2 == null ? (_) => _guardarEscrito() : null,
            decoration: InputDecoration(hintText: pista, isDense: true),
          ),
          if (pista2 != null) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _campo2,
              textCapitalization: TextCapitalization.sentences,
              onSubmitted: (_) => _guardarEscrito(),
              decoration: InputDecoration(hintText: pista2, isDense: true),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => _escribir(null),
                child: Text('Listo', style: TextStyle(color: p.textoSecundario)),
              ),
              const SizedBox(width: 6),
              FilledButton(onPressed: _ocupado ? null : _guardarEscrito, child: Text(boton)),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _l;
    if (l == null) return const Esqueleto(key: ValueKey('c'));
    Map<String, List<Map<String, dynamic>>> porGrupo(String nivel) {
      final g = <String, List<Map<String, dynamic>>>{};
      for (final h in l.where((h) => '${h['nivel'] ?? NivelesCoach.primero}' == nivel && h['activa'] != false)) {
        (g['${h['categoria']}'] ??= []).add(h);
      }
      return g;
    }

    final niveles = NivelesCoach.lista;
    Widget nivelCard(int idx, NivelCoach nv) {
      final nivel = nv.clave;
      final g = porGrupo(nivel);
      final n = g.values.fold<int>(0, (a, x) => a + x.length);
      final abierto = _abiertos.contains(nivel);
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: p.tarjeta,
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: () => setState(() => abierto ? _abiertos.remove(nivel) : _abiertos.add(nivel)),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              nv.nombre,
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                            ),
                            Text(
                              '$n ${n == 1 ? 'habilidad' : 'habilidades'} · ${g.length} ${g.length == 1 ? 'subgrupo' : 'subgrupos'}',
                              style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                            ),
                          ],
                        ),
                      ),
                      // Ordenar aquí mismo (Victor, 2026-12-05).
                      IconButton(
                        tooltip: 'Subir',
                        visualDensity: VisualDensity.compact,
                        onPressed: idx == 0 || _ocupado ? null : () => _moverNivel(idx, -1),
                        icon: const Icon(Icons.keyboard_arrow_up_rounded),
                      ),
                      IconButton(
                        tooltip: 'Bajar',
                        visualDensity: VisualDensity.compact,
                        onPressed: idx == niveles.length - 1 || _ocupado ? null : () => _moverNivel(idx, 1),
                        icon: const Icon(Icons.keyboard_arrow_down_rounded),
                      ),
                      IconButton(
                        tooltip: 'Más opciones',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _menuNivel(nv, n),
                        icon: const Icon(Icons.more_vert_rounded),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: !abierto
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 8, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (g.isEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text('Todavía no hay habilidades aquí.', style: TextStyle(color: p.textoSecundario)),
                              ),
                            for (final e in g.entries) ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      e.key.toUpperCase(),
                                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.6, color: p.textoSecundario),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Agregar habilidad',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _escribir('hab:$nivel\u0001${e.key}'),
                                    icon: const Icon(Icons.add_rounded, size: 20),
                                  ),
                                  IconButton(
                                    tooltip: 'Opciones del subgrupo',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => _menuSubgrupo(nivel, e.key, e.value.length),
                                    icon: const Icon(Icons.more_horiz_rounded, size: 20),
                                  ),
                                ],
                              ),
                              for (final h in e.value)
                                InkWell(
                                  borderRadius: BorderRadius.circular(PivotRadios.chip),
                                  onTap: () => editar(h),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
                                    child: Text('${h['nombre']}', style: TextStyle(fontSize: 15, color: p.texto)),
                                  ),
                                ),
                              AnimatedSize(
                                duration: const Duration(milliseconds: 200),
                                child: _escribiendo == 'hab:$nivel\u0001${e.key}'
                                    ? _campoEscritura(pista: 'Nueva habilidad en ${e.key}', boton: 'Agregar')
                                    : const SizedBox(width: double.infinity),
                              ),
                              const SizedBox(height: 6),
                            ],
                            AnimatedSize(
                              duration: const Duration(milliseconds: 200),
                              child: _escribiendo == 'sub:$nivel'
                                  ? _campoEscritura(pista: 'Nombre del subgrupo', pista2: 'Su primera habilidad', boton: 'Crear subgrupo')
                                  : Align(
                                      alignment: Alignment.centerLeft,
                                      child: TextButton.icon(
                                        onPressed: () => _escribir('sub:$nivel'),
                                        icon: const Icon(Icons.add_rounded),
                                        label: const Text('Subgrupo'),
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(16, altoBarra(context) + 8, 16, 96 + MediaQuery.paddingOf(context).bottom),
      children: [
        Text(
          'Grupos principales (los niveles), subgrupos y habilidades. Toca una habilidad para editarla. Borrar algo no borra lo que cada persona ya logró.',
          style: TextStyle(fontSize: 14, height: 1.35, color: p.textoSecundario),
        ),
        const SizedBox(height: 12),
        for (final (i, nv) in niveles.indexed) nivelCard(i, nv),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          child: _escribiendo == 'nivel'
              ? Material(
                  color: p.tarjeta,
                  borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
                    child: _campoEscritura(pista: 'Nombre del grupo principal', boton: 'Agregar'),
                  ),
                )
              : Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(onPressed: () => _escribir('nivel'), icon: const Icon(Icons.add_rounded), label: const Text('Grupo principal')),
                ),
        ),
      ],
    );
  }
}

/// Subsección para crear o editar una habilidad.
/// Reemplaza el bottom sheet con campos de texto para evitar cierres accidentales al escribir.
class EditarHabilidadScreen extends StatefulWidget {
  const EditarHabilidadScreen({
    super.key,
    required this.sesion,
    required this.habilidad,
    required this.categoria,
    required this.nivelInicial,
    required this.alGuardar,
    this.subgrupos = const {},
  });

  /// Subgrupos que ya existen en cada grupo principal (nivel), para elegir con un toque.
  final Map<String, List<String>> subgrupos;
  final Sesion sesion;
  final Map<String, dynamic>? habilidad;
  final String? categoria;
  final String? nivelInicial;
  final Future<void> Function(Map<String, dynamic> resultado) alGuardar;

  @override
  State<EditarHabilidadScreen> createState() => _EditarHabilidadScreenState();
}

class _EditarHabilidadScreenState extends State<EditarHabilidadScreen> {
  late final nombre = TextEditingController();
  late final cat = TextEditingController();
  late bool activa = true;
  late String nivel = NivelesCoach.primero;

  @override
  void initState() {
    super.initState();
    nombre.text = widget.habilidad?['nombre'] ?? '';
    cat.text = '${widget.habilidad?['categoria'] ?? widget.categoria ?? ''}';
    activa = widget.habilidad?['activa'] != false;
    nivel = '${widget.habilidad?['nivel'] ?? widget.nivelInicial ?? NivelesCoach.primero}';
  }

  @override
  void dispose() {
    nombre.dispose();
    cat.dispose();
    super.dispose();
  }

  bool _guardando = false;

  Future<void> _guardar() async {
    if (_guardando || nombre.text.trim().isEmpty || cat.text.trim().isEmpty) return;
    setState(() => _guardando = true);
    try {
      final r = await widget.sesion.api.post('coachGuardar', {
        'accion': 'habilidad',
        'id': widget.habilidad?['id'],
        'nombre': nombre.text.trim(),
        'categoria': cat.text.trim(),
        'activa': activa,
        'nivel': nivel,
      });
      if (r['exito'] == false) throw ApiException('${r['error']}');
      if (!mounted) return;
      widget.alGuardar({'nombre': nombre.text.trim(), 'categoria': cat.text.trim(), 'activa': activa, 'nivel': nivel});
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _guardando = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorCoach(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        flexibleSpace: const Vidrio(child: SizedBox.expand()),
        title: Text(widget.habilidad == null ? 'Nueva habilidad' : 'Editar habilidad', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // En orden: nombre, grupo principal y subgrupo (Victor, 2026-12-04).
              const SizedBox(height: 12),
              const Text('1. Nombre de la habilidad', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              TextField(
                controller: nombre,
                autofocus: widget.habilidad == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Habilidad', hintText: 'Ej. Freno en T'),
              ),
              const SizedBox(height: 18),
              const Text('2. Grupo principal', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final nv in NivelesCoach.lista)
                      ChoiceChip(label: Text(nv.nombre), selected: nivel == nv.clave, onSelected: (_) => setState(() => nivel = nv.clave)),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text('3. Subgrupo', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              if ((widget.subgrupos[nivel] ?? const []).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final g in widget.subgrupos[nivel]!)
                        ChoiceChip(label: Text(g), selected: cat.text.trim() == g, onSelected: (_) => setState(() => cat.text = g)),
                    ],
                  ),
                ),
              TextField(
                controller: cat,
                onChanged: (_) => setState(() {}),
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: (widget.subgrupos[nivel] ?? const []).isEmpty ? 'Subgrupo' : 'O escribe uno nuevo',
                  hintText: 'Ej. Frenos',
                ),
              ),
              if (widget.habilidad != null)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('En uso'),
                  subtitle: const Text('Apagada, deja de aparecer en las fichas (no se borra su historial).'),
                  value: activa,
                  onChanged: (v) => setState(() => activa = v),
                ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: _guardando ? null : _guardar, child: const Text('Guardar')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Niveles de la liga (Victor, 2026-11-27) ───────────────────────────────

/// Los niveles de habilidades, en orden: cada uno se completa al lograr todas sus habilidades.
/// Quien completa uno ve el logro en Mi progreso y sus habilidades se pliegan.
class NivelesScreen extends StatefulWidget {
  const NivelesScreen({super.key, required this.sesion});
  final Sesion sesion;
  @override
  State<NivelesScreen> createState() => _NivelesScreenState();
}

class _NivelesScreenState extends State<NivelesScreen> {
  Sesion get s => widget.sesion;
  bool _cambio = false, _ocupado = false;

  Future<void> _recargar() async {
    final r = await s.api.get('getHabilidades');
    NivelesCoach.actualizar(r['niveles']);
    if (mounted) setState(() {});
  }

  Future<void> _hacer(Map<String, Object?> params) async {
    setState(() => _ocupado = true);
    try {
      final r = await s.api.post('coachGuardar', params);
      if (r['exito'] == false) throw ApiException('${r['error']}');
      _cambio = true;
      await _recargar();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorCoach(e))));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<void> _editar([NivelCoach? n]) async {
    final r = await Navigator.of(context).push<Map<String, Object?>>(MaterialPageRoute(builder: (_) => _EditarNivelScreen(nivel: n)));
    if (r == null) return;
    if (r['quitar'] == true) return _hacer({'accion': 'quitarNivel', 'clave': n!.clave});
    await _hacer({'accion': 'guardarNivel', 'clave': n?.clave ?? '', ...r});
  }

  void _mover(int i, int d) {
    final l = [...NivelesCoach.lista];
    final x = l.removeAt(i);
    l.insert(i + d, x);
    NivelesCoach.lista = l;
    setState(() {});
    _hacer({
      'accion': 'ordenNiveles',
      'claves': jsonEncode([for (final n in l) n.clave]),
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = NivelesCoach.lista;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (hizo, _) {
        if (!hizo) Navigator.of(context).pop(_cambio);
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: barraCoach('Niveles'),
        body: ListView(
          padding: EdgeInsets.fromLTRB(16, 8 + altoBarra(context), 16, 96 + MediaQuery.paddingOf(context).bottom),
          children: [
            Text(
              'Se completan en orden. Cuando alguien completa un nivel, lo ve como logro en Mi progreso, le llega un aviso y esas habilidades dejan de mostrarse (se pueden abrir). Lo ya evaluado no se borra.',
              style: TextStyle(fontSize: 14, height: 1.35, color: p.texto),
            ),
            const SizedBox(height: 12),
            for (final (i, n) in l.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: p.tarjeta,
                  borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: p.suave, foregroundColor: p.sobreSuave, child: Text('${i + 1}')),
                    title: Text(n.nombre, style: const TextStyle(fontWeight: FontWeight.w700)),
                    onTap: _ocupado ? null : () => _editar(n),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(tooltip: 'Subir', onPressed: _ocupado || i == 0 ? null : () => _mover(i, -1), icon: const Icon(Icons.arrow_upward_rounded)),
                        IconButton(
                          tooltip: 'Bajar',
                          onPressed: _ocupado || i == l.length - 1 ? null : () => _mover(i, 1),
                          icon: const Icon(Icons.arrow_downward_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(onPressed: _ocupado ? null : () => _editar(), icon: const Icon(Icons.add_rounded), label: const Text('Agregar nivel')),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditarNivelScreen extends StatefulWidget {
  const _EditarNivelScreen({this.nivel});
  final NivelCoach? nivel;
  @override
  State<_EditarNivelScreen> createState() => _EditarNivelScreenState();
}

class _EditarNivelScreenState extends State<_EditarNivelScreen> {
  late final _nombre = TextEditingController(text: widget.nivel?.nombre ?? '');

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barraCoach(widget.nivel == null ? 'Nuevo nivel' : 'Editar nivel'),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 12 + altoBarra(context), 16, 120 + MediaQuery.paddingOf(context).bottom),
        children: [
          TextField(
            controller: _nombre,
            maxLength: 60,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Ej. Habilidades intermedias'),
          ),
          const SizedBox(height: 8),
          // Logros por grupo (Victor, 2026-11-27): ya no se elige una regla.
          Text(const NivelCoach('', '').textoRegla, style: TextStyle(color: p.textoSecundario)),
          if (widget.nivel != null) ...[
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () => Navigator.of(context).pop({'quitar': true}),
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('Quitar este nivel (solo si no tiene habilidades)'),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _nombre.text.trim().isEmpty ? null : () => Navigator.of(context).pop({'nombre': _nombre.text.trim()}),
            child: const Text('Guardar'),
          ),
        ),
      ),
    );
  }
}
