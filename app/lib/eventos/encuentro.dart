import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ajustes/componentes.dart' show SubAjustes, abrirFormulario;
import '../core/banner_ayuda.dart';
import '../core/encabezado_seccion.dart' show TarjetaCrear;
import '../core/fechas.dart';
import '../core/tema.dart';
import '../finanzas/tesoreria_repo.dart' show plata;
import '../finanzas/tesoreria_screen.dart' show elegirPersona;
import '../sesion/sesion.dart';
import '../marcador/marcador_screen.dart' show MarcadorScreen;
import '../pivots/categorias_screen.dart' show LogoEquipo;
import 'modelos.dart' show Evento;
import 'widgets_comunes.dart' show Etiqueta;
import '../core/movimiento.dart';
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/grupo_conectado.dart';
import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/vidrio.dart';
import '../core/esqueleto.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

/// Encuentros, parte 3 (Victor, 2026-11-28; solo roller derby): lo que
/// organiza la liga en un evento «Partido» o «Torneo». Lo gestionan los
/// Pivots: equipos, horario de partidos (se corre solo si hay atrasos),
/// oficiales, tareas, equipamiento y la caja del evento, que al cerrarse pasa
/// a Finanzas con la etiqueta del encuentro.

/// Secciones explicativas plegables (estilo «¿Qué es un curso?», Victor
/// 2026-11-28), recordadas por `clave`.
class AyudaEncuentro extends StatelessWidget {
  const AyudaEncuentro(this.tema, {super.key});

  /// crear | que | equipos | oficiales | logistica | caja
  final String tema;

  @override
  Widget build(BuildContext context) => switch (tema) {
    'crear' => const BannerAyuda(
      clave: 'ayuda.encuentro.crear',
      titulo: '¿Cómo se arma un partido o un torneo?',
      texto: 'Primero creas el evento en el calendario; después, en el evento, se organiza todo lo demás.',
      pasos: [
        (Symbols.event_rounded, 'Elige "Partido" para un 1 vs 1 o "Torneo" para un triangular o un torneo, con su día, hora y lugar.'),
        (Symbols.how_to_reg_rounded, 'En un partido de tu equipo, el equipo técnico abre la postulación y arma el roster.'),
        (Symbols.emoji_events_rounded, 'Un Pivot toca "Organizar" en el evento: equipos, horario de partidos, oficiales, tareas, equipamiento y caja.'),
      ],
    ),
    'que' => const BannerAyuda(
      clave: 'ayuda.encuentro',
      titulo: '¿Qué es un encuentro?',
      texto: 'Lo que organiza la liga en un evento "Partido" o "Torneo": un partido 1 vs 1, un triangular o un torneo. Lo gestionan los Pivots.',
      pasos: [
        (Symbols.groups_rounded, 'Equipos: los de la liga y los invitados de fuera, con su inscripción.'),
        (Symbols.schedule_rounded, 'Partidos: los cruces salen solos y el horario se corre si hay atrasos.'),
        (Symbols.sports_rounded, 'Oficiales: SO y NSO con su rol, para cada partido o para todo el día.'),
        (Symbols.checklist_rounded, 'Logística: tareas para la liga y la lista de equipamiento técnico.'),
        (Symbols.point_of_sale_rounded, 'Caja: las ventas del día, que al cerrarse pasan a Finanzas con el nombre del evento.'),
      ],
    ),
    'equipos' => const BannerAyuda(
      clave: 'ayuda.encuentro.equipos',
      titulo: '¿Cómo se cargan los equipos?',
      texto: 'Agrega cada equipo que juega: los de la liga y los de otras ligas.',
      pasos: [
        (Symbols.mail_outline_rounded, '"Invitado" mientras no confirma; "Inscrito" cuando confirma; "Pagó la inscripción" cuando pagó.'),
        (Symbols.auto_awesome_rounded, 'Solo los equipos inscritos o que pagaron entran al "Armar partidos".'),
      ],
    ),
    'oficiales' => const BannerAyuda(
      clave: 'ayuda.encuentro.oficiales',
      titulo: '¿Cómo se suman oficiales?',
      texto: 'Las personas que arbitran (SO) y las que llevan el marcador, las faltas y la caja de penalizaciones (NSO).',
      pasos: [
        (Symbols.person_search_rounded, 'Elige a alguien de la liga (le llega un aviso) o escribe el nombre de alguien de fuera.'),
        (Symbols.badge_rounded, 'Ponle su rol (Head Referee, JR, PLT, SK, SBO…) y si es para un partido o para todo el encuentro.'),
        (Symbols.check_circle_outline_rounded, 'Marca "Confirmó" cuando te confirme.'),
      ],
    ),
    'logistica' => const BannerAyuda(
      clave: 'ayuda.encuentro.logistica',
      titulo: '¿Cómo se organiza la logística?',
      texto: 'Lo que hay que hacer y llevar para el día del evento.',
      pasos: [
        (Symbols.task_alt_rounded, 'Las tareas aparecen en Tareas para que la liga las tome y sumen puntos.'),
        (
          Symbols.inventory_2_rounded,
          'En equipamiento anota lo técnico (computadoras, marcador, transmisión, cables) y quién lo lleva; márcalo cuando esté listo.',
        ),
      ],
    ),
    'invitar' => const BannerAyuda(
      clave: 'ayuda.encuentro.invitar',
      titulo: '¿Cómo se invita a otras ligas?',
      texto: 'Hay dos formas, según si la liga usa Pivot o no.',
      pasos: [
        (Symbols.diversity_3_rounded, 'Si usa Pivot: elígela de la lista. A sus Pivots les llega el aviso, aceptan desde su app y ven el horario en vivo.'),
        (Symbols.link_rounded, 'Si no usa Pivot: abre la inscripción con enlace y compártelo. Se inscriben desde una página web y te llega el aviso.'),
        (Symbols.how_to_reg_rounded, 'Los equipos que aceptan o se inscriben quedan como "Inscrito" y entran al "Armar partidos".'),
      ],
    ),
    _ => const BannerAyuda(
      clave: 'ayuda.encuentro.caja',
      titulo: '¿Cómo funciona la caja?',
      texto: 'Aquí se anota cada venta del día: entradas, inscripciones, buffet, merch u otras.',
      pasos: [
        (Symbols.person_add_alt_rounded, 'Un Pivot elige quiénes manejan la caja; esas personas ven solo sus propias ventas.'),
        (Symbols.add_card_rounded, 'En cada venta: el concepto, el monto y si fue en efectivo o a qué cuenta de la liga.'),
        (Symbols.cancel_rounded, 'Si te equivocas, anula la venta: queda tachada y no pasa a Finanzas.'),
        (Symbols.lock_rounded, 'Al final, un Pivot cierra la caja y los ingresos pasan a Finanzas con la etiqueta del evento.'),
      ],
    ),
  };
}

const _formatos = {'partido': 'Partido 1 vs 1', 'triangular': 'Triangular', 'torneo': 'Torneo'};
const _estadosEquipo = {'invitado': 'Invitado', 'inscrito': 'Inscrito', 'pagado': 'Pagó la inscripción'};

class DatosEncuentro {
  DatosEncuentro(this.r);
  final Map<String, dynamic> r;
  bool get existe => r['existe'] == true;
  bool get puedeGestionar => r['puedeGestionar'] == true;
  bool get puedoCaja => r['puedoCaja'] == true;
  Map<String, dynamic> get e => (r['encuentro'] as Map?)?.cast<String, dynamic>() ?? const {};
  String get id => '${e['id']}';
  String get nombre => '${e['nombre'] ?? ''}';
  String get formato => '${e['formato'] ?? 'partido'}';
  List<Map<String, dynamic>> _lista(String k) => [for (final x in (r[k] as List? ?? const [])) (x as Map).cast<String, dynamic>()];
  List<Map<String, dynamic>> get equipos => _lista('equipos');
  List<Map<String, dynamic>> get partidos => _lista('partidos');
  List<Map<String, dynamic>> get oficiales => _lista('oficiales');
  List<Map<String, dynamic>> get equipamiento => _lista('equipamiento');
  List<Map<String, dynamic>> get tareas => _lista('tareas');
  List<String> get roles => [for (final x in (r['roles'] as List? ?? const [])) '$x'];
  Map<String, dynamic>? get caja => (r['caja'] as Map?)?.cast<String, dynamic>();
  Map<String, String> get conceptos => {for (final e in ((r['conceptos'] as Map?) ?? const {}).entries) '${e.key}': '${(e.value as Map)['nombre']}'};
  String equipo(Object? id) => '${equipos.firstWhere((x) => x['id'] == id, orElse: () => const {'nombre': 'Por definir'})['nombre']}';
  DateTime? fecha(Object? v) => DateTime.tryParse('${v ?? ''}')?.toLocal();

