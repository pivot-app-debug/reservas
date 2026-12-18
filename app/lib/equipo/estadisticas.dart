import 'package:flutter/material.dart';

import '../ajustes/componentes.dart';
import '../core/encabezado_seccion.dart' show TarjetaCrear;
import '../core/pronombres.dart';
import '../core/api.dart';
import '../core/fechas.dart';
import '../core/onda_avance.dart';
import '../core/tema.dart';
import '../core/fondo_logo.dart';

import 'desglose_screen.dart';
import 'equipo_modelos.dart';
import 'equipo_repo.dart';
import '../core/vidrio.dart';
import '../core/esqueleto.dart';
import '../core/movimiento.dart';
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/grupo_conectado.dart';
import '../coach/estadisticas_coach.dart';
import '../core/flotante.dart';

/// Un evento con asistencia tomada y cómo le fue a la persona.
class _Ev {
  _Ev(this.fecha, this.estado);
  final DateTime fecha;
  final String? estado; // 'A tiempo', 'Tarde' o null (no fue)
  bool get fue => estado != null;
}

int? _pct(List<_Ev> l) => l.isEmpty ? null : (l.where((e) => e.fue).length * 100 / l.length).round();

/// Datos de un año (`getEstadisticasPersona`).
class _Anio {
  _Anio(Map<String, dynamic> r)
    : eventos = [
        for (final e in (r['eventos'] as List? ?? const []))
          if (e is Map && DateTime.tryParse('${e['fecha']}') != null) _Ev(DateTime.parse('${e['fecha']}'), e['estado'] == null ? null : '${e['estado']}'),
      ],
      puntos = {
        for (final x in (r['puntos'] as List? ?? const []))
          if (x is Map) (x['mes'] as num).toInt(): x.cast<String, dynamic>(),
      },
      anios = [for (final a in (r['anios'] as List? ?? const [])) (a as num).toInt()],
      progreso = r['progreso'] is Map ? (r['progreso'] as Map).cast<String, dynamic>() : null;
  final List<_Ev> eventos;
  final Map<int, Map<String, dynamic>> puntos;
  final List<int> anios;
  final Map<String, dynamic>? progreso;

  List<_Ev> delMes(int mes) => [
    for (final e in eventos)
      if (e.fecha.month == mes) e,
  ];
  num pts(int mes, String k) => (puntos[mes]?[k] as num?) ?? 0;
  num suma(String k) => puntos.values.fold<num>(0, (s, x) => s + ((x[k] as num?) ?? 0));
  num sumaMeses(Iterable<int> meses, String k) => meses.fold<num>(0, (s, m) => s + pts(m, k));

  /// `progreso.tiers` del servidor (nombre, orden y logo de cada equipo).
  List<Map<String, dynamic>> get tiers => [
    for (final t in (progreso?['tiers'] as List? ?? const []))
      if (t is Map) t.cast<String, dynamic>(),
  ];

  Map<String, dynamic>? tierDe(String nombre) {
    final n = nombre.trim().toLowerCase();
    for (final t in tiers) {
      if ('${t['nombre'] ?? ''}'.trim().toLowerCase() == n) return t;
    }
    return null;
  }

  /// Si el equipo de destino está más arriba que el de origen, según el
  /// orden que ya manda `progreso.tiers`. Null cuando alguno no está.
  bool? subeDe(String desde, String hasta) {
    final orden = <String, int>{for (final t in tiers) '${t['nombre'] ?? ''}'.trim().toLowerCase(): (t['orden'] as num?)?.toInt() ?? 0};
    final d = orden[desde.trim().toLowerCase()], h = orden[hasta.trim().toLowerCase()];
    if (d == null || h == null) return null;
    return h < d;
  }

  /// Cambios de equipo que manda el servidor (Victor, 2026-12-09): un mes con
  /// equipo distinto al anterior, como `{fecha, desde, hasta}`. No trae el
  /// motivo: la app no lo inventa.
  List<Map<String, dynamic>> get cambiosEquipo {
    final crudo = progreso?['cambiosEquipo'];
    if (crudo is! List) return const [];
    return [
      for (final c in crudo)
        if (c is Map && DateTime.tryParse('${c['fecha'] ?? ''}') != null) c.cast<String, dynamic>(),
    ];
  }

  /// Solo hay historial cuando el servidor lo confirma y manda una lista
  /// (aunque esté vacía). El servidor lo confirma por año (`historialEquipo`);
  /// si el dato viejo no lo trae, alcanza con que venga la lista.
  bool get hayHistorialEquipo {
    final liste = progreso?['cambiosEquipo'] is List;
    final flag = progreso?['historialEquipo'];
    return flag is bool ? flag && liste : liste;
  }

  /// Fecha de ingreso a la liga (Victor, 2026-12-16): no se muestran meses
  /// anteriores ni se da por hecho que estuvo todo el año.
  DateTime? get fechaIngreso => DateTime.tryParse('${progreso?['fechaIngreso'] ?? ''}');

  String? get equipoActual {
    final c = '${progreso?['categoria'] ?? ''}'.trim();
    return c.isEmpty ? null : c;
  }
}

/// Un equipo con los meses del año en los que estuvo la persona y los números
/// de esos meses (Victor, 2026-12-09). El servidor manda los puntos por mes y
/// el historial de equipo por mes; cada mes se suma al equipo en el que estaba.
class _EquipoAnio {
  _EquipoAnio({
    required this.equipo,
    required this.meses,
    required this.eventos,
    required this.asistencia,
    required this.tareas,
    required this.total,
    required this.logo,
  });
  final String equipo;
  final List<int> meses;
  final List<_Ev> eventos;
  final num asistencia;
  final num tareas;
  final num total;
  final String? logo;

  int? get pct => _pct(eventos);
}

/// Una barra del gráfico: etiqueta, valor y si va marcada.
class _Barra {
  const _Barra({required this.etiqueta, required this.valor, this.destacada = false, this.alTocar});
  final String etiqueta;
  final num? valor;
  final bool destacada;
  final VoidCallback? alTocar;
}

/// Estadísticas de una persona (Victor, 2026-11-13): pantalla propia, desde
/// Mi perfil ("Mis estadísticas") y desde la ficha de Equipo ("Ver
/// estadísticas"). El período se elige con pills arriba (meses o años),
/// varios meses o varios años se comparan en un mismo gráfico y «Mi equipo»
/// muestra el año cuando el período es un año.
class EstadisticasScreen extends StatefulWidget {
  const EstadisticasScreen({super.key, required this.repo, required this.username, required this.nombre});
  final EquipoRepo repo;
  final String username;
  final String nombre;

  static Future<void> abrir(BuildContext context, EquipoRepo repo, Integrante p) =>
      SubAjustes.abrir(context, EstadisticasScreen(repo: repo, username: p.username, nombre: p.nombreMostrar));

  @override
  State<EstadisticasScreen> createState() => _EstadisticasScreenState();
}

class _EstadisticasScreenState extends State<EstadisticasScreen> {
  static DateTime get _hoy => Fechas.hoy();
  late int _anio = _hoy.year;
  late int _mes = _hoy.month;

  /// Meses elegidos: uno o varios para comparar (Victor, 2026-12-09).
  late Set<int> _mesesElegidos = {_hoy.month};

  /// Años elegidos: uno o varios para comparar (Victor, 2026-12-09).
  late Set<int> _aniosElegidos = {_hoy.year};

  final Map<int, _Anio> _datos = {};
  final Set<int> _cargando = {};
  final Map<int, String> _errores = {};
  bool _verTareas = false;
  bool _verAnio = false;

  /// Como jugador o como equipo técnico (Victor, 18-12-2026): las estadísticas
  /// del equipo técnico viven aquí, con los mismos filtros de mes y año.
  bool _verTecnico = false;
  bool get _esTecnico {
    if (_yo && repo.sesion.esCoach) return true;
    final x = repo.persona(widget.username);
    return x != null && (x.esCoach || x.funcionesTecnicas.isNotEmpty);
  }

  /// La pill del mes principal, para dejarla a la vista al entrar o cambiar
  /// de año (Victor, 2026-12-09).
  final GlobalKey _claveMes = GlobalKey();

  EquipoRepo get repo => widget.repo;
  bool get _yo => widget.username.toLowerCase() == (repo.sesion.nombre ?? '').toLowerCase();

