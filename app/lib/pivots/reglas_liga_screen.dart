import 'package:flutter/material.dart';

import '../ajustes/herramientas_liga.dart' show FuncionesLiga;
import '../ajustes/componentes.dart' show SubAjustes, GrupoAjustes, FilaAjuste;
import '../core/espacio_barra.dart' show aireAbajo;
import '../core/api.dart';
import '../core/aviso_sin_conexion.dart';
import '../core/banner_ayuda.dart';
import '../core/esqueleto.dart';
import '../core/filtros.dart';
import '../core/tema.dart';
import '../core/texto_expandible.dart';
import '../core/campo_busqueda.dart';
import '../core/hoja_vidrio.dart';
import '../sesion/sesion.dart';
import 'cobro_equipo_screen.dart' show ReservasReglasScreen, ClaseBienvenidaScreen, EstadosScreen;
import 'editores_liga.dart' show numeroLiga, guardarReglaLiga, repasarCambio;
import 'vencimiento_screen.dart' show VencimientoScreen;
import 'periodos_sin_cobro_screen.dart' show PeriodosSinCobroScreen;
import 'racha_editor.dart' show RachaAsistenciaScreen;
import '../finanzas/cobros_screen.dart' show CobrosScreen;
import '../finanzas/tesoreria_screen.dart' show TesoreriaScreen;
import 'categorias_screen.dart' show HistorialAjustesScreen, LogoEquipo, ReglasDeEquipo, editarCorteEquipos, textoCorteExplicacion, tuCasoCorte;
import '../eventos/anticipada_screen.dart';
import '../eventos/eventos_repo.dart';
import '../core/movimiento.dart';
import '../core/config_liga.dart';
import 'recompensas_screen.dart' show textoRecompensa, RecompensasScreen;
import '../liga/perfil_liga.dart' show PerfilLigaScreen;

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/vidrio.dart' show aireArriba;
import '../core/dialogo.dart';
import '../core/toast.dart';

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

  /// Avisa a la subsección abierta que algo cambió (Victor, 18-12-2026: cada
  /// sección de Reglas se abre aparte y tiene que verse al día).
  final _rev = ValueNotifier<int>(0);

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _rev.value++;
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

  /// Horas antes del evento para el resumen de Pivots (1, 2 o 3). Antes se
  /// elegía en Notificaciones; ahora va en Reglas (Victor, 2026-12-16).
  int _horasResumen = 1;
  static const _horasTexto = {1: '1 hora antes', 2: '2 horas antes', 3: '3 horas antes'};

  @override
  void dispose() {
    _rev.dispose();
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

  /// Título visible de la card: la de recompensas se llama así (Victor,
  /// 2026-12-16), aunque el servidor todavía mande el nombre viejo.
  String _tituloDe(Map<String, dynamic> t) => '${t['id']}' == 'premios' ? 'Recompensas' : '${t['titulo']}';

  /// Encendido o apagado de una card, o null si no tiene on/off y se muestra
  /// siempre (Victor, 2026-12-16). El estado de las que sí lo tienen se lee de
  /// lo que ya conocen la app y el servidor.
  bool? _estadoDe(Map<String, dynamic> t) {
    final activa = t['activa'];
    if (activa is bool) return activa;
    final c = ConfigLiga.de(s);
    return switch ('${t['id']}') {
      'premios' => _hayRecompensas(t),
      'cupon' => c.cuponBienvenida,
      'racha' => _datosRacha(c).activa,
      'tecnico' => c.reglas['coachActivo'] != false,
      'cuentas' => c.reglas['finanzasActiva'] != false,
      _ => null,
    };
  }

  bool _hayRecompensas(Map<String, dynamic> t) {
    final lineas = _lineas(t['regla']);
    // Las líneas de equipos que no dan recompensa no cuentan como activas
    // (Victor, 2026-12-17).
    return lineas.any((l) => l != 'La liga no tiene recompensas por ahora.' && !l.endsWith('no hay recompensa por pagar a tiempo.'));
  }

  bool _pasaEstado(Map<String, dynamic> t) {
    final activa = _estadoDe(t);
    if (activa == null) return true;
    return switch (_estadoReglas) {
      _EstadoReglas.todas => true,
      _EstadoReglas.activas => activa,
      _EstadoReglas.inactivas => !activa,
    };
  }

  Widget _pildoraEstado(BuildContext context, bool activa) {
    final p = context.pivot;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: activa ? PivotExpresivo.activo(p) : PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.chip)),
      child: Text(
        activa ? 'Activa' : 'Desactivada',
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: activa ? PivotExpresivo.sobreActivo(p) : p.textoSecundario),
      ),
    );
  }

  bool _gestiona = false;
  String? _error;

  /// Se mostraron las reglas guardadas porque no había conexión (Victor,
  /// 2026-12-11): arriba se avisa «viendo lo último guardado», como la franja
  /// del calendario (esta pantalla se abre encima y la tapa).
  bool _viendoGuardado = false;
  final _abiertas = <String>{};

  /// Tipo de regla que se filtra dentro de las reglas de un equipo (Victor,
  /// 2026-12-10; títulos ajustados el 2026-12-17 para que digan lo mismo que
  /// los títulos de la lista: Cobros y pagos, Puntos y asistencia, Requisitos
  /// y equipamiento). Vacío = todas. Las claves se conservan porque las usa
  /// ReglasDeEquipo.
  final Set<String> _filtros = {};
  static const _tiposRegla = <String, String>{'cobros': 'Cobros y pagos', 'asistencia': 'Puntos y asistencia', 'equipos': 'Requisitos y equipamiento'};

  /// Estado de las reglas que se muestran (Victor, 2026-12-16): por defecto,
  /// todas. Las reglas sin encender o apagar se muestran siempre.
  _EstadoReglas _estadoReglas = _EstadoReglas.todas;

  /// Sección de la lista que se está viendo (Victor, 2026-12-17): null = todas.
  /// Las secciones son los títulos de la lista: los temas de las reglas de la
  /// liga y las demás secciones (Reglas más usadas, Reglas de un equipo,
  /// Equipos, Cambios de equipo, Avisos).
  String? _seccionReglas;

  /// Temas de las tarjetas de la liga (Victor, 2026-12-17): cada tarjeta va
  /// en un solo tema, la lista muestra el título de cada uno y el filtro ofrece
  /// los mismos títulos. Las claves no chocan con las de otras secciones.
  static const _temas = <(String, String, Set<String>)>[
    // La clase gratis de bienvenida va en Cuotas y pagos (Victor, 17-12-2026).
    ('tema_cuotas', 'Cuotas y pagos', {'cuota', 'clases', 'deuda', 'sinCobro', 'cupon'}),
    ('tema_puntos', 'Puntos y recompensas', {'puntos', 'racha', 'premios'}),
    ('tema_asistencia', 'Asistencia', {'tolerancia', 'rectificaciones', 'minimo'}),
    ('tema_viajes', 'Viajes y ausencias', {'ausencias'}),
    ('tema_equipos', 'Equipos y cambios de equipo', {'equipos'}),
    ('tema_tecnico', 'Equipo técnico y personal', {'tecnico', 'personal'}),
    ('tema_cuentas', 'Cuentas y privacidad', {'cuentas', 'privacidad'}),
    ('tema_otros', 'Otras reglas', {}),
  ];

  String _temaDe(Map<String, dynamic> t) {
    final id = '${t['id']}';
    for (final (clave, _, ids) in _temas) {
      if (ids.contains(id)) return clave;
    }
    return 'tema_otros';
  }

  /// Tarjetas de un tema, en el orden en que se pensó el tema (Victor,
  /// 2026-12-17): en Cuotas y pagos va primero la cuota y al final lo local.
  List<Map<String, dynamic>> _cartasDelTema(List<Map<String, dynamic>> cards, String clave) {
    final res = [
      for (final t in cards)
        if (_temaDe(t) == clave) t,
    ];
    final orden = <String>[];
    for (final (k, _, ids) in _temas) {
      if (k == clave) orden.addAll(ids);
    }
    if (orden.isNotEmpty) {
      res.sort((a, b) {
        final ia = orden.indexOf('${a['id']}'), ib = orden.indexOf('${b['id']}');
        return (ia < 0 ? orden.length : ia).compareTo(ib < 0 ? orden.length : ib);
      });
    }
    return res;
  }

  bool _verSeccion(String clave) => _seccionReglas == null || _seccionReglas == clave;

  /// Opciones del filtro por sección para cada vista, con el mismo título que
  /// se ve en la lista (Victor, 2026-12-17). En la búsqueda se ve de todo, así
  /// que se ofrecen también los temas de la liga y los equipos.
  List<(String, String)> _seccionesDisponibles(String vista) {
    final deEquipo = _gestiona && vista != '__liga__';
    final cards = [...?_t, ..._locales(ConfigLiga.de(s))];
    final conCartas = {for (final t in cards) _temaDe(t)};
    final temas = [
      for (final (clave, titulo, _) in _temas)
        if (conCartas.contains(clave)) (clave, titulo),
    ];
    final res = <(String, String)>[];
    if (!deEquipo) {
      if (!_buscando) {
        if (_gestiona && _usadas.isNotEmpty) res.add(('usadas', 'Reglas más usadas'));
        res.addAll(temas);
        if (_gestiona && _equipos.length == 1) res.add(('equipos', 'Reglas de ${_equipos.first['nombre']}'));
      } else {
        res.addAll(temas);
        if (_gestiona && _equipos.isNotEmpty) {
          res.add(('equipos', _equipos.length == 1 ? 'Reglas de ${_equipos.first['nombre']}' : 'Equipos'));
        }
      }
    } else if (_buscando) {
      res.addAll(temas);
      if (_gestiona && _equipos.isNotEmpty) {
        res.add(('equipos', _equipos.length == 1 ? 'Reglas de ${_equipos.first['nombre']}' : 'Equipos'));
      }
    } else {
      res.add(('equipos', 'Reglas de $vista'));
    }
    if (_gestiona) res.add(('cambios', 'Cambios de equipo'));
    if (!deEquipo && !_buscando && s.tieneArea('asistencia')) res.add(('avisos', 'Avisos'));
    return res;
  }

  /// Si la sección elegida deja de existir (por ejemplo, al cambiar de vista o
  /// al cerrar la búsqueda), se vuelve a mostrar toda la lista.
  void _validarSeccion() {
    if (_seccionReglas == null) return;
    final disponibles = _seccionesDisponibles(_gestiona ? _vistaElegida : '__liga__');
    if (!disponibles.any((x) => x.$1 == _seccionReglas)) _seccionReglas = null;
  }

  /// Los filtros de estado y de parte de las reglas solo se ven donde aplican
  /// (Victor, 2026-12-17): el estado en las tarjetas de la liga y la parte en
  /// las reglas de un equipo. Al cambiar de vista se limpia lo que ya no
  /// aplica para no dejar filtros activos escondidos.
  void _normalizarFiltrosVista() {
    _validarSeccion();
    if (_gestiona && _vistaElegida != '__liga__') {
      _estadoReglas = _EstadoReglas.todas;
    } else {
      _filtros.clear();
    }
  }

  // ─── Pirámide (Victor, 17-12-2026) ────────────────────────────────────
  // Arriba, lo que usa la liga. Si algo está apagado, sus tarjetas no se
  // muestran: en su lugar va una sola tarjeta que explica qué es y cómo se
  // activa. Así la lista solo muestra lo que la liga usa de verdad.

  /// ¿Algún equipo cobra? Sin reglas por equipo (ligas de antes) cuenta como sí.
  bool _algunoCobra(ConfigLiga c) {
    final ce = c.reglas['cobroEquipos'];
    if (ce is! Map || ce.isEmpty) return true;
    return ce.values.any((v) => v is Map && '${v['modo'] ?? 'mes'}' != 'sin_cobro');
  }

  /// (tema, nombre, qué es, clave en las reglas o null si se activa armando
  /// los cobros de cada equipo, encendido).
  List<(String, String, String, String?, bool)> _piramide(ConfigLiga c) => [
    (
      'tema_cuotas',
      'Cobros',
      'Pivot registra los pagos de cada persona, avisa cuándo vencen y lleva las cuentas. Con cobros también puedes dar descuentos y recompensas por pagar a tiempo.',
      null,
      _algunoCobra(c),
    ),
    ('tema_puntos', 'Puntos', 'Cada asistencia suma puntos. Sirven para dar recompensas y ver quién viene más.', 'usaPuntos', c.reglas['usaPuntos'] != false),
    if (_equipos.length > 1)
      ('tema_equipos', 'Cambios de equipo', 'Cada equipo pide un mínimo de clases al mes.', 'cambiosEquipoActivo', c.reglas['cambiosEquipoActivo'] != false),
    (
      'tema_tecnico',
      'Equipo técnico',
      'Quienes arman los entrenamientos y siguen el avance de cada persona. Si cobran, se les puede pagar desde Finanzas.',
      'coachActivo',
      c.reglas['coachActivo'] != false,
    ),
  ];

  /// Temas apagados: sus tarjetas no se muestran.
  Set<String> _temasApagados(ConfigLiga c) => {
    for (final (tema, _, _, _, on) in _piramide(c))
      if (!on) tema,
  };

  bool _guardandoPiramide = false;

  Future<void> _alternarPiramide(String clave, bool valor) async {
    if (_guardandoPiramide) return;
    // Repaso antes de guardar (Victor, 17-12-2026): qué se apaga o se prende.
    final (cambia, efecto) = switch ((clave, valor)) {
      ('usaPuntos', false) => (
        [
          'Hoy cada asistencia suma puntos. Desde que guardes, no se suman puntos nuevos.',
          'Se ocultan los puntos y la racha en Progreso y las recompensas por puntos.',
        ],
        'Los puntos ya ganados no se borran: vuelven a verse si se prende de nuevo.',
      ),
      ('usaPuntos', true) => (
        ['Desde que guardes, cada asistencia suma puntos según las reglas de la liga.'],
        'Cuenta desde hoy; las asistencias anteriores no suman.',
      ),
      ('cambiosEquipoActivo', false) => (
        ['Hoy Pivot propone cada mes quién sube o baja de equipo. Desde que guardes, nadie cambia de equipo por su asistencia.'],
        'Un Pivot cambia a alguien de equipo a mano cuando haga falta.',
      ),
      ('cambiosEquipoActivo', true) => (
        ['Desde que guardes, Pivot revisa cada mes la asistencia y propone cambios de equipo según el mínimo de cada equipo.'],
        'Los cambios llegan como propuesta: un Pivot los aprueba.',
      ),
      ('coachActivo', false) => (['Desde que guardes, se ocultan el equipo técnico, sus planes y el pago por entrenamiento.'], 'Lo ya registrado no se borra.'),
      _ => (<String>[], ''),
    };
    if (cambia.isNotEmpty) {
      if (!await repasarCambio(
            context,
            cambia: cambia,
            efecto: efecto,
            titulo: valor ? 'Antes de activar' : 'Antes de desactivar',
            boton: valor ? 'Activar' : 'Desactivar',
          ) ||
          !mounted) {
        return;
      }
    }
    setState(() => _guardandoPiramide = true);
    try {
      await ConfigLiga.de(s).guardarReglas({clave: valor});
    } on ApiException catch (e) {
      if (mounted) Avisos(context).mostrar(e.message);
    } catch (_) {
      if (mounted) Avisos(context).mostrar('No se pudo guardar. Revisa tu conexión.');
    }
    if (mounted) setState(() => _guardandoPiramide = false);
  }

  /// Interruptor de cobros (Victor, 18-12-2026). Apagar deja a todos los
  /// equipos sin cobro y guarda cómo cobraba cada uno; prender lo devuelve
  /// igual. Si nunca se configuró, lleva a configurar cómo paga cada equipo.
  Future<void> _alternarCobros(bool valor, {VoidCallback? cerrar}) async {
    if (_guardandoPiramide) return;
    final c = ConfigLiga.de(s);
    final ce = c.reglas['cobroEquipos'];
    // Todos los equipos, también los que todavía no tienen cobro guardado:
    // esos cobran como dice el servidor por defecto (`_cobroEquipo`).
    final gracia = c.reglas['graciaClases'];
    final actual = <String, Map<String, dynamic>>{
      for (final eq in _equipos)
        '${eq['nombre']}': {'modo': '${eq['nombre']}' == 'Quindes' || (gracia is Map && gracia.containsKey('${eq['nombre']}')) ? 'mes' : 'segun_equipamiento'},
      if (ce is Map)
        for (final e in ce.entries)
          if (e.value is Map) '${e.key}': Map<String, dynamic>.from(e.value as Map),
    };
    final hayAntes = actual.values.any((v) => '${v['modoAntes'] ?? ''}'.isNotEmpty);
    if (valor && !hayAntes) {
      cerrar?.call();
      _irACobros();
      return;
    }
    final ok = await repasarCambio(
      context,
      cambia: valor
          ? ['Desde que actives, cada equipo vuelve a cobrar como lo hacía antes de desactivar los cobros.']
          : [
              'Hoy al menos un equipo cobra. Desde que desactives, ningún equipo cobra: no se generan cuotas ni cobros de clases nuevos.',
              'Se ocultan los recordatorios de pago y las recompensas por pagar a tiempo.',
            ],
      efecto: valor
          ? 'Los cobros nuevos empiezan desde hoy; lo anterior no cambia.'
          : 'Lo ya cobrado y lo que alguien debe no se borra. Cómo cobraba cada equipo queda guardado para volver a activarlo igual.',
      titulo: valor ? 'Antes de activar' : 'Antes de desactivar',
      boton: valor ? 'Activar' : 'Desactivar',
    );
    if (!ok || !mounted) return;
    final nuevo = <String, Object?>{
      for (final e in actual.entries)
        e.key: valor
            ? {...e.value, 'modo': '${e.value['modoAntes'] ?? e.value['modo']}', 'modoAntes': null}
            : {...e.value, 'modo': 'sin_cobro', if ('${e.value['modo']}' != 'sin_cobro') 'modoAntes': '${e.value['modo']}'},
    };
    setState(() => _guardandoPiramide = true);
    try {
      await c.guardarReglas({'cobroEquipos': nuevo});
    } on ApiException catch (e) {
      if (mounted) Avisos(context).mostrar(e.message);
    } catch (_) {
      if (mounted) Avisos(context).mostrar('No se pudo guardar. Revisa tu conexión.');
    }
    if (mounted) setState(() => _guardandoPiramide = false);
  }

  /// Los cobros se activan armando cómo paga cada equipo.
  void _irACobros() => setState(() {
    if (_equipos.isNotEmpty) _equipoSel = '${_equipos.first['nombre']}';
    _seccionReglas = null;
    _estadoReglas = _EstadoReglas.todas;
    _filtros
      ..clear()
      ..add('cobros');
  });

  /// En lugar de las tarjetas de un tema apagado: qué es y cómo se activa.
  Widget _tarjetaApagada(BuildContext context, String tema) {
    final p = context.pivot;
    final x = _piramide(ConfigLiga.de(s)).firstWhere((e) => e.$1 == tema);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: PivotExpresivo.informativa(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Text(
        '${x.$2}: sin configurar. ${x.$3} ${x.$4 == null ? 'Para activarlo, configura cómo paga cada equipo.' : 'Se activa con el interruptor de arriba.'}',
        style: TextStyle(height: 1.4, color: p.sobreSuave),
      ),
    );
  }

  Widget _tituloLista(BuildContext context, String texto, {double arriba = 12}) => Padding(
    padding: EdgeInsets.fromLTRB(4, arriba, 4, 8),
    child: Text(texto, style: PivotEstilos.tituloSeccion(context.pivot)),
  );

  Sesion get s => widget.sesion;

  @override
  void initState() {
    super.initState();
    // Si llega de una regla de un equipo, esa queda marcada (Victor, 2026-12-09).
    if (widget.equipo != null) _resaltar = widget.resaltar?.toLowerCase();
    _cargar();
    _cargarEquipos();
    _cargarPagoTecnico();
    _cargarCorte();
    if (s.tieneArea('asistencia')) _cargarResumenHoras();
    // Si se abre una regla de un equipo, «Cuándo se aplican» se cierra.
    ReglasDeEquipo.abrioRegla.addListener(_cerrarCorte);
  }

  Future<void> _cargarCorte() async {
    // Cada consulta por separado: sin conexión, «Cuándo se aplican» sale de la
    // última copia guardada de las reglas aunque el caso propio no llegue
    // (Victor, 2026-12-11).
    final r = await Future.wait([
      _intentar(s.api.post('miCasoEquipo', const {})),
      if (s.adminToken != null) _intentar(s.api.get('getReglasLiga', {'adminToken': s.adminToken})) else Future.value(const <String, dynamic>{}),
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
  }

  /// Una lectura que, si falla (por ejemplo, sin conexión), devuelve vacío.
  Future<Map<String, dynamic>> _intentar(Future<Map<String, dynamic>> f) async {
    try {
      return await f;
    } catch (_) {
      return const {};
    }
  }

  /// Lee el valor actual de `resumenHoras` sin bloquear las reglas: si falla,
  /// queda en 1 hora (Victor, 2026-12-16).
  Future<void> _cargarResumenHoras() async {
    try {
      final r = await s.api.get('getPreferenciasPush');
      final h = ((r['preferencias'] as Map?)?['resumenHoras'] as num?)?.toInt() ?? 1;
      if (!mounted) return;
      setState(() => _horasResumen = _horasTexto.containsKey(h) ? h : 1);
    } catch (_) {}
  }

  /// Cuándo llega el resumen de cada evento a un Pivot: el mismo bottom sheet
  /// de 3 opciones que tenía en Notificaciones (Victor, 2026-12-16).
  Widget _resumenEvento(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(Symbols.schedule_rounded, color: p.marcaTexto),
          title: const Text('Resumen antes de cada evento', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('Quiénes vienen y qué equipamiento llevar · ${_horasTexto[_horasResumen] ?? '1 hora antes'}'),
          trailing: const Icon(Symbols.unfold_more_rounded),
          onTap: () async {
            final v = await abrirHoja<int>(
              context,
              builder: (h) => SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Text('¿Cuándo te llega el resumen?', style: Theme.of(h).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    ),
                    for (final e in _horasTexto.entries)
                      ListTile(
                        leading: Icon(
                          e.key == _horasResumen ? Symbols.radio_button_checked_rounded : Symbols.radio_button_unchecked_rounded,
                          color: p.marcaTexto,
                        ),
                        title: Text(e.value),
                        onTap: () => Navigator.of(h).pop(e.key),
                      ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            );
            if (v == null || v == _horasResumen) return;
            final antes = _horasResumen;
            setState(() => _horasResumen = v);
            try {
              final r = await s.api.post('guardarPreferenciasPush', {'clave': 'resumenHoras', 'valor': '$v'});
              if (r['exito'] != true) throw ApiException('${r['error'] ?? ''}');
            } catch (_) {
              if (!mounted || !context.mounted) return;
              setState(() => _horasResumen = antes);
              Avisos(context).mostrar('No se pudo guardar. Revisa tu conexión.', error: true);
            }
          },
        ),
      ),
    );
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

  /// Racha de asistencia: cada cuántas asistencias y cuántos puntos da
  /// (Victor, 2026-12-16).
  static ({int cada, int puntos, bool activa}) _datosRacha(ConfigLiga c) {
    final racha = (c.reglas['racha'] as Map?) ?? const {};
    final cada = (racha['cada'] as num?)?.toInt() ?? 3, puntos = (racha['puntos'] as num?)?.toInt() ?? 2;
    // Apagada = cada 0; sin puntos tampoco suma (Victor, 2026-12-15).
    return (cada: cada, puntos: puntos, activa: cada > 0 && puntos > 0);
  }

  /// Tarjetas que arma la app con las reglas de la liga (Victor, 2026-12-07):
  /// lo que antes estaba en Más reglas de la liga y en Armar las reglas con
  /// preguntas, con el mismo estilo (qué dice, en la liga, tu caso y Cambiar).
  /// Las que solo le sirven a quien organiza no se muestran al resto.
  List<Map<String, dynamic>> _locales(ConfigLiga c) {
    final r = c.reglas;
    final racha = _datosRacha(c);
    final cada = racha.cada, pts = racha.puntos;
    final rachaActiva = racha.activa;
    String n(int v, String uno, String varios) => '$v ${v == 1 ? uno : varios}';
    final tol = c.toleranciaMin, minimo = c.eventosMinPersonas, ver = c.rankingVisible;
    final tecnico = r['coachActivo'] != false;
    // La clase gratis vuelve según la anticipación con que se cancela
    // (Victor, 2026-12-17).
    final cuponVuelveTxt = !c.cuponVuelve
        ? ' Si cancela, ya no la tiene.'
        : ' Si cancela hasta ${n(c.cuponCancelarMin > 0 ? c.cuponCancelarMin : 60, 'minuto', 'minutos')} antes, la vuelve a tener.';
    final pt = _pagoTec;
    final liga = (pt?['liga'] as Map?) ?? const {};
    final pagoTexto = pt == null
        ? null
        : pt['activa'] == false
        ? 'No, es voluntario.'
        : liga['modo'] == 'fijo'
        ? 'Sí, ${c.moneda} ${liga['monto'] ?? 0} por cada entrenamiento dado.'
        // General: el porcentaje es de todo lo que se cobra (Victor, 18-12-2026).
        : 'Sí, el ${liga['porcentaje'] ?? 25} % de lo que se cobra, repartido por entrenamiento dado.';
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
        'titulo': 'Descuentos o periodos sin cobro',
        // Una línea por período, con qué pasa y a quién aplica (Victor, 2026-12-17).
        'regla': () {
          final vigentes = c.periodosSinCobro.where((x) => !x.terminado).toList();
          if (vigentes.isEmpty) return ['No hay descuentos ni periodos sin cobro por ahora.'];
          return [for (final x in vigentes) '${x.aviso}${x.equipos.isEmpty ? '' : ' Solo para ${x.equipos.join(', ')}.'}'];
        }(),
        'cambiar': () => SubAjustes.abrir<void>(context, PeriodosSinCobroScreen(config: c, equipos: [for (final e in _equipos) '${e['nombre']}'])),
      },
      if (_gestiona)
        {
          'id': 'cupon',
          'titulo': 'Clase gratis de bienvenida',
          'regla': [
            // Una sola vez, con el cupón (Victor, 18-12-2026).
            !c.cuponBienvenida
                ? 'Las personas nuevas no tienen clase gratis.'
                : 'Cada persona nueva tiene una clase gratis para probar, una sola vez, con el cupón de bienvenida.$cuponVuelveTxt',
          ],
          'cambiar': () => SubAjustes.abrir<void>(context, ClaseBienvenidaScreen(config: c)),
        },
      {
        'id': 'racha',
        'titulo': 'Racha de asistencia',
        'regla': [
          rachaActiva
              ? 'Cada ${n(cada, 'asistencia seguida', 'asistencias seguidas')} suman ${n(pts, 'punto extra', 'puntos extra')}. Si no vienes a un evento, la cuenta vuelve a cero; un evento cancelado no la corta.'
              : 'Desactivada: venir seguido no suma puntos extra.',
        ],
        'liga': ['Cuentan a horario y tarde. Un cambio rige desde que lo guardas; los puntos ya ganados no cambian.'],
        if (rachaActiva) 'tuyo': ['Si vienes a ${n(cada, 'evento', 'eventos')} seguidos, sumas ${n(pts, 'punto extra', 'puntos extra')} ese mes.'],
        'cambiar': () => _editarRacha(c, cada, pts),
      },
      {
        'id': 'tolerancia',
        'titulo': 'Llegadas tarde',
        'regla': [
          tol == 0
              ? 'No hay margen de tolerancia. Al tomar lista no aparece aviso: quien toma lista decide si marca Tarde.'
              : 'La liga da hasta ${n(tol, 'minuto', 'minutos')} de margen. Pasado ese tiempo, al tomar lista se sugiere marcar Tarde.',
        ],
        'liga': ['Es una sugerencia: quien toma lista decide.'],
        'tuyo': [
          tol == 0
              ? 'Si llegas después de la hora, tu asistencia puede quedar como Tarde.'
              : 'Si llegas más de ${n(tol, 'minuto', 'minutos')} tarde, tu asistencia puede quedar como Tarde.',
        ],
        'cambiar': () => numeroLiga(context, c, 'Tolerancia para llegadas tarde', 'toleranciaMin', tol, 0, 120, 'minutos'),
      },
      if (_gestiona)
        {
          'id': 'minimo',
          'titulo': 'Pocas personas en un evento',
          'regla': [
            minimo == 0
                ? 'No se avisa por pocas personas en el resumen previo. Dos horas antes del evento solo se avisa si nadie confirmó.'
                : 'Dos horas antes del evento, si hay menos de ${n(minimo, 'persona confirmada', 'personas confirmadas')}, la app avisa a los Pivots para que puedan cancelarlo.',
          ],
          'liga': ['Es solo una sugerencia para quien organiza; nunca se cancela solo.'],
          'cambiar': () => numeroLiga(context, c, 'Sugerir cancelar con menos de', 'eventosMinPersonas', minimo, 0, 200, 'personas'),
        },
      {
        'id': 'privacidad',
        'titulo': 'Puntos de otras personas',
        'regla': [ver ? 'Todas las personas de la liga ven los puntos de las demás.' : 'Cada persona solo ve sus propios puntos.'],
        'liga': ['Los Pivots siempre ven todo.'],
        'tuyo': [ver ? 'Ves tus puntos y los de las demás personas.' : 'Solo ves tus puntos.'],
        'cambiar': () => _elegirPrivacidad(c),
      },
      // Personal de liga: puntos y fondos de viaje (Victor, 2026-12-10).
      if (_gestiona)
        {
          'id': 'personal',
          'titulo': 'Personal de liga',
          // Resumido en una línea con lo que recibe y lo que no (Victor,
          // 18-12-2026: se leía repetido en tres líneas).
          'regla': [
            () {
              final si = [
                if (periodoActivo(r['personalPuntos'])) 'puntos por asistencia',
                if (periodoActivo(r['personalFondos'])) 'fondos de viaje',
                if (periodoActivo(r['personalPremios'])) 'premios de racha y del mes',
              ];
              final no = [if (!periodoActivo(r['personalPuntos'])) 'puntos', if (!periodoActivo(r['personalPremios'])) 'premios'];
              String unir(List<String> l) => l.length < 2 ? l.join() : '${l.sublist(0, l.length - 1).join(', ')} y ${l.last}';
              return [
                if (si.isNotEmpty) 'Recibe ${unir(si)}.',
                if (no.isNotEmpty) 'No suma ${unir(no)}.',
                if (!periodoActivo(r['personalFondos'])) 'Fondos de viaje solo si su equipo los recibe.',
              ].join(' ');
            }(),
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
          // Las cuentas se cambian en Finanzas (Victor, 2026-12-11).
          'cambiar': () => _irAjuste('cuentas'),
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
    final ok = await mostrarDialogo<bool>(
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
      (true, 'Todas las personas de la liga ven los puntos de las demás', null, c.rankingVisible),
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

  /// Racha: ahora es una subsección con interruptor (Victor, 2026-12-15).
  Future<void> _editarRacha(ConfigLiga c, int cada0, int pts0) async {
    await SubAjustes.abrir<void>(context, RachaAsistenciaScreen(config: c, cada: cada0, puntos: pts0));
    if (mounted) setState(() {});
  }

  /// Abre una tarjeta y la trae a la vista (desde el buscador o un acceso).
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
    await _acomodar(_kTarjetas[id]);
  }

  /// Deja a la vista el bloque que se abrió, entero y centrado si cabe
  /// (Victor, 2026-12-11): con `alignment: 0.1` la tarjeta quedaba debajo de
  /// la barra de arriba. La barra deja pasar el contenido por detrás, así que
  /// lo visible empieza debajo de los pills.
  Future<void> _acomodar(GlobalKey? clave) async {
    // Espera a que el bloque termine de abrirse para medirlo entero.
    await Future<void>.delayed(Movimiento.medio + const Duration(milliseconds: 60));
    if (!mounted) return;
    final ctx = clave?.currentContext;
    if (ctx == null || !ctx.mounted) return;
    final caja = ctx.findRenderObject();
    final pos = Scrollable.maybeOf(ctx)?.position;
    if (caja is! RenderBox || pos == null || !pos.hasContentDimensions) return;
    final arriba = aireArriba(context);
    final visible = MediaQuery.sizeOf(context).height - arriba - 16;
    final alto = caja.size.height;
    final tope = caja.localToGlobal(Offset.zero).dy;
    // Si no cabe, se apoya justo debajo de la barra y se lee hacia abajo.
    final destino = alto < visible ? arriba + (visible - alto) / 2 : arriba;
    final nuevo = (pos.pixels + tope - destino).clamp(pos.minScrollExtent, pos.maxScrollExtent);
    if ((nuevo - pos.pixels).abs() < 1) return;
    await pos.animateTo(nuevo, duration: Movimiento.medio, curve: Movimiento.curva);
  }

  /// Abre o cierra «Cuándo se aplican los cambios» y cierra la regla que
  /// estaba abierta (Victor, 2026-12-11: la última tarjeta quedaba abierta
  /// junto con otra).
  Future<void> _alternarCorte() async {
    final abrir = !_corteAbierto;
    setState(() {
      _corteAbierto = abrir;
      if (abrir) _abiertas.clear();
    });
    if (abrir) await _acomodar(_vistaElegida == '__liga__' ? _kCorteLiga : _kCorte);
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
    t ??= todas.where((x) => _plano('${x['id']} ${_tituloDe(x)}').contains(q)).firstOrNull;
    if (t == null) return;
    final id = '${t['id']}';
    setState(() => _resaltada = id);
    _abrirTemaDeTarjeta(id);
  }

  Future<void> _cargar() async {
    try {
      // Lectura guardada en el teléfono (Victor, 2026-12-11): sin conexión se
      // muestra la última respuesta de las reglas y se avisa arriba.
      final r = await s.api.get('reglasLiga', {if (s.adminToken != null) 'adminToken': s.adminToken});
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudieron cargar las reglas.'}');
      if (!mounted) return;
      setState(() {
        _gestiona = r['gestiona'] == true;
        _t = [for (final x in (r['tarjetas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
        _usadas = [for (final x in (r['usadas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
        _mesPasado = '${r['mesPasado'] ?? ''}';
        _error = null;
        _viendoGuardado = s.api.usoGuardado.value;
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
    'premios': 'recompensas',
    'puntos': 'equipos:puntos por asistencia',
    'equipos': 'equipos:qué pide',
    'ausencias': 'estados',
    // «Cuentas de la liga» lleva a Finanzas (Victor, 2026-12-11).
    'cuentas': 'cuentas',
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

  /// Cambiar lleva directo al editor de esa regla (Victor, 2026-12-06): los
  /// montos de la cuota y de la clase, a Finanzas; lo de cada equipo, a la
  /// pestaña Equipos; el resto abre su editor. Ya no se pasa por la vista vieja.
  Future<void> _irAjuste(String clave) async {
    // Lo de cada equipo (Victor, 2026-12-06): primero a qué equipo, después a esa regla.
    if (clave.startsWith('equipos')) {
      // Cada equipo con su logo; al elegir uno se abre esa regla del equipo
      // encima, sin cambiar la pantalla de atrás (Victor, 18-12-2026: antes no
      // hacía nada y la vista del equipo aparecía debajo al volver).
      final eq = _equipos.length <= 1
          ? (_equipos.isEmpty ? null : '${_equipos.first['nombre']}')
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
                    for (final e in _equipos)
                      ListTile(
                        leading: LogoEquipo(nombre: '${e['nombre']}', url: '${e['logo'] ?? ''}', tamano: 36),
                        title: Text('${e['nombre']}'),
                        onTap: () => Navigator.pop(h, '${e['nombre']}'),
                      ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            );
      if (eq == null || !mounted) return;
      final i = clave.indexOf(':');
      final resaltar = i < 0 ? null : clave.substring(i + 1);
      final tipo = resaltar == 'puntos por asistencia' ? 'asistencia' : (resaltar == 'qué pide' ? 'requisitos' : null);
      await SubAjustes.abrir<void>(
        context,
        _SeccionReglas(
          titulo: 'Reglas de $eq',
          cambios: _rev,
          hijos: (_) => [
            ReglasDeEquipo(sesion: s, nombre: eq, resaltar: resaltar, filtrosTipo: {?tipo}),
          ],
        ),
      );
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
      case 'recompensas':
        await abrir(RecompensasScreen(sesion: s, config: c, equipos: [for (final e in _equipos) '${e['nombre']}']));
      case 'sinCobro':
        await abrir(PeriodosSinCobroScreen(config: c, equipos: [for (final e in _equipos) '${e['nombre']}']));
      case 'cuentas':
        // «Cuentas de la liga» lleva a Finanzas: Tesorería o Cobros (Victor,
        // 2026-12-11).
        final op = await elegir(const [
          ('tesoreria', 'Cuentas y movimientos, en Tesorería', Symbols.account_balance_wallet_rounded),
          ('cobros', 'Cuánto se cobra, en Cobros', Symbols.payments_rounded),
        ]);
        if (op == 'tesoreria') await abrir(TesoreriaScreen(sesion: s));
        if (op == 'cobros') await abrir(CobrosScreen(sesion: s));
      case 'estados':
        await abrir(EstadosScreen(config: c));
      default:
        // Lo demás (deudas, llegadas tarde, privacidad…) es una tarjeta más.
        if (clave.isNotEmpty) await _abrirTarjeta(clave);
    }
    _cargar();
  }

  /// Lo que se puede quitar de cada tarjeta: (texto del menú, qué pasa, cambios).
  List<(String, String, Map<String, Object?>)> _quitables(String id) {
    final c = ConfigLiga.de(s);
    final r = c.recompensaPago;
    return [
      if (id == 'cuota' && c.cuotaRecargo > 0)
        (
          'Quitar el recargo',
          'Desde ahora no se suma recargo de la liga a las cuotas que se paguen tarde. Los equipos con regla propia la conservan. Lo ya cobrado no cambia.',
          {'cuotaRecargo': 0},
        ),
      if (id == 'clases' && c.cuponBienvenida)
        (
          'Quitar la clase gratis de bienvenida',
          'Las personas nuevas ya no reciben una clase gratis. Las que ya la tienen la conservan.',
          {'cuponBienvenida': false},
        ),
      if (id == 'premios' && r['activa'] != false && textoRecompensa(r).isNotEmpty)
        (
          'Quitar la recompensa por pagar a tiempo',
          'Desde ahora nadie recibe la recompensa de la liga por pagar a tiempo. Los equipos con regla propia la conservan. Lo ya dado no cambia.',
          {
            'recompensaPago': {...r, 'activa': false},
          },
        ),
    ];
  }

  /// Hoja de opciones de una regla (Victor, 2026-12-06). [cambiar] es el
  /// mismo «Cambiar» de la tarjeta: las reglas que arma la app lo traen y las
  /// del servidor van por su ajuste (Victor, 2026-12-11).
  Future<void> _opcionesRegla(String id, String titulo, {VoidCallback? cambiar}) async {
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
    if (op == -1) return cambiar != null ? cambiar() : _irAjuste(_ajustePorTarjeta[id] ?? '');
    final q = quitar[op];
    final ok = await mostrarDialogo<bool>(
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
      Avisos(context).mostrar('Listo. La regla ya no se aplica.');
      await _cargar();
    } catch (e) {
      if (mounted) Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo quitar.', error: true);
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
          TextoExpandible(
            texto: lineas.join('\n'),
            estilo: TextStyle(height: 1.4, color: destacado ? p.sobreSuave : p.texto),
          ),
          ?extra,
        ],
      ),
    );
  }

  Widget _tarjeta(BuildContext context, Map<String, dynamic> t, {bool unica = false}) {
    final p = context.pivot;
    final id = '${t['id']}';
    // Sola en su sección: abierta, sin plegarse y sin Ver más (Victor,
    // 18-12-2026: ahí sí hay espacio).
    final abierta = unica || _abiertas.contains(id);
    final titulo = _tituloDe(t);
    final estado = _estadoDe(t);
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
            onTap: unica ? null : () => _abrirTarjeta(id),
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titulo,
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                            ),
                            // Sin pill Activa (Victor, 18-12-2026): confundía, otras reglas
                            // también están activas. Solo se marca la desactivada.
                            if (estado == false) Padding(padding: const EdgeInsets.only(top: 4), child: _pildoraEstado(context, estado!)),
                          ],
                        ),
                      ),
                      if (!unica)
                        AnimatedRotation(
                          turns: abierta ? 0.5 : 0,
                          duration: Movimiento.medio,
                          child: Icon(Symbols.expand_more_rounded, color: p.textoSecundario),
                        ),
                      // Tres puntos para cambiar o quitar la regla (Victor,
                      // 2026-12-06), en todas las tarjetas (Victor, 2026-12-11:
                      // igual que las de equipo).
                      if (_gestiona)
                        IconButton(
                          tooltip: 'Opciones de la regla',
                          icon: Icon(Symbols.more_vert_rounded, color: p.textoSecundario),
                          onPressed: () => _opcionesRegla(id, titulo, cambiar: cambiar),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Qué dice: siempre a la vista; si es largo, con Ver más
                  // (Victor, 2026-12-17).
                  if (unica)
                    // Cada parte de la regla en su bloque, para leerla ordenada.
                    for (final linea in regla)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                        decoration: BoxDecoration(color: PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 6)),
                        child: Text(linea, style: TextStyle(height: 1.4, color: p.texto)),
                      )
                  else
                    TextoExpandible(
                      texto: regla.join('\n'),
                      estilo: TextStyle(height: 1.4, color: p.texto),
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
                              _bloque(context, 'POR EQUIPO', _lineas(t['equipos'])),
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

  /// Equipo del que se están viendo las reglas: '__liga__' o el nombre de un
  /// equipo que exista (Victor, 2026-12-10).
  String get _vistaElegida {
    final nombres = [for (final e in _equipos) '${e['nombre']}'];
    return _equipoSel != null && nombres.contains(_equipoSel) ? _equipoSel! : '__liga__';
  }

  void _cerrarBusqueda() {
    _focoBuscador.unfocus();
    setState(() {
      _buscando = false;
      _busca = '';
      _buscador.clear();
      _normalizarFiltrosVista();
    });
  }

  /// En la búsqueda, saca los filtros y deja el texto buscado (Victor,
  /// 2026-12-17): equivale a «Buscar en todo» del timeline.
  void _quitarFiltrosBusqueda() {
    setState(() {
      _filtros.clear();
      _estadoReglas = _EstadoReglas.todas;
      _seccionReglas = null;
      _equipoSel = '__liga__';
    });
  }

  /// A qué parte de las reglas de un equipo pertenece una entrada del buscador
  /// (Victor, 2026-12-17): se filtra con la misma Parte de las reglas que en
  /// la vista del equipo. Las claves son las que arma ReglasDeEquipo.
  String? _tipoEntradaEquipo(String clave) => switch (clave.toLowerCase()) {
    'cobros' || 'clases de gracia' || 'pago al equipo técnico' || 'fecha límite de pago' || 'recompensa por pagar a tiempo' => 'cobros',
    'equipamiento propio' || 'curso aprobado' || 'préstamo de equipamiento' || 'qué pide' || 'cómo se sube' || 'cuándo se baja' => 'equipos',
    'puntos por asistencia' || 'qué cuenta como clase' => 'asistencia',
    _ => null,
  };

  /// Abre una tarjeta de la liga desde la búsqueda: vuelve a Toda la liga y
  /// quita los filtros que podrían esconderla (Victor, 2026-12-17).
  void _abrirReglaLigaDesdeBusqueda(String id) {
    _cerrarBusqueda();
    setState(() {
      _equipoSel = '__liga__';
      _seccionReglas = null;
      _filtros.clear();
      _validarSeccion();
    });
    _abrirTemaDeTarjeta(id);
  }

  /// Abre las reglas de un equipo desde la búsqueda con la regla pedida
  /// marcada: quita la sección y la parte que podrían esconderla (Victor,
  /// 2026-12-17).
  void _abrirReglasDeEquipoDesdeBusqueda(String equipo, String clave) {
    _cerrarBusqueda();
    setState(() {
      _equipoSel = equipo;
      _resaltar = clave.toLowerCase();
      _seccionReglas = null;
      _filtros.clear();
      _estadoReglas = _EstadoReglas.todas;
      _validarSeccion();
    });
  }

  Widget _resultadosBusqueda(BuildContext context, List<Map<String, dynamic>> l) {
    final p = context.pivot;
    final q = _plano(_busca.trim());
    final palabras = q.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final todasLiga = [...l, ..._locales(ConfigLiga.de(s))].where(_coincide).where(_pasaEstado).toList();
    // Las tarjetas de la liga se agrupan por tema, igual que en la lista
    // (Victor, 2026-12-17).
    final porTema = <String, List<Map<String, dynamic>>>{};
    for (final (clave, _, _) in _temas) {
      final lista = _cartasDelTema(todasLiga, clave);
      if (lista.isNotEmpty) porTema[clave] = lista;
    }
    final deEquipos = _gestiona
        ? ReglasDeEquipo.entradasBusqueda(_equipos, ConfigLiga.de(s), conFinanzas: s.tieneArea('finanzas')).where((e) {
            final t = _plano('${e.equipo} ${e.titulo} ${e.texto} ${e.palabras}');
            if (!palabras.every(t.contains)) return false;
            if (_filtros.isEmpty) return true;
            final tipo = _tipoEntradaEquipo(e.clave);
            return tipo != null && _filtros.contains(tipo);
          }).toList()
        : const <({String equipo, String clave, String titulo, String texto, String palabras})>[];
    final corteTexto = _plano('Cuándo se aplican los cambios de equipo revisar antes automático corte ascenso descenso');
    final coincideCorte = _gestiona && palabras.every(corteTexto.contains);
    // Cada título de la lista es una sección del filtro (Victor, 2026-12-17).
    final verTemas = porTema.keys.any(_verSeccion);
    final verEquipos = _verSeccion('equipos') && deEquipos.isNotEmpty;
    final verCorte = _verSeccion('cambios') && coincideCorte;
    if (!verTemas && !verEquipos && !verCorte) {
      final hayFiltros = _hayFiltrosReglas;
      return Center(
        key: const ValueKey('sin-resultados'),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                hayFiltros ? 'No hay resultados con esos filtros' : 'No hay resultados para esa búsqueda',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textoSecundario),
              ),
              const SizedBox(height: 12),
              // Como en el timeline: con filtros, buscar lo mismo sin filtros;
              // si no, quitar la búsqueda (Victor, 2026-12-17).
              if (hayFiltros)
                FilledButton.tonal(onPressed: _quitarFiltrosBusqueda, child: const Text('Buscar en todo'))
              else
                OutlinedButton(onPressed: _cerrarBusqueda, child: const Text('Quitar búsqueda')),
            ],
          ),
        ),
      );
    }
    Widget tarjetaLiga(Map<String, dynamic> t) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(_icono('${t['id']}'), color: p.marcaTexto),
          title: Text(_tituloDe(t), style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(_lineas(t['regla']).join(' '), maxLines: 2, overflow: TextOverflow.ellipsis),
          trailing: const Icon(Symbols.chevron_right_rounded),
          onTap: () {
            final id = '${t['id']}';
            _abrirReglaLigaDesdeBusqueda(id);
          },
        ),
      ),
    );
    return ListView(
      key: const ValueKey('resultados'),
      padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 80),
      children: [
        if (_viendoGuardado) ...[const AvisoGuardado(), const SizedBox(height: 10)],
        for (final (clave, titulo, _) in _temas)
          if (_verSeccion(clave) && (porTema[clave]?.isNotEmpty ?? false)) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
              child: Text(titulo.toUpperCase(), style: PivotEstilos.tituloSeccion(p)),
            ),
            for (final t in porTema[clave]!) tarjetaLiga(t),
          ],
        if (verEquipos) ...[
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
                  onTap: () => _abrirReglasDeEquipoDesdeBusqueda(e.equipo, e.clave),
                ),
              ),
            ),
        ],
        if (verCorte) ...[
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
              onTap: () {
                _cerrarBusqueda();
                _alternarCorte();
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
        extendBodyBehindAppBar: true,
        // Sin «Estás viendo» en la barra (Victor, 2026-12-11): el buscador
        // queda siempre en la barra, con los filtros adentro (Victor,
        // 2026-12-11: ya no hay pills debajo), y el historial afuera.
        appBar: BarraPivot(
          title: CampoBusqueda(
            controller: _buscador,
            focusNode: _focoBuscador,
            hint: 'Buscar en reglas',
            onChanged: (v) => setState(() {
              _busca = v;
              _buscando = v.trim().isNotEmpty;
              _validarSeccion();
            }),
            onLimpiar: _cerrarBusqueda,
            // Mismo botón de filtros que el resto de la app (Victor, 2026-12-16).
            // Sin filtros en la lista: las secciones ya ordenan todo (Victor,
            // 18-12-2026). Siguen para afinar una búsqueda.
            accion: _buscando || (_gestiona && _vistaElegida != '__liga__') ? BotonFiltros(activos: _hayFiltrosReglas, alTocar: _abrirFiltrosReglas) : null,
          ),
          actions: [
            if (_gestiona)
              IconButton(
                tooltip: 'Historial de cambios',
                iconSize: 27,
                icon: const Icon(Symbols.history_rounded),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => HistorialAjustesScreen(sesion: s))),
              ),
          ],
        ),
        body: AnimatedSwitcher(
          duration: Movimiento.medio,
          child: l == null || (_gestiona && !_equiposListos)
              ? (_error == null
                    // Skeleton en vez de la rueda de carga (Victor, 2026-12-05);
                    // también mientras no se sabe de qué equipo son las reglas
                    // al entrar desde la ficha de un equipo (Victor, 2026-12-10).
                    ? Esqueleto(forma: FormaEsqueleto.tarjetas, key: const ValueKey('c'), arriba: aireArriba(context))
                    : Center(
                        key: const ValueKey('e'),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(_error!, textAlign: TextAlign.center),
                        ),
                      ))
              : buscandoActivo
              ? _resultadosBusqueda(context, l)
              // Secciones como en Mi perfil (Victor, 18-12-2026); las reglas de
              // un equipo, cuando se abre desde ese equipo, siguen igual.
              : !_gestiona || _vistaElegida == '__liga__'
              ? _indice(context, l)
              : _vistaGestion(context, l),
        ),
      ),
    );
  }

  // ─── Secciones como en Mi perfil (Victor, 18-12-2026) ───────────────────

  /// Grupos de la pantalla principal y sus secciones. Lo que antes quedaba
  /// suelto entra en una: el resumen antes de cada evento en Asistencia y
  /// cuándo se aplican los cambios en Equipos.
  static const _gruposIndice = <(String, List<String>)>[
    ('DINERO', ['tema_cuotas']),
    ('PARTICIPACIÓN', ['tema_puntos', 'tema_asistencia', 'tema_viajes']),
    ('EQUIPOS', ['tema_equipos', 'cambios', 'equipos']),
    ('PERSONAS', ['tema_tecnico', 'tema_cuentas']),
    ('MÁS', ['tema_otros']),
  ];

  static IconData _iconoSeccion(String clave) => switch (clave) {
    'tema_cuotas' => Symbols.payments_rounded,
    'tema_puntos' => Symbols.star_outline_rounded,
    'tema_asistencia' => Symbols.event_available_rounded,
    'tema_viajes' => Symbols.flight_takeoff_rounded,
    'tema_equipos' => Symbols.groups_rounded,
    'cambios' => Symbols.swap_vert_rounded,
    'equipos' => Symbols.shield_person_rounded,
    'tema_tecnico' => Symbols.sports_rounded,
    'tema_cuentas' => Symbols.lock_rounded,
    'usadas' => Symbols.trending_up_rounded,
    _ => Symbols.rule_rounded,
  };

  String _tituloSeccion(String clave) => switch (clave) {
    'tema_equipos' => 'Equipos y requisitos',
    'cambios' => 'Cambios de equipo',
    'equipos' => _equipos.length == 1 ? 'Reglas de ${_equipos.first['nombre']}' : 'Reglas de cada equipo',
    'usadas' => 'Reglas más usadas en $_mesPasado',
    _ => _temas.firstWhere((x) => x.$1 == clave, orElse: () => (clave, clave, const <String>{})).$2,
  };

  /// Las tarjetas de la liga que ve quien mira: sin filtros, y quien no
  /// gestiona no ve las desactivadas.
  List<Map<String, dynamic>> _cartasVisibles(List<Map<String, dynamic>> l) =>
      [...l, ..._locales(ConfigLiga.de(s))].where((t) => _gestiona || _estadoDe(t) != false).toList();

  /// Debajo del nombre de cada sección: cuántas activas y apagadas, o si el
  /// tema no se usa.
  String? _resumenSeccion(String clave, List<Map<String, dynamic>> cards) {
    final c = ConfigLiga.de(s);
    if (clave == 'cambios') return 'Cuándo se aplican los cambios de la liga';
    if (clave == 'equipos') return _equipos.length == 1 ? _vistazoEquipo(_equipos.first) : _equipos.map((e) => '${e['nombre']}').join(', ');
    if (clave == 'usadas') return '${_usadas.length} ${_usadas.length == 1 ? 'regla' : 'reglas'}';
    if (_temasApagados(c).contains(clave)) return 'No se usa en tu liga';
    final del = _cartasDelTema(cards, clave);
    final estados = [for (final t in del) _estadoDe(t)].whereType<bool>().toList();
    final on = estados.where((x) => x).length;
    final off = estados.length - on;
    final partes = [
      if (del.length - estados.length + on > 0) '${del.length - estados.length + on} ${del.length - estados.length + on == 1 ? 'activa' : 'activas'}',
      if (off > 0 && _gestiona) '$off ${off == 1 ? 'apagada' : 'apagadas'}',
    ];
    return partes.join(' · ');
  }

  bool _haySeccion(String clave, List<Map<String, dynamic>> cards) {
    // Con Finanzas apagadas no hay reglas de dinero (Victor, 18-12-2026).
    if (clave == 'tema_cuotas' && !FuncionesLiga.finanzas(s)) return false;
    if (clave == 'cambios') return _gestiona;
    if (clave == 'equipos') return _gestiona && _equipos.isNotEmpty;
    if (clave == 'usadas') return _gestiona && _usadas.isNotEmpty;
    final enPiramide = _gestiona && _piramide(ConfigLiga.de(s)).any((x) => x.$1 == clave);
    return enPiramide || _cartasDelTema(cards, clave).isNotEmpty;
  }

  Widget _indice(BuildContext context, List<Map<String, dynamic>> l) => ListenableBuilder(
    key: const ValueKey('indice'),
    listenable: ConfigLiga.de(s),
    builder: (context, _) {
      final cards = _cartasVisibles(l);
      Widget fila(String clave) => FilaAjuste(
        key: ValueKey('seccion-$clave'),
        icono: _iconoSeccion(clave),
        titulo: _tituloSeccion(clave),
        valor: _resumenSeccion(clave, cards),
        // Con un solo equipo se entra directo a sus reglas.
        alTocar: () => clave == 'equipos' && _equipos.length == 1 ? _abrirEquipo('${_equipos.first['nombre']}') : _abrirSeccion(clave),
      );
      return RefreshIndicator(
        onRefresh: _cargar,
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
          children: [
            if (_viendoGuardado) ...[const AvisoGuardado(), const SizedBox(height: 10)],
            if (!_gestiona)
              const BannerAyuda(
                clave: 'ayuda_reglas_de_la_liga',
                titulo: '¿Qué reglas tiene la liga?',
                texto: 'Entra a cada sección: cada tarjeta dice la regla y cómo te afecta.',
              ),
            if (_haySeccion('usadas', cards)) GrupoAjustes(filas: [fila('usadas')]),
            for (final (titulo, claves) in _gruposIndice)
              if (claves.any((k) => _haySeccion(k, cards)))
                GrupoAjustes(
                  titulo: titulo,
                  filas: [
                    for (final k in claves)
                      if (_haySeccion(k, cards)) fila(k),
                  ],
                ),
          ],
        ),
      );
    },
  );

  /// Abre una sección en su subsección, con las mismas tarjetas de siempre.
  Future<void> _abrirSeccion(String clave) => SubAjustes.abrir<void>(
    context,
    _SeccionReglas(titulo: _tituloSeccion(clave), cambios: Listenable.merge([_rev, ConfigLiga.de(s)]), hijos: (c) => _contenidoSeccion(c, clave)),
  );

  /// «Pago mensual · mínimo 8 clases · puntos»: lo que usa un equipo.
  String _vistazoEquipo(Map<String, dynamic> e) {
    final c = ConfigLiga.de(s);
    final ce = c.reglas['cobroEquipos'];
    final modo = ce is Map && ce['${e['nombre']}'] is Map ? '${(ce['${e['nombre']}'] as Map)['modo'] ?? ''}' : '';
    final minimo = (e['min_clases'] as num?)?.toInt() ?? 0;
    return [
      switch (modo) {
        'mes' => 'Pago mensual',
        'clase' => 'Pago por clase',
        'elige' => 'Mensual o por clase',
        'segun_equipamiento' => 'Pago según equipamiento',
        'sin_cobro' => 'Sin cobro',
        _ => '',
      },
      if (minimo > 0) 'mínimo $minimo ${minimo == 1 ? 'clase' : 'clases'}',
      if (c.reglas['usaPuntos'] != false) 'puntos',
    ].where((x) => x.isNotEmpty).join(' · ');
  }

  /// Las reglas de un equipo en secciones, como la pantalla principal.
  Future<void> _abrirEquipo(String nombre) => SubAjustes.abrir<void>(
    context,
    _SeccionReglas(
      titulo: 'Reglas de $nombre',
      cambios: _rev,
      hijos: (c) => [
        GrupoAjustes(
          filas: [
            // Requisitos y equipamiento separados (Victor, 18-12-2026).
            for (final (tipo, titulo, icono) in [
              if (_equipos.any((e) => '${e['nombre']}' == nombre && e['es_default'] != true)) ('requisitos', 'Requisitos del equipo', Symbols.verified_rounded),
              if (FuncionesLiga.finanzas(s)) ('cobros', 'Cobros y pagos', Symbols.payments_rounded),
              ('asistencia', 'Puntos y asistencia', Symbols.event_available_rounded),
              ('equipamiento', 'Equipamiento', Symbols.inventory_2_rounded),
            ])
              FilaAjuste(
                icono: icono,
                titulo: titulo,
                alTocar: () => SubAjustes.abrir<void>(
                  c,
                  _SeccionReglas(
                    titulo: titulo,
                    cambios: _rev,
                    hijos: (_) => [
                      ReglasDeEquipo(sesion: s, nombre: nombre, filtrosTipo: {tipo}),
                    ],
                  ),
                ),
              ),
            if (_gestiona)
              FilaAjuste(
                icono: Symbols.swap_vert_rounded,
                titulo: 'Cambios de equipo',
                valor: 'Cuándo se aplican los cambios de $nombre',
                alTocar: () => SubAjustes.abrir<void>(
                  c,
                  _SeccionReglas(
                    titulo: 'Cambios de equipo',
                    cambios: _rev,
                    hijos: (c2) => [
                      _tarjetaCorte(
                        c2,
                        titulo: 'Cuándo se aplican los cambios de $nombre',
                        corte: _cortePorEquipo[nombre] ?? _corte,
                        equipo: nombre,
                        siempreAbierta: true,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );

  /// Abre la sección de una tarjeta y la deja abierta (buscador, avisos).
  void _abrirTemaDeTarjeta(String id) {
    final t = [...?_t, ..._locales(ConfigLiga.de(s))].where((x) => '${x['id']}' == id).firstOrNull;
    if (t == null) return;
    _abrirSeccion(_temaDe(t));
    Future<void>.delayed(Movimiento.largo, () {
      if (mounted) _abrirTarjeta(id);
    });
  }

  /// Interruptor de un tema, dentro de su sección (Victor, 18-12-2026): al
  /// tocarlo sale el repaso de lo que cambia y recién al confirmar se mueve.
  Widget _interruptorTema(BuildContext context, (String, String, String, String?, bool) x) {
    final p = context.pivot;
    final (_, nombre, que, clave, on) = x;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: clave == null
            ? SwitchListTile(
                value: on,
                title: Text('Usar ${nombre.toLowerCase()}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(on ? 'Al menos un equipo cobra.' : 'Ningún equipo cobra. $que', style: TextStyle(height: 1.35, color: p.textoSecundario)),
                onChanged: !s.tieneArea('finanzas') || _guardandoPiramide ? null : (v) => _alternarCobros(v, cerrar: () => Navigator.of(context).pop()),
              )
            : SwitchListTile(
                value: on,
                title: Text('Usar ${nombre.toLowerCase()}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(on ? que : 'No se usa en tu liga.', style: TextStyle(height: 1.35, color: p.textoSecundario)),
                onChanged: !s.tieneArea('equipo') || _guardandoPiramide ? null : (v) => _alternarPiramide(clave, v),
              ),
      ),
    );
  }

  List<Widget> _contenidoSeccion(BuildContext context, String clave) {
    final p = context.pivot;
    final c = ConfigLiga.de(s);
    final cards = _cartasVisibles(_t ?? const []);
    return [
      if (_viendoGuardado) ...[const AvisoGuardado(), const SizedBox(height: 10)],
      if (_gestiona)
        for (final x in _piramide(c))
          if (x.$1 == clave) _interruptorTema(context, x),
      if (clave.startsWith('tema_'))
        if (_temasApagados(c).contains(clave)) ...[
          if (_gestiona) _tarjetaApagada(context, clave),
        ] else
          for (final t in _cartasDelTema(cards, clave)) _tarjeta(context, t, unica: _cartasDelTema(cards, clave).length == 1),
      if (clave == 'tema_asistencia' && s.tieneArea('asistencia')) _resumenEvento(context),
      if (clave == 'cambios')
        Padding(
          key: _kCorteLiga,
          padding: const EdgeInsets.only(top: 2),
          child: _tarjetaCorte(context, titulo: 'Cuándo se aplican los cambios de la liga', corte: _corte, equipo: null, siempreAbierta: true),
        ),
      // Cada equipo con su logo y un vistazo de lo que usa; al entrar, sus
      // reglas en secciones como la pantalla principal (Victor, 18-12-2026).
      if (clave == 'equipos')
        GrupoAjustes(
          filas: [
            for (final e in _equipos)
              FilaAjuste(
                key: ValueKey('equipo-${e['nombre']}'),
                icono: Symbols.groups_rounded,
                leading: LogoEquipo(nombre: '${e['nombre']}', url: '${e['logo'] ?? ''}', tamano: 36),
                titulo: '${e['nombre']}',
                valor: _vistazoEquipo(e),
                alTocar: () => _abrirEquipo('${e['nombre']}'),
              ),
          ],
        ),
      if (clave == 'usadas')
        Material(
          color: p.tarjeta,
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
                  children: [Text('Se aplicó a: ${(u['quienes'] as List? ?? const []).join(', ')}', style: TextStyle(height: 1.4, color: p.textoSecundario))],
                ),
            ],
          ),
        ),
    ];
  }

  /// Tarjetas de las reglas de la liga y sus accesos, sin el ListView propio:
  /// así se ven igual en la vista con selector (Toda la liga) para Pivots.
  List<Widget> _contenidoLiga(BuildContext context, List<Map<String, dynamic>> l, {Widget? extra}) {
    final p = context.pivot;
    // Todas las reglas como tarjetas (Victor, 2026-12-07): las del servidor y
    // las que arma la app; sin Más reglas de la liga ni Armar con preguntas.
    // Se agrupan por tema y cada tema es una sección de la lista y del filtro
    // (Victor, 2026-12-17).
    // Quien no gestiona no ve las reglas desactivadas (Victor, 18-12-2026).
    final cards = [...l, ..._locales(ConfigLiga.de(s))].where(_coincide).where(_pasaEstado).where((t) => _gestiona || _estadoDe(t) != false).toList();
    final apagados = _temasApagados(ConfigLiga.de(s));
    final porTema = <String, List<Map<String, dynamic>>>{};
    for (final (clave, _, _) in _temas) {
      final lista = _cartasDelTema(cards, clave);
      if (lista.isNotEmpty) porTema[clave] = lista;
    }
    return [
      // Sin conexión: se está viendo la última respuesta guardada de las reglas
      // (Victor, 2026-12-11).
      if (_viendoGuardado) ...[const AvisoGuardado(), const SizedBox(height: 10)],
      // «Así funciona tu liga» se quitó para Pivots: no agregaba (Victor, 2026-12-05).
      if (!_gestiona && _seccionReglas == null)
        const BannerAyuda(
          clave: 'ayuda_reglas_de_la_liga',
          titulo: '¿Qué reglas tiene la liga?',
          texto: 'Cada tarjeta dice la regla y cómo te afecta. Toca una para ver tu caso.',
        ),
      // Reglas más usadas el mes pasado y a quién (2026-12-04).
      if (_gestiona && _usadas.isNotEmpty && _verSeccion('usadas')) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Text('REGLAS MÁS USADAS EN ${_mesPasado.toUpperCase()}', style: PivotEstilos.tituloSeccion(p)),
        ),
        Material(
          color: p.tarjeta,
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
                  children: [Text('Se aplicó a: ${(u['quienes'] as List? ?? const []).join(', ')}', style: TextStyle(height: 1.4, color: p.textoSecundario))],
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
      ],
      for (final (clave, titulo, _) in _temas)
        if (_verSeccion(clave) && (porTema[clave]?.isNotEmpty ?? false)) ...[
          _tituloLista(context, titulo.toUpperCase(), arriba: 4),
          if (apagados.contains(clave)) ...[if (_gestiona) _tarjetaApagada(context, clave)] else for (final t in porTema[clave]!) _tarjeta(context, t),
        ],
      ?extra,
      // Preferencia de aviso del Pivot: antes vivía en Notificaciones (Victor, 2026-12-16).
      if (_verSeccion('avisos') && s.tieneArea('asistencia')) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
          child: Text('AVISOS', style: PivotEstilos.tituloSeccion(p)),
        ),
        _resumenEvento(context),
      ],
      const SizedBox(height: 80),
    ];
  }

  /// Filtros de Reglas (Victor, 2026-12-11): el botón va dentro del buscador
  /// de la barra y la hoja elige de quién son las reglas (Toda la liga o cada
  /// equipo), el estado, la sección de la lista y, en las reglas de un
  /// equipo, la parte que se quiere ver (Victor, 2026-12-17). En la liga los
  /// temas de la lista reemplazan al viejo filtro por tipo. Ya no hay pills
  /// debajo del buscador.
  bool get _hayFiltrosReglas =>
      _filtros.isNotEmpty || _estadoReglas != _EstadoReglas.todas || _seccionReglas != null || (_gestiona && _vistaElegida != '__liga__');

  Future<void> _abrirFiltrosReglas() async {
    _focoBuscador.unfocus();
    await abrirHoja<void>(
      context,
      builder: (_) => _HojaFiltrosReglas(
        // Con un solo equipo se puede ver solo ese equipo, aunque por defecto
        // se vean sus reglas junto a las de la liga.
        equipos: _gestiona ? [for (final e in _equipos) '${e['nombre']}'] : const [],
        elegido: _gestiona ? _vistaElegida : '__liga__',
        tipos: Set<String>.of(_filtros),
        opcionesTipo: _tiposRegla,
        estado: _estadoReglas,
        seccion: _seccionReglas,
        buscando: _buscando,
        opcionesSeccion: _seccionesDisponibles,
        alElegirEquipo: (clave) => setState(() {
          if (clave != _vistaElegida) _resaltar = null;
          _equipoSel = clave;
          _normalizarFiltrosVista();
        }),
        alElegirEstado: (valor) => setState(() => _estadoReglas = valor),
        alAlternarTipo: (clave) => setState(() {
          if (clave == null) {
            _filtros.clear();
          } else if (_filtros.contains(clave)) {
            _filtros.remove(clave);
          } else {
            _filtros.add(clave);
          }
        }),
        alElegirSeccion: (clave) => setState(() => _seccionReglas = clave),
      ),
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
      padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 96),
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
                extra: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Un solo equipo: sus reglas debajo de las de la liga, en la
                    // misma lista (no hace falta elegir entre liga y equipo).
                    if (_verSeccion('equipos') && _equipos.length == 1) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
                        child: Text('REGLAS DE ${'${_equipos.first['nombre']}'.toUpperCase()}', style: PivotEstilos.tituloSeccion(context.pivot)),
                      ),
                      ReglasDeEquipo(
                        key: ValueKey('unico|$claveFiltros'),
                        sesion: s,
                        nombre: '${_equipos.first['nombre']}',
                        filtrosTipo: Set<String>.of(_filtros),
                      ),
                    ],
                    if (_verSeccion('cambios')) ...[
                      _tituloLista(context, 'CAMBIOS DE EQUIPO'),
                      Padding(
                        key: _kCorteLiga,
                        padding: const EdgeInsets.only(top: 2),
                        child: _tarjetaCorte(context, titulo: 'Cuándo se aplican los cambios de la liga', corte: corteVista, equipo: null),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          )
        else if (_verSeccion('equipos'))
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Sin título suelto arriba (Victor, 18-12-2026): ya se ve qué equipo es.
              const SizedBox(height: 4),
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
            ],
          ),
        // En un equipo, «Cuándo se aplican» espera a que sus reglas hayan
        // cargado y muestra el corte de ese equipo (Victor, 2026-12-09).
        if (esEquipo && _verSeccion('cambios'))
          ValueListenableBuilder<bool>(
            valueListenable: ReglasDeEquipo.cargado,
            builder: (_, listo, _) => AnimatedSwitcher(
              duration: Movimiento.medio,
              transitionBuilder: Movimiento.fundido,
              child: !listo && _seccionReglas != 'cambios'
                  ? const SizedBox.shrink()
                  : Padding(
                      key: _kCorte,
                      padding: const EdgeInsets.only(top: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _tituloLista(context, 'CAMBIOS DE EQUIPO'),
                          _tarjetaCorte(context, titulo: 'Cuándo se aplican los cambios de $elegido', corte: corteVista, equipo: elegido),
                        ],
                      ),
                    ),
            ),
          ),
      ],
    );
  }

  /// Tarjeta «Cuándo se aplican los cambios de equipo» (Victor, 2026-12-09):
  /// muestra y edita el corte de la liga (`equipo` null) o el de un equipo.
  Widget _tarjetaCorte(
    BuildContext context, {
    required String titulo,
    required Map<String, dynamic>? corte,
    required String? equipo,
    bool siempreAbierta = false,
  }) {
    // Sola en su sección: abierta y sin plegarse (Victor, 18-12-2026).
    final abierta = siempreAbierta || _corteAbierto;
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
          color: activa ? PivotExpresivo.activo(p) : PivotExpresivo.secundaria(p),
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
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
        onTap: siempreAbierta ? null : _alternarCorte,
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
                  if (!siempreAbierta)
                    AnimatedRotation(
                      turns: _corteAbierto ? 0.5 : 0,
                      duration: Movimiento.medio,
                      child: Icon(Symbols.expand_more_rounded, color: p.textoSecundario),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Plegable(
                abierto: abierta,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    opcion('revisar', 'Revisar antes', 'Un Pivot la aprueba o la deja como está. Si nadie la revisa, se puede aplicar sola o esperar.'),
                    opcion('auto', 'Automático', 'Se aplican solos cuando la liga recalcula, sin revisión.'),
                    const SizedBox(height: 10),
                    AnimatedSize(
                      duration: Movimiento.medio,
                      curve: Movimiento.curva,
                      child: AnimatedSwitcher(
                        duration: Movimiento.medio,
                        transitionBuilder: Movimiento.fundido,
                        child: Text(
                          textoCorteExplicacion(modo, dia, aviso, auto),
                          key: ValueKey('$modo-$dia-$aviso-$auto'),
                          style: TextStyle(fontSize: 13.5, height: 1.4, color: p.textoSecundario),
                        ),
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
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

/// Filtro de estado de las reglas: activas, inactivas o todas (Victor,
/// 2026-12-16).
enum _EstadoReglas { todas, activas, inactivas }

/// Filtros de Reglas en una hoja de abajo (Victor, 2026-12-11): de quién son
/// las reglas (Toda la liga o cada equipo), la sección de la lista, el estado
/// y, en las reglas de un equipo, la parte que se quiere ver (Victor,
/// 2026-12-17). En la liga los temas de la lista reemplazan al viejo filtro
/// por tipo. Los cambios se aplican mientras la hoja está abierta, como en
/// Liga.
class _HojaFiltrosReglas extends StatefulWidget {
  const _HojaFiltrosReglas({
    required this.equipos,
    required this.elegido,
    required this.tipos,
    required this.opcionesTipo,
    required this.estado,
    required this.seccion,
    required this.buscando,
    required this.opcionesSeccion,
    required this.alElegirEquipo,
    required this.alElegirEstado,
    required this.alAlternarTipo,
    required this.alElegirSeccion,
  });

  final List<String> equipos;
  final String elegido;
  final Set<String> tipos;
  final Map<String, String> opcionesTipo;
  final _EstadoReglas estado;
  final String? seccion;

  /// Si se está buscando: en la búsqueda se ven tarjetas de la liga aunque la
  /// vista sea un equipo, así que el estado vuelve a ofrecerse (Victor,
  /// 2026-12-17).
  final bool buscando;

  /// Secciones que tiene la lista según la vista elegida.
  final List<(String, String)> Function(String vista) opcionesSeccion;
  final ValueChanged<String> alElegirEquipo;
  final ValueChanged<_EstadoReglas> alElegirEstado;

  /// null = todos los tipos.
  final ValueChanged<String?> alAlternarTipo;

  /// null = todas las secciones.
  final ValueChanged<String?> alElegirSeccion;

  @override
  State<_HojaFiltrosReglas> createState() => _HojaFiltrosReglasState();
}

class _HojaFiltrosReglasState extends State<_HojaFiltrosReglas> {
  late String _equipo = widget.elegido;
  late final Set<String> _tipos = {...widget.tipos};
  late _EstadoReglas _estado = widget.estado;
  late String? _seccion = widget.seccion;

  bool get _hay => _equipo != '__liga__' || _tipos.isNotEmpty || _estado != _EstadoReglas.todas || _seccion != null;

  void _limpiar() {
    setState(() {
      _equipo = '__liga__';
      _tipos.clear();
      _estado = _EstadoReglas.todas;
      _seccion = null;
    });
    widget.alElegirEquipo('__liga__');
    widget.alElegirEstado(_EstadoReglas.todas);
    widget.alAlternarTipo(null);
    widget.alElegirSeccion(null);
  }

  void _elegirEquipo(String clave) {
    final disponibles = widget.opcionesSeccion(clave).map((x) => x.$1).toSet();
    final nueva = _seccion != null && disponibles.contains(_seccion) ? _seccion : null;
    final aEquipo = clave != '__liga__';
    setState(() {
      _equipo = clave;
      _seccion = nueva;
      // Cada filtro vive donde aplica (Victor, 2026-12-17): en las reglas de
      // un equipo el estado no hace nada y en la liga la parte del equipo no
      // se ve, así que se limpian al cambiar de vista.
      if (aEquipo) {
        _estado = _EstadoReglas.todas;
      } else {
        _tipos.clear();
      }
    });
    widget.alElegirEquipo(clave);
    widget.alElegirSeccion(nueva);
    if (aEquipo) {
      widget.alElegirEstado(_EstadoReglas.todas);
    } else {
      widget.alAlternarTipo(null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final opcionesSeccion = widget.opcionesSeccion(_equipo);
    final esEquipo = _equipo != '__liga__';
    return HojaFiltros(
      hayFiltros: _hay,
      alQuitar: _limpiar,
      alListo: () => Navigator.of(context).pop(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.equipos.isNotEmpty) ...[
            const TituloFiltro('De quién son las reglas'),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 268),
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (clave, nombre, icono) in [
                    ('__liga__', 'Toda la liga', Symbols.stadium_rounded),
                    for (final e in widget.equipos) (e, e, Symbols.groups_rounded),
                  ])
                    ListTile(
                      leading: Icon(icono),
                      title: Text(nombre),
                      selected: _equipo == clave,
                      trailing: _equipo == clave ? const Icon(Symbols.check_rounded) : null,
                      onTap: () => _elegirEquipo(clave),
                    ),
                ],
              ),
            ),
          ],
          if (!esEquipo || widget.buscando) ...[
            const TituloFiltro('Estado'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ChipsFiltro(
                children: [
                  for (final (valor, texto) in const [
                    (_EstadoReglas.todas, 'Todas'),
                    (_EstadoReglas.activas, 'Activas'),
                    (_EstadoReglas.inactivas, 'Inactivas'),
                  ])
                    ChipFiltro(
                      texto: texto,
                      elegido: _estado == valor,
                      alTocar: (_) {
                        setState(() => _estado = valor);
                        widget.alElegirEstado(valor);
                      },
                    ),
                ],
              ),
            ),
          ],
          if (esEquipo) ...[
            TituloFiltro('Parte de las reglas de $_equipo'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ChipsFiltro(
                children: [
                  ChipFiltro(
                    texto: 'Todas',
                    elegido: _tipos.isEmpty,
                    alTocar: (_) {
                      setState(_tipos.clear);
                      widget.alAlternarTipo(null);
                    },
                  ),
                  for (final t in widget.opcionesTipo.entries)
                    ChipFiltro(
                      texto: t.value,
                      elegido: _tipos.contains(t.key),
                      alTocar: (_) {
                        setState(() => _tipos.contains(t.key) ? _tipos.remove(t.key) : _tipos.add(t.key));
                        widget.alAlternarTipo(t.key);
                      },
                    ),
                ],
              ),
            ),
          ],
          const TituloFiltro('Sección'),
          // Las secciones van en dos filas que se deslizan juntas de derecha a
          // izquierda (Victor, 2026-12-17): la hoja queda compacta y el borde
          // difuminado avisa que hay más para ver.
          BordesDifuminados(
            child: SingleChildScrollView(
              key: const ValueKey('secciones-deslizables'),
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _ChipsSeccionDosFilas(
                chips: [
                  ChipFiltro(
                    texto: 'Todas',
                    elegido: _seccion == null,
                    alTocar: (_) {
                      setState(() => _seccion = null);
                      widget.alElegirSeccion(null);
                    },
                  ),
                  for (final (clave, texto) in opcionesSeccion)
                    ChipFiltro(
                      texto: texto,
                      elegido: _seccion == clave,
                      alTocar: (_) {
                        setState(() => _seccion = clave);
                        widget.alElegirSeccion(clave);
                      },
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

/// Chips repartidos en dos filas que se mueven con el mismo scroll horizontal
/// (Victor, 2026-12-17). Se alternan para que las dos filas ocupen un ancho
/// parecido.
class _ChipsSeccionDosFilas extends StatelessWidget {
  const _ChipsSeccionDosFilas({required this.chips});

  final List<Widget> chips;

  Widget _fila(List<Widget> l) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < l.length; i++) ...[if (i > 0) const SizedBox(width: 8), l[i]],
    ],
  );

  @override
  Widget build(BuildContext context) {
    final pares = <Widget>[], impares = <Widget>[];
    for (var i = 0; i < chips.length; i++) {
      (i.isEven ? pares : impares).add(chips[i]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _fila(pares),
        if (impares.isNotEmpty) ...[const SizedBox(height: 8), _fila(impares)],
      ],
    );
  }
}

/// Una sección de Reglas en su subsección (Victor, 18-12-2026). Se rearma
/// cuando cambia algo en la pantalla de Reglas.
class _SeccionReglas extends StatelessWidget {
  const _SeccionReglas({required this.titulo, required this.cambios, required this.hijos});
  final String titulo;
  final Listenable cambios;
  final List<Widget> Function(BuildContext) hijos;

  @override
  Widget build(BuildContext context) => Scaffold(
    extendBodyBehindAppBar: true,
    appBar: BarraPivot(
      title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
    ),
    body: ListenableBuilder(
      listenable: cambios,
      builder: (context, _) => ListView(padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)), children: hijos(context)),
    ),
  );
}