  String? get enlace => r['enlace'] as String?;
  List<Map<String, dynamic>> get invitaciones => _lista('invitaciones');

  Map<String, dynamic>? get enJuego => partidos.where((x) => x['estado'] == 'en_juego').firstOrNull;
  Map<String, dynamic>? get proximo => partidos.where((x) => x['estado'] == 'pendiente').firstOrNull;
}

Future<DatosEncuentro> _cargar(Sesion s, {String? idEvento, String? id}) async {
  final r = await s.api.get('getEncuentro', {'idEvento': ?idEvento, 'id': ?id, 'adminToken': s.adminToken});
  if (r['exito'] != true) throw Exception(r['error'] ?? 'No se pudo cargar.');
  return DatosEncuentro(r);
}

Future<String?> _accion(Sesion s, String accion, {String? id, Map<String, Object?> datos = const {}}) async {
  try {
    final r = await s.api.post('adminEncuentro', {'accion': accion, 'id': ?id, 'adminToken': s.adminToken, 'datos': jsonEncode(datos)});
    return r['exito'] == true ? null : '${r['error'] ?? 'No se pudo guardar.'}';
  } catch (_) {
    return 'Sin conexión: intenta de nuevo.';
  }
}

void _avisar(BuildContext c, String t, {bool error = false}) => Avisos(c).mostrar(t, error: error);

/// Tarjeta en el detalle del evento.
class EncuentroEnEvento extends StatefulWidget {
  const EncuentroEnEvento({super.key, required this.sesion, required this.evento});
  final Sesion sesion;
  final Evento evento;

  @override
  State<EncuentroEnEvento> createState() => _EncuentroEnEventoState();
}

class _EncuentroEnEventoState extends State<EncuentroEnEvento> {
  DatosEncuentro? _d;

  @override
  void initState() {
    super.initState();
    _recargar();
  }

  Future<void> _recargar() async {
    try {
      final d = await _cargar(widget.sesion, idEvento: widget.evento.id);
      if (mounted) setState(() => _d = d);
    } catch (_) {}
  }

  Future<void> _crear() async {
    final ev = widget.evento;
    final err = await _accion(
      widget.sesion,
      'crear',
      datos: {
        'idEvento': ev.id,
        'nombre': ev.titulo,
        'formato': ev.tipo == 'Torneo' ? 'torneo' : 'partido',
        'lugar': ev.lugar,
        'inicio': ev.inicioUtc?.toIso8601String(),
      },
    );
    if (!mounted) return;
    if (err != null) return _avisar(context, err, error: true);
    await _recargar();
    if (mounted && _d?.existe == true) _abrir();
  }