  /// Pruebas de la persona con su mejor marca (Victor, 2026-11-28), según
  /// lo que quien mira puede ver.
  List<Map<String, dynamic>>? _pruebas;

  Future<void> _cargarPruebas() async {
    try {
      final r = await repo.sesion.api.get('getFichaDeportiva', {
        'username': widget.username,
        if (repo.sesion.adminToken != null) 'adminToken': repo.sesion.adminToken,
      });
      final l = [for (final x in (r['pruebas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
      if (mounted) setState(() => _pruebas = l.where((x) => (x['marcas'] as List? ?? const []).isNotEmpty).toList());
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    repo.cargar();
    _cargar(_anio);
    _cargarPruebas();
  }

  Future<void> _cargar(int anio) async {
    if (_datos.containsKey(anio) || _cargando.contains(anio)) return;
    _cargando.add(anio);
    _errores.remove(anio);
    if (mounted) setState(() {});
    try {
      final r = await repo.sesion.api.get('getEstadisticasPersona', {
        'nombreUsuario': widget.username,
        'anio': anio,
        if (repo.esAdmin) 'adminToken': repo.sesion.adminToken,
      });
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo cargar.'}');
      if (!mounted) return;
      setState(() => _datos[anio] = _Anio(r));
      _mostrarMes();
    } catch (e) {
      if (mounted) setState(() => _errores[anio] = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.');
    } finally {
      if (mounted) setState(() => _cargando.remove(anio));
    }
  }

  /// Deja la pill del mes principal a la vista dentro del carrusel (Victor,
  /// 2026-12-09). Usa solo el scroll horizontal, no el de la pantalla.
  void _mostrarMes() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _claveMes.currentContext;
      if (ctx == null) return;
      final box = ctx.findRenderObject();
      final scrollable = Scrollable.maybeOf(ctx);
      if (box == null || scrollable == null) return;
      scrollable.position.ensureVisible(box, alignment: 0.5, duration: Movimiento.largo, curve: Movimiento.curva);
    });
  }

  /// Meses del año que ya empezaron (en el año en curso no se muestran los
  /// que todavía no llegaron).
  List<int> _mesesDelAnio(int anio) => [
    for (var m = 1; m <= 12; m++)
      if (anio != _hoy.year || m <= _hoy.month) m,
  ];

  /// Meses del año que le corresponden a la persona (Victor, 2026-12-16): si
  /// ingresó a mitad de año, no se muestran los meses anteriores.
  List<int> _mesesDePersona(_Anio d, int anio) {
    final meses = _mesesDelAnio(anio);
    final ingreso = d.fechaIngreso;
    if (ingreso == null) return meses;
    if (ingreso.year > anio) return const [];
    if (ingreso.year < anio) return meses;
    return [
      for (final m in meses)
        if (m >= ingreso.month) m,
    ];
  }

  /// El equipo de cada mes del año, armado con `progreso.cambiosEquipo`
  /// (Victor, 2026-12-09). El servidor manda un cambio por mes con equipo
  /// distinto al anterior: el equipo de los meses sin cambio es el del primer
  /// cambio que viene después o, si no hay, el del último cambio anterior.
  List<String?> _equiposPorMes(_Anio d, int anio) {
    final meses = _mesesDePersona(d, anio);
    final cambios = [...d.cambiosEquipo]..sort((a, b) => '${a['fecha']}'.compareTo('${b['fecha']}'));
    final primero = DateTime(anio, 1, 1);
    String? inicial;
    for (final c in cambios) {
      final f = DateTime.tryParse('${c['fecha']}');
      if (f == null || f.isBefore(primero)) continue;
      final desde = '${c['desde'] ?? ''}'.trim();
      if (desde.isNotEmpty) inicial = desde;
      break;
    }
    if (inicial == null) {
      for (final c in cambios) {
        final f = DateTime.tryParse('${c['fecha']}');
        if (f == null || !f.isBefore(primero)) continue;
        final hasta = '${c['hasta'] ?? ''}'.trim();
        if (hasta.isNotEmpty) inicial = hasta;
      }
    }
    inicial ??= d.equipoActual;
    final salida = <String?>[for (final _ in meses) inicial];
    for (final c in cambios) {
      final f = DateTime.tryParse('${c['fecha']}');
      if (f == null || f.year != anio) continue;
      final hasta = '${c['hasta'] ?? ''}'.trim();
      if (hasta.isEmpty) continue;
      for (var i = 0; i < meses.length; i++) {
        if (meses[i] >= f.month) salida[i] = hasta;
      }
    }
    return salida;
  }

  /// Los equipos en los que estuvo ese año, con sus meses y números (Victor,
  /// 2026-12-09). Solo esos: no se comparan todos los equipos de la liga.
  List<_EquipoAnio> _equiposDelAnio(_Anio d, int anio) {
    final porMes = _equiposPorMes(d, anio);
    final meses = _mesesDePersona(d, anio);
    final porEquipo = <String, List<int>>{};
    for (var i = 0; i < meses.length; i++) {
      final e = porMes[i];
      if (e == null || e.isEmpty) continue;
      porEquipo.putIfAbsent(e, () => []).add(meses[i]);
    }
    return [
      for (final e in porEquipo.entries)
        _EquipoAnio(
          equipo: e.key,
          meses: e.value,
          eventos: [for (final m in e.value) ...d.delMes(m)],
          asistencia: d.sumaMeses(e.value, 'asistencia'),
          tareas: d.sumaMeses(e.value, 'tareas'),
          total: d.sumaMeses(e.value, 'total'),
          logo: _logoDe(d, e.key),
        ),
    ];
  }

  String? _logoDe(_Anio d, String equipo) {
    final l = '${d.tierDe(equipo)?['logo'] ?? ''}'.trim();
    return l.isEmpty ? null : l;
  }

  /// El equipo del último mes del período es «Mi equipo»; si cambió, el
  /// gráfico de equipos muestra los demás (Victor, 2026-12-09).
  _EquipoAnio? _equipoPrincipal(List<_EquipoAnio> equipos) {
    if (equipos.isEmpty) return null;
    var mejor = equipos.first;
    for (final e in equipos) {
      if (e.meses.last > mejor.meses.last) mejor = e;
    }
    return mejor;
  }

  /// Mes ↔ año con un solo cambio de estado: el fundido lo hace el
  /// AnimatedSwitcher del cuerpo (Victor, 2026-12-09).
  void _cambiarVista(bool anio) {
    if (anio == _verAnio) return;
    setState(() {
      _verAnio = anio;
      if (anio) {
        // La comparación de años arranca con el año que se estaba viendo.
        _aniosElegidos = {_anio};
      } else {
        _anio = _aniosElegidos.reduce((a, b) => a > b ? a : b);
        final maxMes = _anio == _hoy.year ? _hoy.month : 12;
        if (_mes < 1 || _mes > maxMes) _mes = maxMes;
        _mesesElegidos = {_mes};
      }
    });
    _cargar(_anio);
    if (!anio) {
      _mostrarMes();
      if (_mes == 1) _cargar(_anio - 1);
    }
  }

  Future<void> _elegirAnioMes() async {
    // La lista de años es la misma en cualquier respuesta: sirve aunque el
    // año que se está viendo todavía no haya cargado (Victor, 2026-12-09).
    final d = _datos[_anio] ?? _algunAnio;
    if (d == null || d.anios.length < 2) return;
    final a = await abrirHoja<int>(
      context,
      builder: (c) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text('Elige el año', style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            ),
            for (final x in d.anios)
              ListTile(
                title: Text('$x'),
                trailing: x == _anio ? Icon(Symbols.check_rounded, color: c.pivot.marcaTexto) : null,
                onTap: () => Navigator.of(c).pop(x),
              ),
          ],
        ),
      ),
    );
    if (a == null || !mounted || a == _anio) return;
    setState(() {
      _anio = a;
      _mes = a == _hoy.year ? _hoy.month : 12;
      _mesesElegidos = {_mes};
    });
    await _cargar(a);
    _mostrarMes();
    if (_mes == 1) _cargar(a - 1);
  }

  /// Un mes se suma o se quita de la comparación (Victor, 2026-12-09).
  void _alternarMes(int m) {
    final maxMes = _anio == _hoy.year ? _hoy.month : 12;
    if (m < 1 || m > maxMes) return;
    if (_mesesElegidos.contains(m) && _mesesElegidos.length == 1) return;
    setState(() {
      if (_mesesElegidos.contains(m)) {
        _mesesElegidos.remove(m);
        if (_mes == m) _mes = _mesesElegidos.first;
      } else {
        _mesesElegidos.add(m);
        _mes = m;
      }
    });
    if (_mesesElegidos.length == 1 && _mes == 1) _cargar(_anio - 1);
    _mostrarMes();
  }

  /// Un año se suma o se quita de la comparación (Victor, 2026-12-09).
  void _alternarAnio(int a) {
    if (_aniosElegidos.contains(a) && _aniosElegidos.length == 1) return;
    final agregando = !_aniosElegidos.contains(a);
    setState(() {
      if (agregando) {
        _aniosElegidos.add(a);
      } else {
        _aniosElegidos.remove(a);
        // Si queda uno solo, el cuerpo vuelve a ser el de ese año.
        if (_aniosElegidos.length == 1) _anio = _aniosElegidos.single;
      }
    });
    if (agregando) _cargar(a);
  }

  /// El mes anterior (puede ser diciembre del año pasado).
  (int, int) _anterior(int anio, int mes) => mes == 1 ? (anio - 1, 12) : (anio, mes - 1);
  List<_Ev>? _eventosDe(int anio, int mes) => _datos[anio]?.delMes(mes);

  /// Lecturas concretas del mes elegido, sin tono de reproche.
  List<(IconData, String)> _lecturas() {
    final out = <(IconData, String)>[];
    final ahora = _eventosDe(_anio, _mes) ?? const [];
    final (aA, mA) = _anterior(_anio, _mes);
    final antes = _eventosDe(aA, mA);
    final mes = Fechas.mes(DateTime(_anio, _mes)), mesAntes = Fechas.mes(DateTime(aA, mA));
    final esActual = _anio == _hoy.year && _mes == _hoy.month;
    final fue = ahora.where((e) => e.fue).length;
    final tu = _yo ? 'fuiste' : 'fue';

    if (antes != null && antes.isNotEmpty) {
      if (esActual) {
        // Mismo tramo del mes: del 1 al día de hoy.
        final d = _hoy.day;
        final antesTramo = antes.where((e) => e.fecha.day <= d && e.fue).length;
        final dif = fue - antesTramo;
        final tramo = d == 1 ? 'El 1 de $mes' : 'Del 1 al $d de $mes';
        final txt = dif == 0
            ? '$tramo $tu a $fue ${fue == 1 ? 'clase' : 'clases'}, igual que en esas fechas de $mesAntes.'
            : '$tramo $tu a $fue ${fue == 1 ? 'clase' : 'clases'}: ${dif.abs()} ${dif > 0 ? 'más' : 'menos'} que en esas mismas fechas de $mesAntes.';
        out.add((dif >= 0 ? Symbols.trending_up_rounded : Symbols.event_note_rounded, txt));
      } else {
        final fueAntes = antes.where((e) => e.fue).length;
        final dif = fue - fueAntes;
        if (dif != 0) {
          out.add((
            dif > 0 ? Symbols.trending_up_rounded : Symbols.event_note_rounded,
            'En $mes $tu a $fue ${fue == 1 ? 'clase' : 'clases'}, ${dif.abs()} ${dif > 0 ? 'más' : 'menos'} que en $mesAntes.',
          ));
        }
      }
      final p = _pct(ahora), pa = _pct(antes);
      if (p != null && pa != null && p != pa) {
        out.add((Symbols.percent_rounded, 'La asistencia pasó de $pa% en $mesAntes a $p% en $mes.'));
      }
    }
    // Puntualidad.
    final tarde = ahora.where((e) => e.estado == 'Tarde').length;
    if (fue >= 2) {
      out.add((
        Symbols.schedule_rounded,
        tarde == 0
            ? '${_yo ? 'Llegaste' : 'Llegó'} a horario a todas las clases de $mes.'
            : '${_yo ? 'Llegaste' : 'Llegó'} a horario a ${fue - tarde} de $fue clases.',
      ));
    }
    // Clases seguidas (las últimas, en el mes en curso).
    if (esActual) {
      final todas = [...?_eventosDe(aA, mA), ...ahora];
      var seguidas = 0;
      for (final e in todas.reversed) {
        if (!e.fue) break;
        seguidas++;
      }
      if (seguidas >= 3) out.add((Symbols.local_fire_department_rounded, '${_yo ? 'Fuiste' : 'Fue'} a las últimas $seguidas clases seguidas.'));
    }
    // Promedio de su Equipo (solo el mes en curso, con la lista ya cargada).
    final p = _pct(ahora);
    final yo = repo.persona(widget.username);
    if (esActual && p != null && yo != null) {
      final pares = [
        for (final o in repo.personas ?? const <Integrante>[])
          if (o.categoria == yo.categoria && !o.inactivx && o.asistenciaPct != null) o.asistenciaPct!,
      ];
      if (pares.length >= 3) {
        final prom = (pares.reduce((a, b) => a + b) / pares.length).round();
        out.add((
          Symbols.groups_rounded,
          p > prom + 5
              ? 'Por encima del promedio de ${yo.categoria} este mes ($prom%).'
              : p < prom - 5
              ? 'El promedio de ${yo.categoria} este mes es $prom%.'
              : 'En el promedio de ${yo.categoria} este mes ($prom%).',
        ));
      }
    }
    return out.take(4).toList();
  }

  @override
  Widget build(BuildContext context) {
    final d = _datos[_anio];
    final base = d ?? _algunAnio;
    final Widget cuerpo;
    if (base == null) {
      final error = _errores[_anio];
      cuerpo = error != null || !_cargando.contains(_anio)
          ? _errorCarga(error ?? 'No se pudo cargar. Revisa tu conexión.')
          : const Esqueleto(forma: FormaEsqueleto.tarjetas, key: ValueKey('c'));
    } else {
      final comparando = _verAnio ? _aniosElegidos.length > 1 : _mesesElegidos.length > 1;
      // Un año sin eventos ni puntos: la sección no tiene datos, así que va la
      // tarjeta de estado vacío en lugar de la tarjeta con todo en «—»
      // (Victor, 2026-12-13), como Cursos cuando no hay cursos. Quien mira las
      // estadísticas no puede crearlas: la tarjeta va sin botón.
      final vacio = d != null && d.eventos.isEmpty && d.puntos.isEmpty && !comparando;
      final anioUnico = _verAnio && !comparando ? _aniosElegidos.single : null;
      // Año: el resumen y Mi equipo en una sola tarjeta, como piezas unidas
      // (Victor, notas del doc).
      final conEquipo = _verAnio && !comparando && anioUnico != null && _puedeVerEquipo();
      final contenido = vacio
          ? TarjetaCrear(
              icono: Symbols.insights_rounded,
              seccion: 'entrenamientos',
              titulo: 'Aún no tienes estadísticas',
              texto: 'Participa en las actividades de tu equipo. Si en tu equipo se ganan puntos o hay eventos, lo verás aquí.',
            )
          : _verAnio
          ? (comparando
                ? _comparacionAnios(base)
                : conEquipo
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _RadioCaja(
                        radio: const BorderRadius.vertical(top: Radius.circular(PivotRadios.grande), bottom: Radius.circular(PivotRadios.interior)),
                        child: _contenidoAnio(anioUnico),
                      ),
                      const SizedBox(height: 3),
                      _RadioCaja(
                        radio: const BorderRadius.vertical(top: Radius.circular(PivotRadios.interior), bottom: Radius.circular(PivotRadios.grande)),
                        child: _miEquipoAnio(anioUnico),
                      ),
                    ],
                  )
                : _contenidoAnio(anioUnico!))
          : (d == null ? _cartaCargando(_anio) : (comparando ? _comparacionMeses(d) : _mesCaja(d)));
      final tecnico = _esTecnico && _verTecnico;
      final claveContenido = tecnico
          ? 'tecnico'
          : vacio
          ? 'vacio-${_verAnio ? 'anio' : 'mes'}-$_anio'
          : _verAnio
          ? 'anio-${comparando ? 'varios' : 'uno'}'
          : 'mes-${comparando ? 'varios' : 'uno'}-$_anio';
      final extras = <Widget>[
        // Mi equipo en Mes: el mes actual sigue como hoy (`_ProgresoCategoria`)
        // y, al elegir un mes puntual, no desaparece: se muestra la card del
        // año, con el equipo que tenía en ese año (Victor, 2026-12-11). Se
        // mantiene también sin estadísticas: explica cómo funciona el equipo.
        if (!_verAnio && !comparando && d != null) ...[
          if (_mes == _hoy.month && _anio == _hoy.year && d.progreso != null)
            _ProgresoCategoria(progreso: d.progreso!, yo: _yo, verPrivado: _yo || repo.esAdmin)
          else if (_puedeVerEquipo())
            _miEquipoAnio(_anio),
        ],
      ];
      cuerpo = ListView(
        key: const ValueKey('l'),
        padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 40 + MediaQuery.paddingOf(context).bottom),
        children: [
          // Las pills de mes y de año también cambian con fundido (Victor,
          // 2026-12-10: el cambio se trababa).
          AnimatedSwitcher(
            duration: Movimiento.medio,
            switchInCurve: Movimiento.curva,
            switchOutCurve: Movimiento.curvaSalida,
            transitionBuilder: Movimiento.fundido,
            layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
            child: KeyedSubtree(key: ValueKey(_verAnio), child: _verAnio ? _filaAnios(base) : _filaMeses(base)),
          ),
          const SizedBox(height: 12),
          if (_esTecnico) ...[
            SizedBox(
              width: double.infinity,
              child: GrupoConectado<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Como jugador')),
                  ButtonSegment(value: true, label: Text('Como equipo técnico')),
                ],
                selected: {_verTecnico},
                onSelectionChanged: (v) => setState(() => _verTecnico = v.first),
              ),
            ),
            const SizedBox(height: 12),
          ],
          AnimatedSwitcher(
            duration: Movimiento.medio,
            switchInCurve: Movimiento.curva,
            switchOutCurve: Movimiento.curvaSalida,
            transitionBuilder: Movimiento.fundido,
            layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
            child: KeyedSubtree(
              key: ValueKey(claveContenido),
              child: tecnico
                  ? EstadisticasCoach(
                      sesion: repo.sesion,
                      username: widget.username,
                      anio: _verAnio ? _aniosElegidos.reduce((a, b) => a > b ? a : b) : _anio,
                      meses: _verAnio ? null : _mesesElegidos,
                    )
                  : contenido,
            ),
          ),
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: Movimiento.medio,
              switchInCurve: Movimiento.curva,
              switchOutCurve: Movimiento.curvaSalida,
              transitionBuilder: Movimiento.fundido,
              layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
              child: tecnico || comparando || vacio || (!_verAnio && d == null)
                  ? const SizedBox(key: ValueKey('sin-grafico'), width: double.infinity)
                  : Padding(
                      key: ValueKey('grafico-${_verAnio ? 'anio' : 'mes'}-$_anio'),
                      padding: const EdgeInsets.only(top: 12),
                      child: _verAnio ? _graficoAnio(anioUnico!) : _graficoMeses(d!),
                    ),
            ),
          ),
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: Movimiento.medio,
              switchInCurve: Movimiento.curva,
              switchOutCurve: Movimiento.curvaSalida,
              transitionBuilder: Movimiento.fundido,
              layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topCenter, children: [...previos, ?actual]),
              child: tecnico || extras.isEmpty
                  ? const SizedBox(key: ValueKey('sin-extras'), width: double.infinity)
                  : Padding(
                      // La card de Mi equipo cambia con el mes elegido: se
                      // funde como el resto (Victor, 2026-12-11).
                      key: ValueKey('extras-$_verAnio-${comparando ? 'varios' : 'uno'}-${anioUnico ?? _anio}-${_verAnio ? '' : _mes}'),
                      padding: const EdgeInsets.only(top: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, e) in extras.indexed) ...[if (i > 0) const SizedBox(height: 12), e],
                        ],
                      ),
                    ),
            ),
          ),
          if (!tecnico && (_pruebas ?? const []).isNotEmpty) ...[const SizedBox(height: 12), _pruebasCaja()],
        ],
      );
    }
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        // Solo Estadísticas: el nombre de la persona no va en el pill
        // (Victor, 2026-12-11).
        title: const Text('Estadísticas', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          // Mes / Año centrados en su pill, sin el relleno que los corría a la
          // izquierda (Victor, 2026-12-11).
          GrupoConectado<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: false, label: Text('Mes')),
              ButtonSegment(value: true, label: Text('Año')),
            ],
            selected: {_verAnio},
            onSelectionChanged: (s) => _cambiarVista(s.first),
          ),
        ],
      ),
      // Un solo fundido para pasar de esqueleto a contenido (Victor, 2026-12-09).
      body: AnimatedSwitcher(
        duration: Movimiento.medio,
        switchInCurve: Movimiento.curva,
        switchOutCurve: Movimiento.curvaSalida,
        transitionBuilder: Movimiento.fundido,
        child: cuerpo,
      ),
    );
  }

  _Anio? get _algunAnio {
    for (final d in _datos.values) {
      return d;
    }
    return null;
  }

  bool _puedeVerEquipo() {
    if (repo.persona(widget.username)?.personalLiga == true) return false;
    return true;
  }

  /// El gráfico del mes o del año según el toggle (Victor, 2026-12-09):
  /// puntos de asistencia o puntos de tareas, nunca el total mezclado.
  num? _valorMes(_Anio d, int m) {
    if (d.puntos[m] == null) return null;
    return d.pts(m, _verTareas ? 'tareas' : 'asistencia');
  }

  num? _valorAnio(int anio) {
    final d = _datos[anio];
    if (d == null) return null;
    return d.suma(_verTareas ? 'tareas' : 'asistencia');
  }

  num _maximo(Iterable<num?> valores) => valores.fold<num>(1, (a, b) => b != null && b > a ? b : a);

  /// Las barras siempre dicen la unidad (Victor, 2026-12-10: un «107» suelto
  /// no se entendía).
  String get _sufijo => ' pts';

  /// El toggle del gráfico: puntos de asistencia y puntos de tareas, sin
  /// títulos de período (Victor, 2026-12-09).
  Widget _cabeceraGrafico() => Align(
    alignment: Alignment.centerRight,
    child: GrupoConectado<bool>(
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: const [
        ButtonSegment(value: false, label: Text('Asistencia')),
        ButtonSegment(value: true, label: Text('Tareas')),
      ],
      selected: {_verTareas},
      onSelectionChanged: (s) => setState(() => _verTareas = s.first),
    ),
  );

  /// Cards de mes/año con su contenido y su fundido.
  Widget _contenidoAnio(int anio) {
    final d = _datos[anio];
    if (d == null) return _cartaCargando(anio);
    return _anioCaja(d, anio);
  }

  // ─── Pills de período ──────────────────────────────────────────────────

  Widget _filaMeses(_Anio d) {
    final pal = context.pivot;
    final maxMes = _anio == _hoy.year ? _hoy.month : 12;
    final puedeCambiarAnio = d.anios.length > 1;
    return SizedBox(
      height: 36,
      child: Row(
        children: [
          // El año queda fijo a la izquierda: no se va con el deslizamiento
          // de los meses (Victor, 2026-12-09).
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Material(
              color: pal.suave,
              borderRadius: BorderRadius.circular(PivotRadios.boton),
              child: InkWell(
                borderRadius: BorderRadius.circular(PivotRadios.boton),
                onTap: puedeCambiarAnio ? _elegirAnioMes : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$_anio',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: pal.sobreSuave),
                        ),
                        if (puedeCambiarAnio) ...[const SizedBox(width: 2), Icon(Symbols.expand_more_rounded, size: 18, color: pal.sobreSuave)],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: BordesDifuminados(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var m = 1; m <= 12; m++)
                      Padding(
                        key: m == _mes ? _claveMes : null,
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Opacity(
                          opacity: m <= maxMes ? 1 : 0.35,
                          child: Material(
                            color: _mesesElegidos.contains(m) ? pal.marca : pal.tarjeta,
                            borderRadius: BorderRadius.circular(PivotRadios.boton),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(PivotRadios.boton),
                              onTap: m <= maxMes ? () => _alternarMes(m) : null,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                child: Center(
                                  child: Text(
                                    Fechas.mes(DateTime(_anio, m)).substring(0, 3),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: _mesesElegidos.contains(m) ? FontWeight.w700 : FontWeight.w500,
                                      color: _mesesElegidos.contains(m) ? pal.sobreMarca : pal.texto,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filaAnios(_Anio d) {
    return SizedBox(
      height: 36,
      child: BordesDifuminados(
        sangria: 16,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final a in d.anios)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Material(
                    color: _aniosElegidos.contains(a) ? context.pivot.marca : context.pivot.tarjeta,
                    borderRadius: BorderRadius.circular(PivotRadios.boton),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(PivotRadios.boton),
                      onTap: () => _alternarAnio(a),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: Center(
                          child: Text(
                            '$a',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: _aniosElegidos.contains(a) ? FontWeight.w700 : FontWeight.w500,
                              color: _aniosElegidos.contains(a) ? context.pivot.sobreMarca : context.pivot.texto,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Contenido de un mes ───────────────────────────────────────────────

  Widget _mesCaja(_Anio d) {
    final pal = context.pivot;
    final ev = d.delMes(_mes);
    final pct = _pct(ev);
    final fue = ev.where((e) => e.fue).length;
    final lecturas = _lecturas();
    return _Caja(
      hijo: AnimatedSize(
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        alignment: Alignment.topCenter,
        child: AnimatedSwitcher(
          duration: Movimiento.medio,
          layoutBuilder: (actual, previos) => Stack(alignment: Alignment.topLeft, children: [...previos, ?actual]),
          child: Column(
            key: ValueKey('mes$_anio-$_mes'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _fila([
                _Stat(valor: pct == null ? '—' : '$pct%', etiqueta: 'Asistencia'),
                _Stat(valor: ev.isEmpty ? '—' : '$fue/${ev.length}', etiqueta: 'Clases'),
              ]),
              const SizedBox(height: 10),
              _fila([
                _Stat(
                  valor: numero(d.pts(_mes, 'asistencia')),
                  etiqueta: 'Puntos por asistencia',
                  alTocar: () => _desglose('asistencia', 'Puntos por asistencia'),
                ),
                _Stat(valor: numero(d.pts(_mes, 'tareas')), etiqueta: 'Puntos por tareas', alTocar: () => _desglose('tareas', 'Puntos por tareas')),
                _Stat(valor: numero(d.pts(_mes, 'racha')), etiqueta: 'Puntos por racha', alTocar: () => _desglose('racha', 'Puntos por racha')),
              ]),
              if (lecturas.isNotEmpty) ...[
                const SizedBox(height: 14),
                for (final (icono, texto) in lecturas)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icono, size: 18, color: pal.marcaTexto),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(texto, style: TextStyle(fontSize: 14, height: 1.3, color: pal.texto)),
                        ),
                      ],
                    ),
                  ),
              ],
              // Un cambio de equipo en el mes que se está viendo (Victor, 2026-12-09).
              ..._listaCambios(d, anio: _anio, meses: {_mes}, periodo: Fechas.mes(DateTime(_anio, _mes))),
            ],
          ),
        ),
      ),
    );
  }

  /// Comparación de los meses elegidos: los mismos números y el gráfico
  /// comparativo en una sola tarjeta (Victor, 2026-12-09).
  Widget _comparacionMeses(_Anio d) {
    final meses = _mesesElegidos.toList()..sort();
    final ev = [for (final m in meses) ...d.delMes(m)];
    final pct = _pct(ev);
    final fue = ev.where((e) => e.fue).length;
    final barras = [
      for (final m in meses)
        _Barra(
          etiqueta: Fechas.mes(DateTime(_anio, m)).substring(0, 3).toUpperCase(),
          valor: _valorMes(d, m),
          destacada: true,
          alTocar: meses.length > 1 ? () => _alternarMes(m) : null,
        ),
    ];
    return _Caja(
      titulo: _cabeceraGrafico(),
      hijo: AnimatedSize(
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _fila([
              _Stat(valor: pct == null ? '—' : '$pct%', etiqueta: 'Asistencia'),
              _Stat(valor: ev.isEmpty ? '—' : '$fue/${ev.length}', etiqueta: 'Clases'),
              _Stat(valor: numero(d.sumaMeses(meses, 'total')), etiqueta: 'Puntos en total'),
            ]),
            const SizedBox(height: 14),
            _Barras(barras: barras, maximo: _maximo(barras.map((b) => b.valor)), sufijo: _sufijo),
            const SizedBox(height: 6),
            for (final (i, m) in meses.indexed) ...[if (i > 0) const SizedBox(height: 18), _filaMes(d, m)],
            ..._listaCambios(d, anio: _anio, meses: meses.toSet(), periodo: 'los meses elegidos', mostrarVacio: false),
          ],
        ),
      ),
    );
  }

  Widget _filaMes(_Anio d, int m) {
    final pal = context.pivot;
    final ev = d.delMes(m);
    final pct = _pct(ev);
    final fue = ev.where((e) => e.fue).length;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(
              Fechas.mesNombre(DateTime(_anio, m)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: pal.texto),
            ),
          ),
          Expanded(
            child: Text(
              ev.isEmpty ? 'Sin clases' : '$fue de ${ev.length} clases',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: pal.textoSecundario),
            ),
          ),
          Text(
            pct == null ? '—' : '$pct%',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: pal.texto),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 64,
            child: Text(
              '${numero(d.pts(m, 'total'))} pts',
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 12.5, color: pal.textoSecundario),
            ),
          ),
        ],
      ),
    );
  }

  // ─── Contenido de un año ───────────────────────────────────────────────

  Widget _anioCaja(_Anio d, int anio) {
    final pal = context.pivot;
    final fue = d.eventos.where((e) => e.fue).length;
    final pct = _pct(d.eventos);
    final p = repo.persona(widget.username);
    return _Caja(
      hijo: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fila([
            _Stat(valor: pct == null ? '—' : '$pct%', etiqueta: 'Asistencia'),
            _Stat(valor: d.eventos.isEmpty ? '—' : '$fue/${d.eventos.length}', etiqueta: 'Clases'),
            if (anio == _hoy.year && p != null) _Stat(valor: numero(p.horasAnio), etiqueta: 'Horas patinadas'),
          ]),
          const SizedBox(height: 10),
          _fila([
            _Stat(valor: numero(d.suma('asistencia')), etiqueta: 'Puntos por asistencia'),
            _Stat(valor: numero(d.suma('tareas')), etiqueta: 'Puntos por tareas'),
            _Stat(valor: numero(d.suma('racha')), etiqueta: 'Puntos por racha'),
          ]),
          if (d.eventos.isEmpty && d.puntos.isEmpty) ...[
            const SizedBox(height: 12),
            Text('No hay clases ni puntos registrados en $anio.', style: TextStyle(fontSize: 13, color: pal.textoSecundario)),
          ],
        ],
      ),
    );
  }

  /// Comparación de los años elegidos: el gráfico y, debajo, los datos
  /// completos de cada año (asistencia, puntos y equipos) (Victor, 2026-12-09).
  Widget _comparacionAnios(_Anio d) {
    final anios = _aniosElegidos.toList()..sort();
    final barras = [
      for (final a in anios) _Barra(etiqueta: '$a', valor: _valorAnio(a), destacada: true, alTocar: anios.length > 1 ? () => _alternarAnio(a) : null),
    ];
    return _Caja(
      titulo: _cabeceraGrafico(),
      hijo: AnimatedSize(
        duration: Movimiento.medio,
        curve: Movimiento.curva,
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Barras(barras: barras, maximo: _maximo(barras.map((b) => b.valor)), sufijo: _sufijo),
            const SizedBox(height: 6),
            for (final (i, a) in anios.indexed) ...[if (i > 0) const SizedBox(height: 20), _filaAnio(a)],
            ..._listaCambios(d, anios: anios.toSet(), periodo: 'los años elegidos'),
          ],
        ),
      ),
    );
  }

  Widget _filaAnio(int anio) {
    final pal = context.pivot;
    final d = _datos[anio];
    if (d == null) {
      final error = _errores[anio];
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              child: Text(
                '$anio',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: pal.texto),
              ),
            ),
            const SizedBox(width: 8),
            if (error == null) ...[
              const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 8),
              Text('Cargando…', style: TextStyle(fontSize: 13, color: pal.textoSecundario)),
            ] else ...[
              Expanded(
                child: Text(error, style: TextStyle(fontSize: 12.5, color: pal.textoSecundario)),
              ),
              TextButton(onPressed: () => _cargar(anio), child: const Text('Reintentar')),
            ],
          ],
        ),
      );
    }
    final pct = _pct(d.eventos);
    final fue = d.eventos.where((e) => e.fue).length;
    final equipos = _equiposDelAnio(d, anio);
    final nombres = !d.hayHistorialEquipo
        ? 'Sin historial'
        : equipos.isEmpty
        ? 'Sin equipo'
        : [for (final e in equipos) '${e.equipo} (${e.meses.length} ${e.meses.length == 1 ? 'mes' : 'meses'})'].join(' · ');
    final puntos =
        '${numero(d.suma('asistencia'))} de asistencia · ${numero(d.suma('tareas'))} de tareas · '
        '${numero(d.suma('racha'))} de racha · ${numero(d.suma('total'))} en total';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SizedBox(
                width: 46,
                child: Text(
                  '$anio',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: pal.texto),
                ),
              ),
              Expanded(
                child: Text(
                  d.eventos.isEmpty ? 'Sin clases' : '$fue de ${d.eventos.length} clases',
                  style: TextStyle(fontSize: 13, color: pal.textoSecundario),
                ),
              ),
              Text(
                pct == null ? '—' : '$pct%',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: pal.marcaTexto),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('Puntos: $puntos', style: TextStyle(fontSize: 12.5, height: 1.3, color: pal.textoSecundario)),
          const SizedBox(height: 2),
          Text('Equipos: $nombres', style: TextStyle(fontSize: 12.5, height: 1.3, color: pal.textoSecundario)),
        ],
      ),
    );
  }

  /// El gráfico del período: los meses del año, los meses elegidos o los
  /// años elegidos, según el caso (Victor, 2026-12-09).
  Widget _graficoMeses(_Anio d) {
    final barras = [
      for (final m in _mesesDelAnio(_anio))
        _Barra(
          etiqueta: Fechas.mes(DateTime(_anio, m)).substring(0, 3).toUpperCase(),
          valor: _valorMes(d, m),
          destacada: _mesesElegidos.contains(m),
          alTocar: () => _alternarMes(m),
        ),
    ];
    return _Caja(
      titulo: _cabeceraGrafico(),
      hijo: _Barras(barras: barras, maximo: _maximo(barras.map((b) => b.valor)), sufijo: _sufijo),
    );
  }

  Widget _graficoAnio(int anio) {
    final d = _datos[anio];
    if (d == null) return const SizedBox.shrink();
    final barras = [
      for (final m in _mesesDelAnio(anio))
        _Barra(
          etiqueta: Fechas.mes(DateTime(anio, m)).substring(0, 3).toUpperCase(),
          valor: _valorMes(d, m),
          destacada: true,
          alTocar: () {
            setState(() {
              _verAnio = false;
              _mes = m;
              _mesesElegidos = {m};
            });
            _mostrarMes();
          },
        ),
    ];
    return _Caja(
      titulo: _cabeceraGrafico(),
      hijo: _Barras(barras: barras, maximo: _maximo(barras.map((b) => b.valor)), sufijo: _sufijo),
    );
  }

  // ─── Mi equipo con año ─────────────────────────────────────────────────

  /// «Mi equipo» cuando el período es un año (Victor, 2026-12-09): la
  /// asistencia y los puntos del equipo en el que terminó el año, si estuvo
  /// todos los meses o cambió, el gráfico de los equipos de ese año y los
  /// cambios con su fecha. El motivo no viene del servidor: no se inventa.
  Widget _miEquipoAnio(int anio) {
    final pal = context.pivot;
    final titulo = Row(
      children: [
        Icon(Symbols.workspace_premium_rounded, size: 20, color: pal.marcaTexto),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _yo ? 'Mi equipo' : 'Su equipo',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: pal.texto),
          ),
        ),
      ],
    );
    final d = _datos[anio];
    if (d == null) {
      return _Caja(titulo: titulo, hijo: _cargandoLinea());
    }
    if (!d.hayHistorialEquipo) {
      return _Caja(
        titulo: titulo,
        hijo: Text('El historial de equipo todavía no está disponible.', style: TextStyle(fontSize: 13, height: 1.3, color: pal.textoSecundario)),
      );
    }
    final equipos = _equiposDelAnio(d, anio);
    final equipo = _equipoPrincipal(equipos);
    if (equipo == null) {
      return _Caja(
        titulo: titulo,
        hijo: Text('No hay datos de equipo para $anio.', style: TextStyle(fontSize: 13, height: 1.3, color: pal.textoSecundario)),
      );
    }
    final considerados = _mesesDePersona(d, anio);
    final todos = equipos.length == 1;
    final nombres = [for (final e in equipos) e.equipo];
    final hasta = Fechas.mes(DateTime(anio, considerados.last));
    final String textoMeses;
    if (todos) {
      // Sin el «Sí:» delante (Victor, 2026-12-11). Si ingresó a mitad de año,
      // se dice el mes de ingreso (Victor, 2026-12-16).
      if (considerados.first > 1) {
        textoMeses = 'Entró a ${equipo.equipo} en ${Fechas.mes(DateTime(anio, considerados.first))}.';
      } else {
        textoMeses = anio == _hoy.year ? 'Estuvo en ${equipo.equipo} de enero a $hasta.' : 'Estuvo todo $anio en ${equipo.equipo}.';
      }
    } else {
      textoMeses = anio == _hoy.year ? 'No: en lo que va de $anio estuvo en ${_unir(nombres)}.' : 'No: en $anio estuvo en ${_unir(nombres)}.';
    }
    return _Caja(
      logo: equipo.logo,
      titulo: titulo,
      hijo: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${equipo.equipo} · $anio',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: pal.textoSecundario),
          ),
          const SizedBox(height: 12),
          // Cada número con su nombre completo (Victor, 2026-12-10): antes un
          // «107» sin unidad no se entendía.
          _fila([
            _Stat(valor: equipo.pct == null ? '—' : '${equipo.pct}%', etiqueta: 'Asistencia en el año'),
            _Stat(valor: '${equipo.meses.length} de ${considerados.length}', etiqueta: 'Meses en el equipo'),
            _Stat(valor: numero(equipo.total), etiqueta: 'Puntos en el año'),
          ]),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(todos ? Symbols.check_circle_outline_rounded : Symbols.swap_horiz_rounded, size: 18, color: pal.marcaTexto),
              const SizedBox(width: 8),
              Expanded(
                child: Text(textoMeses, style: TextStyle(fontSize: 13.5, height: 1.3, color: pal.texto)),
              ),
            ],
          ),
          if (equipos.length > 1) ...[
            const SizedBox(height: 14),
            Text('EQUIPOS DEL AÑO', style: PivotEstilos.tituloSeccion(pal)),
            const SizedBox(height: 2),
            Text(
              _verTareas ? 'Puntos de tareas que sumaste en cada equipo.' : 'Puntos de asistencia que sumaste en cada equipo.',
              style: TextStyle(fontSize: 12.5, height: 1.3, color: pal.textoSecundario),
            ),
            const SizedBox(height: 4),
            _Barras(
              barras: [for (final e in equipos) _Barra(etiqueta: e.equipo, valor: _verTareas ? e.tareas : e.asistencia, destacada: e.equipo == equipo.equipo)],
              maximo: _maximo([for (final e in equipos) _verTareas ? e.tareas : e.asistencia]),
              sufijo: _sufijo,
            ),
          ],
          ..._listaCambios(d, anio: anio, periodo: '$anio', mostrarVacio: false),
        ],
      ),
    );
  }

  Widget _cargandoLinea() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Center(
      child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: context.pivot.marcaTexto)),
    ),
  );

  // ─── Cambios de equipo ─────────────────────────────────────────────────

  /// Los cambios de equipo del período, con su fecha (Victor, 2026-12-09).
  /// El servidor manda `{fecha, desde, hasta}`; si alguna vez trae `motivo`,
  /// se muestra; si no, se avisa que no está disponible, sin inventarlo.
  List<Widget> _listaCambios(_Anio d, {int? anio, Set<int>? meses, Set<int>? anios, required String periodo, bool mostrarVacio = true}) {
    final pal = context.pivot;
    final hayCampo = d.hayHistorialEquipo;
    if (!hayCampo && !repo.esAdmin) return const [];
    final cambios = <Map<String, dynamic>>[];
    for (final c in d.cambiosEquipo) {
      final f = DateTime.tryParse('${c['fecha']}');
      if (f == null) continue;
      if (anio != null && f.year != anio) continue;
      if (anios != null && !anios.contains(f.year)) continue;
      if (meses != null && meses.isNotEmpty && !meses.contains(f.month)) continue;
      cambios.add(c);
    }
    cambios.sort((a, b) => '${a['fecha']}'.compareTo('${b['fecha']}'));
    if (!hayCampo) {
      return [
        const SizedBox(height: 14),
        Text('CAMBIOS DE EQUIPO', style: PivotEstilos.tituloSeccion(pal)),
        const SizedBox(height: 6),
        _nota('El historial de cambios de equipo todavía no está disponible.'),
      ];
    }
    if (cambios.isEmpty) {
      if (!mostrarVacio) return const [];
      return [
        const SizedBox(height: 14),
        Text('CAMBIOS DE EQUIPO', style: PivotEstilos.tituloSeccion(pal)),
        const SizedBox(height: 6),
        Text('Sin cambios de equipo en $periodo.', style: TextStyle(fontSize: 13, color: pal.textoSecundario)),
      ];
    }
    var conMotivo = false;
    final filas = <Widget>[];
    for (final c in cambios) {
      final motivo = '${c['motivo'] ?? ''}'.trim();
      if (motivo.isNotEmpty) conMotivo = true;
      final fecha = DateTime.tryParse('${c['fecha']}')!;
      filas.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(_iconoCambio(d, c), size: 18, color: pal.marcaTexto),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _textoCambio(d, c),
                      style: TextStyle(fontWeight: FontWeight.w700, color: pal.texto),
                    ),
                    Text(Fechas.corta(fecha), style: TextStyle(fontSize: 12.5, color: pal.textoSecundario)),
                    if (motivo.isNotEmpty) Text('Motivo: $motivo', style: TextStyle(fontSize: 12.5, height: 1.3, color: pal.textoSecundario)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return [
      const SizedBox(height: 14),
      Text('CAMBIOS DE EQUIPO', style: PivotEstilos.tituloSeccion(pal)),
      const SizedBox(height: 6),
      ...filas,
      if (!conMotivo) _nota('El motivo no está disponible.'),
    ];
  }

  Widget _nota(String texto) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(Symbols.info_rounded, size: 16, color: context.pivot.textoSecundario),
      const SizedBox(width: 8),
      Expanded(
        child: Text(texto, style: TextStyle(fontSize: 12.5, height: 1.3, color: context.pivot.textoSecundario)),
      ),
    ],
  );

  IconData _iconoCambio(_Anio d, Map<String, dynamic> c) {
    final desde = '${c['desde'] ?? ''}'.trim();
    final hasta = '${c['hasta'] ?? ''}'.trim();
    if (desde.isEmpty || hasta.isEmpty) return Symbols.swap_horiz_rounded;
    final sube = d.subeDe(desde, hasta);
    return sube == true
        ? Symbols.trending_up_rounded
        : sube == false
        ? Symbols.trending_down_rounded
        : Symbols.swap_horiz_rounded;
  }

  String _textoCambio(_Anio d, Map<String, dynamic> c) {
    final desde = '${c['desde'] ?? ''}'.trim();
    final hasta = '${c['hasta'] ?? ''}'.trim();
    if (desde.isEmpty && hasta.isEmpty) return 'Cambió de equipo';
    if (desde.isEmpty) return 'Entró a $hasta';
    if (hasta.isEmpty) return 'Salió de $desde';
    final sube = d.subeDe(desde, hasta);
    if (sube == true) return 'Subió de $desde a $hasta';
    if (sube == false) return 'Bajó de $desde a $hasta';
    return 'Pasó de $desde a $hasta';
  }

  /// "A, B y C" (sin repetir).
  String _unir(List<String> l) {
    final v = <String>[];
    for (final x in l) {
      if (x.isNotEmpty && !v.contains(x)) v.add(x);
    }
    if (v.isEmpty) return '';
    if (v.length == 1) return v.first;
    return '${v.sublist(0, v.length - 1).join(', ')} y ${v.last}';
  }

  // ─── Piezas ─────────────────────────────────────────────────────────────

  Widget _pruebasCaja() {
    final pal = context.pivot;
    String n(num v) => v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);
    return _Caja(
      titulo: Text(
        'Pruebas',
        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: pal.texto),
      ),
      hijo: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final x in _pruebas!)
            Builder(
              builder: (context) {
                final marcas = [for (final m in (x['marcas'] as List? ?? const [])) Map<String, dynamic>.from(m as Map)];
                final ultima = marcas.last;
                final mejor = x['mejor'] as num?;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Symbols.timer_rounded, color: pal.marcaTexto),
                  title: Text('${x['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    [
                      if (mejor != null) 'Mejor: ${n(mejor)} ${x['unidad'] ?? ''}'.trim(),
                      'Última: ${n((ultima['valor'] as num?) ?? 0)} el ${Fechas.corta(DateTime.parse('${ultima['fecha']}'))}',
                      marcas.length == 1 ? '1 marca' : '${marcas.length} marcas',
                    ].join(' · '),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _errorCarga(String texto) {
    final pal = context.pivot;
    return Center(
      key: const ValueKey('e'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Symbols.cloud_off_rounded, size: 36, color: pal.textoSecundario),
            const SizedBox(height: 12),
            Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(color: pal.textoSecundario),
            ),
            const SizedBox(height: 12),
            FilledButton(onPressed: () => _cargar(_anio), child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }

  Widget _cartaCargando(int anio) {
    final pal = context.pivot;
    final error = _errores[anio];
    if (error == null) {
      return _Caja(hijo: _cargandoLinea());
    }
    return _Caja(
      hijo: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            error,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: pal.textoSecundario),
          ),
          const SizedBox(height: 12),
          Center(
            child: FilledButton(onPressed: () => _cargar(anio), child: const Text('Reintentar')),
          ),
        ],
      ),
    );
  }

  Widget _fila(List<Widget> tarjetas) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, t) in tarjetas.indexed) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: t)],
      ],
    ),
  );

  void _desglose(String concepto, String titulo) {
    final m = DateTime(_anio, _mes);
    DesgloseScreen.abrir(context, repo: repo, username: widget.username, concepto: concepto, titulo: titulo, mes: m, nombreMes: Fechas.mes(m));
  }
}

