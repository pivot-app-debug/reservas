import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../ajustes/componentes.dart' show abrirFormulario;

import '../core/banner_ayuda.dart';
import '../core/tema.dart';
import '../reglamento/reglamento_datos.dart';
import '../sesion/sesion.dart';
import 'modelos.dart' show Evento;
import 'widgets_comunes.dart' show AvatarPersona;
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/grupo_conectado.dart';
import '../core/flotante.dart';
import '../core/vidrio.dart';
import '../core/espacio_barra.dart' show aireAbajo;

/// Partidos, parte 2: coaching (Victor, 2026-11-28; solo roller derby). Para
/// el equipo técnico y el Bench, varias personas a la vez: Antes (estrategia y
/// líneas), En vivo (quién entra a cada jam, puntos, lead y faltas), Números
/// (por persona y paredes) y Después (qué funcionó, cansancio y rendimiento).
/// Se sincroniza consultando cada pocos segundos.

class JugadorPartido {
  JugadorPartido(Map m)
    : username = '${m['username']}',
      nombre = '${m['nombre'] ?? m['username']}',
      foto = '${m['foto'] ?? ''}',
      numero = '${m['numero'] ?? ''}',
      posiciones = [for (final x in (m['posiciones'] as List? ?? const [])) '$x'],
      suplente = m['suplente'] == true,
      cansancio = (m['cansancio'] as num?)?.toInt(),
      rendimiento = (m['rendimiento'] as num?)?.toInt(),
      nota = '${m['nota'] ?? ''}';
  final String username, nombre, foto, numero;
  final List<String> posiciones;
  final bool suplente;
  int? cansancio, rendimiento;
  String nota;
  String get corto => numero.isEmpty ? nombre : '$nombre #$numero';
}

class JamPartido {
  JamPartido(this.periodo, this.jam, {this.jammer, this.pivot, List<String>? blockers, this.puntos = 0, this.puntosRival = 0, this.lead, this.nota = ''})
    : blockers = blockers ?? [];
  factory JamPartido.desde(Map m) => JamPartido(
    (m['periodo'] as num).toInt(),
    (m['jam'] as num).toInt(),
    jammer: m['jammer']?.toString(),
    pivot: m['pivot']?.toString(),
    blockers: [for (final x in (m['blockers'] as List? ?? const [])) '$x'],
    puntos: (m['puntos'] as num?)?.toInt() ?? 0,
    puntosRival: (m['puntos_rival'] as num?)?.toInt() ?? 0,
    lead: m['lead']?.toString(),
    nota: '${m['nota'] ?? ''}',
  );
  final int periodo, jam;
  String? jammer, pivot, lead;
  List<String> blockers;
  int puntos, puntosRival;
  String nota;
  List<String> get enPista => [?jammer, ?pivot, ...blockers];
}

class FaltaPartido {
  FaltaPartido(Map m)
    : id = '${m['id']}',
      periodo = (m['periodo'] as num).toInt(),
      jam = (m['jam'] as num).toInt(),
      username = '${m['username']}',
      codigo = '${m['codigo']}';
  final String id, username, codigo;
  final int periodo, jam;
}

class LineaPartido {
  LineaPartido({this.nombre = '', this.jammer, this.pivot, List<String>? blockers}) : blockers = blockers ?? [];
  factory LineaPartido.desde(Map m) => LineaPartido(
    nombre: '${m['nombre'] ?? ''}',
    jammer: m['jammer']?.toString(),
    pivot: m['pivot']?.toString(),
    blockers: [for (final x in (m['blockers'] as List? ?? const [])) '$x'],
  );
  String nombre;
  String? jammer, pivot;
  List<String> blockers;
  Map<String, Object?> json() => {'nombre': nombre, 'jammer': jammer, 'pivot': pivot, 'blockers': blockers};
}

/// Pared: pivot y blockers que estuvieron juntos en pista.
class Pared {
  Pared(this.personas);
  final List<String> personas;
  int jams = 0, puntosRival = 0;
  double get promedio => jams == 0 ? 0 : puntosRival / jams;
}

/// Códigos de falta de WFTDA por si el reglamento todavía no cargó.
const _codigosBase = <(String, String)>[
  ('B', 'Bloqueo por la espalda'),
  ('A', 'Bloqueo alto'),
  ('L', 'Bloqueo bajo'),
  ('H', 'Bloqueo con la cabeza'),
  ('F', 'Uso de brazos'),
  ('E', 'Bloqueo con pierna'),
  ('C', 'Contacto ilegal'),
  ('D', 'Contrasentido'),
  ('M', 'Multi'),
  ('P', 'Posicionamiento ilegal'),
  ('X', 'Corte de pista'),
  ('N', 'Interferencia'),
  ('I', 'Procedimiento ilegal'),
  ('G', 'Conducta antideportiva'),
];