  Future<void> _abrir([int pestana = 0]) async {
    await SubAjustes.abrir<void>(context, EncuentroScreen(sesion: widget.sesion, id: _d!.id, pestana: pestana));
    await _recargar();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final d = _d;
    return AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: d == null
            ? const SizedBox(width: double.infinity)
            : !d.existe
            ? (d.puedeGestionar
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const AyudaEncuentro('que'),
                        TarjetaCrear(
                          icono: Symbols.emoji_events_rounded,
                          titulo: 'Organiza el encuentro',
                          texto: 'Equipos, horario de partidos, oficiales, tareas, equipamiento y la caja del evento.',
                          boton: 'Organizar',
                          alTocar: _crear,
                          seccion: 'eventos',
                        ),
                      ],
                    )
                  : const SizedBox(width: double.infinity))
            : Material(
                color: p.tarjeta,
                borderRadius: BorderRadius.circular(PivotRadios.grande),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _abrir,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(Symbols.emoji_events_rounded, color: p.marcaTexto),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                d.nombre,
                                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.texto),
                              ),
                            ),
                            Etiqueta(texto: _formatos[d.formato] ?? d.formato),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(_resumen(d), style: TextStyle(color: p.textoSecundario)),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(onPressed: _abrir, icon: const Icon(Symbols.schedule_rounded), label: const Text('Ver el encuentro')),
                            ),
                            if (d.puedoCaja && d.caja?['cerrada'] != true) ...[
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton.tonalIcon(
                                  onPressed: () => _abrir(4),
                                  icon: const Icon(Symbols.point_of_sale_rounded),
                                  label: const Text('Caja'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  String _resumen(DatosEncuentro d) {
    final j = d.enJuego;
    if (j != null) return 'En juego: ${d.equipo(j['equipo_a'])} contra ${d.equipo(j['equipo_b'])}';
    final px = d.proximo;
    if (px != null) {
      final h = d.fecha(px['inicio_plan']);
      return 'Próximo: ${d.equipo(px['equipo_a'])} contra ${d.equipo(px['equipo_b'])}${h == null ? '' : ' a las ${Fechas.hora(h)}'}';
    }
    if (d.partidos.isEmpty) return '${d.equipos.length} ${d.equipos.length == 1 ? 'equipo' : 'equipos'} · todavía sin partidos';
    return 'Terminó: ${d.partidos.length} ${d.partidos.length == 1 ? 'partido' : 'partidos'}';
  }
}

class EncuentroScreen extends StatefulWidget {
  const EncuentroScreen({super.key, required this.sesion, required this.id, this.pestana = 0});
  final Sesion sesion;
  final String id;
  final int pestana;

  @override
  State<EncuentroScreen> createState() => _EncuentroScreenState();
}

class _EncuentroScreenState extends State<EncuentroScreen> with SingleTickerProviderStateMixin {
  DatosEncuentro? _d;
  TabController? _tabs;
  Timer? _reloj;

  /// Pestaña abierta: el botón de agregar de cada una cambia a FAB (Victor,
  /// 2026-12-12).
  int _pestanaVista = 0;

  Sesion get s => widget.sesion;

  @override
  void initState() {
    super.initState();
    _recargar();
    // El horario se corre solo: se pone al día cada 15 segundos.
    _reloj = Timer.periodic(const Duration(seconds: 15), (_) => _recargar());
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _tabs?.removeListener(_alCambiarPestana);
    _tabs?.dispose();
    super.dispose();
  }

  /// Al cambiar de pestaña se arma otra vez el botón flotante (Victor,
  /// 2026-12-12): cada pestaña tiene el suyo y solo si ya tiene contenido.
  void _alCambiarPestana() {
    final i = _tabs?.index;
    if (!mounted || i == null || i == _pestanaVista) return;
    setState(() => _pestanaVista = i);
  }

  Future<void> _recargar() async {
    try {
      final d = await _cargar(s, id: widget.id);
      if (!mounted) return;
      final n = d.puedoCaja ? 5 : 3;
      if (_tabs == null || _tabs!.length != n) {
        _tabs?.removeListener(_alCambiarPestana);
        _tabs?.dispose();
        _tabs = TabController(length: n, vsync: this, initialIndex: widget.pestana.clamp(0, n - 1))..addListener(_alCambiarPestana);
        _pestanaVista = _tabs!.index;
      }
      setState(() => _d = d);
    } catch (_) {}
  }

  Future<void> _hacer(String accion, Map<String, Object?> datos, {String? ok}) async {
    final err = await _accion(s, accion, id: widget.id, datos: datos);
    if (!mounted) return;
    if (err != null) return _avisar(context, err, error: true);
    if (ok != null) _avisar(context, ok);
    await _recargar();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(d?.nombre ?? 'Encuentro', style: const TextStyle(fontWeight: FontWeight.w800)),
        bottom: _tabs == null || d == null
            ? null
            : TabBar(
                controller: _tabs,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [
                  const Tab(text: 'Partidos'),
                  const Tab(text: 'Equipos'),
                  const Tab(text: 'Oficiales'),
                  if (d.puedoCaja) ...[const Tab(text: 'Logística'), const Tab(text: 'Caja')],
                ],
              ),
      ),
      body: Builder(
        // El alto de la barra incluye las pestañas del encuentro
        // (Victor, 2026-12-11).
        builder: (c) => d == null || _tabs == null
            ? Esqueleto(forma: FormaEsqueleto.tarjetas, arriba: aireArriba(c))
            : TabBarView(
                controller: _tabs,
                children: [
                  _partidos(c, d),
                  _equipos(c, d),
                  _oficiales(c, d),
                  if (d.puedoCaja) ...[_logistica(c, d), CajaEncuentro(sesion: s, datos: d, alCambiar: _recargar, hacer: _hacer)],
                ],
              ),
      ),
      // Agregar a la pestaña abierta: FAB solo cuando esa pestaña ya tiene
      // contenido (Victor, 2026-12-12). Vacía, queda el botón de siempre
      // dentro de la lista para poder empezar.
      floatingActionButton: d == null ? null : _fab(d),
    );
  }

  /// El FAB de la pestaña abierta, si esa sección ya tiene algo.
  Widget? _fab(DatosEncuentro d) {
    if (!d.puedeGestionar) return null;
    return switch (_pestanaVista) {
      0 when d.partidos.isNotEmpty => FloatingActionButton.extended(
        onPressed: () => _editarPartido(d, null),
        icon: const Icon(Symbols.add_rounded),
        label: const Text('Agregar partido'),
      ),
      1 when d.equipos.isNotEmpty => FloatingActionButton.extended(
        onPressed: () => _editarEquipo(d, null),
        icon: const Icon(Symbols.add_rounded),
        label: const Text('Agregar equipo'),
      ),
      2 when d.oficiales.isNotEmpty => FloatingActionButton.extended(
        onPressed: () => _editarOficial(d, null),
        icon: const Icon(Symbols.add_rounded),
        label: const Text('Agregar oficial'),
      ),
      _ => null,
    };
  }

  EdgeInsets _relleno(BuildContext c) => EdgeInsets.fromLTRB(16, aireArriba(c), 16, aireAbajo(c));
  TextStyle _titulo(PivotPaleta p) => PivotEstilos.tituloSeccion(p);

  // ─── Partidos ────────────────────────────────────────────────────────────

  Widget _partidos(BuildContext c, DatosEncuentro d) {
    final p = context.pivot;
    final inicio = d.fecha(d.e['inicio']);
    final todosPendientes = d.partidos.every((x) => x['estado'] == 'pendiente');
    return RefreshIndicator(
      onRefresh: _recargar,
      child: ListView(
        padding: _relleno(c),
        children: [
          const AyudaEncuentro('que'),
          if (d.puedeGestionar)
            const BannerAyuda(
              clave: 'ayuda.encuentro.horario',
              titulo: '¿Cómo funciona el horario?',
              texto: 'Cada partido ocupa un bloque (duración más descanso) desde la hora de inicio.',
              pasos: [
                (Symbols.playlist_add_check_rounded, 'Inscribe los equipos y toca "Armar partidos": los cruces salen solos según el formato.'),
                (Symbols.play_arrow_rounded, 'El día del evento toca "Empezar" y "Terminar" en cada partido.'),
                (Symbols.update_rounded, 'Si un partido se atrasa, los siguientes se corren solos y todos ven el horario nuevo.'),
              ],
            ),
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: Icon(Symbols.event_rounded, color: p.marcaTexto),
              title: Text(_formatos[d.formato] ?? d.formato, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                [
                  if (inicio != null) 'Desde las ${Fechas.hora(inicio)}',
                  if ('${d.e['lugar'] ?? ''}'.isNotEmpty) '${d.e['lugar']}',
                  'Partidos de ${d.e['duracion_min']} min y ${d.e['descanso_min']} min de descanso',
                ].join(' · '),
              ),
              trailing: d.puedeGestionar ? const Icon(Symbols.edit_rounded) : null,
              onTap: d.puedeGestionar ? () => _editarDatos(d) : null,
            ),
          ),
          const SizedBox(height: 14),
          for (final x in d.partidos) _partido(d, x, p),
          if (d.partidos.isEmpty)
            // Sin partidos: la tarjeta explica; los botones de abajo (Armar
            // partidos / Agregar partido) siguen como estaban (Victor, 2026-12-17).
            TarjetaCrear(
              icono: Symbols.sports_rounded,
              seccion: 'eventos',
              titulo: 'Todavía no hay partidos',
              texto: d.puedeGestionar ? 'Inscribe los equipos y arma los partidos.' : 'Cuando se armen, van a aparecer aquí.',
            ),
          if (d.puedeGestionar && (todosPendientes || d.partidos.isEmpty)) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                if (todosPendientes)
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _hacer('armarPartidos', const {}, ok: 'Partidos armados.'),
                      icon: const Icon(Symbols.auto_awesome_rounded),
                      label: Text(d.partidos.isEmpty ? 'Armar partidos' : 'Volver a armar'),
                    ),
                  ),
                if (todosPendientes && d.partidos.isEmpty) const SizedBox(width: 10),
                // Con partidos, «Agregar partido» pasa al FAB (Victor, 2026-12-12).
                if (d.partidos.isEmpty)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _editarPartido(d, null),
                      icon: const Icon(Symbols.add_rounded),
                      label: const Text('Agregar partido'),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _partido(DatosEncuentro d, Map<String, dynamic> x, PivotPaleta p) {
    final plan = d.fecha(x['inicio_plan']);
    final estado = '${x['estado']}';
    final enJuego = estado == 'en_juego';
    final res = x['puntos_a'] != null && x['puntos_b'] != null ? '${x['puntos_a']} – ${x['puntos_b']}' : null;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: enJuego ? PivotExpresivo.activo(p) : null,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 54,
                  child: Text(
                    plan == null ? '—' : Fechas.hora(plan),
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: enJuego ? PivotExpresivo.sobreActivo(p) : p.marcaTexto),
                  ),
                ),
                Expanded(
                  child: Text(
                    '${d.equipo(x['equipo_a'])}  vs  ${d.equipo(x['equipo_b'])}',
                    style: TextStyle(fontWeight: FontWeight.w700, color: enJuego ? PivotExpresivo.sobreActivo(p) : p.texto),
                  ),
                ),
                if (res != null) Text(res, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                if (d.puedeGestionar)
                  PopupMenuButton<String>(
                    tooltip: 'Opciones',
                    onSelected: (v) => switch (v) {
                      'editar' => _editarPartido(d, x),
                      'deshacer' => _hacer('partido', {'id': x['id'], 'paso': 'deshacer'}),
                      _ => _hacer('partido', {'id': x['id'], 'paso': 'borrar'}),
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'editar', child: Text('Equipos y resultado')),
                      if (estado != 'pendiente') const PopupMenuItem(value: 'deshacer', child: Text('Volver a pendiente')),
                      const PopupMenuItem(value: 'borrar', child: Text('Quitar partido')),
                    ],
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 54, top: 2),
              child: Text(switch (estado) {
                'en_juego' => 'En juego',
                'terminado' => 'Terminado',
                _ => 'Pendiente',
              }, style: TextStyle(fontSize: 13, color: enJuego ? PivotExpresivo.sobreActivo(p) : p.textoSecundario)),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _abrirMarcador(x),
                icon: const Icon(Symbols.scoreboard_rounded),
                label: Text((x['marcador_partidos'] as List?)?.isNotEmpty == true ? 'Marcador' : 'Abrir el marcador'),
              ),
            ),
            if (d.puedeGestionar && estado != 'terminado')
              Align(
                alignment: Alignment.centerRight,
                child: estado == 'pendiente'
                    ? TextButton.icon(
                        onPressed: () => _hacer('partido', {'id': x['id'], 'paso': 'empezar'}),
                        icon: const Icon(Symbols.play_arrow_rounded),
                        label: const Text('Empezar'),
                      )
                    : FilledButton.icon(onPressed: () => _terminar(d, x), icon: const Icon(Symbols.flag_rounded), label: const Text('Terminar')),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _abrirMarcador(Map<String, dynamic> x) async {
    var id = ((x['marcador_partidos'] as List?)?.firstOrNull as Map?)?['id'] as String?;
    if (id == null) {
      try {
        final r = await s.api.post('marcador', {
          'accion': 'abrir',
          'adminToken': s.adminToken,
          'datos': jsonEncode({'encuentroPartidoId': x['id']}),
        });
        if (r['exito'] != true) {
          if (mounted) _avisar(context, '${r['error'] ?? 'No se pudo abrir el marcador.'}', error: true);
          return;
        }
        id = '${r['id']}';
      } catch (_) {
        if (mounted) _avisar(context, 'Sin conexión: intenta de nuevo.', error: true);
        return;
      }
    }
    if (!mounted) return;
    await SubAjustes.abrir<void>(context, MarcadorScreen(sesion: s, id: id));
    await _recargar();
  }

  Future<void> _terminar(DatosEncuentro d, Map<String, dynamic> x) async {
    final a = TextEditingController(text: '${x['puntos_a'] ?? ''}');
    final b = TextEditingController(text: '${x['puntos_b'] ?? ''}');
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Resultado'),
        content: Row(
          children: [
            Expanded(
              child: TextField(
                controller: a,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: d.equipo(x['equipo_a'])),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: b,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: d.equipo(x['equipo_b'])),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Terminar')),
        ],
      ),
    );
    if (ok != true) return;
    await _hacer('partido', {'id': x['id'], 'paso': 'terminar', 'puntosA': int.tryParse(a.text), 'puntosB': int.tryParse(b.text)});
  }

  Future<void> _editarPartido(DatosEncuentro d, Map<String, dynamic>? x) async {
    String? ea = x?['equipo_a'] as String?, eb = x?['equipo_b'] as String?;
    final a = TextEditingController(text: '${x?['puntos_a'] ?? ''}');
    final b = TextEditingController(text: '${x?['puntos_b'] ?? ''}');
    final ok = await abrirFormulario<bool>(
      context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(c).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(x == null ? 'Nuevo partido' : 'Partido', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              for (final (lado, valor) in [('Equipo A', ea), ('Equipo B', eb)])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: DropdownButtonFormField<String?>(
                    initialValue: valor,
                    decoration: InputDecoration(labelText: lado),
                    items: [for (final e in d.equipos) DropdownMenuItem(value: '${e['id']}', child: Text('${e['nombre']}'))],
                    onChanged: (v) => set(() => lado == 'Equipo A' ? ea = v : eb = v),
                  ),
                ),
              if (x != null)
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: a,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Puntos A'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: b,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Puntos B'),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Guardar')),
            ],
          ),
        ),
      ),
    );
    if (ok != true) return;
    await _hacer('partido', {
      'id': x?['id'],
      'paso': x == null ? 'nuevo' : 'editar',
      'equipoA': ea,
      'equipoB': eb,
      if (x != null) 'puntosA': int.tryParse(a.text),
      if (x != null) 'puntosB': int.tryParse(b.text),
    });
  }

  Future<void> _editarDatos(DatosEncuentro d) async {
    final nombre = TextEditingController(text: d.nombre);
    final lugar = TextEditingController(text: '${d.e['lugar'] ?? ''}');
    var formato = d.formato;
    var dur = (d.e['duracion_min'] as num?)?.toInt() ?? 120, desc = (d.e['descanso_min'] as num?)?.toInt() ?? 30;
    var inicio = d.fecha(d.e['inicio']);
    final ok = await abrirFormulario<bool>(
      context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(c).bottom),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nombre,
                  decoration: const InputDecoration(labelText: 'Nombre del encuentro'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: lugar,
                  decoration: const InputDecoration(labelText: 'Lugar'),
                ),
                const SizedBox(height: 12),
                GrupoConectado<String>(
                  segments: [for (final f in _formatos.entries) ButtonSegment(value: f.key, label: Text(f.key == 'partido' ? '1 vs 1' : f.value))],
                  selected: {formato},
                  onSelectionChanged: (v) => set(() => formato = v.first),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Hora de inicio'),
                  subtitle: Text(inicio == null ? 'Sin definir' : '${Fechas.corta(inicio!)} a las ${Fechas.hora(inicio!)}'),
                  trailing: const Icon(Symbols.schedule_rounded),
                  onTap: () async {
                    final base = inicio ?? DateTime.now();
                    final h = await elegirHoraSistema(context: c, initialTime: TimeOfDay.fromDateTime(base));
                    if (h != null) set(() => inicio = DateTime(base.year, base.month, base.day, h.hour, h.minute));
                  },
                ),
                _contador(
                  c,
                  'Duración de cada partido',
                  '$dur min',
                  () => set(() => dur = (dur - 15).clamp(30, 600)),
                  () => set(() => dur = (dur + 15).clamp(30, 600)),
                ),
                _contador(
                  c,
                  'Descanso entre partidos',
                  '$desc min',
                  () => set(() => desc = (desc - 5).clamp(0, 240)),
                  () => set(() => desc = (desc + 5).clamp(0, 240)),
                ),
                const SizedBox(height: 12),
                FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Guardar')),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok != true) return;
    await _hacer('datos', {
      'nombre': nombre.text,
      'lugar': lugar.text,
      'formato': formato,
      'duracionMin': dur,
      'descansoMin': desc,
      if (inicio != null) 'inicio': inicio!.toUtc().toIso8601String(),
    });
  }

  Widget _contador(BuildContext c, String titulo, String valor, VoidCallback menos, VoidCallback mas) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(titulo),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(onPressed: menos, icon: const Icon(Symbols.remove_rounded)),
        Text(valor, style: const TextStyle(fontWeight: FontWeight.w800)),
        IconButton(onPressed: mas, icon: const Icon(Symbols.add_rounded)),
      ],
    ),
  );

  // ─── Equipos ─────────────────────────────────────────────────────────────

  Widget _equipos(BuildContext c, DatosEncuentro d) {
    final p = context.pivot;
    return ListView(
      padding: _relleno(c),
      children: [
        if (d.puedeGestionar) const AyudaEncuentro('equipos'),
        for (final e in d.equipos)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: p.suave,
                child: Icon(e['propio'] == true ? Symbols.home_rounded : Symbols.groups_rounded, color: p.sobreSuave),
              ),
              title: Text('${e['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                [
                  if (e['propio'] == true) 'De nuestra liga' else if ('${e['liga'] ?? ''}'.isNotEmpty) '${e['liga']}',
                  _estadosEquipo['${e['estado']}'] ?? '',
                  if (e['por_enlace'] == true) 'Por el enlace',
                  if (e['personas'] != null) '${e['personas']} personas',
                  if (d.puedeGestionar && '${e['nota'] ?? ''}'.isNotEmpty) '${e['nota']}',
                  if (d.puedeGestionar && '${e['contacto'] ?? ''}'.isNotEmpty) '${e['contacto']}',
                ].where((x) => x.isNotEmpty).join(' · '),
              ),
              trailing: d.puedeGestionar ? const Icon(Symbols.edit_rounded) : null,
              onTap: d.puedeGestionar ? () => _editarEquipo(d, e) : null,
            ),
          ),
        if (d.equipos.isEmpty)
          // Sin equipos: la tarjeta con «Agregar equipo» solo para quien
          // gestiona (Victor, 2026-12-17).
          TarjetaCrear(
            icono: Symbols.groups_rounded,
            seccion: 'eventos',
            titulo: 'Todavía no hay equipos',
            texto: d.puedeGestionar ? 'Inscribe los equipos que participan del encuentro.' : 'Cuando se inscriban, van a aparecer aquí.',
            boton: d.puedeGestionar ? 'Agregar equipo' : null,
            alTocar: d.puedeGestionar ? () => _editarEquipo(d, null) : null,
          ),
        if (d.puedeGestionar) ...[
          const SizedBox(height: 22),
          Text('INVITAR A OTRAS LIGAS', style: _titulo(p)),
          const SizedBox(height: 8),
          const AyudaEncuentro('invitar'),
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: Icon(Symbols.diversity_3_rounded, color: p.marcaTexto),
              title: const Text('Invitar a una liga que usa Pivot', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Les llega el aviso y aceptan desde su app'),
              trailing: const Icon(Symbols.chevron_right_rounded),
              onTap: () => _invitarLiga(d),
            ),
          ),
          for (final i in d.invitaciones)
            ListTile(
              contentPadding: const EdgeInsets.only(left: 12),
              dense: true,
              leading: Icon(switch ('${i['estado']}') {
                'aceptada' => Symbols.check_circle_rounded,
                'rechazada' => Symbols.cancel_rounded,
                _ => Symbols.schedule_send_rounded,
              }, color: p.marcaTexto),
              title: Text('${i['liga']}'),
              subtitle: Text(switch ('${i['estado']}') {
                'aceptada' => 'Aceptó',
                'rechazada' => 'No puede ir',
                _ => 'Esperando respuesta',
              }),
              trailing: IconButton(
                tooltip: 'Quitar invitación',
                icon: const Icon(Symbols.close_rounded),
                onPressed: () => _hacer('quitarInvitacion', {'id': i['id']}),
              ),
            ),
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: SwitchListTile(
              secondary: Icon(Symbols.link_rounded, color: p.marcaTexto),
              title: const Text('Inscripción con enlace', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                d.e['inscripcion_abierta'] == true
                    ? 'Abierta${d.e['cuota_inscripcion'] != null ? ' · cuota ${plata(num.parse('${d.e['cuota_inscripcion']}'))}' : ''}'
                    : 'Para ligas que no usan Pivot',
              ),
              value: d.e['inscripcion_abierta'] == true,
              onChanged: (v) => v ? _abrirInscripcion(d) : _hacer('inscripcion', {'abierta': false}),
            ),
          ),
          if (d.e['inscripcion_abierta'] == true && d.enlace != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      d.enlace!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textoSecundario),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: d.enlace!));
                      if (mounted) _avisar(context, 'Enlace copiado: compártelo con las ligas.');
                    },
                    icon: const Icon(Symbols.content_copy_rounded),
                    label: const Text('Copiar'),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _abrirInscripcion(DatosEncuentro d) async {
    final cuota = TextEditingController(text: d.e['cuota_inscripcion'] == null ? '' : '${d.e['cuota_inscripcion']}');
    final ok = await abrirFormulario<bool>(
      context,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(c).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Abrir la inscripción', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
              'Te damos un enlace para compartir. Quien se inscribe queda como "Inscrito" y te llega el aviso.',
              style: TextStyle(color: c.pivot.textoSecundario),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: cuota,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Cuota de inscripción por equipo (opcional)'),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Abrir y crear el enlace')),
          ],
        ),
      ),
    );
    if (ok == true) await _hacer('inscripcion', {'abierta': true, 'cuota': cuota.text}, ok: 'Inscripción abierta: copia el enlace y compártelo.');
  }

  Future<void> _invitarLiga(DatosEncuentro d) async {
    final err = await () async {
      try {
        final r = await s.api.post('adminEncuentro', {'accion': 'ligasPivot', 'id': widget.id, 'adminToken': s.adminToken});
        return r;
      } catch (_) {
        return null;
      }
    }();
    if (!mounted) return;
    final ligas = [for (final x in ((err?['ligas'] as List?) ?? const [])) (x as Map).cast<String, dynamic>()];
    final ya = {for (final i in d.invitaciones) '${i['liga_invitada']}'};
    final elegida = await abrirHoja<Map<String, dynamic>>(
      context,
      builder: (c) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(c).height * 0.6,
          child: ligas.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    TarjetaCrear(
                      icono: Symbols.diversity_3_rounded,
                      seccion: 'eventos',
                      titulo: 'Todavía no hay otras ligas',
                      texto: 'Las ligas de roller derby que usan Pivot aparecen aquí para invitarlas.',
                    ),
                  ],
                )
              : ListView(
                  children: [
                    for (final l in ligas)
                      ListTile(
                        enabled: !ya.contains(l['id']),
                        // Logo en caché de disco como el resto de la app
                        // (Victor, 2026-12-17): no se descarga al reabrir.
                        leading: LogoEquipo(nombre: '${l['nombre']}', url: '${l['logo'] ?? ''}', tamano: 40),
                        title: Text('${l['nombre']}'),
                        subtitle: Text(ya.contains(l['id']) ? 'Ya invitada' : [l['ciudad'], l['pais']].where((x) => '${x ?? ''}'.isNotEmpty).join(', ')),
                        onTap: () => Navigator.pop(c, l),
                      ),
                  ],
                ),
        ),
      ),
    );
    if (elegida == null || !mounted) return;
    final mensaje = TextEditingController();
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Invitar a ${elegida['nombre']}'),
        content: TextField(
          controller: mensaje,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Mensaje (opcional)', hintText: 'Ej. Nos encantaría tenerles en el torneo'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Invitar')),
        ],
      ),
    );
    if (ok == true) await _hacer('invitarLiga', {'ligaId': elegida['id'], 'mensaje': mensaje.text}, ok: 'Invitación enviada.');
  }

  Future<void> _editarEquipo(DatosEncuentro d, Map<String, dynamic>? e) async {
    final nombre = TextEditingController(text: '${e?['nombre'] ?? ''}');
    final liga = TextEditingController(text: '${e?['liga'] ?? ''}');
    final contacto = TextEditingController(text: '${e?['contacto'] ?? ''}');
    var propio = e?['propio'] == true;
    var estado = '${e?['estado'] ?? 'invitado'}';
    final res = await abrirFormulario<String>(
      context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(c).bottom),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nombre,
                  decoration: const InputDecoration(labelText: 'Nombre del equipo'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Es de nuestra liga'),
                  value: propio,
                  onChanged: (v) => set(() => propio = v),
                ),
                if (!propio) ...[
                  TextField(
                    controller: liga,
                    decoration: const InputDecoration(labelText: 'Liga'),
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: contacto,
                  decoration: const InputDecoration(labelText: 'Contacto (opcional)'),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final x in _estadosEquipo.entries)
                      ChoiceChip(label: Text(x.value), selected: estado == x.key, onSelected: (_) => set(() => estado = x.key)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (e != null) TextButton(onPressed: () => Navigator.pop(c, 'quitar'), child: const Text('Quitar')),
                    const Spacer(),
                    FilledButton(onPressed: () => Navigator.pop(c, 'ok'), child: const Text('Guardar')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (res == 'quitar') return _hacer('quitarEquipo', {'id': e?['id']});
    if (res != 'ok') return;
    await _hacer('equipo', {
      'id': e?['id'],
      'nombre': nombre.text,
      'liga': propio ? null : liga.text,
      'contacto': contacto.text,
      'propio': propio,
      'estado': estado,
      'orden': e?['orden'] ?? d.equipos.length,
    });
  }

  // ─── Oficiales ───────────────────────────────────────────────────────────

  Widget _oficiales(BuildContext c, DatosEncuentro d) {
    final p = context.pivot;
    final porRol = <String, List<Map<String, dynamic>>>{};
    for (final o in d.oficiales) {
      (porRol['${o['rol']}'] ??= []).add(o);
    }
    return ListView(
      padding: _relleno(c),
      children: [
        if (d.puedeGestionar) const AyudaEncuentro('oficiales'),
        for (final rol in d.roles.where(porRol.containsKey)) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 12, 2, 4),
            child: Text(rol.toUpperCase(), style: _titulo(p)),
          ),
          for (final o in porRol[rol]!)
            Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                title: Text('${o['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(
                  [
                    o['estado'] == 'confirmado' ? 'Confirmó' : 'Invitado',
                    if (o['partido_id'] != null)
                      () {
                        final x = d.partidos.where((x) => x['id'] == o['partido_id']).firstOrNull;
                        return x == null ? '' : '${d.equipo(x['equipo_a'])} vs ${d.equipo(x['equipo_b'])}';
                      }()
                    else
                      'Todo el encuentro',
                    if (o['username'] == null && '${o['contacto'] ?? ''}'.isNotEmpty && d.puedeGestionar) '${o['contacto']}',
                  ].where((x) => x.isNotEmpty).join(' · '),
                ),
                trailing: d.puedeGestionar ? const Icon(Symbols.edit_rounded) : null,
                onTap: d.puedeGestionar ? () => _editarOficial(d, o) : null,
              ),
            ),
        ],
        if (d.oficiales.isEmpty)
          // Sin oficiales: la tarjeta con «Agregar oficial» solo para quien
          // gestiona (Victor, 2026-12-17).
          TarjetaCrear(
            icono: Symbols.badge_rounded,
            seccion: 'eventos',
            titulo: 'Todavía no hay oficiales',
            texto: d.puedeGestionar ? 'Agrega a quienes dirigen los partidos.' : 'Cuando se agreguen, van a aparecer aquí.',
            boton: d.puedeGestionar ? 'Agregar oficial' : null,
            alTocar: d.puedeGestionar ? () => _editarOficial(d, null) : null,
          ),
      ],
    );
  }

  Future<void> _editarOficial(DatosEncuentro d, Map<String, dynamic>? o) async {
    String? username = o?['username'] as String?;
    final nombre = TextEditingController(text: '${o?['nombre'] ?? ''}');
    final contacto = TextEditingController(text: '${o?['contacto'] ?? ''}');
    var rol = '${o?['rol'] ?? d.roles.first}';
    String? partido = o?['partido_id'] as String?;
    var confirmado = o?['estado'] == 'confirmado';
    final res = await abrirFormulario<String>(
      context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(c).bottom),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final x = await elegirPersona(c, s, titulo: '¿Quién de la liga?');
                    if (x != null) set(() => (username = x.username, nombre.text = x.nombreMostrar));
                  },
                  icon: const Icon(Symbols.person_search_rounded),
                  label: Text(username == null ? 'Elegir de la liga' : 'De la liga: ${nombre.text}'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nombre,
                  onChanged: (_) => username = null,
                  decoration: const InputDecoration(labelText: 'O escribe el nombre (oficial de fuera)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: contacto,
                  decoration: const InputDecoration(labelText: 'Contacto (opcional)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: rol,
                  decoration: const InputDecoration(labelText: 'Rol'),
                  items: [for (final r in d.roles) DropdownMenuItem(value: r, child: Text(r))],
                  onChanged: (v) => set(() => rol = v ?? rol),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  initialValue: partido,
                  decoration: const InputDecoration(labelText: 'Partido'),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Todo el encuentro')),
                    for (final x in d.partidos)
                      DropdownMenuItem<String?>(value: '${x['id']}', child: Text('${d.equipo(x['equipo_a'])} vs ${d.equipo(x['equipo_b'])}')),
                  ],
                  onChanged: (v) => set(() => partido = v),
                ),
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Confirmó'), value: confirmado, onChanged: (v) => set(() => confirmado = v)),
                Row(
                  children: [
                    if (o != null) TextButton(onPressed: () => Navigator.pop(c, 'quitar'), child: const Text('Quitar')),
                    const Spacer(),
                    FilledButton(onPressed: () => Navigator.pop(c, 'ok'), child: const Text('Guardar')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (res == 'quitar') return _hacer('quitarOficial', {'id': o?['id']});
    if (res != 'ok') return;
    await _hacer('oficial', {
      'id': o?['id'],
      'username': username,
      'nombre': nombre.text,
      'contacto': contacto.text,
      'rol': rol,
      'partidoId': partido,
      'estado': confirmado ? 'confirmado' : 'invitado',
    });
  }

  // ─── Logística: tareas y equipamiento ────────────────────────────────────

  Widget _logistica(BuildContext c, DatosEncuentro d) {
    final p = context.pivot;
    return ListView(
      padding: _relleno(c),
      children: [
        const AyudaEncuentro('logistica'),
        Row(
          children: [
            Expanded(child: Text('TAREAS', style: _titulo(p))),
            if (d.puedeGestionar) TextButton.icon(onPressed: _nuevaTarea, icon: const Icon(Symbols.add_rounded), label: const Text('Agregar')),
          ],
        ),
        for (final t in d.tareas)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon('${t['estado']}' == 'archivada' ? Symbols.check_circle_rounded : Symbols.radio_button_unchecked_rounded, color: p.marcaTexto),
            title: Text('${t['titulo']}'),
            subtitle: Text(switch ('${t['estado']}') {
              'no_iniciada' => 'Nadie la tomó todavía',
              'en_progreso' => 'En curso',
              'archivada' => 'Lista',
              _ => '${t['estado']}',
            }),
          ),
        if (d.tareas.isEmpty) Text('Las tareas que agregues aparecen en Tareas para que la liga las tome.', style: TextStyle(color: p.textoSecundario)),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(child: Text('EQUIPAMIENTO TÉCNICO', style: _titulo(p))),
            if (d.puedeGestionar) TextButton.icon(onPressed: () => _nuevoEquipamiento(), icon: const Icon(Symbols.add_rounded), label: const Text('Agregar')),
          ],
        ),
        for (final x in d.equipamiento)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: x['listo'] == true,
            onChanged: d.puedeGestionar ? (v) => _hacer('equipamiento', {'id': x['id'], 'listo': v == true}) : null,
            title: Text('${x['cantidad'] != 1 ? '${x['cantidad']} × ' : ''}${x['nombre']}'),
            subtitle: '${x['responsable'] ?? ''}'.isEmpty ? null : Text('Lo lleva: ${x['responsable']}'),
            secondary: d.puedeGestionar
                ? IconButton(
                    tooltip: 'Quitar',
                    icon: const Icon(Symbols.close_rounded),
                    onPressed: () => _hacer('equipamiento', {'id': x['id'], 'quitar': true}),
                  )
                : null,
          ),
        if (d.equipamiento.isEmpty)
          Text('Computadoras, marcador, transmisión, cables… marca lo que ya está listo.', style: TextStyle(color: p.textoSecundario)),
      ],
    );
  }

  Future<void> _nuevaTarea() async {
    final titulo = TextEditingController();
    var puntos = 1, cupo = 1;
    final ok = await abrirFormulario<bool>(
      context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(c).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: titulo,
                decoration: const InputDecoration(labelText: 'Tarea', hintText: 'Ej. Marcar la pista'),
              ),
              _contador(c, 'Puntos', '$puntos', () => set(() => puntos = (puntos - 1).clamp(0, 50)), () => set(() => puntos = (puntos + 1).clamp(0, 50))),
              _contador(c, 'Personas', '$cupo', () => set(() => cupo = (cupo - 1).clamp(1, 20)), () => set(() => cupo = (cupo + 1).clamp(1, 20))),
              const SizedBox(height: 8),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Crear tarea')),
            ],
          ),
        ),
      ),
    );
    if (ok == true) await _hacer('tarea', {'titulo': titulo.text, 'puntos': puntos, 'cupo': cupo}, ok: 'Tarea creada: ya aparece en Tareas.');
  }

  Future<void> _nuevoEquipamiento() async {
    final nombre = TextEditingController(), responsable = TextEditingController();
    var cantidad = 1;
    final ok = await abrirFormulario<bool>(
      context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(c).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: nombre,
                decoration: const InputDecoration(labelText: 'Qué hay que llevar'),
              ),
              _contador(c, 'Cantidad', '$cantidad', () => set(() => cantidad = (cantidad - 1).clamp(1, 999)), () => set(() => cantidad = cantidad + 1)),
              TextField(
                controller: responsable,
                decoration: const InputDecoration(labelText: 'Quién lo lleva (opcional)'),
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Agregar')),
            ],
          ),
        ),
      ),
    );
    if (ok == true) await _hacer('equipamiento', {'nombre': nombre.text, 'cantidad': cantidad, 'responsable': responsable.text});
  }
}