/// Tarjeta de Equipo (Victor, 2026-11-13): qué pide la actual,
/// cuánto lleva, qué falta y cómo sumar, en tono amable.
class _ProgresoCategoria extends StatelessWidget {
  const _ProgresoCategoria({required this.progreso, required this.yo, required this.verPrivado});
  final Map<String, dynamic> progreso;
  final bool yo;
  final bool verPrivado;

  static String _unidad(Object? u, int n) => switch ('$u') {
    'dia' => n == 1 ? 'día' : 'días',
    'semana' => n == 1 ? 'semana' : 'semanas',
    'anio' => n == 1 ? 'año' : 'años',
    _ => n == 1 ? 'mes' : 'meses',
  };

  /// "un mínimo de 3 clases asistidas o 5 puntos por tareas al mes".
  static String regla(Map t) {
    final c = (t['minClases'] as num).toInt(), p = (t['minPuntos'] as num).toInt();
    final tareas = t['puntosFuente'] != 'todos';
    final partes = [if (c > 0) c == 1 ? '1 clase asistida' : '$c clases asistidas', if (p > 0) '$p puntos${tareas ? ' por tareas' : ''}'];
    final n = (t['ventana'] as num?)?.toInt() ?? 1;
    final u = t['unidad'] ?? 'mes';
    final cada = n == 1
        ? (u == 'mes'
              ? 'al mes'
              : u == 'semana'
              ? 'a la semana'
              : u == 'anio'
              ? 'al año'
              : 'al día')
        : 'cada $n ${_unidad(u, n)}';
    return 'un mínimo de ${partes.join(t['logica'] == 'Y' ? ' y ' : ' o ')} $cada';
  }

