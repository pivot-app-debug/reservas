import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ajustes/componentes.dart' show SubAjustes;
import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/esqueleto.dart';
import '../core/tema.dart';
import '../sesion/sesion.dart';
import 'reglas_screen.dart';
import 'cobro_equipo_screen.dart' show ReservasReglasScreen, ClaseBienvenidaScreen, EstadosScreen, TiposEventoScreen;
import 'vencimiento_screen.dart' show VencimientoScreen;
import 'periodos_sin_cobro_screen.dart' show PeriodosSinCobroScreen;
import 'recompensas_asistencia.dart' show RecompensaAsistenteScreen, RecompensasRepo;
import '../finanzas/cobros_screen.dart' show CobrosScreen;
import 'categorias_screen.dart' show HistorialAjustesScreen, ReglasDeEquipo, editarCorteEquipos;
import '../eventos/anticipada_screen.dart';
import '../eventos/eventos_repo.dart';
import '../core/movimiento.dart';
import '../core/config_liga.dart';
import 'recompensas_screen.dart' show textoRecompensa, RecompensasPagoScreen;
import '../equipo/equipo_repo.dart';
import '../liga/perfil_liga.dart' show PerfilLigaScreen;

/// Reglas de la liga en tarjetas (Victor, 2026-12-04; claude/reglas-en-tarjetas.md):
/// seis temas en frases completas. El servidor (`reglasLiga`) arma los textos:
/// quien gestiona reglas ve ejemplos de la liga; quien consulta, su caso solo
/// si la regla le aplica, o «No te aplica» y por qué.
class ReglasLigaScreen extends StatefulWidget {
  const ReglasLigaScreen({super.key, required this.sesion, this.equipo});
  final Sesion sesion;

  /// Abre con las reglas de ese equipo desplegadas (desde el equipo).
  final String? equipo;

  @override
  State<ReglasLigaScreen> createState() => _ReglasLigaScreenState();
}