/// Caja del evento: quienes manejan la caja anotan cada venta con su concepto
/// y dónde entró la plata; un Pivot la cierra y pasa todo a Finanzas.
class CajaEncuentro extends StatelessWidget {
  const CajaEncuentro({super.key, required this.sesion, required this.datos, required this.alCambiar, required this.hacer});
  final Sesion sesion;
  final DatosEncuentro datos;
  final Future<void> Function() alCambiar;
  final Future<void> Function(String, Map<String, Object?>, {String? ok}) hacer;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final d = datos;
    final caja = d.caja ?? const {};
    final cuentas = [for (final x in (caja['cuentas'] as List? ?? const [])) (x as Map).cast<String, dynamic>()];
    String cuenta(Object? id) => '${cuentas.firstWhere((c) => c['id'] == id, orElse: () => const {'nombre': 'Cuenta'})['nombre']}';
    final ventas = [for (final x in (caja['ventas'] as List? ?? const [])) (x as Map).cast<String, dynamic>()];
    final porCuenta = (caja['porCuenta'] as Map?) ?? const {};
    final porConcepto = (caja['porConcepto'] as Map?) ?? const {};
    final cerrada = caja['cerrada'] == true;
    final titulo = PivotEstilos.tituloSeccion(p);
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: cerrada
          ? null
          : FloatingActionButton.extended(onPressed: () => _vender(context, cuentas), icon: const Icon(Symbols.add_rounded), label: const Text('Anotar venta')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
        children: [
          const AyudaEncuentro('caja'),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(gradient: PivotPaleta.degradadoNoche, borderRadius: BorderRadius.circular(PivotRadios.grande)),
            child: Column(
              children: [
                Text(
                  cerrada ? 'Caja cerrada' : 'En caja',
                  style: const TextStyle(color: PivotPaleta.sobreNocheSecundario, fontWeight: FontWeight.w700),
                ),
                Text(
                  plata((caja['total'] as num?) ?? 0),
                  style: const TextStyle(color: PivotPaleta.sobreNoche, fontSize: 36, fontWeight: FontWeight.w900),
                ),
                if (!d.puedeGestionar) const Text('Tus ventas', style: TextStyle(color: PivotPaleta.sobreNocheSecundario)),
              ],
            ),
          ),
          if (porCuenta.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text('POR CUENTA', style: titulo),
            for (final e in porCuenta.entries)
              ListTile(contentPadding: EdgeInsets.zero, dense: true, title: Text(cuenta(e.key)), trailing: Text(plata(e.value as num))),
            Text('POR CONCEPTO', style: titulo),
            for (final e in porConcepto.entries)
              ListTile(contentPadding: EdgeInsets.zero, dense: true, title: Text(d.conceptos[e.key] ?? '${e.key}'), trailing: Text(plata(e.value as num))),
          ],
          if (d.puedeGestionar) ...[
            const SizedBox(height: 10),
            Text('QUIÉNES MANEJAN LA CAJA', style: titulo),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in (d.e['cajerosNombres'] as List? ?? const []))
                  InputChip(
                    label: Text('${(c as Map)['nombre']}'),
                    onDeleted: cerrada
                        ? null
                        : () => hacer('datos', {
                            'cajeros': [
                              for (final x in (d.e['cajeros'] as List? ?? const []))
                                if (x != c['username']) x,
                            ],
                          }),
                  ),
                if (!cerrada)
                  ActionChip(
                    avatar: const Icon(Symbols.add_rounded, size: 18),
                    label: const Text('Agregar'),
                    onPressed: () async {
                      final x = await elegirPersona(context, sesion, titulo: '¿Quién maneja la caja?');
                      if (x != null) {
                        await hacer('datos', {
                          'cajeros': [...(d.e['cajeros'] as List? ?? const []), x.username],
                        });
                      }
                    },
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Text('VENTAS', style: titulo),
          for (final v in ventas)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                '${d.conceptos[v['concepto']] ?? v['concepto']}${'${v['detalle'] ?? ''}'.isEmpty ? '' : ' · ${v['detalle']}'}',
                style: TextStyle(decoration: v['anulada_en'] != null ? TextDecoration.lineThrough : null),
              ),
              subtitle: Text(
                [
                  cuenta(v['cuenta_id']),
                  if (DateTime.tryParse('${v['creado_en']}') case final f?) Fechas.hora(f.toLocal()),
                  if (d.puedeGestionar) '${v['registrado_por'] ?? ''}',
                  if (v['anulada_en'] != null) 'Anulada',
                ].where((x) => x.isNotEmpty).join(' · '),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(plata((v['monto'] as num?) ?? num.parse('${v['monto']}')), style: const TextStyle(fontWeight: FontWeight.w800)),
                  if (!cerrada && v['anulada_en'] == null)
                    IconButton(tooltip: 'Anular', icon: const Icon(Symbols.close_rounded), onPressed: () => _anular(context, v)),
                ],
              ),
            ),
          if (ventas.isEmpty)
            TarjetaCrear(
              icono: Symbols.payments_rounded,
              seccion: 'eventos',
              titulo: 'Todavía no hay ventas',
              texto: 'Cuando se venda una entrada o algo del evento, aparece aquí.',
            ),
          if (d.puedeGestionar && !cerrada && ventas.isNotEmpty) ...[
            const SizedBox(height: 18),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () => _cerrar(context, cuentas, porCuenta),
              icon: const Icon(Symbols.lock_rounded),
              label: const Text('Cerrar la caja y pasar a Finanzas'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _vender(BuildContext context, List<Map<String, dynamic>> cuentas) async {
    final monto = TextEditingController(), detalle = TextEditingController();
    var concepto = 'entrada';
    String? cuenta = cuentas.where((c) => c['tipo'] == 'efectivo').firstOrNull?['id'] as String? ?? cuentas.firstOrNull?['id'] as String?;
    final ok = await abrirFormulario<bool>(
      context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(c).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Anotar venta', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final x in datos.conceptos.entries)
                    ChoiceChip(label: Text(x.value), selected: concepto == x.key, onSelected: (_) => set(() => concepto = x.key)),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: monto,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                decoration: const InputDecoration(labelText: 'Monto'),
              ),
              const SizedBox(height: 10),
              Text(
                '¿Dónde entró la plata?',
                style: TextStyle(fontWeight: FontWeight.w700, color: c.pivot.texto),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final x in cuentas)
                    ChoiceChip(label: Text('${x['nombre']}'), selected: cuenta == x['id'], onSelected: (_) => set(() => cuenta = '${x['id']}')),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: detalle,
                decoration: const InputDecoration(labelText: 'Detalle (opcional)', hintText: 'Ej. 2 camisetas talla M'),
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Guardar')),
            ],
          ),
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      final r = await sesion.api.post('cajaEncuentro', {
        'id': datos.id,
        'accion': 'vender',
        'adminToken': sesion.adminToken,
        'datos': jsonEncode({'concepto': concepto, 'monto': monto.text, 'cuentaId': cuenta, 'detalle': detalle.text}),
      });
      if (!context.mounted) return;
      if (r['exito'] != true) return _avisar(context, '${r['error'] ?? 'No se pudo guardar.'}', error: true);
      _avisar(context, 'Venta anotada.');
      await alCambiar();
    } catch (_) {
      if (context.mounted) _avisar(context, 'Sin conexión: la venta no se guardó.', error: true);
    }
  }

  Future<void> _anular(BuildContext context, Map<String, dynamic> v) async {
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Anular esta venta?'),
        content: const Text('Queda en la lista como anulada y no pasa a Finanzas.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Anular')),
        ],
      ),
    );
    if (ok != true) return;
    await sesion.api.post('cajaEncuentro', {
      'id': datos.id,
      'accion': 'anular',
      'adminToken': sesion.adminToken,
      'datos': jsonEncode({'id': v['id']}),
    });
    await alCambiar();
  }

  Future<void> _cerrar(BuildContext context, List<Map<String, dynamic>> cuentas, Map porCuenta) async {
    String cuenta(Object? id) => '${cuentas.firstWhere((c) => c['id'] == id, orElse: () => const {'nombre': 'Cuenta'})['nombre']}';
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Cerrar la caja?'),
        content: Text(
          'Pasa a Finanzas como ingresos con la etiqueta "${datos.nombre}":\n\n'
          '${porCuenta.entries.map((e) => '• ${cuenta(e.key)}: ${plata(e.value as num)}').join('\n')}\n\n'
          'Después no se pueden anotar más ventas.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Cerrar y pasar')),
        ],
      ),
    );
    if (ok == true) await hacer('cerrarCaja', const {}, ok: 'Caja cerrada: los ingresos ya están en Finanzas.');
  }
}

