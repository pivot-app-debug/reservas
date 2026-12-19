import 'dart:convert';

import 'package:flutter/material.dart';

import 'equipo_modelos.dart';
import 'equipo_repo.dart';

import '../core/campo_busqueda.dart';
import '../core/encabezado_seccion.dart' show BotonCrear;

import 'package:shared_preferences/shared_preferences.dart';

import '../ajustes/componentes.dart' show SubAjustes;

export '../coach/niveles_coach.dart' show nivelesCoach, nivelesCoachElegibles, NivelesCoach, NivelCoach;
import '../coach/coach_screen.dart' show barraCoach, errorCoach;
import '../core/api.dart';
import '../coach/niveles_coach.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../sesion/sesion.dart';
import '../core/movimiento.dart';
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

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
  const _ListaHabilidades({super.key, required this.sesion, this.embebida = false, this.arribaVisible, this.sliver = false});
  final Sesion sesion;

  /// Dentro de un `CustomScrollView` (Progreso › Contenidos, Victor,
  /// 2026-12-10): cada grupo es un sliver con su encabezado fijo mientras está
  /// abierto, debajo de los encabezados de Contenidos.
  final bool sliver;

  /// Dentro del desplegable Habilidades de Contenidos (Victor, 2026-12-06).
  final bool embebida;

  /// Desde el borde de arriba del scroll hasta donde puede quedar un
  /// encabezado sin taparse con la barra (Victor, 2026-12-10). Sin darlo, se
  /// calcula con la barra de la pantalla.
  final double? arribaVisible;

  @override
  State<_ListaHabilidades> createState() => _ListaHabilidadesState();
}

/// Habilidades con sus grupos, para agregar, editar y ordenar ahí mismo, sin
/// entrar a otra pantalla (Victor, 2026-12-06).
class HabilidadesEnLinea extends StatelessWidget {
  const HabilidadesEnLinea({super.key, required this.sesion, this.arribaVisible, this.sliver = false});
  final Sesion sesion;

  /// El botón flotante de Contenidos (Victor, 2026-12-11 noche): clave,
  /// texto y acción. «Añadir subgrupo» mientras se ven los subgrupos del
  /// grupo abierto; «Añadir grupo» antes o después de ellos.
  static final anadirFlotante = ValueNotifier<(String, String, VoidCallback)?>(null);

  /// Devuelve slivers, con el encabezado del grupo abierto fijo (Victor,
  /// 2026-12-10). Va directo dentro de un `CustomScrollView`.
  final bool sliver;

  /// Desde el borde de arriba del scroll hasta donde puede quedar un
  /// encabezado sin taparse con la barra (Victor, 2026-12-10).
  final double? arribaVisible;

  /// Trae la lista antes de abrir el desplegable.
  static Future<void> precargar(Sesion s) async {
    if (_ListaHabilidadesState._cacheDe(s) != null) return;
    try {
      final r = await s.api.get('getHabilidades');
      NivelesCoach.actualizar(r['niveles'], s);
      _ListaHabilidadesState._guardarCache(s, [for (final h in (r['habilidades'] as List? ?? const [])) Map<String, dynamic>.from(h as Map)]);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => _ListaHabilidades(sesion: sesion, embebida: true, arribaVisible: arribaVisible, sliver: sliver);
}

class _ListaHabilidadesState extends State<_ListaHabilidades> {
  List<Map<String, dynamic>>? _l;
  final Set<String> _abiertos = {};

  /// Con más de 3 grupos se ven los 3 primeros y «Ver todos», con buscador
  /// (mockup de Contenidos, Victor 18-12-2026).
  bool _verTodosGrupos = false;
  final _buscaGrupo = TextEditingController();
  String _qGrupo = '';

  /// Campo abierto para escribir: «hab:nivel\u0001subgrupo», «sub:nivel» o «nivel».
  String? _escribiendo;
  final _campo = TextEditingController();
  final _foco = FocusNode();
  bool _ocupado = false;

  /// Falló la carga y no hay nada guardado: se muestra Reintentar en vez del
  /// esqueleto en gris (Victor, 2026-12-09).
  bool _fallo = false;

  /// Encabezados de los grupos y subgrupos, para dejarlos a la vista cuando se
  /// abren o cierran (Victor, 2026-12-10).
  final _clavesNivel = <String, GlobalKey>{};
  final _clavesSub = <String, GlobalKey>{};

  GlobalKey _clave(Map<String, GlobalKey> mapa, String clave) => mapa.putIfAbsent(clave, () => GlobalKey());

  /// Subgrupos creados sin habilidades todavía (Victor, 2026-12-05). El
  /// servidor guarda el subgrupo en cada habilidad, así que hasta tener la
  /// primera quedan en el teléfono.
  Map<String, List<String>> _vacios = {};
  // Por liga/sesión (Victor, 2026-12-16): los subgrupos vacíos de una liga no
  // aparecen en otra.
  String get _claveVacios => 'habilidades_subgrupos_vacios_${_claveDe(s)}';

  Sesion get s => widget.sesion;

  Map<String, List<String>> get _subgrupos {
    final m = <String, Set<String>>{};
    for (final h in _l ?? const <Map<String, dynamic>>[]) {
      (m['${h['nivel'] ?? NivelesCoach.primero}'] ??= {}).add('${h['categoria']}');
    }
    // El orden guardado manda; lo que no está en la lista, alfabético
    // (Victor, 2026-12-09).
    int por(String nivel, String a, String b) {
      final orden = _ordenSub[nivel] ?? const <String>[];
      final ia = orden.indexOf(a), ib = orden.indexOf(b);
      if (ia >= 0 && ib >= 0) return ia.compareTo(ib);
      if (ia >= 0) return -1;
      if (ib >= 0) return 1;
      return a.toLowerCase().compareTo(b.toLowerCase());
    }

    return {for (final e in m.entries) e.key: (e.value.toList()..sort((a, b) => por(e.key, a, b)))};
  }

  /// Reordena los subgrupos de un nivel y lo guarda (Victor, 2026-12-09).
  Future<void> _ordenarSubgrupos(String nivel, int de, int a) async {
    final actual = [...(_subgrupos[nivel] ?? const <String>[])];
    if (de < 0 || de >= actual.length || a < 0 || a > actual.length) return;
    final movido = actual.removeAt(de);
    actual.insert(a > de ? a - 1 : a, movido);
    setState(() => _ordenSub = {..._ordenSub, nivel: actual});
    await _hacer({'accion': 'ordenSubgrupos', 'nivel': nivel, 'subs': jsonEncode(actual)});
  }

  @override
  void initState() {
    super.initState();
    NivelesCoach.activar(s);
    _l = _cacheDe(s);
    _cargar();
    // Si no llegó la lista, se reintenta y, si sigue sin datos, se muestra
    // Reintentar en vez de quedarse en gris (Victor, 2026-12-09).
    Future<void>.delayed(const Duration(seconds: 5), () {
      if (mounted && _l == null) _cargar();
    });
    Future<void>.delayed(const Duration(seconds: 12), () {
      if (mounted && _l == null && !_fallo) setState(() => _fallo = true);
    });
    _leerVacios();
    _foco.addListener(() {
      // Al salir del campo: si hay texto se guarda, si no se cierra.
      // Se espera un momento: al pasar a otro campo el foco sale y vuelve.
      if (_foco.hasFocus || _escribiendo == null) return;
      final k = _escribiendo;
      Future<void>.delayed(const Duration(milliseconds: 200), () {
        if (mounted && !_foco.hasFocus && _escribiendo == k) _enviar(cerrar: true);
      });
    });
  }

  @override
  void dispose() {
    if (widget.sliver) HabilidadesEnLinea.anadirFlotante.value = null;
    _posicion?.removeListener(_avisarAnadir);
    _campo.dispose();
    _buscaGrupo.dispose();
    _foco.dispose();
    super.dispose();
  }

  /// Botón flotante de Contenidos (Victor, 2026-12-11 noche): uno solo. Con
  /// un grupo abierto y sus subgrupos a la vista, «Añadir subgrupo»; si ya
  /// pasaste el final del grupo o no hay ninguno abierto, «Añadir grupo».
  void _avisarAnadir() {
    if (!widget.sliver || !mounted) return;
    final nivel = _abiertos.isEmpty ? null : _abiertos.last;
    var pasado = nivel == null;
    if (!pasado) {
      final ro = _kFinGrupo.currentContext?.findRenderObject();
      if (ro is RenderBox && ro.attached) {
        // El final del grupo ya subió hasta los encabezados fijos, o se llegó
        // al final de la lista con el final del grupo a la vista (el último
        // grupo nunca sube tanto: por eso nunca decía «Añadir grupo», Victor
        // 2026-12-11 noche).
        final y = ro.localToGlobal(Offset.zero).dy;
        final pos = _posicion;
        final alFinal = pos != null && pos.hasContentDimensions && pos.pixels > 0 && pos.pixels >= pos.maxScrollExtent - 4;
        final alto = MediaQuery.sizeOf(context).height;
        pasado = y < (widget.arribaVisible ?? 0) + 70 || (alFinal && y < alto);
      }
    }
    final escribiendo = _escribiendo == 'nivel' || (nivel != null && _escribiendo == 'sub:$nivel');
    final nuevo = escribiendo
        ? null
        : pasado
        ? ('grupo', 'Añadir grupo', _escribirGrupo)
        : ('sub:$nivel', 'Añadir subgrupo', () => _escribirSubgrupo(nivel!));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final actual = HabilidadesEnLinea.anadirFlotante.value;
      if (actual?.$1 != nuevo?.$1) HabilidadesEnLinea.anadirFlotante.value = nuevo;
    });
  }