class _ReglasLigaScreenState extends State<ReglasLigaScreen> with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>>? _t;
  List<Map<String, dynamic>> _sugerencias = const [];

  /// Sugerencias que la persona descartó, guardadas en el teléfono (Victor, 2026-12-05).
  Set<String> _descartadas = {};
  static const _claveDescartadas = 'reglas_sugerencias_descartadas';

  Future<void> _leerDescartadas() async {
    try {
      final pr = await SharedPreferences.getInstance();
      if (mounted) setState(() => _descartadas = (pr.getStringList(_claveDescartadas) ?? const []).toSet());
    } catch (_) {}
  }

  Future<void> _descartar(String texto) async {
    setState(() => _descartadas = {..._descartadas, texto});
    try {
      final pr = await SharedPreferences.getInstance();
      await pr.setStringList(_claveDescartadas, _descartadas.toList());
    } catch (_) {}
  }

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
    _leerDescartadas();
    _contarActivas();
    _cargarEquipos();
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

  /// Qué ajuste cambia cada tarjeta (fila de ReglasScreen que se resalta).
  static const _ajustePorTarjeta = {
    'cuota': 'vencimiento',
    'clases': 'reservas',
    'premios': 'puntoExtra',
    'puntos': 'equipos:puntos por asistencia',
    'equipos': 'equipos:qué pide',
    'ausencias': 'estados',
  };

  /// Equipos de la liga, para la pestaña Equipos (Victor, 2026-12-06).
  List<Map<String, dynamic>> _equipos = const [];
  late String? _equipoSel = widget.equipo;

  /// Regla a marcar en la pestaña Equipos al venir desde Cambiar.
  String? _resaltar;
  late final _pestanas = TabController(length: 2, vsync: this, initialIndex: widget.equipo == null ? 0 : 1);
  final _kMas = GlobalKey();

  Future<void> _cargarEquipos() async {
    try {
      final r = await s.api.get('getTiers', {'adminToken': s.adminToken});
      if (!mounted) return;
      setState(
        () => _equipos = [
          for (final t in (r['tiers'] as List? ?? const []))
            if (t is Map<String, dynamic>) t,
        ]..sort((a, b) => ((a['orden'] as num?) ?? 0).compareTo((b['orden'] as num?) ?? 0)),
      );
    } catch (_) {}
  }

  /// Personas activas de la liga (todos los equipos), para no sugerir un
  /// recargo en ligas chicas (Victor, 2026-12-06: solo con más de 25).
  int? _activas;
  final _sugAbiertas = <String>{};

  Future<void> _contarActivas() async {
    try {
      final repo = EquipoRepo.de(s);
      if (repo.personas == null) await repo.cargar();
      if (mounted) setState(() => _activas = (repo.personas ?? const []).where((x) => !x.inactivx).length);
    } catch (_) {}
  }

  bool _sugerenciaVisible(Map<String, dynamic> x) {
    final t = '${x['texto']}';
    if (_descartadas.contains(t)) return false;
    if (t.toLowerCase().contains('recargo') && (_activas == null || _activas! <= 25)) return false;
    return true;
  }

  /// Título corto de una sugerencia (Victor, 2026-12-06): el párrafo se abre al tocarla.
  static String _tituloSugerencia(Map<String, dynamic> x) {
    final propio = '${x['titulo'] ?? ''}'.trim();
    if (propio.isNotEmpty) return propio;
    return switch (_ajusteDeSugerencia('${x['texto']}')) {
      'vencimiento' => 'Fecha límite de pago',
      'cupon' => 'Clase de bienvenida',
      'reservas' => 'Clases sueltas',
      'puntoExtra' => 'Recompensas',
      'deuda' => 'Deudas',
      'tolerancia' => 'Llegadas tarde',
      'sinCobro' => 'Meses sin cobro',
      'equipos' => 'Equipos y puntos',
      _ => 'Una idea para tu liga',
    };
  }

  /// Ajuste de una sugerencia, por lo que dice.
  static String _ajusteDeSugerencia(String t) {
    final x = t.toLowerCase();
    if (x.contains('recargo') || x.contains('fecha límite') || x.contains('vencimiento')) return 'vencimiento';
    if (x.contains('bienvenida') || x.contains('clase gratis')) return 'cupon';
    if (x.contains('reserva') || x.contains('por clase') || x.contains('clases sueltas')) return 'reservas';
    if (x.contains('recompensa') || x.contains('premio') || x.contains('a tiempo')) return 'puntoExtra';
    if (x.contains('debe') || x.contains('deuda')) return 'deuda';
    if (x.contains('tarde') || x.contains('tolerancia')) return 'tolerancia';
    if (x.contains('sin cobro') || x.contains('vacaciones')) return 'sinCobro';
    if (x.contains('equipo') || x.contains('puntos')) return 'equipos';
    return '';
  }

  /// Cambiar lleva directo al editor de esa regla (Victor, 2026-12-06): los
  /// montos de la cuota y de la clase, a Finanzas; lo de cada equipo, a la
  /// pestaña Equipos; el resto abre su editor. Ya no se pasa por la vista vieja.
  Future<void> _irAjuste(String clave) async {
    // Lo de cada equipo (Victor, 2026-12-06): primero a qué equipo, después a esa regla.
    if (clave.startsWith('equipos')) {
      final nombres = [for (final e in _equipos) '${e['nombre']}'];
      final eq = nombres.length <= 1
          ? nombres.firstOrNull
          : await showModalBottomSheet<String>(
              context: context,
              showDragHandle: true,
              builder: (h) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Text('¿A qué equipo se lo cambias?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
                    for (final n in nombres) ListTile(leading: const Icon(Icons.groups_outlined), title: Text(n), onTap: () => Navigator.pop(h, n)),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            );
      if (eq == null || !mounted) return;
      final i = clave.indexOf(':');
      setState(() {
        _equipoSel = eq;
        _resaltar = i < 0 ? null : clave.substring(i + 1);
      });
      _pestanas.animateTo(1);
      return;
    }
    final c = ConfigLiga.de(s);
    Future<void> abrir(Widget w) => SubAjustes.abrir<void>(context, w);
    Future<String?> elegir(List<(String, String, IconData)> ops) => showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [for (final (k, t, i) in ops) ListTile(leading: Icon(i), title: Text(t), onTap: () => Navigator.pop(h, k))],
        ),
      ),
    );
    switch (clave) {
      case 'vencimiento':
        final op = await elegir(const [
          ('montos', 'Cuánto cuesta la cuota (Finanzas)', Icons.payments_outlined),
          ('fecha', 'Fecha límite y recargo', Icons.event_busy_outlined),
        ]);
        if (op == 'montos') await abrir(CobrosScreen(sesion: s));
        if (op == 'fecha') await abrir(VencimientoScreen(config: c));
      case 'reservas':
        final op = await elegir(const [
          ('montos', 'Cuánto cuesta cada clase (Finanzas)', Icons.payments_outlined),
          ('reservas', 'Cómo se reservan las clases', Icons.event_available_outlined),
        ]);
        if (op == 'montos') await abrir(CobrosScreen(sesion: s));
        if (op == 'reservas') await abrir(ReservasReglasScreen(config: c));
      case 'cupon':
        await abrir(ClaseBienvenidaScreen(config: c));
      case 'puntoExtra':
        await abrir(RecompensasPagoScreen(config: c));
      case 'recompensaNueva':
        await abrir(RecompensaAsistenteScreen(repo: RecompensasRepo(s), equipos: [for (final e in _equipos) '${e['nombre']}']));
      case 'sinCobro':
        await abrir(PeriodosSinCobroScreen(config: c, equipos: [for (final e in _equipos) '${e['nombre']}']));
      case 'estados':
        await abrir(EstadosScreen(config: c));
      case 'tiposEvento':
        await abrir(TiposEventoScreen(config: c));
      default:
        // Lo demás (deudas, tolerancia, privacidad…) está en Más reglas de la liga.
        _pestanas.animateTo(0);
        final ctx = _kMas.currentContext;
        if (ctx != null) await Scrollable.ensureVisible(ctx, duration: Movimiento.medio, curve: Movimiento.curva);
    }
    _cargar();
  }

  /// FAB «Crear regla»: lo que se puede sumar como regla nueva.
  Future<void> _crearRegla() async {
    final op = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.emoji_events_outlined),
              title: const Text('Una recompensa'),
              subtitle: const Text('Puntos, clases o descuentos por asistir'),
              onTap: () => Navigator.pop(h, 'recompensaNueva'),
            ),
            ListTile(leading: const Icon(Icons.money_off_rounded), title: const Text('Meses o periodos sin cobro'), onTap: () => Navigator.pop(h, 'sinCobro')),
            ListTile(leading: const Icon(Icons.category_outlined), title: const Text('Un tipo de evento'), onTap: () => Navigator.pop(h, 'tiposEvento')),
            ListTile(leading: const Icon(Icons.groups_outlined), title: const Text('Requisitos de un equipo'), onTap: () => Navigator.pop(h, 'equipos')),
          ],
        ),
      ),
    );
    if (op != null && mounted) await _irAjuste(op);
  }

  /// Lo que se puede quitar de cada tarjeta: (texto del menú, qué pasa, cambios).
  List<(String, String, Map<String, Object?>)> _quitables(String id) {
    final c = ConfigLiga.de(s);
    final r = c.recompensaPago;
    return [
      if (id == 'cuota' && c.cuotaRecargo > 0)
        ('Quitar el recargo', 'Desde ahora no se suma recargo a las cuotas que se paguen tarde. Lo ya cobrado no cambia.', {'cuotaRecargo': 0}),
      if (id == 'clases' && c.cuponBienvenida)
        (
          'Quitar la clase gratis de bienvenida',
          'Las personas nuevas ya no reciben una clase gratis. Las que ya la tienen la conservan.',
          {'cuponBienvenida': false},
        ),
      if (id == 'premios' && r['activa'] != false && textoRecompensa(r).isNotEmpty)
        (
          'Quitar la recompensa por pagar a tiempo',
          'Desde ahora nadie recibe la recompensa por pagar a tiempo. Lo ya dado no cambia.',
          {
            'recompensaPago': {...r, 'activa': false},
          },
        ),
    ];
  }

  Future<void> _opcionesRegla(String id, String titulo) async {
    final quitar = _quitables(id);
    final op = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Icons.tune_rounded), title: const Text('Cambiar esta regla'), onTap: () => Navigator.pop(h, -1)),
            for (final (i, q) in quitar.indexed)
              ListTile(leading: const Icon(Icons.remove_circle_outline_rounded), title: Text(q.$1), onTap: () => Navigator.pop(h, i)),
            if (quitar.isEmpty)
              ListTile(
                enabled: false,
                leading: const Icon(Icons.info_outline_rounded),
                title: const Text('Esta regla no se puede quitar'),
                subtitle: Text('$titulo es parte de cómo funciona la liga. Se puede cambiar, no quitar.'),
              ),
          ],
        ),
      ),
    );
    if (op == null || !mounted) return;
    if (op == -1) return _irAjuste(_ajustePorTarjeta[id] ?? '');
    final q = quitar[op];
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿${q.$1}?'),
        content: Text('${q.$2} Es un cambio importante para toda la liga.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Quitar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ConfigLiga.de(s).guardarReglas(q.$3);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Listo. La regla ya no se aplica.')));
      await _cargar();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo quitar.')));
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

  Widget _bloque(BuildContext context, String titulo, List<String> lineas, {bool destacado = false, Widget? extra}) {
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
          ?extra,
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
          // Una abierta a la vez (Victor, 2026-12-05).
          onTap: () => setState(() {
            final era = abierta;
            _abiertas.clear();
            if (!era) _abiertas.add(id);
          }),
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
                      duration: Movimiento.medio,
                      child: Icon(Icons.expand_more_rounded, color: p.textoSecundario),
                    ),
                    // Tres puntos para cambiar o quitar la regla (Victor, 2026-12-06).
                    if (_gestiona)
                      IconButton(
                        tooltip: 'Opciones de la regla',
                        icon: Icon(Icons.more_vert_rounded, color: p.textoSecundario),
                        onPressed: () => _opcionesRegla(id, '${t['titulo']}'),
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
                  duration: Movimiento.medio,
                  curve: Movimiento.curva,
                  alignment: Alignment.topCenter,
                  child: !abierta
                      ? const SizedBox(width: double.infinity)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_gestiona) _bloque(context, 'EN LA LIGA', _lineas(t['liga']), destacado: true),
                            _bloque(context, 'EN CADA EQUIPO', _lineas(t['equipos'])),
                            if (t['noAplica'] != null)
                              _bloque(context, 'TU CASO', ['${t['noAplica']}'])
                            else
                              _bloque(
                                context,
                                'TU CASO',
                                _lineas(t['tuyo']),
                                // Atajo dentro de «Tu caso», sutil (Victor, 2026-12-05).
                                extra: _icono(id) == Icons.flight_takeoff_rounded
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 6),
                                        child: TextButton.icon(
                                          style: TextButton.styleFrom(
                                            padding: EdgeInsets.zero,
                                            minimumSize: const Size(0, 36),
                                            alignment: Alignment.centerLeft,
                                          ),
                                          onPressed: () => SubAjustes.abrir<void>(context, AnticipadaScreen(repo: EventosRepo(s))),
                                          icon: const Icon(Icons.event_available_outlined, size: 18),
                                          label: const Text('Crea una asistencia anticipada'),
                                        ),
                                      )
                                    : null,
                              ),
                            if (_gestiona)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: TextButton.icon(
                                    // Lleva al ajuste exacto y lo resalta (Victor, 2026-12-05).
                                    onPressed: () => _irAjuste(_ajustePorTarjeta[id] ?? ''),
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
      floatingActionButton: _gestiona && _t != null
          ? FloatingActionButton.extended(onPressed: _crearRegla, icon: const Icon(Icons.add_rounded), label: const Text('Crear regla'))
          : null,
      appBar: AppBar(
        title: const Text('Reglas'),
        // Liga y Equipos (Victor, 2026-12-06).
        bottom: _gestiona
            ? TabBar(
                controller: _pestanas,
                tabs: const [
                  Tab(text: 'Liga'),
                  Tab(text: 'Equipos'),
                ],
              )
            : null,
      ),
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: Movimiento.medio,
          child: l == null
              ? (_error == null
                    // Skeleton en vez de la rueda de carga (Victor, 2026-12-05).
                    ? const Esqueleto(key: ValueKey('c'), arriba: 8)
                    : Center(
                        key: const ValueKey('e'),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(_error!, textAlign: TextAlign.center),
                        ),
                      ))
              : !_gestiona
              ? _listaLiga(context, l)
              : TabBarView(key: const ValueKey('t'), controller: _pestanas, children: [_listaLiga(context, l), _listaEquipos(context)]),
        ),
      ),
    );
  }

  Widget _listaLiga(BuildContext context, List<Map<String, dynamic>> l) => RefreshIndicator(
    key: const ValueKey('l'),
    onRefresh: _cargar,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        // «Así funciona tu liga» se quitó para Pivots: no agregaba (Victor, 2026-12-05).
        if (!_gestiona)
          const BannerAyuda(titulo: '¿Qué reglas tiene la liga?', texto: 'Cada tarjeta dice la regla y cómo te afecta. Toca una para ver tu caso.'),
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
              'No hay reglas que digan "${_busca.trim()}". Prueba con otra palabra.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.pivot.textoSecundario),
            ),
          ),
        // Reglas más usadas el mes pasado y a quién (2026-12-04).
        if (_gestiona && _busca.trim().isEmpty && _usadas.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text('REGLAS MÁS USADAS EN ${_mesPasado.toUpperCase()}', style: PivotEstilos.tituloSeccion(context.pivot)),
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
        // Sin encabezado y descartables (Victor, 2026-12-05).
        if (_gestiona && _busca.trim().isEmpty && _sugerencias.any(_sugerenciaVisible)) ...[
          for (final x in _sugerencias.where(_sugerenciaVisible))
            Builder(
              builder: (context) {
                final p = context.pivot;
                final texto = '${x['texto']}';
                final abierta = _sugAbiertas.contains(texto);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: p.suave,
                    borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InkWell(
                          onTap: () => setState(() => abierta ? _sugAbiertas.remove(texto) : _sugAbiertas.add(texto)),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
                            child: Row(
                              children: [
                                Icon(Icons.lightbulb_outline_rounded, color: p.sobreSuave),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    _tituloSugerencia(x),
                                    style: TextStyle(fontWeight: FontWeight.w800, color: p.sobreSuave),
                                  ),
                                ),
                                AnimatedRotation(
                                  turns: abierta ? 0.5 : 0,
                                  duration: Movimiento.medio,
                                  child: Icon(Icons.expand_more_rounded, color: p.sobreSuave),
                                ),
                                IconButton(
                                  tooltip: 'Descartar',
                                  icon: Icon(Icons.close_rounded, color: p.sobreSuave),
                                  onPressed: () => _descartar(texto),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Plegable(
                          abierto: abierta,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(52, 0, 16, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(texto, style: TextStyle(height: 1.4, color: p.sobreSuave)),
                                const SizedBox(height: 8),
                                FilledButton.tonal(onPressed: () => _irAjuste(_ajusteDeSugerencia(texto)), child: const Text('Ir al ajuste')),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          const SizedBox(height: 6),
        ],
        for (final t in l.where(_coincide)) _tarjeta(context, t),
        // Reglas de cada equipo aquí mismo, en desplegables (Victor, 2026-12-06):
        // todas las reglas en un solo lugar.
        // Lo que antes estaba en la vista vieja, aquí mismo y con sus editores (Victor, 2026-12-06).
        if (_gestiona && _busca.trim().isEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Text('MÁS REGLAS DE LA LIGA', style: PivotEstilos.tituloSeccion(context.pivot)),
          ),
          ReglasScreen(key: _kMas, sesion: s, embebido: true),
          const SizedBox(height: 12),
        ],
        // El historial de cambios vive en Reglas, con el equipo en una pastilla (Victor, 2026-12-05).
        if (_gestiona && _busca.trim().isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Material(
              color: context.pivot.tarjeta,
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: Icon(Icons.history_rounded, color: context.pivot.marcaTexto),
                title: const Text('Historial de cambios'),
                subtitle: const Text('Qué cambió en las reglas y en cada equipo, y quién lo hizo'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HistorialAjustesScreen(sesion: s))),
              ),
            ),
          ),
        // Perfil de la liga vive aquí (Victor, 2026-12-06): son las mismas
        // reglas, armadas respondiendo preguntas.
        if (_gestiona && _busca.trim().isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Material(
              color: context.pivot.tarjeta,
              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: Icon(Icons.quiz_outlined, color: context.pivot.marcaTexto),
                title: const Text('Armar las reglas con preguntas'),
                subtitle: const Text('El perfil de la liga: respondes y las reglas se ajustan'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  await SubAjustes.abrir<void>(context, PerfilLigaScreen(sesion: s));
                  _cargar();
                },
              ),
            ),
          ),
        const SizedBox(height: 80),
      ],
    ),
  );

  /// Pestaña Equipos: pastillas para elegir el equipo y sus reglas debajo.
  Widget _listaEquipos(BuildContext context) {
    final p = context.pivot;
    final nombres = [for (final e in _equipos) '${e['nombre']}'];
    final elegido = nombres.contains(_equipoSel) ? _equipoSel! : nombres.firstOrNull;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final n in nombres)
              ChoiceChip(
                showCheckmark: false,
                label: Text(n),
                selected: n == elegido,
                onSelected: (_) => setState(() {
                  _equipoSel = n;
                  _resaltar = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (elegido != null)
          AnimatedSwitcher(
            duration: Movimiento.medio,
            transitionBuilder: Movimiento.fundido,
            child: ReglasDeEquipo(key: ValueKey('$elegido|$_resaltar'), sesion: s, nombre: elegido, resaltar: _resaltar),
          ),
        // Solo cuando ya se ven las reglas del equipo (Victor, 2026-12-06).
        ValueListenableBuilder<bool>(
          valueListenable: ReglasDeEquipo.cargado,
          builder: (_, listo, _) => AnimatedSwitcher(
            duration: Movimiento.medio,
            transitionBuilder: Movimiento.fundido,
            child: !listo
                ? const SizedBox.shrink()
                : Container(
                    margin: const EdgeInsets.only(top: 2),
                    decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                    padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.event_repeat_rounded, color: p.marcaTexto),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Cuándo se aplican los cambios de equipo',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('Cuándo se sube o baja de equipo, para todos los equipos.', style: TextStyle(height: 1.4, color: p.texto)),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(onPressed: () => editarCorteEquipos(context, s, _equipos), child: const Text('Cambiar')),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}