  @override
  Widget build(BuildContext context) {
    final pal = context.pivot;
    final tiers = [
      for (final t in (progreso['tiers'] as List? ?? const []))
        if (t is Map) t,
    ];
    final cat = '${progreso['categoria'] ?? ''}';
    final i = tiers.indexWhere((t) => t['nombre'] == cat);
    final actual = i >= 0 ? tiers[i] : null;
    final superior = i > 0 ? tiers[i - 1] : null;
    final esPiso = actual?['esDefault'] == true;
    // En el equipo inicial se mira el de arriba; si no, el propio.
    final meta = esPiso ? superior : actual;
    final debajo = i >= 0 && i + 1 < tiers.length ? tiers[i + 1] : null;
    final lineas = <(IconData, String)>[];

    if (progreso['modo'] != 'auto') {
      lineas.add((Symbols.push_pin_rounded, 'Un Pivot fijó ${yo ? 'tu' : 'su'} equipo en $cat; no cambia solo.'));
    } else if (progreso['estado'] == 'Lesionadx' || progreso['estado'] == 'De viaje') {
      lineas.add((
        Symbols.pause_circle_outline_rounded,
        'Mientras esté como ${progreso['estado'] == 'Lesionadx' ? conPronombres('lesionadx', progreso['pronombres']) : 'de viaje'}, el equipo no cambia.',
      ));
    } else if (meta != null) {
      final minC = (meta['minClases'] as num).toInt(), minP = (meta['minPuntos'] as num).toInt();
      final cumpleAhora = meta['cumple'] == true;
      final cumpleAntes = meta['cumpleCerrado'] == true;
      final min = [
        if (minC > 0) '$minC clases',
        if (minP > 0) '$minP puntos${meta['puntosFuente'] != 'todos' ? ' por tareas' : ''}',
      ].join(meta['logica'] == 'Y' ? ' y ' : ' o ');
      if (esPiso) {
        final n = (progreso['mesesSeguidos'] as num?)?.toInt() ?? 0, m = (meta['mesesAscenso'] as num).toInt();
        lineas.add((
          Symbols.trending_up_rounded,
          cumpleAntes
              ? '${yo ? 'Llevas' : 'Lleva'} $n de $m meses seguidos cumpliendo lo de ${meta['nombre']} para subir.'
              : 'Para subir a ${meta['nombre']} hacen falta $m meses seguidos cumpliendo $min.',
        ));
      } else if (!cumpleAntes) {
        // Lo que decide: el período cerrado.
        final g = (meta['gracia'] as num?)?.toInt() ?? 0;
        lineas.add((
          Symbols.flag_rounded,
          '${yo ? 'No estás llegando' : 'No está llegando'} a los mínimos de $min. '
              '${g > 0 ? 'Si ${yo ? 'sigues' : 'sigue'} así $g ${_unidad(meta['graciaUnidad'], g)}, ${yo ? 'bajarás' : 'bajará'} a ${debajo?['nombre'] ?? 'otro equipo'}.' : 'Al cierre ${yo ? 'bajarás' : 'bajará'} a ${debajo?['nombre'] ?? 'otro equipo'}.'}',
        ));
      } else if (cumpleAhora) {
        lineas.add((Symbols.verified_rounded, '${yo ? 'Ya cumples' : 'Ya cumple'} con $cat este mes. ¡Bien!'));
      }
    }
    if (verPrivado && progreso['usaEquipo'] == true && progreso['modo'] == 'auto') {
      lineas.add((Symbols.inventory_2_rounded, 'Mientras use equipamiento del equipo, queda en el equipo inicial.'));
    }

    return _Caja(
      logo: actual?['logo'] as String?,
      titulo: Row(
        children: [
          Icon(Symbols.workspace_premium_rounded, size: 20, color: pal.marcaTexto),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              yo ? 'Mi equipo' : 'Su equipo',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: pal.texto),
            ),
          ),
        ],
      ),
      hijo: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (meta != null) ...[
            Text('${meta['nombre']} pide ${regla(meta)}.', style: TextStyle(fontSize: 13.5, color: pal.textoSecundario)),
            const SizedBox(height: 10),
            if ((meta['minClases'] as num) > 0)
              _Avance(titulo: (meta['unidad'] ?? 'mes') == 'mes' ? 'Clases este mes' : 'Clases', valor: meta['clases'] as num, meta: meta['minClases'] as num),
            if ((meta['minPuntos'] as num) > 0 && meta['puntos'] != null)
              _Avance(titulo: meta['puntosFuente'] != 'todos' ? 'Puntos por tareas' : 'Puntos', valor: meta['puntos'] as num, meta: meta['minPuntos'] as num),
            const SizedBox(height: 4),
          ],
          for (final (icono, texto) in lineas)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icono, size: 18, color: pal.marcaTexto),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(texto, style: TextStyle(fontSize: 14, height: 1.3, color: pal.texto)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Avance extends StatelessWidget {
  const _Avance({required this.titulo, required this.valor, required this.meta});
  final String titulo;
  final num valor;
  final num meta;

  @override
  Widget build(BuildContext context) {
    final pal = context.pivot;
    final v = meta <= 0 ? 1.0 : (valor / meta).clamp(0.0, 1.0).toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(titulo, style: TextStyle(fontSize: 13, color: pal.textoSecundario)),
              ),
              Text(
                '${numero(valor)} de ${numero(meta)}',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: pal.texto),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // Avance con la onda del estilo expresivo (DISENO.md 0).
          OndaAvance(valor: v, color: pal.marca, fondo: PivotExpresivo.secundaria(pal)),
        ],
      ),
    );
  }
}