  final _kFinGrupo = GlobalKey(debugLabel: 'fin-grupo');
  final _kCampoGrupo = GlobalKey(debugLabel: 'campo-grupo');
  ScrollPosition? _posicion;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.sliver) return;
    final p = Scrollable.maybeOf(context)?.position;
    if (p == _posicion) return;
    _posicion?.removeListener(_avisarAnadir);
    _posicion = p?..addListener(_avisarAnadir);
  }

  void _escribirGrupo() {
    _escribir('nivel');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _kCampoGrupo.currentContext;
      if (c != null) Scrollable.ensureVisible(c, duration: Movimiento.medio, curve: Movimiento.curva, alignment: 0.6);
    });
  }

  final _kCampoSub = GlobalKey(debugLabel: 'campo-subgrupo');

  void _escribirSubgrupo(String nivel) {
    _escribir('sub:$nivel');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _kCampoSub.currentContext;
      if (c != null) Scrollable.ensureVisible(c, duration: Movimiento.medio, curve: Movimiento.curva, alignment: 0.6);
    });
  }

  Future<void> _leerVacios() async {
    try {
      final pr = await SharedPreferences.getInstance();
      final m = jsonDecode(pr.getString(_claveVacios) ?? '{}') as Map;
      final v = {
        for (final e in m.entries) '${e.key}': ([for (final x in (e.value as List)) '$x']),
      };
      if (mounted) setState(() => _vacios = v);
    } catch (_) {}
  }

  Future<void> _guardarVacios() async {
    try {
      final pr = await SharedPreferences.getInstance();
      await pr.setString(_claveVacios, jsonEncode(_vacios));
    } catch (_) {}
  }

  void _quitarVacio(String nivel, String sub) {
    if (_vacios[nivel]?.remove(sub) ?? false) _guardarVacios();
  }

  /// Lo último cargado por liga/sesión: al abrir el desplegable se ve
  /// enseguida, sin trabarse, y no se mezcla con otra liga (Victor,
  /// 2026-12-16).
  static final Map<String, List<Map<String, dynamic>>> _caches = {};

  static String _claveDe(Sesion s) => '${s.api.token ?? ''}|${s.nombre ?? ''}';

  static List<Map<String, dynamic>>? _cacheDe(Sesion s) => _caches[_claveDe(s)];

  static void _guardarCache(Sesion s, List<Map<String, dynamic>> l) => _caches[_claveDe(s)] = l;

  /// Orden de los subgrupos por nivel (Victor, 2026-12-09): se guarda en
  /// `config_app` y llega con `getHabilidades`.
  Map<String, List<String>> _ordenSub = {};

  /// Catálogo de roles de jugador de la liga (Victor, 2026-12-09): el mismo de
  /// las fichas, editable en Ajustes. Cada habilidad se puede asignar a uno o
  /// varios y llega con su lista `roles`.
  List<String> _rolesJugador = const [];

  /// Subgrupos plegados (Victor, 2026-12-09).
  final Set<String> _subColapsados = {};

  Future<void> _cargar() async {
    try {
      final r = await s.api.get('getHabilidades');
      NivelesCoach.actualizar(r['niveles'], s);
      final lista = [for (final h in (r['habilidades'] as List? ?? const [])) Map<String, dynamic>.from(h as Map)];
      _guardarCache(s, lista);
      final orden = <String, List<String>>{};
      final o = r['subgruposOrden'];
      if (o is Map) {
        for (final e in o.entries) {
          if (e.value is List) orden['${e.key}'] = List<String>.from((e.value as List).map((x) => '$x'));
        }
      }
      if (mounted) {
        setState(() {
          _l = lista;
          _ordenSub = orden;
          _rolesJugador = [for (final r in (r['rolesJugador'] as List? ?? const [])) '$r'];
          _fallo = false;
        });
      }
    } catch (_) {
      // Antes quedaba en gris para siempre; ahora se puede reintentar
      // (Victor, 2026-12-09).
      if (mounted) setState(() => _fallo = _l == null);
    }
  }

  Future<bool> _hacer(Map<String, Object?> params, {String? ok}) async {
    setState(() => _ocupado = true);
    try {
      final r = await s.api.post('coachGuardar', params);
      if (r['exito'] == false) throw Exception('${r['error']}');
      await _cargar();
      if (ok != null && mounted) Avisos(context).mostrar(ok);
      return true;
    } catch (e) {
      if (mounted) Avisos(context).mostrar(errorCoach(e), error: true);
      return false;
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  /// Editar una habilidad (nombre, grupo, roles, apagarla) en su subsección.
  Future<void> editar([Map<String, dynamic>? h, String? categoria, String? nivelInicial]) async {
    final antes = [for (final r in (h?['roles'] as List? ?? const [])) '$r'];
    await SubAjustes.abrir<bool>(
      context,
      EditarHabilidadScreen(
        sesion: s,
        habilidad: h,
        categoria: categoria,
        nivelInicial: nivelInicial,
        subgrupos: _subgrupos,
        rolesJugador: _rolesJugador,
        rolesIniciales: antes,
        alGuardar: (resultado) async {
          if (mounted) setState(() => _abiertos.add('${resultado['nivel']}'));
          await _cargar();
          // Los roles se guardan después de la habilidad (Victor, 2026-12-09):
          // al crear, el id sale de la lista recién recargada.
          final roles = [for (final r in (resultado['roles'] as List? ?? const [])) '$r'];
          var id = '${resultado['id'] ?? h?['id'] ?? ''}';
          if (id.isEmpty) {
            for (final x in (_l ?? const <Map<String, dynamic>>[]).reversed) {
              if ('${x['nombre']}' == '${resultado['nombre']}' &&
                  '${x['categoria']}' == '${resultado['categoria']}' &&
                  '${x['nivel'] ?? NivelesCoach.primero}' == '${resultado['nivel']}') {
                id = '${x['id']}';
                break;
              }
            }
          }
          await _guardarRoles(id, roles, antes: antes);
        },
      ),
    );
  }

  /// Guarda los roles de una habilidad, solo si cambiaron (Victor, 2026-12-09).
  Future<void> _guardarRoles(String id, List<String> roles, {List<String> antes = const []}) async {
    if (id.isEmpty) return;
    if (roles.length == antes.length && roles.every(antes.contains)) return;
    await _hacer({
      'accion': 'rolHabilidad',
      'id': id,
      'roles': jsonEncode(roles),
    }, ok: roles.isEmpty ? 'La habilidad quedó para todas las personas.' : 'Roles guardados.');
  }

  /// Selector de roles de una habilidad ya guardada, desde su menú
  /// (Victor, 2026-12-09): son solo chips, sin teclado.
  Future<void> _editarRoles(Map<String, dynamic> h) async {
    final antes = [for (final r in (h['roles'] as List? ?? const [])) '$r'];
    final roles = await SubAjustes.abrir<List<String>>(context, RolesHabilidadScreen(nombre: '${h['nombre']}', catalogo: _rolesJugador, roles: antes));
    if (roles == null) return;
    await _guardarRoles('${h['id']}', roles, antes: antes);
  }

  void _escribir(String? clave) => setState(() {
    _escribiendo = clave;
    _campo.clear();
  });

  /// Deja a la vista el encabezado que se acaba de abrir o cerrar, justo
  /// debajo de la barra (Victor, 2026-12-10). Se mueve el Scrollable de
  /// verdad: los grupos y subgrupos usan listas de arrastrar que no scrollean.
  /// Con [arribaExtra] se suma lo que reserva el encabezado fijo del grupo: un
  /// subgrupo tiene que quedar debajo de él, no tapado (Victor, 2026-12-11).
  void _acomodar(GlobalKey? clave, {double arribaExtra = 0}) {
    if (clave == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = clave.currentContext;
      final ro = c?.findRenderObject();
      if (c == null || ro is! RenderBox || !ro.hasSize) return;
      final scroll = _scrollQueSeMueve(c);
      final caja = scroll?.context.findRenderObject();
      if (scroll == null || caja is! RenderBox) return;
      final pos = scroll.position;
      final arriba = (widget.arribaVisible ?? aireArriba(c)) + arribaExtra;
      // Desde el borde de arriba de la pantalla hasta el encabezado.
      final dy = ro.localToGlobal(Offset.zero, ancestor: caja).dy;
      final destino = (pos.pixels + dy - arriba).clamp(pos.minScrollExtent, pos.maxScrollExtent).toDouble();
      if ((destino - pos.pixels).abs() < 1) return;
      pos.animateTo(destino, duration: Movimiento.largo, curve: Movimiento.curva);
    });
  }

  /// El primer Scrollable que de verdad se puede mover (Victor, 2026-12-10).
  /// Las listas de arrastrar de los grupos no scrollean; el que mueve la
  /// pantalla es el de afuera.
  ScrollableState? _scrollQueSeMueve(BuildContext context) {
    ScrollableState? s = Scrollable.maybeOf(context);
    while (s != null) {
      final pos = s.position;
      if (pos.physics is! NeverScrollableScrollPhysics && pos.maxScrollExtent > 0) return s;
      s = Scrollable.maybeOf(s.context);
    }
    return null;
  }

  /// Guarda lo escrito (Enter o salir del campo). Las habilidades dejan el
  /// campo abierto para seguir sumando; un subgrupo nuevo pasa directo a su
  /// primera habilidad. Sin texto, el campo se cierra.
  Future<void> _enviar({bool cerrar = false}) async {
    final k = _escribiendo;
    final t = _campo.text.trim();
    if (k == null) return;
    if (t.isEmpty) return _escribir(null);
    if (k == 'nivel') {
      _escribir(null);
      // Para qué equipos es el grupo nuevo (Victor, 18-12-2026).
      final eq = await _elegirEquipos(t, const []);
      if (eq == null) return;
      await _hacer({'accion': 'guardarNivel', 'clave': '', 'nombre': t, 'equipos': jsonEncode(eq)});
    } else if (k.startsWith('sub:')) {
      final nivel = k.substring(4);
      setState(() {
        final l = _vacios[nivel] ??= [];
        if (!l.contains(t)) l.add(t);
        _abiertos.add(nivel);
      });
      _guardarVacios();
      _escribir(cerrar ? null : 'hab:$nivel\u0001$t');
    } else if (k.startsWith('hab:')) {
      final partes = k.substring(4).split('\u0001');
      _campo.clear();
      if (cerrar) _escribir(null);
      if (await _hacer({'accion': 'habilidad', 'id': '', 'categoria': partes[1], 'nombre': t, 'nivel': partes[0]})) {
        _quitarVacio(partes[0], partes[1]);
      }
    }
  }

  /// Arrastrar una habilidad a otro subgrupo (o a otro grupo).
  Future<void> _mover(Map<String, dynamic> h, String nivel, String sub) async {
    if ('${h['nivel'] ?? NivelesCoach.primero}' == nivel && '${h['categoria']}' == sub) return;
    if (await _hacer({
      'accion': 'habilidad',
      'id': h['id'],
      'nombre': h['nombre'],
      'categoria': sub,
      'nivel': nivel,
      'activa': true,
    }, ok: '"${h['nombre']}" pasó a $sub')) {
      _quitarVacio(nivel, sub);
    }
  }

  /// Ordenar dentro de un subgrupo: se ve al instante y se guarda por detrás.
  Future<void> _ordenar(List<Map<String, dynamic>> habs, int de, int a) async {
    if (a == de) return;
    final nuevo = [...habs];
    nuevo.insert(a, nuevo.removeAt(de));
    final l = _l;
    if (l != null) {
      // Se reemplazan en los mismos lugares de la lista completa.
      final lugares = [
        for (final (i, h) in l.indexed)
          if (habs.contains(h)) i,
      ];
      final copia = [...l];
      for (final (k, i) in lugares.indexed) {
        copia[i] = nuevo[k];
      }
      setState(() => _l = copia);
    }
    await _hacer({
      'accion': 'ordenHabilidades',
      'ids': jsonEncode([for (final h in nuevo) h['id']]),
    });
  }

  /// En modo sliver, lo que es una caja va en un `SliverToBoxAdapter`.
  Widget _caja(Widget hijo) => widget.sliver
      ? SliverToBoxAdapter(
          child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: hijo),
        )
      : hijo;

  /// Campo para escribir sin botones: Enter guarda, salir guarda o cierra.
  Widget _campoRapido(String pista) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 6),
    child: TextField(
      controller: _campo,
      focusNode: _foco,
      autofocus: true,
      textCapitalization: TextCapitalization.sentences,
      textInputAction: TextInputAction.done,
      onEditingComplete: () {}, // no suelta el teclado al guardar
      onSubmitted: (_) => _enviar(),
      // Tocar fuera con el campo vacío lo cierra; con texto, lo guarda (al
      // salir del campo). La × cancela sin guardar (Victor, 2026-12-11 noche:
      // si tocabas Añadir por error no había forma de cancelar).
      onTapOutside: (_) => _foco.unfocus(),
      decoration: InputDecoration(
        hintText: pista,
        isDense: true,
        suffixIcon: IconButton(tooltip: 'Cancelar', icon: const Icon(Symbols.close_rounded), onPressed: () => _escribir(null)),
      ),
    ),
  );

  // Mismo botón que Crear una prueba (Victor, 2026-12-06).
  Widget _botonAnadir(String texto, VoidCallback f, {bool sinBorde = false, bool rojo = false}) =>
      BotonCrear(texto: texto, alTocar: f, sinBorde: sinBorde, rojo: rojo);

  Future<String?> _pedirNombre(String titulo, String actual) async {
    final c = TextEditingController(text: actual);
    final r = await mostrarDialogo<String>(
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

  /// Cambia solo el nombre de una habilidad (deja grupo y nivel iguales).
  Future<void> _cambiarNombre(Map<String, dynamic> h) async {
    final t = await _pedirNombre('Nombre de la habilidad', '${h['nombre']}');
    if (t == null) return;
    await _hacer({
      'accion': 'habilidad',
      'id': h['id'],
      'nombre': t,
      'categoria': '${h['categoria']}',
      'nivel': '${h['nivel'] ?? NivelesCoach.primero}',
      'activa': true,
    }, ok: 'Nombre cambiado a "$t".');
  }

  Future<bool> _confirmar(String titulo, String texto, String boton) async =>
      await mostrarDialogo<bool>(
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
    final op = await abrirHoja<String>(
      context,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Symbols.edit_rounded), title: const Text('Cambiar el nombre'), onTap: () => Navigator.pop(h, 'renombrar')),
            ListTile(leading: const Icon(Symbols.groups_rounded), title: const Text('Para qué equipos es'), onTap: () => Navigator.pop(h, 'equipos')),
            if (NivelesCoach.lista.length > 1)
              ListTile(leading: const Icon(Symbols.delete_outline_rounded), title: const Text('Borrar este grupo'), onTap: () => Navigator.pop(h, 'borrar')),
          ],
        ),
      ),
    );
    if (op == 'equipos') {
      final eq = await _elegirEquipos(nv.nombre, nv.equipos);
      if (eq != null) await _hacer({'accion': 'guardarNivel', 'clave': nv.clave, 'nombre': nv.nombre, 'equipos': jsonEncode(eq)});
    } else if (op == 'renombrar') {
      final t = await _pedirNombre('Nombre del grupo', nv.nombre);
      if (t != null) await _hacer({'accion': 'guardarNivel', 'clave': nv.clave, 'nombre': t});
    } else if (op == 'borrar') {
      final ok = await _confirmar(
        '¿Borrar "${nv.nombre}"?',
        n == 0
            ? 'El grupo está vacío.'
            : 'Sus $n ${n == 1 ? 'habilidad se apaga' : 'habilidades se apagan'}: dejan de contar para los niveles, pero lo que cada persona ya logró queda en su historial.',
        'Borrar',
      );
      if (ok) await _hacer({'accion': 'quitarNivel', 'clave': nv.clave, 'forzar': true}, ok: 'Grupo borrado');
    }
  }

  /// Equipos de un grupo (Victor, 18-12-2026): ninguno marcado = todos.
  Future<List<String>?> _elegirEquipos(String grupo, List<String> actuales) {
    final repo = EquipoRepo.de(s);
    final nombres = <String>{
      for (final x in repo.personas ?? const <Integrante>[])
        if (!x.personalLiga && !x.inactivx && x.categoria.isNotEmpty) x.categoria,
      for (final n in NivelesCoach.lista) ...n.equipos,
    }.toList()..sort();
    final sel = {...actuales};
    return abrirHoja<List<String>>(
      context,
      builder: (h) => StatefulBuilder(
        builder: (h, set) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '¿Para qué equipos es $grupo?',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: h.pivot.texto),
                ),
                const SizedBox(height: 4),
                Text('Cada persona ve los grupos de su equipo. Sin marcar ninguno, es para todos.', style: TextStyle(color: h.pivot.textoSecundario)),
                const SizedBox(height: 8),
                for (final e in nombres)
                  CheckboxListTile(value: sel.contains(e), title: Text(e), onChanged: (v) => set(() => v == true ? sel.add(e) : sel.remove(e))),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(onPressed: () => Navigator.pop(h, sel.toList()..sort()), child: const Text('Guardar')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Menú de una habilidad (Victor, 2026-12-09): renombrar o elegir sus roles
  /// de jugador. Solo opciones, sin teclado dentro de la hoja.
  Future<void> _menuHabilidad(Map<String, dynamic> h) async {
    final roles = [for (final r in (h['roles'] as List? ?? const [])) '$r'];
    final op = await abrirHoja<String>(
      context,
      builder: (hoja) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('${h['nombre']}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              ),
            ),
            ListTile(leading: const Icon(Symbols.edit_rounded), title: const Text('Cambiar el nombre'), onTap: () => Navigator.pop(hoja, 'renombrar')),
            ListTile(
              leading: const Icon(Symbols.groups_2_rounded),
              title: const Text('Roles'),
              subtitle: Text(roles.isEmpty ? 'La ve todo el equipo' : roles.join(' · ')),
              onTap: () => Navigator.pop(hoja, 'roles'),
            ),
          ],
        ),
      ),
    );
    if (op == 'renombrar') {
      await _cambiarNombre(h);
    } else if (op == 'roles') {
      await _editarRoles(h);
    }
  }

  Future<void> _menuSubgrupo(String nivel, String sub, int n) async {
    if (n == 0) {
      // Subgrupo sin habilidades todavía: solo está en el teléfono.
      setState(() => _quitarVacio(nivel, sub));
      return;
    }
    final op = await abrirHoja<String>(
      context,
      builder: (h) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(leading: const Icon(Symbols.edit_rounded), title: const Text('Cambiar el nombre'), onTap: () => Navigator.pop(h, 'renombrar')),
            ListTile(leading: const Icon(Symbols.delete_outline_rounded), title: const Text('Borrar este subgrupo'), onTap: () => Navigator.pop(h, 'borrar')),
          ],
        ),
      ),
    );
    if (op == 'renombrar') {
      final t = await _pedirNombre('Nombre del subgrupo', sub);
      if (t != null) await _hacer({'accion': 'renombrarSubgrupo', 'nivel': nivel, 'de': sub, 'a': t});
    } else if (op == 'borrar') {
      final ok = await _confirmar(
        '¿Borrar "$sub"?',
        'Sus $n ${n == 1 ? 'habilidad se apaga' : 'habilidades se apagan'}: dejan de contar, pero lo ya logrado queda en el historial de cada persona.',
        'Borrar',
      );
      if (ok) await _hacer({'accion': 'quitarSubgrupo', 'nivel': nivel, 'de': sub}, ok: 'Subgrupo borrado');
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _l;
    _avisarAnadir();
    if (l == null) {
      // Sin el esqueleto gris: una línea de carga (Victor, 2026-12-09).
      if (!_fallo) {
        return _caja(
          Padding(
            key: const ValueKey('c'),
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              children: [
                SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: p.marcaTexto)),
                const SizedBox(width: 10),
                Text('Cargando habilidades…', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
              ],
            ),
          ),
        );
      }
      return _caja(
        Card(
          key: const ValueKey('fallo'),
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            leading: Icon(Symbols.cloud_off_rounded, color: p.textoSecundario),
            title: const Text('No se pudieron cargar las habilidades'),
            subtitle: const Text('Revisa la conexión y vuelve a intentarlo.'),
            trailing: TextButton(onPressed: _cargar, child: const Text('Reintentar')),
          ),
        ),
      );
    }
    Map<String, List<Map<String, dynamic>>> porGrupo(String nivel) {
      final g = <String, List<Map<String, dynamic>>>{};
      for (final h in l.where((h) => '${h['nivel'] ?? NivelesCoach.primero}' == nivel && h['activa'] != false)) {
        (g['${h['categoria']}'] ??= []).add(h);
      }
      return g;
    }

    final niveles = NivelesCoach.lista;
    final muchos = niveles.length > 3;
    final qg = _qGrupo.trim().toLowerCase();
    // Los 3 primeros, más el que esté abierto; con «Ver todos», todos los que
    // coinciden con la búsqueda.
    final mostrados = !muchos
        ? niveles
        : !_verTodosGrupos
        ? [
            for (final (i, n) in niveles.indexed)
              if (i < 3 || _abiertos.contains(n.clave)) n,
          ]
        : niveles.where((n) => qg.isEmpty || n.nombre.toLowerCase().contains(qg)).toList();
    Widget buscadorGrupos() => AnimatedSize(
      duration: Movimiento.medio,
      curve: Movimiento.curva,
      child: muchos && _verTodosGrupos
          ? Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: CampoBusqueda(
                controller: _buscaGrupo,
                hint: 'Buscar grupo',
                onChanged: (v) => setState(() => _qGrupo = v),
                onLimpiar: () => setState(() => _qGrupo = ''),
              ),
            )
          : const SizedBox(width: double.infinity),
    );
    Widget verTodos() => !muchos
        ? const SizedBox.shrink()
        : Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() {
                _verTodosGrupos = !_verTodosGrupos;
                _buscaGrupo.clear();
                _qGrupo = '';
              }),
              icon: Icon(_verTodosGrupos ? Symbols.expand_less_rounded : Symbols.expand_more_rounded),
              label: Text(_verTodosGrupos ? 'Ver menos' : 'Ver todos los grupos (${niveles.length})'),
            ),
          );
    Widget habilidad(Map<String, dynamic> h, int indice) {
      final roles = [for (final r in (h['roles'] as List? ?? const [])) '$r'];
      final fila = Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${h['nombre']}', style: TextStyle(fontSize: 15, color: p.texto)),
                  // A qué roles de jugador aplica (Victor, 2026-12-09).
                  if (roles.isNotEmpty) Text('Roles: ${roles.join(' · ')}', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Opciones',
              visualDensity: VisualDensity.compact,
              onPressed: () => _menuHabilidad(h),
              icon: const Icon(Symbols.more_horiz_rounded, size: 20),
            ),
            // Desde los puntitos se ordena dentro del subgrupo: las demás se
            // corren mientras arrastras (Victor, 2026-12-07).
            ReorderableDragStartListener(
              index: indice,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Icon(Symbols.drag_indicator_rounded, size: 20, color: p.textoSecundario),
              ),
            ),
          ],
        ),
      );
      // Mantener presionada para arrastrarla a otro subgrupo (Victor, 2026-12-05).
      return LongPressDraggable<Map<String, dynamic>>(
        key: ValueKey('hab-${h['id']}'),
        data: h,
        feedback: Material(
          color: p.tarjeta,
          elevation: 6,
          borderRadius: BorderRadius.circular(PivotRadios.chip),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(
              '${h['nombre']}',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.texto),
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: 0.35, child: fila),
        child: fila,
      );
    }

    Widget subgrupo(String nivel, String sub, List<Map<String, dynamic>> habs) {
      final clave = 'hab:$nivel\u0001$sub';
      final colapsado = _subColapsados.contains(clave);
      final drag = DragTarget<Map<String, dynamic>>(
        onWillAcceptWithDetails: (d) => '${d.data['nivel'] ?? NivelesCoach.primero}' != nivel || '${d.data['categoria']}' != sub,
        onAcceptWithDetails: (d) => _mover(d.data, nivel, sub),
        builder: (context, candidatos, _) => AnimatedContainer(
          duration: Movimiento.corto,
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: candidatos.isNotEmpty ? PivotExpresivo.activo(p) : Colors.transparent,
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    // Tocar el nombre pliega o despliega el subgrupo
                    // (Victor, 2026-12-09); la vista se acomoda (Victor,
                    // 2026-12-10).
                    child: InkWell(
                      borderRadius: BorderRadius.circular(PivotRadios.chip),
                      onTap: () {
                        setState(() => colapsado ? _subColapsados.remove(clave) : _subColapsados.add(clave));
                        // En Contenidos, debajo del encabezado fijo del grupo
                        // (Victor, 2026-12-11).
                        _acomodar(_clavesSub[clave], arribaExtra: widget.sliver ? _altoEncabezadoGrupo : 0);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Expanded(child: Text(sub.toUpperCase(), style: PivotEstilos.tituloSeccion(p))),
                            AnimatedRotation(
                              turns: colapsado ? 0 : 0.5,
                              duration: Movimiento.corto,
                              child: Icon(Symbols.expand_more_rounded, size: 20, color: p.textoSecundario),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Añadir habilidad',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _escribir(clave),
                    icon: const Icon(Symbols.add_rounded, size: 20),
                  ),
                  IconButton(
                    tooltip: habs.isEmpty ? 'Quitar' : 'Opciones',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _menuSubgrupo(nivel, sub, habs.length),
                    icon: Icon(habs.isEmpty ? Symbols.close_rounded : Symbols.more_horiz_rounded, size: 20),
                  ),
                ],
              ),
              if (!colapsado) ...[
                ReorderableListView(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  proxyDecorator: (hijo, _, _) => Material(color: p.tarjeta, elevation: 6, borderRadius: BorderRadius.circular(PivotRadios.chip), child: hijo),
                  onReorderItem: (de, a) => _ordenar(habs, de, a),
                  children: [for (final (i, h) in habs.indexed) habilidad(h, i)],
                ),
                AnimatedSize(
                  duration: Movimiento.corto,
                  curve: Movimiento.curva,
                  child: _escribiendo == clave ? _campoRapido('Nueva habilidad en $sub') : const SizedBox(width: double.infinity),
                ),
              ],
            ],
          ),
        ),
      );
      return KeyedSubtree(key: _clave(_clavesSub, clave), child: drag);
    }

    Widget nivelCard(int idx, NivelCoach nv) {
      final nivel = nv.clave;
      final g = porGrupo(nivel);
      final n = g.values.fold<int>(0, (a, x) => a + x.length);
      for (final v in _vacios[nivel] ?? const <String>[]) {
        g.putIfAbsent(v, () => []);
      }
      final abierto = _abiertos.contains(nivel);
      void alternar() {
        setState(() => abierto ? _abiertos.remove(nivel) : (_abiertos..clear()).add(nivel));
        _acomodar(_clavesNivel[nivel]);
      }

      final encabezado = Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    nv.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.texto),
                  ),
                  // Con sus equipos en la misma línea: el encabezado tiene alto
                  // fijo (Victor, 18-12-2026).
                  Text(
                    '$n ${n == 1 ? 'habilidad' : 'habilidades'} · ${nv.equipos.isEmpty ? 'Todos los equipos' : nv.equipos.join(', ')}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Subir',
              visualDensity: VisualDensity.compact,
              onPressed: idx == 0 || _ocupado ? null : () => _moverNivel(idx, -1),
              icon: const Icon(Symbols.keyboard_arrow_up_rounded),
            ),
            IconButton(
              tooltip: 'Bajar',
              visualDensity: VisualDensity.compact,
              onPressed: idx == niveles.length - 1 || _ocupado ? null : () => _moverNivel(idx, 1),
              icon: const Icon(Symbols.keyboard_arrow_down_rounded),
            ),
            IconButton(
              tooltip: 'Más opciones',
              visualDensity: VisualDensity.compact,
              onPressed: () => _menuNivel(nv, n),
              icon: const Icon(Symbols.more_vert_rounded),
            ),
            AnimatedRotation(
              turns: abierto ? 0.5 : 0,
              duration: Movimiento.medio,
              child: Icon(Symbols.expand_more_rounded, color: abierto ? p.marcaTexto : p.textoSecundario),
            ),
            const SizedBox(width: 8),
          ],
        ),
      );
      Widget cuerpo() => Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 8, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              proxyDecorator: (hijo, _, _) => Material(color: p.tarjeta, elevation: 6, borderRadius: BorderRadius.circular(PivotRadios.tarjeta), child: hijo),
              onReorderItem: (de, a) => _ordenarSubgrupos(nivel, de, a),
              children: [for (final entry in g.entries) KeyedSubtree(key: ValueKey('sub:$nivel|${entry.key}'), child: subgrupo(nivel, entry.key, entry.value))],
            ),
            AnimatedSize(
              duration: Movimiento.corto,
              curve: Movimiento.curva,
              child: _escribiendo == 'sub:$nivel'
                  ? Padding(key: _kCampoSub, padding: const EdgeInsets.symmetric(horizontal: 6), child: _campoRapido('Nombre del subgrupo'))
                  // En Contenidos el botón va fijo abajo (`anadirFlotante`).
                  : widget.sliver
                  ? const SizedBox(width: double.infinity, height: 8)
                  : _botonAnadir('Añadir subgrupo', () => _escribir('sub:$nivel')),
            ),
          ],
        ),
      );
      if (widget.sliver) {
        // El encabezado del grupo abierto queda fijo debajo de los de
        // Contenidos mientras sus habilidades pasan por debajo, y se suelta al
        // terminar el grupo (Victor, 2026-12-10). Abrir y cerrar se pliega con
        // animación.
        final r = Radius.circular(PivotRadios.tarjeta);
        return SliverMainAxisGroup(
          key: ValueKey('nivel-$nivel'),
          slivers: [
            SliverPersistentHeader(
              pinned: abierto,
              delegate: _EncabezadoGrupo(
                alto: _altoEncabezadoGrupo,
                abajo: abierto ? 0 : 12,
                hijo: KeyedSubtree(
                  key: _clave(_clavesNivel, nivel),
                  child: AnimatedContainer(
                    duration: Movimiento.medio,
                    curve: Movimiento.curva,
                    decoration: BoxDecoration(
                      color: p.tarjeta,
                      borderRadius: BorderRadius.vertical(top: r, bottom: abierto ? Radius.zero : r),
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        borderRadius: BorderRadius.vertical(top: r, bottom: abierto ? Radius.zero : r),
                        onTap: alternar,
                        child: encabezado,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Plegable(
                abierto: abierto,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Container(
                    padding: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(
                      color: p.tarjeta,
                      borderRadius: BorderRadius.vertical(bottom: r),
                    ),
                    child: cuerpo(),
                  ),
                ),
              ),
            ),
          ],
        );
      }
      final tarjeta = Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: p.tarjeta,
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                // Al abrir o cerrar, la vista se acomoda (Victor, 2026-12-10).
                onTap: () {
                  setState(() => abierto ? _abiertos.remove(nivel) : (_abiertos..clear()).add(nivel));
                  _acomodar(_clavesNivel[nivel]);
                },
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
                            Text('$n ${n == 1 ? 'habilidad' : 'habilidades'}', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Subir',
                        visualDensity: VisualDensity.compact,
                        onPressed: idx == 0 || _ocupado ? null : () => _moverNivel(idx, -1),
                        icon: const Icon(Symbols.keyboard_arrow_up_rounded),
                      ),
                      IconButton(
                        tooltip: 'Bajar',
                        visualDensity: VisualDensity.compact,
                        onPressed: idx == niveles.length - 1 || _ocupado ? null : () => _moverNivel(idx, 1),
                        icon: const Icon(Symbols.keyboard_arrow_down_rounded),
                      ),
                      IconButton(
                        tooltip: 'Más opciones',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _menuNivel(nv, n),
                        icon: const Icon(Symbols.more_vert_rounded),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: Movimiento.medio,
                switchInCurve: Movimiento.curva,
                switchOutCurve: Movimiento.curvaSalida,
                transitionBuilder: Movimiento.plegable,
                layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
                child: !abierto
                    ? const SizedBox(key: ValueKey('c'), width: double.infinity)
                    : Padding(
                        key: const ValueKey('a'),
                        padding: const EdgeInsets.fromLTRB(10, 0, 8, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ReorderableListView(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              buildDefaultDragHandles: false,
                              proxyDecorator: (hijo, _, _) =>
                                  Material(color: p.tarjeta, elevation: 6, borderRadius: BorderRadius.circular(PivotRadios.tarjeta), child: hijo),
                              onReorderItem: (de, a) => _ordenarSubgrupos(nivel, de, a),
                              children: [
                                for (final entry in g.entries)
                                  KeyedSubtree(key: ValueKey('sub:$nivel|${entry.key}'), child: subgrupo(nivel, entry.key, entry.value)),
                              ],
                            ),
                            AnimatedSize(
                              duration: Movimiento.corto,
                              curve: Movimiento.curva,
                              child: _escribiendo == 'sub:$nivel'
                                  ? Padding(padding: const EdgeInsets.symmetric(horizontal: 6), child: _campoRapido('Nombre del subgrupo'))
                                  : _botonAnadir('Añadir subgrupo', () => _escribir('sub:$nivel')),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      );
      return KeyedSubtree(key: _clave(_clavesNivel, nivel), child: tarjeta);
    }

    if (widget.sliver) {
      return SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: buscadorGrupos()),
          ),
          for (final nv in mostrados) ...[
            nivelCard(niveles.indexOf(nv), nv),
            // Marca el final del grupo abierto: de ahí para abajo el botón
            // flotante dice «Añadir grupo».
            if (_abiertos.contains(nv.clave)) SliverToBoxAdapter(child: SizedBox(key: _kFinGrupo, height: 0)),
          ],
          SliverToBoxAdapter(
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: verTodos()),
          ),
          // Sin botón «Añadir grupo» abajo (Victor, 2026-12-11 noche): lo hace
          // el botón flotante. Aquí solo aparece el campo para escribirlo.
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AnimatedSize(
                duration: Movimiento.corto,
                curve: Movimiento.curva,
                child: _escribiendo == 'nivel'
                    ? Material(
                        key: _kCampoGrupo,
                        color: p.tarjeta,
                        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                        child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4), child: _campoRapido('Nombre del grupo')),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ),
          ),
        ],
      );
    }
    // Sin texto de introducción ni botones de guardar: se escribe y listo (Victor, 2026-12-05).
    Widget lista(List<Widget> hijos) => widget.embebida
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos)
        : ListView(padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)), children: hijos);
    return lista([
      buscadorGrupos(),
      for (final nv in mostrados) nivelCard(niveles.indexOf(nv), nv),
      verTodos(),
      AnimatedSize(
        duration: Movimiento.corto,
        curve: Movimiento.curva,
        child: _escribiendo == 'nivel'
            ? Material(
                color: p.tarjeta,
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4), child: _campoRapido('Nombre del grupo')),
              )
            // Añadir grupo en rojo, como Crear una prueba (Victor, 2026-12-09);
            // el de subgrupo sigue neutro.
            : _botonAnadir('Añadir grupo', () => _escribir('nivel'), rojo: true),
      ),
    ]);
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
    this.rolesJugador = const [],
    this.rolesIniciales = const [],
  });

  /// Subgrupos que ya existen en cada grupo principal (nivel), para elegir con un toque.
  final Map<String, List<String>> subgrupos;

  /// Catálogo de roles de jugador de la liga y los que ya tiene la habilidad
  /// (Victor, 2026-12-09). Sin roles, la habilidad es para todo el equipo.
  final List<String> rolesJugador;
  final List<String> rolesIniciales;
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

  /// Roles de jugador elegidos (Victor, 2026-12-09). Se guardan al confirmar,
  /// en `config_app.habilidades_roles`.
  late final Set<String> _roles = {
    for (final r in widget.rolesIniciales)
      if (widget.rolesJugador.contains(r)) r,
  };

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
      widget.alGuardar({
        'id': widget.habilidad?['id'],
        'nombre': nombre.text.trim(),
        'categoria': cat.text.trim(),
        'activa': activa,
        'nivel': nivel,
        'roles': _roles.toList(),
      });
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() => _guardando = false);
        Avisos(context).mostrar(errorCoach(e), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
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
              const SizedBox(height: 18),
              // Roles de jugador (Victor, 2026-12-09): la habilidad se califica
              // solo a quien tiene alguno de estos roles. Sin roles, a todo el
              // equipo.
              const Text('4. Roles de jugador', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                widget.rolesJugador.isEmpty
                    ? 'Todavía no hay roles en la liga. Se pueden crear en Ajustes de la liga, en Roles.'
                    : 'Opcional. En Evaluar se califica a quien tenga alguno de estos roles; sin ninguno, la habilidad es para todo el equipo.',
                style: TextStyle(fontSize: 13, height: 1.35, color: context.pivot.textoSecundario),
              ),
              if (widget.rolesJugador.isNotEmpty) ...[
                const SizedBox(height: 6),
                SelectorRolesHabilidad(
                  catalogo: widget.rolesJugador,
                  elegidos: _roles,
                  alCambiar: (r, si) => setState(() => si ? _roles.add(r) : _roles.remove(r)),
                ),
              ],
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

// ─── Roles de las habilidades (Victor, 2026-12-09) ─────────────────────────

/// Chips para elegir uno o varios roles de jugador, con el catálogo de la
/// liga. Se usa al crear o editar una habilidad y en su menú «Roles».
class SelectorRolesHabilidad extends StatelessWidget {
  const SelectorRolesHabilidad({super.key, required this.catalogo, required this.elegidos, required this.alCambiar});
  final List<String> catalogo;
  final Set<String> elegidos;
  final void Function(String rol, bool si) alCambiar;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 6,
    children: [for (final r in catalogo) FilterChip(label: Text(r), selected: elegidos.contains(r), onSelected: (si) => alCambiar(r, si))],
  );
}

