import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ajustes/componentes.dart' show SubAjustes;
import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/esqueleto.dart';
import '../core/tema.dart';
import '../core/campo_busqueda.dart';
import '../core/vidrio.dart';
import '../sesion/sesion.dart';
import 'cobro_equipo_screen.dart' show ReservasReglasScreen, ClaseBienvenidaScreen, EstadosScreen;
import 'editores_liga.dart' show numeroLiga, guardarReglaLiga;
import 'vencimiento_screen.dart' show VencimientoScreen;
import 'periodos_sin_cobro_screen.dart' show PeriodosSinCobroScreen, textoPeriodosSinCobro;
import 'recompensas_asistencia.dart' show RecompensaAsistenteScreen, RecompensasRepo;
import '../finanzas/cobros_screen.dart' show CobrosScreen;
import 'categorias_screen.dart' show HistorialAjustesScreen, LogoEquipo, ReglasDeEquipo, editarCorteEquipos, textoCorteExplicacion, tuCasoCorte;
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
/// si la regla le aplica, o Â«No te aplicaÂ» y por quÃ©.
class ReglasLigaScreen extends StatefulWidget {
  const ReglasLigaScreen({super.key, required this.sesion, this.equipo, this.resaltar});
  final Sesion sesion;

  /// Abre con las reglas de ese equipo desplegadas (desde el equipo).
  final String? equipo;

  /// Regla que se abre y se marca al entrar desde el buscador de Liga
  /// (Victor, 2026-12-09). En la liga es el id o el tÃ­tulo de la tarjeta; en
  /// un equipo, la clave de la regla (`ReglasDeEquipo.resaltar`).
  final String? resaltar;

  @override
  State<ReglasLigaScreen> createState() => _ReglasLigaScreenState();
}

