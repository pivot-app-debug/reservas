import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ajustes/componentes.dart' show SubAjustes;
import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/esqueleto.dart';
import '../core/tema.dart';
import '../core/campo_busqueda.dart';
import '../core/vidrio.dart';
import '../core/hoja_vidrio.dart';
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

import 'package:material_symbols_icons/symbols.dart';

/// Reglas de la liga en tarjetas (Victor, 2026-12-04; claude/reglas-en-tarjetas.md):
/// seis temas en frases completas. El servidor (`reglasLiga`) arma los textos:
/// quien gestiona reglas ve ejemplos de la liga; quien consulta, su caso solo
/// si la regla le aplica, o «No te aplica» y por qué.
class ReglasLigaScreen extends StatefulWidget {
  const ReglasLigaScreen({super.key, required this.sesion, this.equipo, this.resaltar});
  final Sesion sesion;

  /// Abre con las reglas de ese equipo desplegadas (desde el equipo).
  final String? equipo;

  /// Regla que se abre y se marca al entrar desde el buscador de Liga
  /// (Victor, 2026-12-09). En la liga es el id o el título de la tarjeta; en
  /// un equipo, la clave de la regla (`ReglasDeEquipo.resaltar`).
  final String? resaltar;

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
  bool _buscando = false;
  final _buscador = TextEditingController();
  final _focoBuscador = FocusNode();
  final _scrollEquipos = ScrollController();
  bool _corteAbierto = false;
  final _kCorte = GlobalKey();
  final _kCorteLiga = GlobalKey();
  Map<String, dynamic>? _corte;

  /// El corte que rige en cada equipo (`cortePorEquipo` del servidor). Un
  /// equipo sin configuración propia trae la de la liga ya aplicada.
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

  /// Tipo de regla para filtros (Victor, 2026-12-09).
  String? _tipoRegla(Map<String, dynamic> t) {
    final id = '${t['id']}';
    if (['deuda', 'sinCobro', 'cupon'].contains(id)) return 'cobros';
    if (['racha', 'tolerancia', 'rectificaciones'].contains(id)) return 'asistencia';
    if (['minimo', 'privacidad', 'tecnico', 'cuentas', 'personal'].contains(id)) return 'equipos';
    return null;
  }

  bool _gestiona = false;
  String? _error;
  final _abiertas = <String>{};

  /// Tipos de regla que se están viendo (Victor, 2026-12-10): vacío = todos.
  /// Se eligen junto con el equipo en la hoja del control «Estás viendo».
  final Set<String> _filtros = {};
  static const _tiposRegla = <String, String>{'cobros': 'Cobros', 'asistencia': 'Asistencia', 'equipos': 'Equipos'};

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
    // Si se abre una regla de un equipo, «Cuándo se aplican» se cierra.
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