/// Subsección para elegir los roles de una habilidad ya guardada, desde su
/// menú de 3 puntos (Victor, 2026-12-09). Solo chips, sin teclado.
class RolesHabilidadScreen extends StatefulWidget {
  const RolesHabilidadScreen({super.key, required this.nombre, required this.catalogo, required this.roles});
  final String nombre;
  final List<String> catalogo;
  final List<String> roles;

  @override
  State<RolesHabilidadScreen> createState() => _RolesHabilidadScreenState();
}

class _RolesHabilidadScreenState extends State<RolesHabilidadScreen> {
  late final Set<String> _roles = {
    for (final r in widget.roles)
      if (widget.catalogo.contains(r)) r,
  };

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: barraCoach('Roles de la habilidad'),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
        children: [
          Text(
            widget.nombre,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.texto),
          ),
          const SizedBox(height: 6),
          Text(
            'En Evaluar se califica esta habilidad solo a quien tenga alguno de estos roles. Sin ninguno, es para todo el equipo.',
            style: TextStyle(fontSize: 14, height: 1.35, color: p.textoSecundario),
          ),
          const SizedBox(height: 16),
          if (widget.catalogo.isEmpty)
            Text('Todavía no hay roles en la liga. Se crean en Ajustes de la liga, en Roles.', style: TextStyle(height: 1.35, color: p.textoSecundario))
          else
            SelectorRolesHabilidad(catalogo: widget.catalogo, elegidos: _roles, alCambiar: (r, si) => setState(() => si ? _roles.add(r) : _roles.remove(r))),
        ],
      ),
      bottomNavigationBar: BarraAbajo(
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(onPressed: () => Navigator.of(context).pop(_roles.toList()), child: const Text('Guardar')),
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
    NivelesCoach.actualizar(r['niveles'], s);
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
      if (mounted) Avisos(context).mostrar(errorCoach(e), error: true);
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
          padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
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
                        IconButton(
                          tooltip: 'Subir',
                          onPressed: _ocupado || i == 0 ? null : () => _mover(i, -1),
                          icon: const Icon(Symbols.arrow_upward_rounded),
                        ),
                        IconButton(
                          tooltip: 'Bajar',
                          onPressed: _ocupado || i == l.length - 1 ? null : () => _mover(i, 1),
                          icon: const Icon(Symbols.arrow_downward_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(onPressed: _ocupado ? null : () => _editar(), icon: const Icon(Symbols.add_rounded), label: const Text('Agregar nivel')),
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
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)),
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
              icon: const Icon(Symbols.delete_outline_rounded),
              label: const Text('Quitar este nivel (solo si no tiene habilidades)'),
            ),
          ],
        ],
      ),
      bottomNavigationBar: BarraAbajo(
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _nombre.text.trim().isEmpty ? null : () => Navigator.of(context).pop({'nombre': _nombre.text.trim()}),
          child: const Text('Guardar'),
        ),
      ),
    );
  }
}