/// Invitaciones a torneos de otras ligas (Pivots de la liga invitada).
class TarjetaInvitacionesTorneo extends StatefulWidget {
  const TarjetaInvitacionesTorneo({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<TarjetaInvitacionesTorneo> createState() => _TarjetaInvitacionesTorneoState();
}

class _TarjetaInvitacionesTorneoState extends State<TarjetaInvitacionesTorneo> {
  List<Map<String, dynamic>> _l = const [];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.sesion.api.get('invitacionesTorneo', {'adminToken': widget.sesion.adminToken});
      if (mounted) setState(() => _l = [for (final x in (r['invitaciones'] as List? ?? const [])) (x as Map).cast<String, dynamic>()]);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final pendientes = _l.where((x) => x['estado'] == 'pendiente').length;
    return AnimatedSize(
      duration: Movimiento.medio,
      alignment: Alignment.topCenter,
      child: _l.isEmpty
          ? const SizedBox(width: double.infinity)
          : Card(
              margin: const EdgeInsets.only(bottom: 10),
              color: pendientes > 0 ? PivotExpresivo.informativa(p) : null,
              child: ListTile(
                leading: Icon(Symbols.emoji_events_rounded, color: pendientes > 0 ? p.sobreSuave : p.marcaTexto),
                title: Text(
                  'Torneos de otras ligas',
                  style: TextStyle(fontWeight: FontWeight.w700, color: pendientes > 0 ? p.sobreSuave : p.texto),
                ),
                subtitle: Text(
                  pendientes > 0 ? '$pendientes ${pendientes == 1 ? 'invitación' : 'invitaciones'} por responder' : 'Horarios de los torneos a los que van',
                  style: TextStyle(color: pendientes > 0 ? p.sobreSuave : p.textoSecundario),
                ),
                trailing: const Icon(Symbols.chevron_right_rounded),
                onTap: () async {
                  await SubAjustes.abrir<void>(context, InvitacionesTorneoScreen(sesion: widget.sesion));
                  await _cargar();
                },
              ),
            ),
    );
  }
}

class InvitacionesTorneoScreen extends StatefulWidget {
  const InvitacionesTorneoScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<InvitacionesTorneoScreen> createState() => _InvitacionesTorneoScreenState();
}

class _InvitacionesTorneoScreenState extends State<InvitacionesTorneoScreen> {
  List<Map<String, dynamic>>? _l;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final r = await widget.sesion.api.get('invitacionesTorneo', {'adminToken': widget.sesion.adminToken});
      if (mounted) setState(() => _l = [for (final x in (r['invitaciones'] as List? ?? const [])) (x as Map).cast<String, dynamic>()]);
    } catch (_) {
      if (mounted) setState(() => _l = const []);
    }
  }

  Future<void> _responder(Map<String, dynamic> i, bool acepta) async {
    final equipo = TextEditingController();
    final personas = TextEditingController();
    if (acepta) {
      final ok = await abrirFormulario<bool>(
        context,
        builder: (c) => Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(c).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Aceptar: ${(i['encuentro'] as Map)['nombre']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              TextField(
                controller: equipo,
                decoration: const InputDecoration(labelText: '¿Qué equipo va? (opcional)', hintText: 'Ej. A, B, Travel team'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: personas,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: '¿Cuántas personas van? (opcional)'),
              ),
              const SizedBox(height: 8),
              Text(
                'Después crea el evento en tu calendario para que tu equipo se postule y armen el roster.',
                style: TextStyle(fontSize: 13, color: c.pivot.textoSecundario),
              ),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Aceptar la invitación')),
            ],
          ),
        ),
      );
      if (ok != true) return;
    } else {
      final ok = await mostrarDialogo<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('¿Rechazar la invitación?'),
          content: const Text('Le avisamos a la liga que organiza que no pueden ir.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Rechazar')),
          ],
        ),
      );
      if (ok != true) return;
    }
    try {
      final r = await widget.sesion.api.post('invitacionesTorneo', {
        'accion': 'responder',
        'id': i['id'],
        'acepta': acepta,
        'equipo': equipo.text,
        'personas': personas.text,
        'adminToken': widget.sesion.adminToken,
      });
      if (!mounted) return;
      _avisar(
        context,
        r['exito'] == true ? (acepta ? '¡Listo! Ya figuran como inscritos.' : 'Invitación rechazada.') : '${r['error']}',
        error: r['exito'] != true,
      );
      await _cargar();
    } catch (_) {
      if (mounted) _avisar(context, 'Sin conexión: intenta de nuevo.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _l;
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Torneos de otras ligas', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: l == null
          ? Esqueleto(forma: FormaEsqueleto.tarjetas, arriba: aireArriba(context))
          : RefreshIndicator(
              onRefresh: _cargar,
              child: ListView(
                padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
                children: [
                  if (l.isEmpty)
                    TarjetaCrear(
                      icono: Symbols.diversity_3_rounded,
                      seccion: 'eventos',
                      titulo: 'No hay invitaciones',
                      texto: 'Las invitaciones a torneos de otras ligas aparecen aquí.',
                    ),
                  for (final i in l) _tarjeta(i, p),
                ],
              ),
            ),
    );
  }

  Widget _tarjeta(Map<String, dynamic> i, PivotPaleta p) {
    final e = (i['encuentro'] as Map?) ?? const {};
    final inicio = DateTime.tryParse('${e['inicio'] ?? ''}')?.toLocal();
    final partidos = [for (final x in (i['partidos'] as List? ?? const [])) x as Map];
    final pendiente = i['estado'] == 'pendiente';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Organiza ${i['organiza']}',
              style: TextStyle(color: p.textoSecundario, fontWeight: FontWeight.w600),
            ),
            Text('${e['nombre']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              [
                _formatos['${e['formato']}'] ?? '',
                if (inicio != null) '${Fechas.corta(inicio)} a las ${Fechas.hora(inicio)}',
                if ('${e['lugar'] ?? ''}'.isNotEmpty) '${e['lugar']}',
                if (e['cuota'] != null) 'Inscripción ${plata(num.parse('${e['cuota']}'))}',
              ].where((x) => x.isNotEmpty).join(' · '),
              style: TextStyle(color: p.textoSecundario),
            ),
            if ('${i['mensaje'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('"${i['mensaje']}"', style: const TextStyle(fontStyle: FontStyle.italic)),
            ],
            if ((i['equipos'] as List? ?? const []).isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Equipos: ${(i['equipos'] as List).join(', ')}', style: TextStyle(fontSize: 13.5, color: p.textoSecundario)),
            ],
            if (partidos.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final x in partidos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${_horaDe(x['inicio'])}  ${x['a']} vs ${x['b']}'
                    '${x['puntosA'] != null ? '  ${x['puntosA']} – ${x['puntosB']}' : ''}${x['estado'] == 'en_juego' ? '  · en juego' : ''}',
                    style: TextStyle(fontWeight: x['estado'] == 'en_juego' ? FontWeight.w800 : FontWeight.w500),
                  ),
                ),
            ],
            const SizedBox(height: 10),
            if (pendiente)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: () => _responder(i, false), child: const Text('No podemos')),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(onPressed: () => _responder(i, true), child: const Text('Aceptar')),
                  ),
                ],
              )
            else
              Etiqueta(texto: 'Aceptaron', icono: Symbols.check_circle_rounded),
          ],
        ),
      ),
    );
  }
}

String _horaDe(Object? iso) {
  final h = DateTime.tryParse('${iso ?? ''}');
  return h == null ? '—' : Fechas.hora(h.toLocal());
}