/// Barras comparativas (Victor, 2026-12-09): sirven para los meses del año,
/// los meses o años elegidos y los equipos del año. Tocar una barra la
/// elige o la quita, según lo que diga quien la usa.
class _Barras extends StatelessWidget {
  const _Barras({required this.barras, required this.maximo, required this.sufijo});
  final List<_Barra> barras;
  final num maximo;
  final String sufijo;

  @override
  Widget build(BuildContext context) {
    final pal = context.pivot;
    const alto = 110.0;
    final ancho = barras.length > 6
        ? 14.0
        : barras.length > 3
        ? 22.0
        : 34.0;
    return SizedBox(
      height: alto + 48,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final b in barras)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: b.alTocar,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        b.valor == null ? '' : '${numero(b.valor!)}$sufijo',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: b.destacada ? pal.marcaTexto : pal.textoSecundario),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: maximo <= 0 ? 0 : ((b.valor ?? 0) / maximo).clamp(0.0, 1.0).toDouble()),
                      duration: Movimiento.largo,
                      curve: Movimiento.curva,
                      builder: (context, v, _) => AnimatedContainer(
                        duration: Movimiento.corto,
                        width: ancho,
                        height: 4 + (alto - 4) * v,
                        decoration: BoxDecoration(color: b.destacada ? pal.marca : pal.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 18,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          b.etiqueta,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: b.destacada ? FontWeight.w800 : FontWeight.w500,
                            color: b.destacada ? pal.texto : pal.textoSecundario,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.valor, required this.etiqueta, this.alTocar});
  final String valor;
  final String etiqueta;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Material(
      color: PivotExpresivo.secundaria(p),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PivotRadios.boton)),
      child: InkWell(
        borderRadius: BorderRadius.circular(PivotRadios.boton),
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(
            children: [
              Text(
                valor,
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: p.texto),
              ),
              const SizedBox(height: 2),
              Text(
                etiqueta,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.5, height: 1.2, color: p.textoSecundario),
              ),
              if (alTocar != null) Icon(Symbols.expand_more_rounded, size: 16, color: p.textoSecundario),
            ],
          ),
        ),
      ),
    );
  }
}

/// Radios de una `_Caja` que va unida a otra (como una sola tarjeta).
class _RadioCaja extends InheritedWidget {
  const _RadioCaja({required this.radio, required super.child});
  final BorderRadius radio;

  @override
  bool updateShouldNotify(_RadioCaja o) => o.radio != radio;
}

class _Caja extends StatelessWidget {
  const _Caja({required this.hijo, this.titulo, this.logo});
  final Widget? titulo;
  final Widget hijo;
  final String? logo;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final radio = context.dependOnInheritedWidgetOfExactType<_RadioCaja>()?.radio ?? BorderRadius.circular(PivotRadios.grande);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: p.tarjeta, borderRadius: radio),
      child: FondoLogo(
        url: logo,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (titulo != null) ...[titulo!, const SizedBox(height: 12)],
              hijo,
            ],
          ),
        ),
      ),
    );
  }
}