/// Alto del encabezado de un grupo de habilidades fijo (Victor, 2026-12-10).
const _altoEncabezadoGrupo = 60.0;

/// Encabezado fijo de un grupo de habilidades dentro de Contenidos (Victor,
/// 2026-12-10). Lo que pasa por detrás se ve desenfocado.
class _EncabezadoGrupo extends SliverPersistentHeaderDelegate {
  _EncabezadoGrupo({required this.alto, required this.abajo, required this.hijo});
  final double alto;
  final double abajo;
  final Widget hijo;

  @override
  double get minExtent => alto + abajo;

  @override
  double get maxExtent => alto + abajo;

  @override
  // Fijo: tapa con la copia del fondo (definición global, `MascaraFija`).
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => MascaraFija(
    // Siempre: la copia del fondo es igual al fondo, así que no se nota
    // cuando no hay nada detrás (antes no se activaba al quedar fijo debajo
    // de otro fijo y asomaba el contenido).
    activo: true,
    // Sin desvanecido: la máscara tapa el alto real del encabezado (título,
    // contador y aire) y corta en su borde inferior, así los subgrupos no
    // asoman (Victor, 2026-12-11).
    fundido: 0,
    child: Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, abajo),
      child: SizedBox(height: alto, child: hijo),
    ),
  );

  @override
  bool shouldRebuild(_EncabezadoGrupo old) => true;
}