  /// Pago al equipo técnico (solo con acceso a Finanzas), para su tarjeta.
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
  /// lo que antes estaba en Más reglas de la liga y en Armar las reglas con
  /// preguntas, con el mismo estilo (qué dice, en la liga, tu caso y Cambiar).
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
        ? 'Sí, ${c.moneda} ${liga['monto'] ?? 0} por cada entrenamiento dado.'
        : 'Sí, el ${liga['porcentaje'] ?? 25} % de lo que se cobra cada mes, repartido por entrenamiento dado.';
    return [
      {
        'id': 'deuda',
        'titulo': 'Si alguien debe',
        'regla': [
          switch (c.deudaModo) {
            'bloqueo' => 'Quien debe ve una pantalla de pago al abrir la app y no puede usarla hasta pagar o mandar su comprobante.',
            'no' => 'A quien debe no se le avisa nada; solo se aplican las clases de gracia de cada equipo.',
            _ => 'Quien debe puede usar la app; al marcar Asistiré ve cuánto debe y el botón para pagar.',
          },
        ],
        'liga': [
          'Solo cuenta lo que la app tiene registrado.',
          'El equipo técnico y las personas exentas nunca se bloquean. Quien ya mandó su comprobante puede seguir usando la app.',
        ],
        'tuyo': [
          switch (c.deudaModo) {
            'bloqueo' => 'Si te queda algo por pagar, al abrir la app verás cuánto debes y tendrás que pagar o mandar tu comprobante para seguir.',
            'no' => 'Si te queda algo por pagar, la app no te bloquea ni te avisa al marcar Asistiré.',
            _ => 'Si te queda algo por pagar, al marcar Asistiré verás cuánto debes y el botón para pagar.',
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
              ? 'La racha está apagada: venir seguido no suma puntos extra.'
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
              ? 'Al tomar lista, cualquier llegada después de la hora se sugiere como Tarde.'
              : 'Quien llega hasta ${n(tol, 'minuto', 'minutos')} después de la hora cuenta a horario. Después, al tomar lista se sugiere marcar Tarde.',
        ],
        'liga': ['Es una sugerencia: quien toma lista decide.'],
        'tuyo': [
          tol == 0
              ? 'Si llegas después de la hora, tu asistencia puede quedar como Tarde.'
              : 'Si llegas más de ${n(tol, 'minuto', 'minutos')} tarde, tu asistencia puede quedar como Tarde.',
        ],
        'cambiar': () => numeroLiga(context, c, 'Tolerancia para llegadas tarde', 'toleranciaMin', tol, 0, 120, 'minutos'),
      },
      {
        'id': 'rectificaciones',
        'titulo': 'Corregir una asistencia',
        'regla': ['Si una asistencia quedó mal tomada, se puede pedir que se corrija. Se revisa en un máximo de ${n(c.rectificacionDias, 'día', 'días')}.'],
        'tuyo': ['Si ves un error en tu asistencia, puedes pedir que se corrija y un Pivot lo revisa.'],
        'cambiar': () => numeroLiga(context, c, 'Días para revisar una corrección', 'rectificacionDias', c.rectificacionDias, 1, 60, 'días'),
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
        'tuyo': [ver ? 'Ves tus puntos y los de las demás personas.' : 'Solo ves tus puntos.'],
        'cambiar': () => _elegirPrivacidad(c),
      },
      // Personal de liga: puntos y fondos de viaje (Victor, 2026-12-10).
      if (_gestiona)
        {
          'id': 'personal',
          'titulo': 'Personal de liga',
          'regla': [
            periodoActivo(r['personalPuntos']) ? 'El personal de liga suma puntos por asistencia.' : 'El personal de liga no suma puntos por asistencia.',
            periodoActivo(r['personalFondos'])
                ? 'El personal de liga recibe fondos de viaje, aunque su equipo no los reciba.'
                : 'El personal de liga recibe fondos de viaje solo si su equipo los recibe.',
            // Premios de racha y del mes (Victor, 2026-12-11).
            periodoActivo(r['personalPremios'])
                ? 'El personal de liga recibe premios de racha y del mes.'
                : 'El personal de liga no recibe premios de racha ni del mes.',
          ],
          'liga': ['Un cambio rige desde el día en que lo guardas: no cambia puntos ya ganados, fondos ya armados ni premios ya dados.'],
          'cambiar': () => _editarPersonal(c),
        },
      if (_gestiona)
        {
          'id': 'tecnico',
          'titulo': 'Equipo técnico',
          'regla': [
            tecnico ? 'La liga tiene equipo técnico: arma los entrenamientos y sigue el progreso de cada persona.' : 'La liga no usa equipo técnico por ahora.',
          ],
          if (tecnico && pagoTexto != null) 'liga': ['¿Se le paga al equipo técnico por dar entrenamientos? $pagoTexto'],
          'cambiar': _abrirPerfil,
        },
      if (_gestiona)
        {
          'id': 'cuentas',
          'titulo': 'Cuentas de la liga',
          'regla': [
            r['finanzasActiva'] != false
                ? 'Las cuentas de la liga se llevan en Pivot: ingresos, gastos, saldos y cierre del año.'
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
      ('asistire', 'Aviso al marcar Asistiré', 'Puede usar la app; al marcar Asistiré ve cuánto debe y el botón para pagar.'),
      ('bloqueo', 'Pantalla de pago al abrir la app', 'Al abrir la app ve cuánto debe y no puede usarla hasta pagar o mandar su comprobante.'),
      ('no', 'No se le avisa', 'Solo se aplican las clases de gracia de cada equipo.'),
    ];
    final v = await _hoja<String>('Si alguien debe', [for (final (k, t, d) in opciones) (k, t, d, c.deudaModo == k)]);
    if (v == null || v == c.deudaModo || !mounted) return;
    await guardarReglaLiga(context, c, {'deudaModo': v});
  }

  /// Personal de liga: puntos y fondos de viaje (Victor, 2026-12-10).
  Future<void> _editarPersonal(ConfigLiga c) async {
    final puntos0 = periodoActivo(c.reglas['personalPuntos']), fondos0 = periodoActivo(c.reglas['personalFondos']);
    final premios0 = periodoActivo(c.reglas['personalPremios']);
    var puntos = puntos0, fondos = fondos0, premios = premios0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: const Text('Personal de liga'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Suma puntos por asistencia'),
                value: puntos,
                onChanged: (v) => set(() => puntos = v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Recibe fondos de viaje'),
                subtitle: const Text('Aunque su equipo no los reciba'),
                value: fondos,
                onChanged: (v) => set(() => fondos = v),
              ),
              // Premios de racha y del mes (Victor, 2026-12-11).
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Recibe premios de racha y del mes'),
                value: premios,
                onChanged: (v) => set(() => premios = v),
              ),
              const SizedBox(height: 8),
              Text(
                'Rige desde hoy: los puntos ya ganados, los fondos ya armados y los premios ya dados no cambian.',
                style: TextStyle(color: d.pivot.textoSecundario),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Guardar')),
          ],
        ),
      ),
    );
    if (ok != true || (puntos == puntos0 && fondos == fondos0 && premios == premios0) || !mounted) return;
    await guardarReglaLiga(context, c, {
      if (puntos != puntos0) 'personalPuntosActivo': puntos,
      if (fondos != fondos0) 'personalFondosActivo': fondos,
      if (premios != premios0) 'personalPremiosActivo': premios,
    });
  }

  Future<void> _elegirPrivacidad(ConfigLiga c) async {
    final v = await _hoja<bool>('Puntos de otras personas', [
      (true, 'Todo el equipo ve los puntos de todas las personas', null, c.rankingVisible),
      (false, 'Cada persona solo ve sus puntos', null, !c.rankingVisible),
    ]);
    if (v == null || v == c.rankingVisible || !mounted) return;
    await guardarReglaLiga(context, c, {'rankingVisible': v});
  }

  Future<T?> _hoja<T>(String titulo, List<(T, String, String?, bool)> ops) => abrirHoja<T>(
    context,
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
              leading: Icon(elegida ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded, color: h.pivot.marcaTexto),
              title: Text(t),
              subtitle: d == null ? null : Text(d),
              onTap: () => Navigator.of(h).pop(v),
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );

  /// Racha: cada cuántas asistencias y cuántos puntos (0 = apagada). Sin teclado.
  Future<void> _editarRacha(ConfigLiga c, int cada0, int pts0) async {
    var cada = cada0, pts = pts0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) {
          Widget fila(String etiqueta, int v, int min, int max, void Function(int) f) => Row(
            children: [
              Expanded(child: Text(etiqueta)),
              IconButton(onPressed: v > min ? () => set(() => f(v - 1)) : null, icon: const Icon(Symbols.remove_rounded)),
              SizedBox(
                width: 32,
                child: Text(
                  '$v',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(onPressed: v < max ? () => set(() => f(v + 1)) : null, icon: const Icon(Symbols.add_rounded)),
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
      // «Cuándo se aplican los cambios de equipo» también se cierra sola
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

  /// Abre y marca la tarjeta de la liga que pidió el buscador (Victor,
  /// 2026-12-09): coincide por id o por título.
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

  /// Equipos de la liga, para el selector de la vista de reglas (Victor, 2026-12-06).
  List<Map<String, dynamic>> _equipos = const [];

  /// Qué se está viendo (Victor, 2026-12-09): '__liga__' = reglas de la liga,
  /// '__todos__' = reglas de todos los equipos, o el nombre de un equipo.
  /// Reemplaza a las dos pestañas de antes.
  late String? _equipoSel = widget.equipo ?? '__liga__';

  /// Regla a marcar en el desplegable de equipos al venir desde Cambiar.
  String? _resaltar;

  /// Tarjeta de la liga que el buscador pidió abrir y marcar (Victor,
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
    } catch (_) {
      // Sin la lista no se puede elegir equipo; se sigue mostrando la liga.
    } finally {
      // El esqueleto espera a saber si hay equipos (Victor, 2026-12-10): sin
      // esto, al entrar desde un equipo se veían las reglas de la liga un
      // instante antes de que llegara su nombre.
      if (mounted) setState(() => _equiposListos = true);
    }
  }

  /// Ya se sabe si hay equipos (aunque la consulta falle).
  bool _equiposListos = false;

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
          : await abrirHoja<String>(
              context,
              builder: (h) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Text('¿A qué equipo se lo cambias?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ),
                    for (final n in nombres) ListTile(leading: const Icon(Symbols.groups_rounded), title: Text(n), onTap: () => Navigator.pop(h, n)),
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
    Future<String?> elegir(List<(String, String, IconData)> ops) => abrirHoja<String>(
      context,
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
          ('montos', 'Cuánto cuesta la cuota (Finanzas)', Symbols.payments_rounded),
          ('fecha', 'Fecha límite y recargo', Symbols.event_busy_rounded),
        ]);
        if (op == 'montos') await abrir(CobrosScreen(sesion: s));
        if (op == 'fecha') await abrir(VencimientoScreen(config: c));
      case 'reservas':
        final op = await elegir(const [
          ('montos', 'Cuánto cuesta cada clase (Finanzas)', Symbols.payments_rounded),
          ('reservas', 'Cómo se reservan las clases', Symbols.event_available_rounded),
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
        // Lo demás (deudas, llegadas tarde, privacidad…) es una tarjeta más.
        if (clave.isNotEmpty) await _abrirTarjeta(clave);
    }
    _cargar();
  }

  /// FAB «Crear regla»: lo que se puede sumar como regla nueva.
  Future<void> _crearRegla() async {
    final op = await abrirHoja<String>(
      context,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Symbols.emoji_events_rounded),
              title: const Text('Una recompensa'),
              subtitle: const Text('Puntos, clases o descuentos por asistir'),
              onTap: () => Navigator.pop(h, 'recompensaNueva'),
            ),
            ListTile(
              leading: const Icon(Symbols.money_off_rounded),
              title: const Text('Meses o periodos sin cobro'),
              onTap: () => Navigator.pop(h, 'sinCobro'),
            ),
            ListTile(leading: const Icon(Symbols.groups_rounded), title: const Text('Requisitos de un equipo'), onTap: () => Navigator.pop(h, 'equipos')),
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
    final op = await abrirHoja<int>(
      context,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Symbols.tune_rounded), title: const Text('Cambiar esta regla'), onTap: () => Navigator.pop(h, -1)),
            for (final (i, q) in quitar.indexed)
              ListTile(leading: const Icon(Symbols.remove_circle_outline_rounded), title: Text(q.$1), onTap: () => Navigator.pop(h, i)),
            if (quitar.isEmpty)
              ListTile(
                enabled: false,
                leading: const Icon(Symbols.info_rounded),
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
    'cuota' => Symbols.payments_rounded,
    'clases' => Symbols.confirmation_number_rounded,
    'puntos' => Symbols.star_outline_rounded,
    'equipos' => Symbols.groups_rounded,
    'premios' => Symbols.emoji_events_rounded,
    'deuda' => Symbols.lock_clock_rounded,
    'sinCobro' => Symbols.money_off_rounded,
    'cupon' => Symbols.local_activity_rounded,
    'racha' => Symbols.local_fire_department_rounded,
    'tolerancia' => Symbols.timer_rounded,
    'rectificaciones' => Symbols.fact_check_rounded,
    'minimo' => Symbols.groups_2_rounded,
    'privacidad' => Symbols.visibility_rounded,
    'tecnico' => Symbols.sports_rounded,
    'cuentas' => Symbols.account_balance_wallet_rounded,
    _ => Symbols.flight_takeoff_rounded,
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
      // La tarjeta que encontró el buscador queda marcada con el borde de la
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
                        child: Icon(Symbols.expand_more_rounded, color: p.textoSecundario),
                      ),
                      // Tres puntos para cambiar o quitar la regla (Victor, 2026-12-06).
                      if (_gestiona && cambiar == null)
                        IconButton(
                          tooltip: 'Opciones de la regla',
                          icon: Icon(Symbols.more_vert_rounded, color: p.textoSecundario),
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
                                            icon: const Icon(Symbols.event_available_rounded, size: 18),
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
                                      icon: const Icon(Symbols.edit_rounded),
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

  /// Equipo del que se están viendo las reglas: '__liga__' o el nombre de un
  /// equipo que exista (Victor, 2026-12-10).
  String get _vistaElegida {
    final nombres = [for (final e in _equipos) '${e['nombre']}'];
    return _equipoSel != null && nombres.contains(_equipoSel) ? _equipoSel! : '__liga__';
  }

  /// Resumen de los tipos elegidos para el control «Estás viendo»: «Todos»,
  /// «Cobros y asistencia»… (Victor, 2026-12-10). Solo va en mayúscula la
  /// primera palabra, como en el resto de los textos.
  String get _resumenTipos {
    final nombres = [
      for (final t in _tiposRegla.entries)
        if (_filtros.contains(t.key)) t.value,
    ];
    if (nombres.isEmpty) return 'Todos';
    final resto = [for (final n in nombres.skip(1)) n.toLowerCase()];
    if (resto.isEmpty) return nombres.first;
    if (resto.length == 1) return '${nombres.first} y ${resto.first}';
    return '${nombres.first}, ${resto.take(resto.length - 1).join(', ')} y ${resto.last}';
  }

  /// La hoja única del control «Estás viendo» (Victor, 2026-12-10): el equipo
  /// y los tipos de regla en el mismo lugar; al confirmar se aplica.
  Future<void> _abrirVista() async {
    final antes = _vistaElegida;
    final res = await abrirHoja<({String equipo, Set<String> filtros})>(
      context,
      builder: (h) => _HojaVistaReglas(equipo: antes, filtros: _filtros, equipos: _equipos),
    );
    if (res == null || !mounted) return;
    setState(() {
      if (res.equipo != antes) _resaltar = null;
      _equipoSel = res.equipo;
      _filtros
        ..clear()
        ..addAll(res.filtros);
    });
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
    final corteTexto = _plano('Cuándo se aplican los cambios de equipo revisar antes automático corte ascenso descenso');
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
                  trailing: const Icon(Symbols.chevron_right_rounded),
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
                  trailing: const Icon(Symbols.chevron_right_rounded),
                  onTap: () {
                    _cerrarBusqueda();
                    setState(() {
                      _equipoSel = e.equipo;
                      _resaltar = e.clave.toLowerCase();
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
              leading: Icon(Symbols.event_repeat_rounded, color: p.marcaTexto),
              title: const Text('Cuándo se aplican los cambios de equipo', style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Revisar antes o Automático'),
              trailing: const Icon(Symbols.chevron_right_rounded),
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
            ? FloatingActionButton.extended(onPressed: _crearRegla, icon: const Icon(Symbols.add_rounded), label: const Text('Crear regla'))
            : null,
        appBar: AppBar(
          // Vidrio como el resto de las barras (Victor, 2026-12-09).
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          flexibleSpace: const Vidrio(child: SizedBox.expand()),
          toolbarHeight: 64,
          titleSpacing: _buscando ? null : 12,
          leading: _buscando ? IconButton(tooltip: 'Cerrar búsqueda', icon: const Icon(Symbols.arrow_back_rounded), onPressed: _cerrarBusqueda) : null,
          title: AnimatedSwitcher(
            duration: Movimiento.corto,
            child: _buscando
                // Buscador compartido, con el alto único de la app
                // (Victor, 2026-12-09).
                ? CampoBusqueda(
                    key: const ValueKey('campo'),
                    controller: _buscador,
                    focusNode: _focoBuscador,
                    hint: 'Buscar regla',
                    autofocus: true,
                    onChanged: (v) => setState(() => _busca = v),
                  )
                : _gestiona && l != null && _equiposListos
                // Estás viendo en la barra, junto a la lupa (Victor,
                // 2026-12-10, opción A).
                ? KeyedSubtree(key: const ValueKey('vista'), child: _controlEnBarra(context))
                : const Align(key: ValueKey('titulo'), alignment: Alignment.centerLeft, child: Text('Reglas')),
          ),
          // Buscador e Historial fijos juntos en la barra superior (Victor, 2026-12-08).
          actions: [
            if (_buscando && _busca.isNotEmpty)
              IconButton(
                tooltip: 'Borrar texto',
                icon: const Icon(Symbols.close_rounded),
                onPressed: () => setState(() {
                  _buscador.clear();
                  _busca = '';
                }),
              )
            else if (!_buscando && l != null)
              IconButton(tooltip: 'Buscar', icon: const Icon(Symbols.search_rounded), onPressed: _abrirBusqueda),
            // La lupa y el historial quedan en la barra; el equipo y los tipos
            // de regla viven en el control «Estás viendo» del cuerpo
            // (Victor, 2026-12-10).
            if (_gestiona) ...[
              IconButton(
                tooltip: 'Historial de cambios',
                icon: const Icon(Symbols.history_rounded),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HistorialAjustesScreen(sesion: s))),
              ),
            ],
          ],
        ),
        body: SafeArea(
          child: AnimatedSwitcher(
            duration: Movimiento.medio,
            child: l == null || (_gestiona && !_equiposListos)
                ? (_error == null
                      // Skeleton en vez de la rueda de carga (Victor, 2026-12-05);
                      // también mientras no se sabe de qué equipo son las reglas
                      // al entrar desde la ficha de un equipo (Victor, 2026-12-10).
                      ? const Esqueleto(forma: FormaEsqueleto.tarjetas, key: ValueKey('c'), arriba: 8)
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
    child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: _contenidoLiga(context, l)),
  );

  /// Tarjetas de las reglas de la liga y sus accesos, sin el ListView propio:
  /// así se ven igual en la vista con selector (Toda la liga) para Pivots.
  List<Widget> _contenidoLiga(BuildContext context, List<Map<String, dynamic>> l, {Widget? extra}) => [
    // «Así funciona tu liga» se quitó para Pivots: no agregaba (Victor, 2026-12-05).
    if (!_gestiona)
      const BannerAyuda(
        clave: 'ayuda_reglas_de_la_liga',
        titulo: '¿Qué reglas tiene la liga?',
        texto: 'Cada tarjeta dice la regla y cómo te afecta. Toca una para ver tu caso.',
      ),
    // Reglas más usadas el mes pasado y a quién (2026-12-04).
    if (_gestiona && _usadas.isNotEmpty) ...[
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
                  Text('Se aplicó a: ${(u['quienes'] as List? ?? const []).join(', ')}', style: TextStyle(height: 1.4, color: context.pivot.textoSecundario)),
                ],
              ),
          ],
        ),
      ),
      const SizedBox(height: 16),
    ],
    // Sugerencias según cómo está armada la liga (2026-12-04).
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
                            Icon(Symbols.lightbulb_outline_rounded, color: p.sobreSuave),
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
                              child: Icon(Symbols.expand_more_rounded, color: p.sobreSuave),
                            ),
                            IconButton(
                              tooltip: 'Descartar',
                              icon: Icon(Symbols.close_rounded, color: p.sobreSuave),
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
    // Los tipos se eligen en el control «Estás viendo» de arriba
    // (Victor, 2026-12-10); acá solo queda el espacio antes de las tarjetas.
    const SizedBox(height: 2),
    // Todas las reglas como tarjetas (Victor, 2026-12-07): las del servidor y
    // las que arma la app; sin Más reglas de la liga ni Armar con preguntas.
    for (final t in [...l, ..._locales(ConfigLiga.de(s))].where(_coincide).where((t) => _filtros.isEmpty || _filtros.contains(_tipoRegla(t))))
      _tarjeta(context, t),
    ?extra,
    const SizedBox(height: 80),
  ];

  /// Vista de reglas para quien gestiona: un solo control «Estás viendo» que
  /// dice de qué equipo son las reglas y qué tipos se ven, y abre la hoja con
  /// las dos cosas (Victor, 2026-12-10). Queda fijo y más chico al scrollear;
  /// abajo, las reglas de lo elegido y, en un equipo, «Cuándo se aplican los
  /// cambios de equipo».
  /// Estás viendo y la lupa en un solo campo en la barra (Victor,
  /// 2026-12-10, opción A).
  Widget _controlEnBarra(BuildContext context) {
    final elegido = _vistaElegida;
    final esEquipo = elegido != '__liga__';
    final equipoActual = esEquipo ? _equipos.where((e) => '${e['nombre']}' == elegido).firstOrNull : null;
    return _controlVista(
      context,
      titulo: esEquipo ? 'Reglas de $elegido' : 'Reglas de la liga',
      resumen: _resumenTipos,
      logo: equipoActual?['logo'] as String?,
      nombreLogo: elegido,
      icono: esEquipo ? Symbols.groups_rounded : Symbols.public_rounded,
    );
  }

  Widget _vistaGestion(BuildContext context, List<Map<String, dynamic>> l) {
    final elegido = _vistaElegida;
    final esEquipo = elegido != '__liga__';
    final claveFiltros = (_filtros.toList()..sort()).join(',');
    // El corte que se muestra es el del equipo elegido (Victor, 2026-12-09);
    // en «Reglas de la liga», el global. Sin configuración propia, el equipo
    // trae la de la liga ya aplicada.
    final corteVista = esEquipo ? (_cortePorEquipo[elegido] ?? _corte) : _corte;

    return ListView(
      controller: _scrollEquipos,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        if (elegido == '__liga__')
          AnimatedSwitcher(
            duration: Movimiento.medio,
            transitionBuilder: Movimiento.fundido,
            child: Column(
              key: const ValueKey('liga'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _contenidoLiga(
                context,
                l,
                extra: Padding(
                  key: _kCorteLiga,
                  padding: const EdgeInsets.only(top: 2),
                  child: _tarjetaCorte(context, titulo: 'Cuándo se aplican los cambios de la liga', corte: corteVista, equipo: null),
                ),
              ),
            ),
          )
        else
          AnimatedSwitcher(
            duration: Movimiento.medio,
            transitionBuilder: Movimiento.fundido,
            child: ReglasDeEquipo(
              key: ValueKey('$elegido|$_resaltar|$claveFiltros'),
              sesion: s,
              nombre: elegido,
              resaltar: _resaltar,
              filtrosTipo: Set<String>.of(_filtros),
            ),
          ),
        // En un equipo, «Cuándo se aplican» espera a que sus reglas hayan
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
                      child: _tarjetaCorte(context, titulo: 'Cuándo se aplican los cambios de $elegido', corte: corteVista, equipo: elegido),
                    ),
            ),
          ),
      ],
    );
  }

  /// El control único de Reglas (Victor, 2026-12-10): muestra qué se está
  /// viendo («Reglas de Quindes · Cobros y asistencia») y abre la hoja donde
  /// se elige el equipo y los tipos de regla. `chico` es el que queda fijo
  /// arriba al scrollear.
  Widget _controlVista(
    BuildContext context, {
    required String titulo,
    required String resumen,
    required IconData icono,
    String? logo,
    String? nombreLogo,
    bool chico = false,
  }) {
    final p = context.pivot;
    const tamano = 30.0;
    return Material(
      color: p.suave,
      borderRadius: BorderRadius.circular(CampoBusqueda.alto / 2),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _abrirVista,
        child: Container(
          height: CampoBusqueda.alto,
          padding: const EdgeInsets.fromLTRB(10, 0, 12, 0),
          child: Row(
            children: [
              if (logo != null && logo.isNotEmpty)
                LogoEquipo(nombre: nombreLogo ?? titulo, url: logo, tamano: tamano)
              else
                Icon(icono, size: tamano, color: p.sobreSuave),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (!chico)
                      Text(
                        'ESTÁS VIENDO',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, letterSpacing: 0.5, color: p.sobreSuave.withValues(alpha: 0.78)),
                      ),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: titulo,
                            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800, color: p.sobreSuave),
                          ),
                          TextSpan(
                            text: ' · $resumen',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.sobreSuave.withValues(alpha: 0.8)),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (chico) ...[
                const SizedBox(width: 8),
                Text(
                  'Cambiar',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.marcaTexto),
                ),
                const SizedBox(width: 2),
              ],
              // El mismo ícono de filtros que el resto de la app (Victor,
              // 2026-12-10): aquí se elige el equipo y los tipos de regla.
              chico
                  ? Icon(Symbols.chevron_right_rounded, size: 20, color: p.marcaTexto)
                  : Badge(
                      isLabelVisible: _filtros.isNotEmpty,
                      smallSize: 8,
                      child: Icon(Symbols.tune_rounded, size: 24, color: p.sobreSuave),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tarjeta «Cuándo se aplican los cambios de equipo» (Victor, 2026-12-09):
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
            Icon(
              activa ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded,
              size: 20,
              color: activa ? p.marcaTexto : p.textoSecundario,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t,
                    style: TextStyle(fontWeight: FontWeight.w700, color: activa ? p.sobreSuave : p.texto),
                  ),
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
                  Icon(Symbols.event_repeat_rounded, color: p.marcaTexto),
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
                    child: Icon(Symbols.expand_more_rounded, color: p.textoSecundario),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                modo == 'auto' ? 'Automático: apenas alguien cumple o deja de cumplir.' : 'Revisar antes: llega la lista antes del día $dia de cada mes.',
                style: TextStyle(height: 1.4, color: p.texto),
              ),
              Plegable(
                abierto: _corteAbierto,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    opcion('revisar', 'Revisar antes', 'Los cambios llegan a Notificaciones antes del día de corte para aprobarlos o dejarlos como están.'),
                    opcion('auto', 'Automático', 'Se aplican solos, sin revisión.'),
                    const SizedBox(height: 10),
                    Text(textoCorteExplicacion(modo, dia, aviso, auto), style: TextStyle(fontSize: 13.5, height: 1.4, color: p.textoSecundario)),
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
                          Text(tuCasoCorte(_equipos, _miCaso, modo, dia, aviso, auto), style: TextStyle(height: 1.4, color: p.texto)),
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
                            // Vacío = el equipo volvió a la de la liga: se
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
                          icon: const Icon(Symbols.edit_rounded),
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
}

/// Hoja única del control «Estás viendo» de Reglas (Victor, 2026-12-10): se
/// elige el equipo (Reglas de la liga o uno) y se marcan los tipos de regla
/// con chips; al confirmar se aplica.
class _HojaVistaReglas extends StatefulWidget {
  const _HojaVistaReglas({required this.equipo, required this.filtros, required this.equipos});
  final String equipo;
  final Set<String> filtros;
  final List<Map<String, dynamic>> equipos;

  @override
  State<_HojaVistaReglas> createState() => _HojaVistaReglasState();
}

class _HojaVistaReglasState extends State<_HojaVistaReglas> {
  late String _equipo = widget.equipo;
  late final Set<String> _filtros = {...widget.filtros};

  void _aplicar() => Navigator.pop(context, (equipo: _equipo, filtros: _filtros));

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
          child: Text(
            'Estás viendo',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.texto),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Text('Elige de qué equipo son las reglas y qué tipos quieres ver.', style: TextStyle(height: 1.35, color: p.textoSecundario)),
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                child: Text('REGLAS DE', style: PivotEstilos.tituloSeccion(p)),
              ),
              _opcion(equipo: '__liga__', titulo: 'Reglas de la liga', icono: Symbols.public_rounded),
              for (final e in widget.equipos)
                _opcion(equipo: '${e['nombre']}', titulo: 'Reglas de ${e['nombre']}', logo: e['logo'] as String?, icono: Symbols.groups_rounded),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: Text('TIPOS DE REGLA', style: PivotEstilos.tituloSeccion(p)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilterChip(label: const Text('Todos'), selected: _filtros.isEmpty, onSelected: (_) => setState(_filtros.clear)),
                    for (final t in _ReglasLigaScreenState._tiposRegla.entries)
                      FilterChip(
                        label: Text(t.value),
                        selected: _filtros.contains(t.key),
                        onSelected: (marcado) => setState(() => marcado ? _filtros.add(t.key) : _filtros.remove(t.key)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: FilledButton(onPressed: _aplicar, child: const Text('Ver reglas')),
        ),
      ],
    );
  }

  /// Una opción de equipo con su logo (o ícono) y un check si es la elegida.
  Widget _opcion({required String equipo, required String titulo, IconData? icono, String? logo}) {
    final p = context.pivot;
    final elegido = _equipo == equipo;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: elegido ? p.suave : Colors.transparent,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 2),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _equipo = equipo),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Row(
              children: [
                if (logo != null && logo.isNotEmpty)
                  LogoEquipo(nombre: equipo == '__liga__' ? titulo : equipo, url: logo, tamano: 30)
                else if (icono != null)
                  Icon(icono, size: 30, color: elegido ? p.sobreSuave : p.textoSecundario),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    titulo,
                    style: TextStyle(fontWeight: FontWeight.w700, color: elegido ? p.sobreSuave : p.texto),
                  ),
                ),
                if (elegido) Icon(Symbols.check_rounded, size: 20, color: p.marcaTexto) else const SizedBox(width: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