/// Con 7 faltas una persona queda fuera del partido (WFTDA).
const kFaltasCese = 7;

class JuegoPartido {
  JuegoPartido(Map<String, dynamic> r)
    : rival = '${(r['partido'] as Map?)?['rival'] ?? ''}',
      estrategia = '${(r['partido'] as Map?)?['estrategia'] ?? ''}',
      lineas = [for (final x in ((r['partido'] as Map?)?['lineas'] as List? ?? const [])) LineaPartido.desde(x as Map)],
      funciono = '${((r['partido'] as Map?)?['cierre'] as Map?)?['funciono'] ?? ''}',
      fallo = '${((r['partido'] as Map?)?['cierre'] as Map?)?['fallo'] ?? ''}',
      roster = [for (final x in (r['roster'] as List? ?? const [])) JugadorPartido(x as Map)],
      jams = [for (final x in (r['jams'] as List? ?? const [])) JamPartido.desde(x as Map)],
      faltas = [for (final x in (r['faltas'] as List? ?? const [])) FaltaPartido(x as Map)],
      anterior = r['anterior'] is Map ? r['anterior'] as Map : null;

  final String rival, estrategia, funciono, fallo;
  final List<LineaPartido> lineas;
  final List<JugadorPartido> roster;
  final List<JamPartido> jams;
  final List<FaltaPartido> faltas;
  Map? anterior;

  JugadorPartido? persona(String? u) {
    for (final x in roster) {
      if (x.username == u) return x;
    }
    return null;
  }

  String nombre(String? u) => persona(u)?.nombre ?? (u ?? '');

  JamPartido? jam(int periodo, int numero) {
    for (final j in jams) {
      if (j.periodo == periodo && j.jam == numero) return j;
    }
    return null;
  }

  int get puntos => jams.fold(0, (a, j) => a + j.puntos);
  int get puntosRival => jams.fold(0, (a, j) => a + j.puntosRival);
  int faltasDe(String u) => faltas.where((f) => f.username == u).length;

  List<Pared> get paredes {
    final g = <String, Pared>{};
    for (final j in jams) {
      final ps = [?j.pivot, ...j.blockers]..sort();
      if (ps.length < 2) continue;
      final p = g.putIfAbsent(ps.join('|'), () => Pared(ps));
      p.jams++;
      p.puntosRival += j.puntosRival;
    }
    return g.values.toList()..sort((a, b) => a.promedio != b.promedio ? a.promedio.compareTo(b.promedio) : b.jams.compareTo(a.jams));
  }
}

class PartidoCoachingScreen extends StatefulWidget {
  const PartidoCoachingScreen({super.key, required this.sesion, required this.evento, this.pestana = 0});
  final Sesion sesion;
  final Evento evento;
  final int pestana;

  @override
  State<PartidoCoachingScreen> createState() => _PartidoCoachingScreenState();
}