class _ReglasLigaScreenState extends State<ReglasLigaScreen> with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>>? _t;
  List<Map<String, dynamic>> _sugerencias = const [];

  /// Sugerencias que la persona descartÃ³, guardadas en el telÃ©fono (Victor, 2026-12-05).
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
  bool _buscando = false;
  final _buscador = TextEditingController();
  final _focoBuscador = FocusNode();
  final _scrollEquipos = ScrollController();
  bool _selectorFijo = false;
  bool _selectorAbierto = false;
  bool _corteAbierto = false;
  final _kCorte = GlobalKey();
  final _kCorteLiga = GlobalKey();
  Map<String, dynamic>? _corte;
  /// El corte que rige en cada equipo (`cortePorEquipo` del servidor). Un
  /// equipo sin configuraciÃ³n propia trae la de la liga ya aplicada.
  Map<String, Map<String, dynamic>> _cortePorEquipo = const {};
  Map<String, dynamic>? _miCaso;

  @override
  void dispose() {
    ReglasDeEquipo.abrioRegla.removeListener(_cerrarCorte);
    _scrollEquipos.dispose();
    _buscador.dispose();
    _focoBuscador.dispose();
    super.dispose();
  }

  void _cerrarCorte() {
    if (mounted && _corteAbierto) setState(() => _corteAbierto = false);
  }

  /// Sin tildes ni mayÃºsculas, para buscar Â«cuotaÂ» o Â«ponerse al diaÂ».
  static String _plano(String s) {
    const de = 'Ã¡Ã©Ã­Ã³ÃºÃ¼Ã±ÃÃ‰ÃÃ“ÃšÃœÃ‘', a = 'aeiouunAEIOUUN';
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

  /// Tipo de regla para filtros (Victor, 2026-12-09).
  String? _tipoRegla(Map<String, dynamic> t) {
    final id = '${t['id']}';
    if (['deuda', 'sinCobro', 'cupon'].contains(id)) return 'cobros';
    if (['racha', 'tolerancia', 'rectificaciones'].contains(id)) return 'asistencia';
    if (['minimo', 'privacidad', 'tecnico', 'cuentas'].contains(id)) return 'equipos';
    return null;
  }

  bool _gestiona = false;
  String? _error;
  final _abiertas = <String>{};
  String? _filtroTipo; // null=todos, 'cobros', 'asistencia', 'equipos'

  Sesion get s => widget.sesion;

  @override
  void initState() {
    super.initState();
    // Si llega de una regla de un equipo, esa queda marcada (Victor, 2026-12-09).
    if (widget.equipo != null) _resaltar = widget.resaltar?.toLowerCase();
    _cargar();
    _leerDescartadas();
    _contarActivas();
    _cargarEquipos();
    _cargarPagoTecnico();
    _cargarCorte();
    _scrollEquipos.addListener(() {
      if (!_scrollEquipos.hasClients) return;
      final fijo = _scrollEquipos.offset > 140;
      if (fijo != _selectorFijo && mounted) setState(() => _selectorFijo = fijo);
    });
    // Si se abre una regla de un equipo, Â«CuÃ¡ndo se aplicanÂ» se cierra.
    ReglasDeEquipo.abrioRegla.addListener(_cerrarCorte);
  }

  Future<void> _cargarCorte() async {
    try {
      final r = await Future.wait([
        s.api.post('miCasoEquipo', const {}),
        if (s.adminToken != null) s.api.get('getReglasLiga', {'adminToken': s.adminToken}) else Future.value(const <String, dynamic>{}),
      ]);
      if (!mounted) return;
      setState(() {
        if (r[0]['exito'] == true) _miCaso = Map<String, dynamic>.from(r[0]);
        final c = r[1]['corte'];
        if (c is Map) _corte = Map<String, dynamic>.from(c);
        final porEquipo = r[1]['cortePorEquipo'];
        if (porEquipo is Map) {
          _cortePorEquipo = {
            for (final e in porEquipo.entries)
              if (e.value is Map) '${e.key}': Map<String, dynamic>.from(e.value as Map),
          };
        }
      });
    } catch (_) {}
  }

  /// Pago al equipo tÃ©cnico (solo con acceso a Finanzas), para su tarjeta.
  Map<String, dynamic>? _pagoTec;

  Future<void> _cargarPagoTecnico() async {
    if (!s.esAdmin || s.adminToken == null) return;
    try {
      final r = await s.api.post('adminPagoCoaches', {'adminToken': s.adminToken, 'accion': 'ver'});
      if (r['exito'] == false || !mounted) return;
      setState(() => _pagoTec = Map<String, dynamic>.from((r['regla'] as Map?) ?? const {}));
    } catch (_) {}
  }

  /// Tarjetas que arma la app con las reglas de la liga (Victor, 2026-12-07):
  /// lo que antes estaba en MÃ¡s reglas de la liga y en Armar las reglas con
  /// preguntas, con el mismo estilo (quÃ© dice, en la liga, tu caso y Cambiar).
  /// Las que solo le sirven a quien organiza no se muestran al resto.
  List<Map<String, dynamic>> _locales(ConfigLiga c) {
    final r = c.reglas;
    final racha = (r['racha'] as Map?) ?? const {};
    final cada = (racha['cada'] as num?)?.toInt() ?? 3, pts = (racha['puntos'] as num?)?.toInt() ?? 2;
    String n(int v, String uno, String varios) => '$v ${v == 1 ? uno : varios}';
    final tol = c.toleranciaMin, minimo = c.eventosMinPersonas, ver = c.rankingVisible;
    final tecnico = r['coachActivo'] != false;
    final pt = _pagoTec;
    final liga = (pt?['liga'] as Map?) ?? const {};
    final pagoTexto = pt == null
        ? null
        : pt['activa'] == false
        ? 'No, es voluntario.'
        : liga['modo'] == 'fijo'
        ? 'SÃ­, ${c.moneda} ${liga['monto'] ?? 0} por cada entrenamiento dado.'
        : 'SÃ­, el ${liga['porcentaje'] ?? 25} % de lo que se cobra cada mes, repartido por entrenamiento dado.';
    return [
      {
        'id': 'deuda',
        'titulo': 'Si alguien debe',
        'regla': [
          switch (c.deudaModo) {
            'bloqueo' => 'Quien debe ve una pantalla de pago al abrir la app y no puede usarla hasta pagar o mandar su comprobante.',
            'no' => 'A quien debe no se le avisa nada; solo se aplican las clases de gracia de cada equipo.',
            _ => 'Quien debe puede usar la app; al marcar AsistirÃ© ve cuÃ¡nto debe y el botÃ³n para pagar.',
          },
        ],
        'liga': [
          'Solo cuenta lo que la app tiene registrado.',
          'El equipo tÃ©cnico y las personas exentas nunca se bloquean. Quien ya mandÃ³ su comprobante puede seguir usando la app.',
        ],
        'tuyo': [
          switch (c.deudaModo) {
            'bloqueo' => 'Si te queda algo por pagar, al abrir la app verÃ¡s cuÃ¡nto debes y tendrÃ¡s que pagar o mandar tu comprobante para seguir.',
            'no' => 'Si te queda algo por pagar, la app no te bloquea ni te avisa al marcar AsistirÃ©.',
            _ => 'Si te queda algo por pagar, al marcar AsistirÃ© verÃ¡s cuÃ¡nto debes y el botÃ³n para pagar.',
          },
        ],
        'cambiar': () => _elegirDeuda(c),
      },
      {
        'id': 'sinCobro',
        'titulo': 'Meses sin cobro',
        'regla': [textoPeriodosSinCobro(c)],
        'cambiar': () => SubAjustes.abrir<void>(context, PeriodosSinCobroScreen(config: c, equipos: [for (final e in _equipos) '${e['nombre']}'])),
      },
      if (_gestiona)
        {
          'id': 'cupon',
          'titulo': 'Clase gratis de bienvenida',
          'regla': [
            !c.cuponBienvenida
                ? 'Las personas nuevas no tienen clase gratis.'
                : 'Cada persona nueva tiene una clase gratis para probar.${c.cuponVuelve ? ' Si cancela a tiempo, la vuelve a tener.' : ' Si cancela, ya no la tiene.'}',
          ],
          'cambiar': () => SubAjustes.abrir<void>(context, ClaseBienvenidaScreen(config: c)),
        },
      {
        'id': 'racha',
        'titulo': 'Racha de asistencia',
        'regla': [
          pts == 0
              ? 'La racha estÃ¡ apagada: venir seguido no suma puntos extra.'
              : 'Cada ${n(cada, 'asistencia seguida', 'asistencias seguidas')} suman ${n(pts, 'punto extra', 'puntos extra')}. Una falta vuelve a empezar la cuenta; un evento cancelado no la corta.',
        ],
        'liga': ['Cuentan a horario y tarde. Un cambio rige desde que lo guardas; los puntos ya ganados no cambian.'],
        if (pts > 0) 'tuyo': ['Si vienes a ${n(cada, 'entrenamiento', 'entrenamientos')} seguidos, sumas ${n(pts, 'punto extra', 'puntos extra')} ese mes.'],
        'cambiar': () => _editarRacha(c, cada, pts),
      },
      {
        'id': 'tolerancia',
        'titulo': 'Llegadas tarde',
        'regla': [
          tol == 0
              ? 'Al tomar lista, cualquier llegada despuÃ©s de la hora se sugiere como Tarde.'
              : 'Quien llega hasta ${n(tol, 'minuto', 'minutos')} despuÃ©s de la hora cuenta a horario. DespuÃ©s, al tomar lista se sugiere marcar Tarde.',
        ],
        'liga': ['Es una sugerencia: quien toma lista decide.'],
        'tuyo': [
          tol == 0
              ? 'Si llegas despuÃ©s de la hora, tu asistencia puede quedar como Tarde.'
              : 'Si llegas mÃ¡s de ${n(tol, 'minuto', 'minutos')} tarde, tu asistencia puede quedar como Tarde.',
        ],
        'cambiar': () => numeroLiga(context, c, 'Tolerancia para llegadas tarde', 'toleranciaMin', tol, 0, 120, 'minutos'),
      },
      {
        'id': 'rectificaciones',
        'titulo': 'Corregir una asistencia',
        'regla': ['Si una asistencia quedÃ³ mal tomada, se puede pedir que se corrija. Se revisa en un mÃ¡ximo de ${n(c.rectificacionDias, 'dÃ­a', 'dÃ­as')}.'],
        'tuyo': ['Si ves un error en tu asistencia, puedes pedir que se corrija y un Pivot lo revisa.'],
        'cambiar': () => numeroLiga(context, c, 'DÃ­as para revisar una correcciÃ³n', 'rectificacionDias', c.rectificacionDias, 1, 60, 'dÃ­as'),
      },
      if (_gestiona)
        {
          'id': 'minimo',
          'titulo': 'Pocas personas en un evento',
          'regla': [
            minimo == 0
                ? 'No se sugiere cancelar un evento por tener pocas personas.'
                : 'Si una hora antes hay menos de ${n(minimo, 'persona confirmada', 'personas confirmadas')}, la app sugiere cancelar el evento.',
          ],
          'liga': ['Es solo una sugerencia para quien organiza; nunca se cancela solo.'],
          'cambiar': () => numeroLiga(context, c, 'Sugerir cancelar con menos de', 'eventosMinPersonas', minimo, 0, 200, 'personas'),
        },
      {
        'id': 'privacidad',
        'titulo': 'Puntos de otras personas',
        'regla': [ver ? 'Todo el equipo ve los puntos de todas las personas.' : 'Cada persona solo ve sus propios puntos.'],
        'liga': ['Los Pivots siempre ven todo.'],
        'tuyo': [ver ? 'Ves tus puntos y los de las demÃ¡s personas.' : 'Solo ves tus puntos.'],
        'cambiar': () => _elegirPrivacidad(c),
      },
      if (_gestiona)
        {
          'id': 'tecnico',
          'titulo': 'Equipo tÃ©cnico',
          'regla': [
            tecnico ? 'La liga tiene equipo tÃ©cnico: arma los entrenamientos y sigue el progreso de cada persona.' : 'La liga no usa equipo tÃ©cnico por ahora.',
          ],
          if (tecnico && pagoTexto != null) 'liga': ['Â¿Se le paga al equipo tÃ©cnico por dar entrenamientos? $pagoTexto'],
          'cambiar': _abrirPerfil,
        },
      if (_gestiona)
        {
          'id': 'cuentas',
          'titulo': 'Cuentas de la liga',
          'regla': [
            r['finanzasActiva'] != false
                ? 'Las cuentas de la liga se llevan en Pivot: ingresos, gastos, saldos y cierre del aÃ±o.'
                : 'Las cuentas se llevan fuera de Pivot. Las cuotas y los pagos se registran igual.',
          ],
          'cambiar': _abrirPerfil,
        },
    ];
  }

  Future<void> _abrirPerfil() async {
    await SubAjustes.abrir<void>(context, PerfilLigaScreen(sesion: s));
    _cargar();
    _cargarPagoTecnico();
  }

  /// Si alguien debe: elegir en una hoja de abajo.
  Future<void> _elegirDeuda(ConfigLiga c) async {
    const opciones = [
      ('asistire', 'Aviso al marcar AsistirÃ©', 'Puede usar la app; al marcar AsistirÃ© ve cuÃ¡nto debe y el botÃ³n para pagar.'),
      ('bloqueo', 'Pantalla de pago al abrir la app', 'Al abrir la app ve cuÃ¡nto debe y no puede usarla hasta pagar o mandar su comprobante.'),
      ('no', 'No se le avisa', 'Solo se aplican las clases de gracia de cada equipo.'),
    ];
    final v = await _hoja<String>('Si alguien debe', [for (final (k, t, d) in opciones) (k, t, d, c.deudaModo == k)]);
    if (v == null || v == c.deudaModo || !mounted) return;
    await guardarReglaLiga(context, c, {'deudaModo': v});
  }

  Future<void> _elegirPrivacidad(ConfigLiga c) async {
    final v = await _hoja<bool>('Puntos de otras personas', [
      (true, 'Todo el equipo ve los puntos de todas las personas', null, c.rankingVisible),
      (false, 'Cada persona solo ve sus puntos', null, !c.rankingVisible),
    ]);
    if (v == null || v == c.rankingVisible || !mounted) return;
    await guardarReglaLiga(context, c, {'rankingVisible': v});
  }

  Future<T?> _hoja<T>(String titulo, List<(T, String, String?, bool)> ops) => showModalBottomSheet<T>(
    useRootNavigator: true,
    context: context,
    showDragHandle: true,
    builder: (h) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(titulo, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          ),
          for (final (v, t, d, elegida) in ops)
            ListTile(
              leading: Icon(elegida ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: h.pivot.marcaTexto),
              title: Text(t),
              subtitle: d == null ? null : Text(d),
              onTap: () => Navigator.of(h).pop(v),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );

  /// Racha: cada cuÃ¡ntas asistencias y cuÃ¡ntos puntos (0 = apagada). Sin teclado.
  Future<void> _editarRacha(ConfigLiga c, int cada0, int pts0) async {
    var cada = cada0, pts = pts0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) {
          Widget fila(String etiqueta, int v, int min, int max, void Function(int) f) => Row(
            children: [
              Expanded(child: Text(etiqueta)),
              IconButton(onPressed: v > min ? () => set(() => f(v - 1)) : null, icon: const Icon(Icons.remove_rounded)),
              SizedBox(
                width: 32,
                child: Text(
                  '$v',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(onPressed: v < max ? () => set(() => f(v + 1)) : null, icon: const Icon(Icons.add_rounded)),
            ],
          );
          return AlertDialog(
            title: const Text('Racha de asistencia'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                fila('Asistencias seguidas', cada, 2, 20, (v) => cada = v),
                fila('Puntos extra', pts, 0, 20, (v) => pts = v),
                const SizedBox(height: 8),
                Text(
                  pts == 0 ? 'Con 0 puntos la racha queda apagada.' : 'Rige desde hoy; los puntos ya ganados no cambian.',
                  style: TextStyle(color: d.pivot.textoSecundario),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
              FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Guardar')),
            ],
          );
        },
      ),
    );
    if (ok != true || (cada == cada0 && pts == pts0) || !mounted) return;
    await guardarReglaLiga(context, c, {
      'racha': {'cada': cada, 'puntos': pts},
    });
  }

  /// Abre una tarjeta y la trae a la vista (desde una sugerencia).
  final _kTarjetas = <String, GlobalKey>{};
  Future<void> _abrirTarjeta(String id) async {
    setState(() {
      _abiertas
        ..clear()
        ..add(id);
      // Â«CuÃ¡ndo se aplican los cambios de equipoÂ» tambiÃ©n se cierra sola
      // (Victor, 2026-12-08).
      _corteAbierto = false;
      // La marca del buscador dura hasta que se abre otra tarjeta (Victor,
      // 2026-12-09).
      if (_resaltada != id) _resaltada = null;
    });
    await Future<void>.delayed(Movimiento.medio);
    final ctx = _kTarjetas[id]?.currentContext;
    if (ctx != null && ctx.mounted) await Scrollable.ensureVisible(ctx, duration: Movimiento.medio, curve: Movimiento.curva, alignment: 0.1);
  }

  /// Abre y marca la tarjeta de la liga que pidiÃ³ el buscador (Victor,
  /// 2026-12-09): coincide por id o por tÃ­tulo.
  Future<void> _abrirReglaPedida(String pedido) async {
    if (_resaltadoHecho || _equipoSel != '__liga__') return;
    _resaltadoHecho = true;
    final q = _plano(pedido);
    if (q.isEmpty) return;
    final todas = [...?_t, ..._locales(ConfigLiga.de(s))];
    Map<String, dynamic>? t = todas.where((x) => _plano('${x['id']}') == q).firstOrNull;
    t ??= todas.where((x) => _plano('${x['id']} ${x['titulo']}').contains(q)).firstOrNull;
    if (t == null) return;
    final id = '${t['id']}';
    setState(() => _resaltada = id);
    await _abrirTarjeta(id);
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
      final pedido = widget.resaltar;
      if (pedido != null && _equipoSel == '__liga__') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _abrirReglaPedida(pedido);
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudieron cargar las reglas. Revisa tu conexiÃ³n.');
    }
  }

  /// QuÃ© ajuste cambia cada tarjeta (fila de ReglasScreen que se resalta).
  static const _ajustePorTarjeta = {
    'cuota': 'vencimiento',
    'clases': 'reservas',
    'premios': 'puntoExtra',
    'puntos': 'equipos:puntos por asistencia',
    'equipos': 'equipos:quÃ© pide',
    'ausencias': 'estados',
  };

  /// Equipos de la liga, para el selector de la vista de reglas (Victor, 2026-12-06).
  List<Map<String, dynamic>> _equipos = const [];

  /// QuÃ© se estÃ¡ viendo (Victor, 2026-12-09): '__liga__' = reglas de la liga,
  /// '__todos__' = reglas de todos los equipos, o el nombre de un equipo.
  /// Reemplaza a las dos pestaÃ±as de antes.
  late String? _equipoSel = widget.equipo ?? '__liga__';

  /// Regla a marcar en el desplegable de equipos al venir desde Cambiar.
  String? _resaltar;

  /// Tarjeta de la liga que el buscador pidiÃ³ abrir y marcar (Victor,
  /// 2026-12-09). Se limpia al abrir otra tarjeta.
  String? _resaltada;
  bool _resaltadoHecho = false;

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
  /// recargo en ligas chicas (Victor, 2026-12-06: solo con mÃ¡s de 25).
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

  /// TÃ­tulo corto de una sugerencia (Victor, 2026-12-06): el pÃ¡rrafo se abre al tocarla.
  static String _tituloSugerencia(Map<String, dynamic> x) {
    final propio = '${x['titulo'] ?? ''}'.trim();
    if (propio.isNotEmpty) return propio;
    return switch (_ajusteDeSugerencia('${x['texto']}')) {
      'vencimiento' => 'Fecha lÃ­mite de pago',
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
    if (x.contains('recargo') || x.contains('fecha lÃ­mite') || x.contains('vencimiento')) return 'vencimiento';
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
  /// pestaÃ±a Equipos; el resto abre su editor. Ya no se pasa por la vista vieja.
  Future<void> _irAjuste(String clave) async {
    // Lo de cada equipo (Victor, 2026-12-06): primero a quÃ© equipo, despuÃ©s a esa regla.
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
                      child: Text('Â¿A quÃ© equipo se lo cambias?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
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
          ('montos', 'CuÃ¡nto cuesta la cuota (Finanzas)', Icons.payments_outlined),
          ('fecha', 'Fecha lÃ­mite y recargo', Icons.event_busy_outlined),
        ]);
        if (op == 'montos') await abrir(CobrosScreen(sesion: s));
        if (op == 'fecha') await abrir(VencimientoScreen(config: c));
      case 'reservas':
        final op = await elegir(const [
          ('montos', 'CuÃ¡nto cuesta cada clase (Finanzas)', Icons.payments_outlined),
          ('reservas', 'CÃ³mo se reservan las clases', Icons.event_available_outlined),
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
      default:
        // Lo demÃ¡s (deudas, llegadas tarde, privacidadâ€¦) es una tarjeta mÃ¡s.
        if (clave.isNotEmpty) await _abrirTarjeta(clave);
    }
    _cargar();
  }

  /// FAB Â«Crear reglaÂ»: lo que se puede sumar como regla nueva.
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
            ListTile(leading: const Icon(Icons.groups_outlined), title: const Text('Requisitos de un equipo'), onTap: () => Navigator.pop(h, 'equipos')),
          ],
        ),
      ),
    );
    if (op != null && mounted) await _irAjuste(op);
  }

  /// Lo que se puede quitar de cada tarjeta: (texto del menÃº, quÃ© pasa, cambios).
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
                subtitle: Text('$titulo es parte de cÃ³mo funciona la liga. Se puede cambiar, no quitar.'),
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
        title: Text('Â¿${q.$1}?'),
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
    'deuda' => Icons.lock_clock_outlined,
    'sinCobro' => Icons.money_off_rounded,
    'cupon' => Icons.local_activity_outlined,
    'racha' => Icons.local_fire_department_outlined,
    'tolerancia' => Icons.timer_outlined,
    'rectificaciones' => Icons.fact_check_outlined,
    'minimo' => Icons.groups_2_outlined,
    'privacidad' => Icons.visibility_outlined,
    'tecnico' => Icons.sports_rounded,
    'cuentas' => Icons.account_balance_wallet_outlined,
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
    // Las que arma la app traen su propio Cambiar y no tienen tres puntos.
    final f = t['cambiar'] as Function?;
    final VoidCallback? cambiar = f == null ? null : () => f();
    return Padding(
      key: _kTarjetas.putIfAbsent(id, GlobalKey.new),
      padding: const EdgeInsets.only(bottom: 12),
      // La tarjeta que encontrÃ³ el buscador queda marcada con el borde de la
      // marca hasta que se abre otra (Victor, 2026-12-09).
      child: AnimatedContainer(
        duration: Movimiento.medio,
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          border: Border.all(color: _resaltada == id ? p.marcaTexto : Colors.transparent, width: 1.5),
        ),
        child: Material(
          color: p.tarjeta,
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
          // Una abierta a la vez con scroll al expandir (Victor, 2026-12-05).
          onTap: () => _abrirTarjeta(id),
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
                    if (_gestiona && cambiar == null)
                      IconButton(
                        tooltip: 'Opciones de la regla',
                        icon: Icon(Icons.more_vert_rounded, color: p.textoSecundario),
                        onPressed: () => _opcionesRegla(id, '${t['titulo']}'),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                // QuÃ© dice: siempre a la vista.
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
                                // Atajo dentro de Â«Tu casoÂ», sutil (Victor, 2026-12-05).
                                extra: id == 'ausencias'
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
                                    onPressed: cambiar ?? () => _irAjuste(_ajustePorTarjeta[id] ?? ''),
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
      ),
    );
  }

  void _abrirBusqueda() {
    setState(() => _buscando = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focoBuscador.requestFocus();
    });
  }

  /// Filtros de tipo, en hoja (Victor, 2026-12-09). Solo opciones.
  Future<void> _abrirFiltros() async {
    final pal = context.pivot;
    final elegido = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Filtrar por tipo', style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            ),
            for (final (clave, texto) in const [
              ('todas', 'Todas las reglas'),
              ('cobros', 'Cobros'),
              ('asistencia', 'Asistencia'),
              ('equipos', 'Equipos'),
            ])
              ListTile(
                title: Text(texto),
                trailing: (_filtroTipo ?? 'todas') == clave ? Icon(Icons.check_rounded, color: pal.marcaTexto) : null,
                onTap: () => Navigator.pop(c, clave),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (elegido == null || !mounted) return;
    setState(() => _filtroTipo = elegido == 'todas' ? null : elegido);
  }

  void _cerrarBusqueda() {
    _focoBuscador.unfocus();
    setState(() {
      _buscando = false;
      _busca = '';
      _buscador.clear();
    });
  }

  Widget _resultadosBusqueda(BuildContext context, List<Map<String, dynamic>> l) {
    final p = context.pivot;
    final todasLiga = [...l, ..._locales(ConfigLiga.de(s))].where(_coincide).toList();
    final q = _plano(_busca.trim());
    final palabras = q.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final deEquipos = _gestiona
        ? ReglasDeEquipo.entradasBusqueda(_equipos, ConfigLiga.de(s), conFinanzas: s.tieneArea('finanzas')).where((e) {
            final t = _plano('${e.equipo} ${e.titulo} ${e.texto}');
            return palabras.every(t.contains);
          }).toList()
        : const <({String equipo, String clave, String titulo, String texto})>[];
    final corteTexto = _plano('CuÃ¡ndo se aplican los cambios de equipo revisar antes automÃ¡tico corte ascenso descenso');
    final coincideCorte = _gestiona && palabras.every(corteTexto.contains);
    if (todasLiga.isEmpty && deEquipos.isEmpty && !coincideCorte) {
      return Center(
        key: const ValueKey('sin-resultados'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No hay reglas que digan "${_busca.trim()}". Prueba con otra palabra.',
            textAlign: TextAlign.center,
            style: TextStyle(color: p.textoSecundario),
          ),
        ),
      );
    }
    return ListView(
      key: const ValueKey('resultados'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
      children: [
        if (todasLiga.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text('LIGA', style: PivotEstilos.tituloSeccion(p)),
          ),
          for (final t in todasLiga)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: p.tarjeta,
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: Icon(_icono('${t['id']}'), color: p.marcaTexto),
                  title: Text('${t['titulo']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(_lineas(t['regla']).join(' '), maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    final id = '${t['id']}';
                    _cerrarBusqueda();
                    _abrirTarjeta(id);
                  },
                ),
              ),
            ),
        ],
        if (deEquipos.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Text('EQUIPOS', style: PivotEstilos.tituloSeccion(p)),
          ),
          for (final e in deEquipos)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: p.tarjeta,
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  title: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                        child: Text(
                          e.equipo,
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.sobreSuave),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          e.titulo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  subtitle: Text(e.texto, maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    _cerrarBusqueda();
                    setState(() {
                      _equipoSel = e.equipo;
                      _resaltar = e.clave.toLowerCase();
                      _selectorAbierto = false;
                    });
                  },
                ),
              ),
            ),
        ],
        if (coincideCorte) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Text('CAMBIOS DE EQUIPO', style: PivotEstilos.tituloSeccion(p)),
          ),
          Material(
            color: p.tarjeta,
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: Icon(Icons.event_repeat_rounded, color: p.marcaTexto),
              title: const Text('CuÃ¡ndo se aplican los cambios de equipo', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Revisar antes o AutomÃ¡tico'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () async {
                _cerrarBusqueda();
                setState(() => _corteAbierto = true);
                await Future<void>.delayed(Movimiento.largo);
                final esLiga = _equipoSel == null || _equipoSel == '__liga__' || !_equipos.any((e) => '${e['nombre']}' == _equipoSel);
                final ctx = (esLiga ? _kCorteLiga : _kCorte).currentContext;
                if (ctx != null && ctx.mounted) await Scrollable.ensureVisible(ctx, duration: Movimiento.medio, curve: Movimiento.curva);
              },
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = _t;
    final buscandoActivo = _buscando && _busca.trim().isNotEmpty;
    return PopScope(
      canPop: !_buscando,
      onPopInvokedWithResult: (hizo, _) {
        if (!hizo && _buscando) _cerrarBusqueda();
      },
      child: Scaffold(
        floatingActionButton: _gestiona && _t != null && !buscandoActivo
            ? FloatingActionButton.extended(onPressed: _crearRegla, icon: const Icon(Icons.add_rounded), label: const Text('Crear regla'))
            : null,
        appBar: AppBar(
          // Vidrio como el resto de las barras (Victor, 2026-12-09).
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          flexibleSpace: const Vidrio(child: SizedBox.expand()),
          leading: _buscando ? IconButton(tooltip: 'Cerrar bÃºsqueda', icon: const Icon(Icons.arrow_back_rounded), onPressed: _cerrarBusqueda) : null,
          title: AnimatedSwitcher(
            duration: Movimiento.corto,
            child: _buscando
                // Buscador compartido, con el alto Ãºnico de la app
                // (Victor, 2026-12-09).
                ? CampoBusqueda(
                    key: const ValueKey('campo'),
                    controller: _buscador,
                    focusNode: _focoBuscador,
                    hint: 'Buscar en reglas y equiposâ€¦',
                    autofocus: true,
                    onChanged: (v) => setState(() => _busca = v),
                  )
                : const Align(
                    key: ValueKey('titulo'),
                    alignment: Alignment.centerLeft,
                    child: Text('Reglas'),
                  ),
          ),
          // Buscador e Historial fijos juntos en la barra superior (Victor, 2026-12-08).
          actions: [
            if (_buscando && _busca.isNotEmpty)
              IconButton(
                tooltip: 'Borrar texto',
                icon: const Icon(Icons.close_rounded),
                onPressed: () => setState(() {
                  _buscador.clear();
                  _busca = '';
                }),
              )
            else if (!_buscando && l != null)
              IconButton(tooltip: 'Buscar', icon: const Icon(Icons.search_rounded), onPressed: _abrirBusqueda),
            // Filtros por tipo entre la lupa y el historial (Victor, 2026-12-09):
            // sirven para la liga y para los equipos, asÃ­ que no van adentro
            // de ninguna de las dos listas.
            if (_gestiona) ...[
              // Mismo Ã­cono de filtros que el resto de la app y en hoja
              // (Victor, 2026-12-09).
              IconButton(
                tooltip: 'Filtrar por tipo de regla',
                icon: Badge(
                  isLabelVisible: _filtroTipo != null,
                  smallSize: 8,
                  child: const Icon(Icons.tune_rounded),
                ),
                onPressed: _abrirFiltros,
              ),
              IconButton(
                tooltip: 'Historial de cambios',
                icon: const Icon(Icons.history_rounded),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HistorialAjustesScreen(sesion: s))),
              ),
            ],
          ],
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
                : buscandoActivo
                ? _resultadosBusqueda(context, l)
                : !_gestiona
                ? _listaLiga(context, l)
                : _vistaGestion(context, l),
          ),
        ),
      ),
    );
  }

  Widget _listaLiga(BuildContext context, List<Map<String, dynamic>> l) =>
      ListenableBuilder(key: const ValueKey('l'), listenable: ConfigLiga.de(s), builder: (context, _) => _listaLigaCuerpo(context, l));

  Widget _listaLigaCuerpo(BuildContext context, List<Map<String, dynamic>> l) => RefreshIndicator(
    onRefresh: _cargar,
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: _contenidoLiga(context, l),
    ),
  );

  /// Tarjetas de las reglas de la liga y sus accesos, sin el ListView propio:
  /// asÃ­ se ven igual en la vista con selector (Toda la liga) para Pivots.
  List<Widget> _contenidoLiga(BuildContext context, List<Map<String, dynamic>> l, {Widget? extra}) => [
        // Â«AsÃ­ funciona tu ligaÂ» se quitÃ³ para Pivots: no agregaba (Victor, 2026-12-05).
        if (!_gestiona)
          const BannerAyuda(clave: 'ayuda_reglas_de_la_liga', titulo: 'Â¿QuÃ© reglas tiene la liga?', texto: 'Cada tarjeta dice la regla y cÃ³mo te afecta. Toca una para ver tu caso.'),
        // Reglas mÃ¡s usadas el mes pasado y a quiÃ©n (2026-12-04).
        if (_gestiona && _usadas.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text('REGLAS MÃS USADAS EN ${_mesPasado.toUpperCase()}', style: PivotEstilos.tituloSeccion(context.pivot)),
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
                        'Se aplicÃ³ a: ${(u['quienes'] as List? ?? const []).join(', ')}',
                        style: TextStyle(height: 1.4, color: context.pivot.textoSecundario),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        // Sugerencias segÃºn cÃ³mo estÃ¡ armada la liga (2026-12-04).
        // Sin encabezado y descartables (Victor, 2026-12-05).
        if (_gestiona && _sugerencias.any(_sugerenciaVisible)) ...[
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
        // Los filtros por tipo estÃ¡n en la barra superior (Victor, 2026-12-09);
        // acÃ¡ solo queda el espacio antes de las tarjetas.
        const SizedBox(height: 2),
        // Todas las reglas como tarjetas (Victor, 2026-12-07): las del servidor y
        // las que arma la app; sin MÃ¡s reglas de la liga ni Armar con preguntas.
        for (final t in [...l, ..._locales(ConfigLiga.de(s))].where(_coincide).where((t) => _tipoRegla(t) == _filtroTipo || _filtroTipo == null)) _tarjeta(context, t),
        ?extra,
        const SizedBox(height: 80),
  ];

  /// Vista de reglas para quien gestiona: un solo selector arriba (Reglas de
  /// la liga o las de un equipo) en vez de dos pestaÃ±as (Victor, 2026-12-09),
  /// fijo y mÃ¡s chico al scrollear; abajo, las reglas de lo elegido y, en un
  /// equipo, Â«CuÃ¡ndo se aplican los cambios de equipoÂ».
  Widget _vistaGestion(BuildContext context, List<Map<String, dynamic>> l) {
    final p = context.pivot;
    final nombres = [for (final e in _equipos) '${e['nombre']}'];
    final opciones = <String>['__liga__', ...nombres];
    final elegido = opciones.contains(_equipoSel) ? _equipoSel! : '__liga__';
    final esEquipo = elegido != '__liga__';
    final equipoActual = esEquipo ? _equipos.where((e) => '${e['nombre']}' == elegido).firstOrNull : null;
    final titulo = elegido == '__liga__' ? 'Reglas de la liga' : 'Reglas de $elegido';
    // Filtro activo, ya como conjunto para pasarlo a las reglas de cada equipo.
    final filtros = _filtroTipo == null ? const <String>{} : {_filtroTipo!};
    // El corte que se muestra es el del equipo elegido (Victor, 2026-12-09);
    // en Â«Reglas de la ligaÂ», el global. Sin configuraciÃ³n propia, el equipo
    // trae la de la liga ya aplicada.
    final corteVista = esEquipo ? (_cortePorEquipo[elegido] ?? _corte) : _corte;

    return Stack(
      children: [
        ListView(
          controller: _scrollEquipos,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            Material(
                color: p.suave,
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InkWell(
                      onTap: () => setState(() => _selectorAbierto = !_selectorAbierto),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                        child: Row(
                          children: [
                            if (esEquipo)
                              LogoEquipo(nombre: elegido, url: equipoActual?['logo'] as String?, tamano: 36)
                            else
                              Icon(
                                elegido == '__liga__' ? Icons.public_rounded : Icons.groups_rounded,
                                size: 36,
                                color: p.sobreSuave,
                              ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'ESTÃS VIENDO',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: p.sobreSuave.withValues(alpha: 0.78)),
                                  ),
                                  Text(
                                    titulo,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.sobreSuave),
                                  ),
                                ],
                              ),
                            ),
                            AnimatedRotation(
                              turns: _selectorAbierto ? 0.5 : 0,
                              duration: Movimiento.medio,
                              child: Icon(Icons.expand_more_rounded, color: p.sobreSuave),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Plegable(
                      abierto: _selectorAbierto,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                        child: Column(
                          children: [
                            _opcionVista(
                              etiqueta: 'Reglas de la liga',
                              icono: Icons.public_rounded,
                              elegido: elegido == '__liga__',
                              onTap: () => setState(() {
                                _equipoSel = '__liga__';
                                _resaltar = null;
                                _selectorAbierto = false;
                              }),
                            ),
                            if (_equipos.isNotEmpty) const Divider(height: 1),
                            for (final eq in _equipos)
                              _opcionVista(
                                etiqueta: '${eq['nombre']}',
                                logo: eq['logo'] as String?,
                                elegido: elegido == '${eq['nombre']}',
                                onTap: () => setState(() {
                                  _equipoSel = '${eq['nombre']}';
                                  _resaltar = null;
                                  _selectorAbierto = false;
                                }),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            if (elegido == '__liga__')
              AnimatedSwitcher(
                duration: Movimiento.medio,
                transitionBuilder: Movimiento.fundido,
                child: Column(
                  key: const ValueKey('liga'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _contenidoLiga(context, l,
                      extra: Padding(
                        key: _kCorteLiga,
                        padding: const EdgeInsets.only(top: 2),
                        child: _tarjetaCorte(context, titulo: 'CuÃ¡ndo se aplican los cambios de la liga', corte: corteVista, equipo: null),
                      )),
                ),
              )
            else
              AnimatedSwitcher(
                duration: Movimiento.medio,
                transitionBuilder: Movimiento.fundido,
                child: ReglasDeEquipo(
                  key: ValueKey('$elegido|$_resaltar|$_filtroTipo'),
                  sesion: s,
                  nombre: elegido,
                  resaltar: _resaltar,
                  filtrosTipo: filtros,
                ),
              ),
            // En un equipo, Â«CuÃ¡ndo se aplicanÂ» espera a que sus reglas hayan
            // cargado y muestra el corte de ese equipo (Victor, 2026-12-09).
            if (esEquipo)
              ValueListenableBuilder<bool>(
                valueListenable: ReglasDeEquipo.cargado,
                builder: (_, listo, _) => AnimatedSwitcher(
                  duration: Movimiento.medio,
                  transitionBuilder: Movimiento.fundido,
                  child: !listo
                      ? const SizedBox.shrink()
                      : Padding(
                          key: _kCorte,
                          padding: const EdgeInsets.only(top: 2),
                          child: _tarjetaCorte(context, titulo: 'CuÃ¡ndo se aplican los cambios de $elegido', corte: corteVista, equipo: elegido),
                        ),
                ),
              ),
          ],
        ),
        Positioned(
          top: 8,
          left: 16,
          right: 16,
          child: IgnorePointer(
            ignoring: !_selectorFijo,
            child: AnimatedSlide(
              offset: _selectorFijo ? Offset.zero : const Offset(0, -0.35),
              duration: Movimiento.corto,
              curve: Movimiento.curva,
              child: AnimatedOpacity(
                opacity: _selectorFijo ? 1 : 0,
                duration: Movimiento.corto,
                // Con vidrio, como el resto de las barras (Victor, 2026-12-09).
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                  child: Vidrio(
                    child: Material(
                      color: p.suave.withValues(alpha: 0.72),
                      elevation: 0,
                      child: InkWell(
                    onTap: () async {
                      setState(() => _selectorAbierto = true);
                      await _scrollEquipos.animateTo(0, duration: Movimiento.medio, curve: Movimiento.curva);
                    },
                    // MÃ¡s alto que antes para que se lea bien (Victor, 2026-12-08).
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
                      child: Row(
                        children: [
                          if (esEquipo)
                            LogoEquipo(nombre: elegido, url: equipoActual?['logo'] as String?, tamano: 28)
                          else
                            Icon(elegido == '__liga__' ? Icons.public_rounded : Icons.groups_rounded, size: 28, color: p.sobreSuave),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              titulo,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.sobreSuave),
                            ),
                          ),
                          Text(
                            'Cambiar',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.marcaTexto),
                          ),
                          const SizedBox(width: 2),
                          Icon(Icons.keyboard_arrow_up_rounded, size: 18, color: p.marcaTexto),
                        ],
                      ),
                    ),
                  ),
                ),
                ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Tarjeta Â«CuÃ¡ndo se aplican los cambios de equipoÂ» (Victor, 2026-12-09):
  /// muestra y edita el corte de la liga (`equipo` null) o el de un equipo.
  Widget _tarjetaCorte(BuildContext context, {required String titulo, required Map<String, dynamic>? corte, required String? equipo}) {
    final p = context.pivot;
    final modo = '${corte?['modo'] ?? 'revisar'}';
    final dia = (corte?['dia'] as num?)?.toInt() ?? 1;
    final aviso = (corte?['avisoDias'] as num?)?.toInt() ?? 7;
    final auto = corte?['autoAprobar'] != false;

    Widget opcion(String clave, String t, String sub) {
      final activa = modo == clave;
      return Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: activa ? p.suave : p.fondo,
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          border: activa ? Border.all(color: p.marca.withValues(alpha: 0.4)) : null,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(activa ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, size: 20, color: activa ? p.marcaTexto : p.textoSecundario),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: activa ? p.sobreSuave : p.texto)),
                  const SizedBox(height: 2),
                  Text(sub, style: TextStyle(fontSize: 13, height: 1.35, color: activa ? p.sobreSuave : p.textoSecundario)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Material(
      color: p.tarjeta,
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _corteAbierto = !_corteAbierto),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.event_repeat_rounded, color: p.marcaTexto),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      titulo,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _corteAbierto ? 0.5 : 0,
                    duration: Movimiento.medio,
                    child: Icon(Icons.expand_more_rounded, color: p.textoSecundario),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                modo == 'auto'
                    ? 'AutomÃ¡tico: apenas alguien cumple o deja de cumplir.'
                    : 'Revisar antes: llega la lista antes del dÃ­a $dia de cada mes.',
                style: TextStyle(height: 1.4, color: p.texto),
              ),
              Plegable(
                abierto: _corteAbierto,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    opcion(
                      'revisar',
                      'Revisar antes',
                      'Los cambios llegan a Notificaciones antes del dÃ­a de corte para aprobarlos o dejarlos como estÃ¡n.',
                    ),
                    opcion('auto', 'AutomÃ¡tico', 'Se aplican solos, sin revisiÃ³n.'),
                    const SizedBox(height: 10),
                    Text(
                      textoCorteExplicacion(modo, dia, aviso, auto),
                      style: TextStyle(fontSize: 13.5, height: 1.4, color: p.textoSecundario),
                    ),
                    Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: p.fondo, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TU CASO',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: p.textoSecundario),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tuCasoCorte(_equipos, _miCaso, modo, dia, aviso, auto),
                            style: TextStyle(height: 1.4, color: p.texto),
                          ),
                        ],
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: TextButton.icon(
                          onPressed: () async {
                            final res = await editarCorteEquipos(context, s, _equipos, corte: corte, equipo: equipo);
                            if (!mounted || res == null) return;
                            // VacÃ­o = el equipo volviÃ³ a la de la liga: se
                            // recarga en vez de pisar el mapa (Victor, 2026-12-09).
                            if (res.isNotEmpty) {
                              setState(() {
                                if (equipo == null) {
                                  _corte = res;
                                } else {
                                  _cortePorEquipo = {..._cortePorEquipo, equipo: res};
                                }
                              });
                            }
                            _cargarCorte();
                          },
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
    );
  }

  /// Una opciÃ³n del selector de Reglas: Toda la liga, Todos los equipos o un
  /// equipo con su logo (Victor, 2026-12-09).
  Widget _opcionVista({
    required String etiqueta,
    required bool elegido,
    required VoidCallback onTap,
    IconData? icono,
    String? logo,
  }) {
    final p = context.pivot;
    return InkWell(
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 2),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: elegido ? p.tarjeta.withValues(alpha: 0.7) : Colors.transparent,
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 2),
        ),
        child: Row(
          children: [
            if (logo != null && logo.isNotEmpty)
              LogoEquipo(nombre: etiqueta, url: logo, tamano: 30)
            else if (icono != null)
              Icon(icono, size: 30, color: p.sobreSuave)
            else
              const SizedBox(width: 30),
            const SizedBox(width: 10),
            Expanded(child: Text(etiqueta, style: TextStyle(fontWeight: FontWeight.w700, color: p.sobreSuave))),
            if (elegido) Icon(Icons.check_rounded, size: 20, color: p.marcaTexto),
          ],
        ),
      ),
    );
  }
}