class _PartidoCoachingScreenState extends State<PartidoCoachingScreen> with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 4, vsync: this, initialIndex: widget.pestana);
  JuegoPartido? _j;
  Map? _anterior;
  Timer? _reloj;
  int _periodo = 1, _jam = 1;

  /// Pestaña abierta: el botón de agregar cambia a FAB (Victor, 2026-12-12).
  late int _pestana = widget.pestana;
  bool _escribiendo = false;
  String? _error;
  final _estrategia = TextEditingController();
  final _funciono = TextEditingController();
  final _fallo = TextEditingController();
  bool _textosCargados = false;

  Sesion get s => widget.sesion;

  @override
  void initState() {
    super.initState();
    _tabs.addListener(_alCambiarPestana);
    ReglamentoRepo.cargar(s);
    _pedir('ver', const {}, primera: true);
    // Varias personas a la vez: se pone al día cada 3 segundos.
    _reloj = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!_escribiendo && mounted) _pedir('ver', const {});
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _tabs.removeListener(_alCambiarPestana);
    _tabs.dispose();
    _estrategia.dispose();
    _funciono.dispose();
    _fallo.dispose();
    super.dispose();
  }

  /// Al cambiar de pestaña se arma otra vez el botón flotante (Victor,
  /// 2026-12-12): Antes agrega líneas y En vivo, jams.
  void _alCambiarPestana() {
    if (!mounted || _tabs.index == _pestana) return;
    setState(() => _pestana = _tabs.index);
  }

  Future<bool> _pedir(String accion, Map<String, Object?> datos, {bool primera = false}) async {
    if (accion != 'ver') _escribiendo = true;
    try {
      final r = await s.api.post('partidoJuego', {
        'idEvento': widget.evento.id,
        'accion': accion,
        'adminToken': s.adminToken,
        'datos': jsonEncode(datos),
        'conAnterior': primera ? 'true' : 'false',
      });
      if (r['exito'] != true) {
        if (mounted) setState(() => _error = '${r['error'] ?? 'No se pudo guardar.'}');
        return false;
      }
      final j = JuegoPartido(r);
      if (primera) {
        _anterior = j.anterior;
        // Arranca en el último jam anotado.
        if (j.jams.isNotEmpty) {
          _periodo = j.jams.last.periodo;
          _jam = j.jams.last.jam;
        }
      }
      if (!_textosCargados) {
        _estrategia.text = j.estrategia;
        _funciono.text = j.funciono;
        _fallo.text = j.fallo;
        _textosCargados = true;
      }
      if (mounted) setState(() => (_j = j, _error = null));
      return true;
    } catch (_) {
      if (mounted && accion != 'ver') {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sin conexión: no se guardó, intenta de nuevo.')));
      }
      return false;
    } finally {
      if (accion != 'ver') _escribiendo = false;
    }
  }

  Future<void> _jamCampos(Map<String, Object?> campos) => _pedir('jam', {'periodo': _periodo, 'jam': _jam, 'campos': campos});

  @override
  Widget build(BuildContext context) {
    final j = _j;
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(j == null ? 'Partido' : 'Contra ${j.rival}', style: const TextStyle(fontWeight: FontWeight.w800)),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: false,
          tabs: const [
            Tab(text: 'Antes'),
            Tab(text: 'En vivo'),
            Tab(text: 'Números'),
            Tab(text: 'Después'),
          ],
        ),
      ),
      body: Builder(
        // El alto de la barra incluye las pestañas (Victor, 2026-12-11).
        builder: (c) => j == null
            ? Center(child: _error == null ? const CircularProgressIndicator() : Text(_error!))
            : TabBarView(controller: _tabs, children: [_antes(c, j), _enVivo(c, j), _numeros(c, j), _despues(c, j)]),
      ),
      // Agregar a la pestaña abierta: FAB solo cuando ya hay contenido
      // (Victor, 2026-12-12). Vacía, queda el botón de siempre.
      floatingActionButton: j == null ? null : _fab(j),
    );
  }

  /// El FAB de la pestaña abierta, si esa sección ya tiene algo.
  Widget? _fab(JuegoPartido j) {
    return switch (_pestana) {
      // Antes: una línea más, cuando ya hay líneas.
      0 when j.lineas.isNotEmpty => FloatingActionButton.extended(
        onPressed: () => _editarLinea(j, null),
        icon: const Icon(Symbols.add_rounded),
        label: const Text('Agregar línea'),
      ),
      // En vivo: el próximo jam, cuando ya hay jams anotados y estás en el
      // último (el botón de siempre solo aparece ahí).
      1 when j.jams.isNotEmpty && _jam >= _ultimoJam(j) => FloatingActionButton.extended(
        onPressed: j.jam(_periodo, _jam) == null ? null : () => setState(() => _jam++),
        icon: const Icon(Symbols.add_rounded),
        label: const Text('Nuevo jam'),
      ),
      _ => null,
    };
  }

  /// Último jam anotado del periodo que se está viendo.
  int _ultimoJam(JuegoPartido j) => j.jams.where((x) => x.periodo == _periodo).fold(0, (a, x) => x.jam > a ? x.jam : a);

  /// Aire de arriba de cada pestaña: la barra con sus pestañas ya ocupa ese
  /// alto (Victor, 2026-12-11). Abajo deja `aireAbajo`, el lugar del FAB.
  EdgeInsets _relleno(BuildContext c, {double? abajo}) =>
      EdgeInsets.fromLTRB(16, aireArriba(c), 16, abajo == null ? aireAbajo(c) : abajo + MediaQuery.paddingOf(c).bottom);

  // ─── Antes ───────────────────────────────────────────────────────────────

  Widget _antes(BuildContext c, JuegoPartido j) {
    final p = context.pivot;
    final ant = _anterior;
    return ListView(
      padding: _relleno(c),
      children: [
        const BannerAyuda(
          clave: 'ayuda.modoPartido',
          titulo: '¿Cómo se usa el modo partido?',
          texto: 'Todo el equipo técnico y el Bench pueden usarlo a la vez desde sus teléfonos; lo que anota cada quien les aparece a los demás en segundos.',
          pasos: [
            (Symbols.edit_note_rounded, 'Antes: la estrategia contra el rival y, si quieren, las líneas armadas (jammer, pivot y blockers).'),
            (Symbols.sports_rounded, 'En vivo: en cada jam, quién entra, los puntos de cada equipo, quién fue lead y las faltas.'),
            (Symbols.insights_rounded, 'Números: puntos y faltas por persona y qué paredes de blockers frenan mejor al equipo rival.'),
            (Symbols.fact_check_rounded, 'Después: qué funcionó, qué falló y cómo terminó cada persona. Lo ven en el próximo partido.'),
          ],
        ),
        if (ant != null) _tarjetaAnterior(ant, j, p),
        Text('ESTRATEGIA CONTRA ${j.rival.toUpperCase()}', style: _titulo(p)),
        const SizedBox(height: 8),
        TextField(
          controller: _estrategia,
          maxLines: null,
          minLines: 4,
          decoration: const InputDecoration(hintText: 'Cómo juega el rival, qué queremos hacer, a quién marcar…'),
          onTapOutside: (_) => _guardarEstrategia(),
          onEditingComplete: _guardarEstrategia,
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: Text('LÍNEAS (OPCIONAL)', style: _titulo(p))),
            // Con líneas, «Agregar» pasa al FAB (Victor, 2026-12-12).
            if (j.lineas.isEmpty) TextButton.icon(onPressed: () => _editarLinea(j, null), icon: const Icon(Symbols.add_rounded), label: const Text('Agregar')),
          ],
        ),
        if (j.lineas.isEmpty)
          Text('Arma grupos para entrar rápido en cada jam. También puedes elegir a cada persona en vivo.', style: TextStyle(color: p.textoSecundario)),
        for (final (i, l) in j.lineas.indexed)
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: ListTile(
              title: Text(l.nombre.isEmpty ? 'Línea ${i + 1}' : l.nombre, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(_textoLinea(j, l)),
              trailing: const Icon(Symbols.edit_rounded),
              onTap: () => _editarLinea(j, i),
            ),
          ),
        const SizedBox(height: 20),
        Text('ROSTER', style: _titulo(p)),
        for (final x in j.roster)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: AvatarPersona(nombre: x.nombre, foto: x.foto, tamano: 36),
            title: Text(x.corto),
            subtitle: Text([...x.posiciones, if (x.suplente) 'Suplente'].join(' · ')),
          ),
      ],
    );
  }

  TextStyle _titulo(PivotPaleta p) => PivotEstilos.tituloSeccion(p);

  String _textoLinea(JuegoPartido j, LineaPartido l) =>
      [if (l.jammer != null) '★ ${j.nombre(l.jammer)}', if (l.pivot != null) 'Pivot ${j.nombre(l.pivot)}', ...l.blockers.map(j.nombre)].join(' · ');

  Widget _tarjetaAnterior(Map ant, JuegoPartido j, PivotPaleta p) {
    final cierre = (ant['cierre'] as Map?) ?? const {};
    final paredes = (ant['paredes'] as List?) ?? const [];
    if ('${cierre['funciono'] ?? ''}'.isEmpty && '${cierre['fallo'] ?? ''}'.isEmpty && paredes.isEmpty) return const SizedBox.shrink();
    return Card(
      color: PivotExpresivo.informativa(p),
      margin: const EdgeInsets.only(bottom: 18),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Del partido anterior (contra ${ant['rival']})',
              style: TextStyle(fontWeight: FontWeight.w800, color: p.sobreSuave),
            ),
            if ('${cierre['funciono'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('Funcionó: ${cierre['funciono']}', style: TextStyle(color: p.sobreSuave)),
            ],
            if ('${cierre['fallo'] ?? ''}'.isNotEmpty) ...[const SizedBox(height: 4), Text('Falló: ${cierre['fallo']}', style: TextStyle(color: p.sobreSuave))],
            if (paredes.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Mejor pared: ${[for (final u in ((paredes.first as Map)['personas'] as List)) j.nombre('$u')].join(', ')} '
                '(${(paredes.first as Map)['promedio']} puntos del rival por jam)',
                style: TextStyle(color: p.sobreSuave),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _guardarEstrategia() {
    final j = _j;
    if (j == null || _estrategia.text == j.estrategia) return;
    _pedir('preparar', {'estrategia': _estrategia.text});
  }

  Future<void> _editarLinea(JuegoPartido j, int? i) async {
    final l = i == null ? LineaPartido() : LineaPartido.desde(j.lineas[i].json());
    final nombre = TextEditingController(text: l.nombre);
    final res = await abrirFormulario<String>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nombre,
                  decoration: const InputDecoration(labelText: 'Nombre de la línea', hintText: 'Ej. Pared fuerte'),
                ),
                const SizedBox(height: 12),
                _selectorPersonas(ctx, j, 'Jammer', l.jammer == null ? [] : [l.jammer!], 1, (v) => set(() => l.jammer = v.firstOrNull)),
                _selectorPersonas(ctx, j, 'Pivot', l.pivot == null ? [] : [l.pivot!], 1, (v) => set(() => l.pivot = v.firstOrNull)),
                _selectorPersonas(ctx, j, 'Blockers', l.blockers, 3, (v) => set(() => l.blockers = v)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (i != null) TextButton(onPressed: () => Navigator.pop(ctx, 'borrar'), child: const Text('Borrar línea')),
                    const Spacer(),
                    FilledButton(onPressed: () => Navigator.pop(ctx, 'ok'), child: const Text('Guardar')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    l.nombre = nombre.text.trim();
    nombre.dispose();
    if (res == null) return;
    final lineas = [for (final x in j.lineas) x.json()];
    if (res == 'borrar' && i != null) {
      lineas.removeAt(i);
    } else if (i == null) {
      lineas.add(l.json());
    } else {
      lineas[i] = l.json();
    }
    await _pedir('preparar', {'lineas': lineas});
  }

  /// Chips del roster para elegir hasta [max] personas.
  Widget _selectorPersonas(BuildContext ctx, JuegoPartido j, String titulo, List<String> elegidos, int max, ValueChanged<List<String>> alCambiar) {
    final p = ctx.pivot;
    final orden = [...j.roster]
      ..sort((a, b) {
        final pa = a.posiciones.any((x) => titulo.startsWith(x)) ? 0 : 1;
        final pb = b.posiciones.any((x) => titulo.startsWith(x)) ? 0 : 1;
        return pa.compareTo(pb);
      });
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final x in orden)
                FilterChip(
                  label: Text(x.corto),
                  selected: elegidos.contains(x.username),
                  onSelected: (v) {
                    final l = [...elegidos];
                    if (v) {
                      if (max == 1) l.clear();
                      if (l.length >= max) l.removeAt(0);
                      l.add(x.username);
                    } else {
                      l.remove(x.username);
                    }
                    alCambiar(l);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── En vivo ─────────────────────────────────────────────────────────────

  Widget _enVivo(BuildContext c, JuegoPartido j) {
    final p = context.pivot;
    final jam = j.jam(_periodo, _jam) ?? JamPartido(_periodo, _jam);
    final ultimoDelPeriodo = _ultimoJam(j);
    final faltasJam = j.faltas.where((f) => f.periodo == _periodo && f.jam == _jam).toList();
    return ListView(
      padding: _relleno(c),
      children: [
        // Marcador.
        Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          decoration: BoxDecoration(gradient: PivotPaleta.degradadoNoche, borderRadius: BorderRadius.circular(PivotRadios.grande)),
          child: Row(
            children: [
              Expanded(child: _marcador('Nosotros', j.puntos)),
              const Text('—', style: TextStyle(color: PivotPaleta.sobreNocheSecundario, fontSize: 28)),
              Expanded(child: _marcador(j.rival, j.puntosRival)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            GrupoConectado<int>(
              segments: const [
                ButtonSegment(value: 1, label: Text('Periodo 1')),
                ButtonSegment(value: 2, label: Text('Periodo 2')),
              ],
              selected: {_periodo},
              onSelectionChanged: (v) => setState(() {
                _periodo = v.first;
                final ult = j.jams.where((x) => x.periodo == _periodo).fold(0, (a, x) => x.jam > a ? x.jam : a);
                _jam = ult == 0 ? 1 : ult;
              }),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton.filledTonal(onPressed: _jam > 1 ? () => setState(() => _jam--) : null, icon: const Icon(Symbols.chevron_left_rounded)),
            Expanded(
              child: Text(
                'Jam $_jam',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
            ),
            if (_jam < ultimoDelPeriodo)
              IconButton.filledTonal(onPressed: () => setState(() => _jam++), icon: const Icon(Symbols.chevron_right_rounded))
            else if (j.jams.isEmpty)
              // Para empezar, el botón de siempre; con jams anotados el FAB
              // hace el próximo (Victor, 2026-12-12).
              FilledButton.icon(
                onPressed: j.jam(_periodo, _jam) == null ? null : () => setState(() => _jam++),
                icon: const Icon(Symbols.add_rounded),
                label: const Text('Nuevo jam'),
              )
            else
              const SizedBox(width: 48),
          ],
        ),
        const SizedBox(height: 14),
        // Quién entra.
        Row(
          children: [
            Expanded(child: Text('QUIÉN ENTRA', style: _titulo(p))),
            if (j.lineas.isNotEmpty)
              PopupMenuButton<int>(
                tooltip: 'Usar una línea',
                onSelected: (i) {
                  final l = j.lineas[i];
                  _jamCampos({'jammer': l.jammer ?? jam.jammer, 'pivot': l.pivot, 'blockers': l.blockers});
                },
                itemBuilder: (_) => [
                  for (final (i, l) in j.lineas.indexed) PopupMenuItem(value: i, child: Text(l.nombre.isEmpty ? 'Línea ${i + 1}' : l.nombre)),
                ],
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    'Usar una línea',
                    style: TextStyle(color: p.marcaTexto, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        _puesto(j, '★ Jammer', jam.jammer == null ? [] : [jam.jammer!], 1, (v) => _jamCampos({'jammer': v.firstOrNull})),
        _puesto(j, 'Pivot', jam.pivot == null ? [] : [jam.pivot!], 1, (v) => _jamCampos({'pivot': v.firstOrNull})),
        _puesto(j, 'Blockers', jam.blockers, 3, (v) => _jamCampos({'blockers': v})),
        const SizedBox(height: 14),
        // Puntos.
        Text('PUNTOS DE ESTE JAM', style: _titulo(p)),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(child: _puntos('Nosotros', jam.puntos, (d) => _pedir('jam', {'periodo': _periodo, 'jam': _jam, 'campos': {}, 'sumar': d}))),
            const SizedBox(width: 10),
            Expanded(child: _puntos(j.rival, jam.puntosRival, (d) => _pedir('jam', {'periodo': _periodo, 'jam': _jam, 'campos': {}, 'sumarRival': d}))),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: GrupoConectado<String>(
            emptySelectionAllowed: true,
            segments: const [
              ButtonSegment(value: 'nuestro', label: Text('Lead nuestro')),
              ButtonSegment(value: 'rival', label: Text('Lead rival')),
            ],
            selected: {?jam.lead},
            onSelectionChanged: (v) => _jamCampos({'lead': v.firstOrNull}),
          ),
        ),
        const SizedBox(height: 16),
        // Faltas.
        Row(
          children: [
            Expanded(child: Text('FALTAS DE ESTE JAM', style: _titulo(p))),
            FilledButton.tonalIcon(onPressed: () => _anotarFalta(j, jam), icon: const Icon(Symbols.front_hand_rounded), label: const Text('Anotar falta')),
          ],
        ),
        for (final f in faltasJam)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: _Codigo(f.codigo),
            title: Text(j.nombre(f.username)),
            subtitle: Text('${_nombreCodigo(f.codigo)} · ${j.faltasDe(f.username)} en el partido'),
            trailing: IconButton(tooltip: 'Quitar', icon: const Icon(Symbols.close_rounded), onPressed: () => _pedir('quitarFalta', {'id': f.id})),
          ),
        if (faltasJam.isEmpty) Text('Sin faltas en este jam.', style: TextStyle(color: p.textoSecundario)),
      ],
    );
  }

  Widget _marcador(String nombre, int puntos) => Column(
    children: [
      Text(
        nombre,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: PivotPaleta.sobreNocheSecundario, fontWeight: FontWeight.w700),
      ),
      Text(
        '$puntos',
        style: const TextStyle(color: PivotPaleta.sobreNoche, fontSize: 40, fontWeight: FontWeight.w900),
      ),
    ],
  );

  Widget _puesto(JuegoPartido j, String titulo, List<String> elegidos, int max, ValueChanged<List<String>> alCambiar) {
    final p = context.pivot;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(
          titulo,
          style: TextStyle(fontSize: 13, color: p.textoSecundario, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          elegidos.isEmpty ? 'Toca para elegir' : elegidos.map(j.nombre).join(', '),
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: elegidos.isEmpty ? p.textoSecundario : p.texto),
        ),
        trailing: const Icon(Symbols.swap_horiz_rounded),
        onTap: () async {
          var sel = [...elegidos];
          final ok = await abrirHoja<bool>(
            context,
            builder: (ctx) => StatefulBuilder(
              builder: (ctx, set) => SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _selectorPersonas(ctx, j, titulo.replaceAll('★ ', ''), sel, max, (v) {
                        set(() => sel = v);
                        if (max == 1 && v.isNotEmpty) Navigator.pop(ctx, true);
                      }),
                      if (max > 1) FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Listo')),
                    ],
                  ),
                ),
              ),
            ),
          );
          if (ok == true || (max == 1 && sel.join() != elegidos.join())) alCambiar(sel);
        },
      ),
    );
  }

  Widget _puntos(String nombre, int valor, void Function(int) sumar) {
    final p = context.pivot;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Column(
        children: [
          Text(
            nombre,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: p.textoSecundario, fontWeight: FontWeight.w700),
          ),
          Text('$valor', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final d in const [1, 2, 3, 4])
                SizedBox(
                  width: 52,
                  height: 44,
                  child: FilledButton(
                    style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                    onPressed: () => sumar(d),
                    child: Text('+$d', style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              SizedBox(
                width: 52,
                height: 44,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                  onPressed: valor > 0 ? () => sumar(-1) : null,
                  child: const Text('−1', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  List<(String, String)> get _codigos {
    final r = ReglamentoRepo.datos.value;
    if (r == null || r.faltas.isEmpty) return _codigosBase;
    return [for (final f in r.faltas) (f.codigo, f.nombre.isEmpty ? f.codigo : f.nombre[0] + f.nombre.substring(1).toLowerCase())];
  }

  String _nombreCodigo(String c) => _codigos.firstWhere((x) => x.$1 == c, orElse: () => (c, c)).$2;

  Future<void> _anotarFalta(JuegoPartido j, JamPartido jam) async {
    final p = context.pivot;
    // Primero quienes están en pista en este jam.
    final orden = [
      for (final u in jam.enPista) ?j.persona(u),
      for (final x in j.roster)
        if (!jam.enPista.contains(x.username)) x,
    ];
    String? quien;
    final codigo = await abrirHoja<String>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(quien == null ? '¿Quién?' : '¿Qué falta de ${j.nombre(quien)}?', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  if (quien == null)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final x in orden)
                          ActionChip(
                            avatar: jam.enPista.contains(x.username) ? Icon(Symbols.sports_rounded, size: 16, color: p.marcaTexto) : null,
                            label: Text('${x.corto} · ${j.faltasDe(x.username)}'),
                            onPressed: () => set(() => quien = x.username),
                          ),
                      ],
                    )
                  else
                    GridView.count(
                      crossAxisCount: 4,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1,
                      children: [
                        for (final (c, nombre) in _codigos)
                          Material(
                            color: PivotExpresivo.secundaria(p),
                            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                              onTap: () => Navigator.pop(ctx, c),
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      c,
                                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: p.texto),
                                    ),
                                    Text(
                                      nombre,
                                      maxLines: 2,
                                      textAlign: TextAlign.center,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 10.5, color: p.sobreSuave),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (codigo == null || quien == null) return;
    final antes = j.faltasDe(quien!);
    final ok = await _pedir('falta', {'periodo': _periodo, 'jam': _jam, 'username': quien, 'codigo': codigo});
    if (!ok || !mounted) return;
    final total = antes + 1;
    if (total >= kFaltasCese - 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            total >= kFaltasCese
                ? '${j.nombre(quien)} llegó a $kFaltasCese faltas: queda fuera del partido.'
                : '${j.nombre(quien)} tiene $total faltas: con una más queda fuera del partido.',
          ),
        ),
      );
    }
  }

  // ─── Números ─────────────────────────────────────────────────────────────

  Widget _numeros(BuildContext c, JuegoPartido j) {
    final p = context.pivot;
    final paredes = j.paredes;
    final filas = [
      for (final x in j.roster)
        (
          x,
          j.jams.where((m) => m.enPista.contains(x.username)).length,
          j.jams.where((m) => m.jammer == x.username).toList(),
          j.faltas.where((f) => f.username == x.username).map((f) => f.codigo).toList(),
        ),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final jugados = j.jams.length;
    return ListView(
      padding: _relleno(c),
      children: [
        Text(
          '$jugados ${jugados == 1 ? 'jam' : 'jams'} · ${j.puntos} a ${j.puntosRival} · '
          '${j.jams.where((m) => m.lead == 'nuestro').length} leads nuestros y ${j.jams.where((m) => m.lead == 'rival').length} del rival',
          style: TextStyle(color: p.textoSecundario, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 14),
        Text('POR PERSONA', style: _titulo(p)),
        for (final (x, enPista, comoJammer, faltas) in filas)
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: ListTile(
              leading: AvatarPersona(nombre: x.nombre, foto: x.foto, tamano: 38),
              title: Text(x.corto, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                [
                  '$enPista ${enPista == 1 ? 'jam' : 'jams'}',
                  if (comoJammer.isNotEmpty)
                    'de jammer: ${comoJammer.fold(0, (a, m) => a + m.puntos)} puntos en ${comoJammer.length}, '
                        '${comoJammer.where((m) => m.lead == 'nuestro').length} lead',
                  if (faltas.isNotEmpty) '${faltas.length} ${faltas.length == 1 ? 'falta' : 'faltas'} (${faltas.join(', ')})',
                ].join(' · '),
              ),
              trailing: faltas.length >= kFaltasCese - 1 ? Icon(Symbols.warning_amber_rounded, color: p.marcaTexto) : null,
            ),
          ),
        const SizedBox(height: 18),
        Text('PAREDES: CUÁLES FRENAN MEJOR AL RIVAL', style: _titulo(p)),
        const SizedBox(height: 4),
        Text(
          'Pivot y blockers que estuvieron juntos en pista; menos puntos del rival por jam es mejor.',
          style: TextStyle(fontSize: 13, color: p.textoSecundario),
        ),
        if (paredes.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Anota quién entra en cada jam para ver las paredes.', style: TextStyle(color: p.textoSecundario)),
          ),
        for (final (i, w) in paredes.take(8).indexed)
          Card(
            margin: const EdgeInsets.only(top: 8),
            color: i == 0 ? PivotExpresivo.activo(p) : null,
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: i == 0 ? p.marca : PivotExpresivo.secundaria(p),
                child: Text(
                  '${i + 1}',
                  style: TextStyle(color: i == 0 ? p.sobreMarca : p.texto, fontWeight: FontWeight.w800),
                ),
              ),
              title: Text(w.personas.map(j.nombre).join(', ')),
              subtitle: Text('${w.promedio.toStringAsFixed(1)} puntos del rival por jam · ${w.jams} ${w.jams == 1 ? 'jam' : 'jams'}'),
            ),
          ),
      ],
    );
  }

  // ─── Después ─────────────────────────────────────────────────────────────

  Widget _despues(BuildContext c, JuegoPartido j) {
    final p = context.pivot;
    return ListView(
      padding: _relleno(c, abajo: 100),
      children: [
        Text('QUÉ FUNCIONÓ', style: _titulo(p)),
        const SizedBox(height: 6),
        TextField(
          controller: _funciono,
          maxLines: null,
          minLines: 3,
          decoration: const InputDecoration(hintText: 'Lo que hay que repetir'),
        ),
        const SizedBox(height: 14),
        Text('QUÉ FALLÓ', style: _titulo(p)),
        const SizedBox(height: 6),
        TextField(
          controller: _fallo,
          maxLines: null,
          minLines: 3,
          decoration: const InputDecoration(hintText: 'Lo que hay que entrenar o cambiar'),
        ),
        const SizedBox(height: 18),
        Text('CÓMO TERMINÓ CADA PERSONA', style: _titulo(p)),
        for (final x in j.roster)
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      AvatarPersona(nombre: x.nombre, foto: x.foto, tamano: 32),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(x.corto, style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _escala('Cansancio', x.cansancio, (v) => setState(() => x.cansancio = v), 'Con energía', 'Sin energía'),
                  _escala('Rendimiento', x.rendimiento, (v) => setState(() => x.rendimiento = v), 'Bajo', 'Excelente'),
                ],
              ),
            ),
          ),
        const SizedBox(height: 18),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          onPressed: () async {
            final ok = await _pedir('cierre', {
              'funciono': _funciono.text,
              'fallo': _fallo.text,
              'personas': [
                for (final x in j.roster) {'username': x.username, 'cansancio': x.cansancio, 'rendimiento': x.rendimiento, 'nota': x.nota},
              ],
            });
            if (ok && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Guardado. Lo verán al preparar el próximo partido.')));
          },
          icon: const Icon(Symbols.check_rounded),
          label: const Text('Guardar el cierre'),
        ),
      ],
    );
  }

  Widget _escala(String titulo, int? valor, ValueChanged<int?> alCambiar, String bajo, String alto) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(titulo, style: TextStyle(color: p.textoSecundario)),
          ),
          Expanded(
            child: Wrap(
              spacing: 4,
              children: [
                for (var i = 1; i <= 5; i++)
                  ChoiceChip(
                    label: Text('$i'),
                    selected: valor == i,
                    tooltip: i == 1 ? bajo : (i == 5 ? alto : null),
                    onSelected: (v) => alCambiar(v ? i : null),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Codigo extends StatelessWidget {
  const _Codigo(this.codigo);
  final String codigo;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: p.marca, shape: BoxShape.circle),
      child: Text(
        codigo,
        style: TextStyle(color: p.sobreMarca, fontWeight: FontWeight.w900, fontSize: 17),
      ),
    );
  }
}
