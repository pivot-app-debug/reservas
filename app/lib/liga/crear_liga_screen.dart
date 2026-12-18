import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:animations/animations.dart';
import 'package:flutter/material.dart';

import '../core/api.dart';

import 'package:share_plus/share_plus.dart';
import 'package:flutter/services.dart';

import '../ajustes/campos.dart' show elegirPais;
import '../ajustes/componentes.dart' show abrirFormulario;
import '../core/banner_ayuda.dart';
import '../core/nombre_equipo.dart';
import '../core/paises.dart';
import '../core/tema.dart';
import '../core/zonas_horarias.dart';
import '../eventos/crear_evento_screen.dart' show CrearEventoScreen;
import '../liga/directorio_screen.dart';
import '../sesion/boton_google.dart';
import '../sesion/sesion.dart';
import '../ajustes/completar_perfil.dart';
import 'crear_liga_datos.dart';
import 'crear_liga_widgets.dart';
import 'perfil_liga.dart';
import '../core/asistente.dart' show CabeceraAsistente, EstiloBoton;
import '../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/grupo_conectado.dart';
import '../core/espacio_barra.dart';
import '../core/dialogo.dart';
import '../core/vidrio.dart';
import '../core/toast.dart';

/// Asistente para crear una liga (Victor, 2026-11-17; rehecho 2026-12-03):
/// cuenta (Google o correo con código), lo básico, Rápido o Paso a paso,
/// resumen editable y tu perfil. La liga se crea recién al final.

/// Deportes de equipo. Por ahora solo roller derby está habilitado.
const _deportes = <(String, String)>[
  ('roller_derby', 'Roller derby'),
  ('futbol', 'Fútbol'),
  ('futsal', 'Fútbol sala'),
  ('basquet', 'Básquet'),
  ('voley', 'Vóley'),
  ('handball', 'Handball'),
  ('rugby', 'Rugby'),
  ('hockey_patines', 'Hockey sobre patines'),
  ('hockey_cesped', 'Hockey sobre césped'),
  ('hockey_hielo', 'Hockey sobre hielo'),
  ('waterpolo', 'Waterpolo'),
  ('ultimate', 'Ultimate frisbee'),
  ('beisbol', 'Béisbol'),
  ('softbol', 'Sóftbol'),
  ('futbol_americano', 'Fútbol americano'),
  ('quidditch', 'Quadball'),
  ('cricket', 'Críquet'),
  ('lacrosse', 'Lacrosse'),
  ('korfball', 'Korfball'),
  ('netball', 'Netball'),
];

/// Roles como los guarda el servidor (`ROLES_DEPORTE`); Coach y Bench son el
/// equipo técnico y siempre están.
const _rolesJugadores = ['Jammer', 'Blocker', 'Pivot'];
const _rolesTecnicos = ['Coach', 'Bench'];
const _rolesPersonal = ['SO', 'NSO'];

/// Los roles que tiene una liga creada en modo Rápido (los de siempre).
const _rolesRapido = ['Jammer', 'Pivot', 'Blocker', 'Bench', 'Coach', 'SO', 'NSO'];

/// Pasos del asistente.
enum _Paso {
  cuenta,
  basico,
  modo,
  equipos,
  cobran,
  cobros,
  medios,
  equipamiento,
  entrenamientos,
  asistencia,
  cambios,
  roles,
  herramientas,
  premios,
  resumen,
  perfilNombre,
  perfilDatos,
  perfil,
}

// Crear liga v2 (Victor, 17-12-2026): cada paso dice para qué sirve, nada se
// asume y lo que no se pregunta queda apagado («Sin configurar» en Reglas).
const _pasosAvanzados = [
  _Paso.cobros,
  _Paso.medios,
  _Paso.equipamiento,
  // Entrenamientos: ya no es un paso (Victor, 2026-12-05: confundía); se
  // ofrece armarlos en la bienvenida, al terminar.
  _Paso.asistencia,
  _Paso.cambios,
  _Paso.herramientas,
  _Paso.premios,
  _Paso.roles,
];

/// Cómo pagan las personas de un equipo.
const _modosCobro = [
  ('sin_cobro', 'No pagan', Symbols.money_off_rounded, 'Entrenan sin pagar.'),
  ('mes', 'Por mes', Symbols.calendar_month_rounded, 'Un pago mensual que vence el mismo día cada mes.'),
  ('clase', 'Por clase', Symbols.confirmation_number_rounded, 'Pagan cada clase a la que vienen.'),
  ('elige', 'Pueden elegir', Symbols.alt_route_rounded, 'Cada persona elige entre el pago mensual o por clase.'),
];

class _Equipo {
  _Equipo(this.id, [String nombre = '']) : nombre = TextEditingController(text: nombre);
  final int id;
  final TextEditingController nombre;
  final cuota = TextEditingController();
  final precioClase = TextEditingController();

  /// 'sin_cobro' | 'mes' | 'clase' | 'elige' (null = sin responder).
  String? modo;

  /// Clases al mes para quedarse en el equipo (0 = sin requisito).
  int minClases = 0;
  void dispose() {
    nombre.dispose();
    cuota.dispose();
    precioClase.dispose();
  }
}

/// Lo que se recibe por un premio.
class _Premio {
  bool puntos = true;
  int cuantosPuntos = 1;
  bool claseGratis = false;
  bool saldo = false;
  bool mensualidad = false;
  bool descuento = false;
  int porcentaje = 10;
  final monto = TextEditingController();

  /// Lo que la liga usa (QA-006): sin puntos no hay puntos extra y sin pago
  /// mensual no hay mensualidad gratis, aunque se hayan marcado antes.
  bool usaPuntos = true;
  bool usaMensual = true;
  bool get _puntos => puntos && usaPuntos;
  bool get _mensualidad => mensualidad && usaMensual;

  bool get alguno => _puntos || claseGratis || saldo || _mensualidad || descuento;

  Map<String, Object?> json() => {
    'puntos': _puntos ? cuantosPuntos : 0,
    'claseGratis': claseGratis,
    'saldo': saldo ? (_numero(monto.text) ?? 0) : 0,
    'mensualidadGratis': _mensualidad,
    'descuentoPct': descuento ? porcentaje : 0,
  };

  String texto(String simbolo) {
    final l = [
      if (_mensualidad) 'la mensualidad siguiente gratis',
      if (descuento) '$porcentaje % de descuento en su próximo pago',
      if (_puntos) cuantosPuntos == 1 ? '1 punto extra' : '$cuantosPuntos puntos extra',
      if (claseGratis) 'una clase gratis',
      if (saldo) '$simbolo ${monto.text.trim()} de saldo a favor',
    ];
    return l.length > 1 ? '${l.sublist(0, l.length - 1).join(', ')} y ${l.last}' : (l.firstOrNull ?? '');
  }
}

double? _numero(String t) {
  final n = double.tryParse(t.trim().replaceAll(',', '.'));
  return n == null || n <= 0 ? null : n;
}

class CrearLigaScreen extends StatefulWidget {
  const CrearLigaScreen({super.key, required this.sesion});
  final Sesion sesion;
  @override
  State<CrearLigaScreen> createState() => _CrearLigaScreenState();
}

class _CrearLigaScreenState extends State<CrearLigaScreen> {
  Sesion get s => widget.sesion;
  _Paso _paso = _Paso.cuenta;
  bool _adelante = true;
  bool _ocupado = false;
  String? _error;

  // Cuenta.
  String? _idToken;
  String? _registroToken;
  String _email = '';
  bool _codigoEnviado = false;
  bool _yaTieneCuenta = false;

  /// Varias ligas (2026-12-04): la cuenta ya existe pero puede crear esta liga.
  bool _otraLiga = false;

  /// Por qué no puede crear la liga con ese correo: 'creo' (ya creó una) o 'lleno' (3 ligas).
  String _motivoCuenta = '';
  int _reenviarEn = 0;
  Timer? _reloj;
  final _correo = TextEditingController();
  final _codigo = TextEditingController();

  bool get _cuentaLista => _idToken != null || _registroToken != null;

  // Básico.
  final _nombre = TextEditingController();
  final _ciudad = TextEditingController();
  String _deporte = 'roller_derby';
  late String _pais = paisDelTelefono();
  late String _zona = zonaDePais(_pais);
  bool _avisoRepetida = false;

  // Camino.
  bool _avanzado = false;

  // Paso a paso.
  int _sigId = 1;
  late final List<_Equipo> _equipos = [_Equipo(0)];

  /// Modo rápido: solo «¿Cobran?».
  bool? _cobraRapido;

  /// Paso a paso: lo mismo para todos los equipos (usa el primero).
  bool _cobroIgual = true;
  final _monto = TextEditingController();
  bool? _presta;
  bool? _tardeCuenta;
  int _vence = 10;
  bool? _recargo;
  final _recargoMonto = TextEditingController();
  String _recargoTipo = 'fijo';
  final _precioClase = TextEditingController();
  final List<Map<String, dynamic>> _medios = [];

  /// Armar los entrenamientos con el asistente del calendario apenas se cree
  /// la liga (Victor, 2026-12-04): mismo asistente (lugar con mapa, días,
  /// horario y reserva), que necesita la liga ya creada.
  bool? _armarEntrenamientos;

  /// Perfil de la liga (equipo técnico, cuentas, cuota del personal).
  final _perfilLiga = PerfilLiga();
  bool? _usaPuntos;
  int _puntosAsistencia = 1;
  String _tarde = 'mitad'; // 'igual' | 'mitad' | 'nada'
  bool? _cambiosEquipo;
  final Set<String> _jugadores = {..._rolesJugadores};
  final Set<String> _personal = {..._rolesPersonal};
  final List<String> _otrosRoles = [];
  bool _premioPagoActivo = false;
  bool _premioMesActivo = false;
  bool _premioRachaActivo = false;
  bool _premioTareasActivo = false;
  int _racha = 8;
  int _tareasMes = 2;
  final _premioTareas = _Premio();
  final _premioPago = _Premio();
  final _premioMes = _Premio();
  final _premioRacha = _Premio();

  // Perfil.
  final _usuario = TextEditingController();
  final _derby = TextEditingController();
  final _numeroDerby = TextEditingController();
  final Set<String> _pronombres = {};
  final Set<String> _misRoles = {};
  DateTime? _nacimiento;
  bool _faltaNacimiento = false;

  /// Perfil completo (salud, emergencia y equipamiento al entrar) o solo lo básico (2026-12-04).
  bool _perfilCompleto = false;

  /// Cómo paga cada equipo (con «lo mismo para todos», el del primero).
  String? _modoDe(_Equipo e) {
    final l = _equiposConNombre;
    if (_cobroIgual && l.isNotEmpty) return l.first.modo;
    return e.modo;
  }

  _Equipo _datosCobroDe(_Equipo e) {
    final l = _equiposConNombre;
    return _cobroIgual && l.isNotEmpty ? l.first : e;
  }

  /// ¿Algún equipo paga? null mientras falte responder.
  bool? get _cobra {
    if (!_avanzado) return _cobraRapido;
    final modos = [for (final e in _equiposConNombre) _modoDe(e)];
    if (modos.any((m) => m == 'mes' || m == 'elige')) return true;
    if (modos.isEmpty || modos.any((m) => m == null)) return null;
    return false;
  }

  /// ¿Algún equipo paga por clase?
  bool? get _vendeClase {
    if (!_avanzado) return _cobraRapido == null ? null : false;
    final modos = [for (final e in _equiposConNombre) _modoDe(e)];
    if (modos.any((m) => m == 'clase' || m == 'elige')) return true;
    if (modos.isEmpty || modos.any((m) => m == null)) return null;
    return false;
  }

  bool get _algunoPaga => _cobra == true || _vendeClase == true;

  /// Hay recompensas que ofrecer: por pagar o por sumar puntos y venir.
  bool get _hayRecompensas => _algunoPaga || _usaPuntos == true;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      Sesion.capturaGoogle = (cuenta) {
        final t = cuenta.authentication.idToken;
        if (t == null || !mounted) return;
        _usarGoogle(t);
      };
    }
  }

  @override
  void dispose() {
    Sesion.capturaGoogle = null;
    _reloj?.cancel();
    for (final c in [_correo, _codigo, _nombre, _ciudad, _monto, _recargoMonto, _precioClase, _usuario, _derby, _numeroDerby]) {
      c.dispose();
    }
    for (final e in _equipos) {
      e.dispose();
    }
    _perfilLiga.dispose();
    for (final p in [_premioPago, _premioMes, _premioRacha, _premioTareas]) {
      p.monto.dispose();
    }
    super.dispose();
  }

  String get _monedaCodigo => monedaCodigoDe(_pais);
  String get _monedaSimbolo => monedaInfo(_monedaCodigo).$2;

  // Sin pago mensual ni clases pagas no se pregunta cómo les pagan (QA-007).
  List<_Paso> get _pasos => [
    _Paso.cuenta,
    _Paso.basico,
    _Paso.modo,
    _Paso.equipos,
    if (!_avanzado) _Paso.cobran,
    if (_avanzado)
      for (final p in _pasosAvanzados)
        if ((p != _Paso.medios || _algunoPaga) && (p != _Paso.cambios || _equiposConNombre.length > 1) && (p != _Paso.premios || _hayRecompensas)) p,
    _Paso.resumen,
    // Tu perfil en 3 pasos cortos (Victor, 17-12-2026).
    _Paso.perfilNombre,
    _Paso.perfilDatos,
    _Paso.perfil,
  ];

  /// Roles de la liga, como los guarda el servidor.
  List<String> get _roles => _avanzado
      ? [
          for (final r in _rolesJugadores)
            if (_jugadores.contains(r)) r,
          ..._rolesTecnicos,
          for (final r in _rolesPersonal)
            if (_personal.contains(r)) r,
          ..._otrosRoles,
        ]
      : _rolesRapido;

  List<_Equipo> get _equiposConNombre => _equipos.where((e) => e.nombre.text.trim().isNotEmpty).toList();

  static String _nombrePaso(_Paso x) => switch (x) {
    _Paso.cuenta => 'Tu cuenta',
    _Paso.basico => 'Tu liga',
    _Paso.modo => 'Configuración',
    _Paso.equipos => 'Equipos',
    _Paso.cobran => 'Cobros',
    _Paso.cobros => 'Cobros',
    _Paso.equipamiento => 'Equipamiento',
    _Paso.cambios => 'Cambios de equipo',
    _Paso.medios => 'Formas de pago',
    _Paso.entrenamientos => 'Entrenamientos',
    _Paso.asistencia => 'Puntos',
    _Paso.roles => 'Roles',
    _Paso.herramientas => 'Tu liga en Pivot',
    _Paso.premios => 'Recompensas',
    _Paso.resumen => 'Resumen',
    _Paso.perfilNombre => 'Tu perfil',
    _Paso.perfilDatos => 'Tu perfil',
    _Paso.perfil => 'Tu perfil',
  };

  void _ir(_Paso p) => setState(() {
    _adelante = _pasos.indexOf(p) >= _pasos.indexOf(_paso);
    _paso = p;
    _error = null;
  });

  Future<void> _siguiente() async {
    final error = _validar(_paso);
    if (error != null) return setState(() => _error = error);
    if (_paso == _Paso.basico && !await _revisarNombre()) return;
    if (_paso == _Paso.medios && !await _confirmarSinMedios()) return;
    if (!mounted) return;
    final l = _pasos;
    final i = l.indexOf(_paso);
    if (i < l.length - 1) _ir(l[i + 1]);
  }

  /// «Lo veo después»: salta la pregunta sin pedir que esté completa.
  Future<void> _saltar() async {
    if (_paso == _Paso.medios && !await _confirmarSinMedios()) return;
    _olvidarIncompleto(_paso);
    final l = _pasos;
    final i = l.indexOf(_paso);
    if (i < l.length - 1) _ir(l[i + 1]);
  }

  /// Lo que quedó a medias en un paso saltado no se usa.
  void _olvidarIncompleto(_Paso p) {
    if (_validar(p) == null) return;
    switch (p) {
      case _Paso.cobros:
        for (final e in _equipos) {
          e.modo = null;
        }
        _recargo = null;
      case _Paso.asistencia:
        _usaPuntos = null;
        _tardeCuenta = null;
      case _Paso.cambios:
        _cambiosEquipo = null;
      case _Paso.equipamiento:
        _presta = null;
      case _Paso.premios:
        _premioPagoActivo = _premioMesActivo = _premioRachaActivo = _premioTareasActivo = false;
      default:
        break;
    }
  }

  void _atras() {
    final l = _pasos;
    final i = l.indexOf(_paso);
    if (i <= 0) {
      Navigator.of(context).maybePop();
    } else {
      _ir(l[i - 1]);
    }
  }

  /// Qué falta para seguir en cada paso (null = listo).
  String? _validar(_Paso p) {
    switch (p) {
      case _Paso.basico:
        if (_nombre.text.trim().isEmpty) return 'Escribe el nombre de tu liga.';
      case _Paso.equipos:
        final n = _equiposConNombre;
        if (n.isEmpty) return 'Escribe el nombre de al menos un equipo.';
        final unicos = {for (final e in n) normalizarNombreEquipo(e.nombre.text)};
        if (unicos.length < n.length) return 'Ya hay un equipo con ese nombre en la liga.';
      case _Paso.cobran:
        if (_cobraRapido == null) return 'Elige si cobran.';
      case _Paso.cobros:
        final l = _cobroIgual ? _equiposConNombre.take(1) : _equiposConNombre;
        for (final e in l) {
          final n = _cobroIgual ? 'las personas de la liga' : e.nombre.text.trim();
          if (e.modo == null) return 'Elige cómo pagan $n.';
          if ((e.modo == 'mes' || e.modo == 'elige') && _numero(e.cuota.text) == null) return 'Escribe el pago mensual de $n.';
          if ((e.modo == 'clase' || e.modo == 'elige') && _numero(e.precioClase.text) == null) return 'Escribe el precio por clase de $n.';
        }
        if (_cobra == true) {
          if (_recargo == null) return 'Elige si hay recargo por pagar tarde.';
          if (_recargo!) {
            final r = _numero(_recargoMonto.text);
            if (r == null) return 'Escribe el recargo.';
            if (_recargoTipo == 'porcentaje' && r > 100) return 'El porcentaje no puede pasar de 100.';
          }
        }
      case _Paso.equipamiento:
        if (_presta == null) return 'Elige si la liga presta equipamiento.';
      case _Paso.asistencia:
        if (_usaPuntos == null) return 'Elige si usan puntos por asistencia.';
        if (_tardeCuenta == null) return 'Elige si llegar tarde cuenta como clase.';
      case _Paso.cambios:
        if (_cambiosEquipo == null) return 'Elige si las personas pueden pasar de un equipo a otro.';
        if (_cambiosEquipo! && !_equiposConNombre.any((e) => e.minClases > 0)) return 'Pon un mínimo de clases en al menos un equipo.';
      case _Paso.herramientas:
        return _perfilLiga.falta();
      case _Paso.perfilNombre:
        if (!RegExp(r"^[a-zA-ZáéíóúÁÉÍÓÚñÑüÜ\s'\-]{2,40}$").hasMatch(_usuario.text.trim())) return 'Tu nombre de usuario solo puede tener letras y espacios.';
      case _Paso.perfilDatos:
        if (_nacimiento == null) {
          _faltaNacimiento = true;
          return 'Elige tu fecha de nacimiento.';
        }
      case _Paso.premios:
        for (final (activo, premio) in [
          (_premioPagoActivo && _cobra == true, _premioPago),
          (_premioMesActivo, _premioMes),
          (_premioRachaActivo, _premioRacha),
          (_premioTareasActivo, _premioTareas),
        ]) {
          if (!activo) continue;
          if (!premio.alguno) return 'Elige qué se recibe en cada recompensa.';
          if (premio.saldo && _numero(premio.monto.text) == null) return 'Escribe el monto del saldo a favor.';
        }
      default:
        break;
    }
    return null;
  }

  Future<bool> _confirmarSinMedios() async {
    if (_medios.isNotEmpty || (_cobra != true && _vendeClase != true)) return true;
    final seguir = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Seguir sin formas de pago?'),
        content: const Text(
          'El pago mensual y las clases quedan guardadas igual. Las formas de pago se pueden agregar después en Ajustes de la liga, en Pagos.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Agregar ahora')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Seguir')),
        ],
      ),
    );
    return seguir == true;
  }

  /// Si ya hay una liga con ese nombre del mismo deporte, pregunta.
  Future<bool> _revisarNombre() async {
    if (_avisoRepetida) return true;
    try {
      final r = await s.api.get('verificarNombreLiga', {'nombre': _nombre.text.trim(), 'deporte': _deporte});
      final l = (r['ligas'] as List? ?? const []);
      if (r['existe'] == true && l.isNotEmpty && mounted) {
        final x = l.first as Map;
        final pais = '${x['pais'] ?? ''}';
        final donde = [x['ciudad'], pais.length == 2 ? Paises.porCodigo(pais).nombre : pais].where((v) => '${v ?? ''}'.isNotEmpty).join(', ');
        final seguir = await mostrarDialogo<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('¿Es la misma liga?'),
            content: Text(
              'Ya hay una liga de ${_nombreDeporte(_deporte).toLowerCase()} llamada "${x['nombre']}"${donde.isEmpty ? '' : ' en $donde'}. Si es tu liga, pide a un Pivot de ahí tu enlace de inscripción en vez de crear otra.',
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Es mi liga')),
              FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Es otra, seguir')),
            ],
          ),
        );
        if (seguir != true) {
          if (mounted) Navigator.of(context).maybePop();
          return false;
        }
        _avisoRepetida = true;
      }
    } catch (_) {
      // Sin señal: se revisa igual en el servidor al crear.
    }
    return true;
  }

  static String _nombreDeporte(String id) => _deportes.firstWhere((d) => d.$1 == id, orElse: () => _deportes.first).$2;

  // ─── Cuenta ────────────────────────────────────────────────────────────

  void _ocupar() => setState(() {
    _ocupado = true;
    _error = null;
  });

  void _fallo(String m) {
    if (mounted) {
      setState(() {
        _ocupado = false;
        _error = m.isEmpty ? null : m;
      });
    }
  }

  /// ¿El correo puede crear esta liga? true si no (y anota el motivo);
  /// con cuenta y lugar libre, sigue como «una liga más» (null si no se pudo saber).
  Future<bool?> _tieneCuenta({String? idToken, String? email}) async {
    final r = await s.api.post('revisarCorreoNuevaLiga', {'idToken': ?idToken, 'email': ?email});
    if (r['exito'] != true) return null;
    if (idToken != null) _email = '${r['email'] ?? ''}';
    _otraLiga = r['tieneCuenta'] == true && r['puedeCrear'] == true;
    _motivoCuenta = r['yaCreo'] == true ? 'creo' : (r['lleno'] == true ? 'lleno' : '');
    return r['tieneCuenta'] == true && r['puedeCrear'] != true;
  }

  Future<void> _conGoogle() async {
    _ocupar();
    try {
      final t = await s.idTokenGoogle();
      if (!mounted) return;
      await _usarGoogle(t);
    } on LoginFallido catch (e) {
      _fallo(e.mensaje);
    } catch (_) {
      _fallo('No se pudo usar Google.');
    }
  }

  Future<void> _usarGoogle(String token) async {
    _ocupar();
    try {
      final tiene = await _tieneCuenta(idToken: token);
      if (!mounted) return;
      if (tiene == true) {
        return setState(() {
          _ocupado = false;
          _yaTieneCuenta = true;
        });
      }
      setState(() {
        _ocupado = false;
        _idToken = token;
        _registroToken = null;
        _codigoEnviado = false;
        if (_usuario.text.trim().isEmpty) _usuario.text = _nombreDeToken(token);
      });
      _siguiente();
    } on ApiException catch (e) {
      _fallo(e.message);
    } catch (_) {
      _fallo('No se pudo revisar tu cuenta. Revisa tu conexión.');
    }
  }

  /// Nombre de la cuenta de Google, para proponer el nombre de usuario.
  static String _nombreDeToken(String token) {
    try {
      final b = token.split('.')[1];
      final m = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(b)))) as Map;
      final n = '${m['name'] ?? ''}'.trim();
      return RegExp(r"^[a-zA-ZáéíóúÁÉÍÓÚñÑüÜ\s'\-]{2,40}$").hasMatch(n) ? n : '';
    } catch (_) {
      return '';
    }
  }

  void _contarReenvio() {
    _reloj?.cancel();
    setState(() => _reenviarEn = 60);
    _reloj = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _reenviarEn = (_reenviarEn - 1).clamp(0, 60));
      if (_reenviarEn == 0) t.cancel();
    });
  }

  Future<void> _enviarCodigo({bool reenvio = false}) async {
    final e = _correo.text.trim().toLowerCase();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(e)) return setState(() => _error = 'Escribe un correo válido.');
    _ocupar();
    try {
      if (!reenvio) {
        final tiene = await _tieneCuenta(email: e);
        if (!mounted) return;
        if (tiene == true) {
          return setState(() {
            _ocupado = false;
            _email = e;
            _yaTieneCuenta = true;
          });
        }
      }
      await s.enviarCodigoCorreo(e);
      if (!mounted) return;
      setState(() {
        _ocupado = false;
        _codigoEnviado = true;
        _email = e;
        _codigo.clear();
      });
      _contarReenvio();
    } on LoginFallido catch (x) {
      _fallo(x.mensaje);
    } on ApiException catch (x) {
      _fallo(x.message);
    } catch (_) {
      _fallo('No se pudo enviar el código. Revisa tu conexión.');
    }
  }

  Future<void> _verificarCodigo() async {
    final codigo = _codigo.text.replaceAll(RegExp(r'\D'), '');
    if (codigo.length < 6) return setState(() => _error = 'Escribe el código completo que te llegó.');
    _ocupar();
    try {
      final r = await s.api.post('verificarCodigoCorreo', {'email': _email, 'codigo': codigo});
      if (!mounted) return;
      if (r['noRegistrado'] == true) {
        setState(() {
          _ocupado = false;
          _registroToken = '${r['registroToken']}';
          _idToken = null;
          _reloj?.cancel();
        });
        _siguiente();
      } else if (r['valido'] == true && _otraLiga && r['registroToken'] != null) {
        // Cuenta que ya está en otra liga: esta será una liga más (2026-12-04).
        setState(() {
          _ocupado = false;
          _registroToken = '${r['registroToken']}';
          _idToken = null;
          _reloj?.cancel();
        });
        _siguiente();
      } else if (r['valido'] == true) {
        setState(() {
          _ocupado = false;
          _yaTieneCuenta = true;
        });
      } else {
        _fallo('No se pudo verificar el código. Pide uno nuevo.');
      }
    } on ApiException catch (x) {
      _fallo(x.message);
    } catch (_) {
      _fallo('No se pudo verificar el código. Revisa tu conexión o pide uno nuevo.');
    }
  }

  /// Volver a elegir correo sin salir del paso (el correo escrito se mantiene).
  void _otroCorreo() {
    _reloj?.cancel();
    setState(() {
      _codigoEnviado = false;
      _yaTieneCuenta = false;
      _otraLiga = false;
      _idToken = null;
      _registroToken = null;
      _reenviarEn = 0;
      _codigo.clear();
      _error = null;
    });
  }

  // ─── Crear ─────────────────────────────────────────────────────────────

  String _fecha(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, Object?> _datos() {
    final equipos = _equiposConNombre;
    final cobrosOk = _avanzado && _validar(_Paso.cobros) == null;
    final cobra = _avanzado ? cobrosOk && _cobra == true : _cobraRapido == true;
    final vende = cobrosOk && _vendeClase == true;
    final primera = equipos.where((e) => _datosCobroDe(e).precioClase.text.trim().isNotEmpty).firstOrNull;
    final primerMes = equipos.where((e) => _datosCobroDe(e).cuota.text.trim().isNotEmpty).firstOrNull;
    _ajustarPremios();
    final premiosOk = _validar(_Paso.premios) == null;
    return {
      'nombre': _nombre.text.trim(),
      'deporte': _deporte,
      'pais': _pais,
      'ciudad': _ciudad.text.trim(),
      'zonaHoraria': _zona,
      'moneda': _monedaSimbolo,
      'monedaCodigo': _monedaCodigo,
      'modo': _avanzado ? 'pasos' : 'rapido',
      if (equipos.isNotEmpty)
        'equipos': [
          for (final e in equipos) {'nombre': e.nombre.text.trim(), 'nuevxs': e == equipos.first, 'cuota': _numero(_datosCobroDe(e).cuota.text)},
        ],
      if (!_avanzado) ...{
        'cobra': _cobraRapido == true,
        'puntos': {'usa': false},
      },
      if (_avanzado) ...{
        if (cobrosOk)
          'cobros': {
            for (final e in equipos)
              e.nombre.text.trim(): {
                'modo': _modoDe(e),
                'precioMensual': _numero(_datosCobroDe(e).cuota.text),
                'precioClase': _numero(_datosCobroDe(e).precioClase.text),
              },
          },
        'equipamiento': {
          'presta': _presta == true,
          'listas': [
            if (_presta == true && _deporte == 'roller_derby') ...['patines', 'protecciones'],
          ],
        },
        'cuota': {
          'cobra': cobra,
          'monto': cobra && primerMes != null ? (_numero(_datosCobroDe(primerMes).cuota.text) ?? 0) : 0,
          'igual': _cobroIgual || equipos.length < 2,
          'dia': _vence,
          'recargo': cobra && _recargo == true ? (_numero(_recargoMonto.text) ?? 0) : 0,
          'recargoTipo': _recargoTipo,
        },
        'claseSuelta': {'vende': vende, 'precio': vende && primera != null ? (_numero(_datosCobroDe(primera).precioClase.text) ?? 0) : 0},
        'medios': _medios,
        'cambiosEquipo': _cambiosEquipo == true,
        if (_cambiosEquipo == true)
          'requisitos': {
            for (final e in equipos) e.nombre.text.trim(): {'minClases': e.minClases},
          },
        'roles': _roles,
        if (_validar(_Paso.herramientas) == null) 'perfilLiga': _perfilLiga.json(),
        if (_usaPuntos != null)
          'puntos': {
            'usa': _usaPuntos,
            'aTiempo': _puntosAsistencia,
            'tarde': switch (_tarde) {
              'igual' => _puntosAsistencia,
              'nada' => 0,
              _ => _puntosAsistencia / 2,
            },
            'tardeCuenta': _tardeCuenta != false,
          },
        if (_usaPuntos == null && _tardeCuenta != null) 'puntos': {'usa': false, 'tardeCuenta': _tardeCuenta},
        'premios': {
          if (premiosOk && _premioPagoActivo && cobra) 'pago': _premioPago.json(),
          'asistencia': [
            if (premiosOk && _premioMesActivo) {'motivo': 'mes_completo', 'premio': _premioMes.json()},
            if (premiosOk && _premioRachaActivo) {'motivo': 'racha', 'valor': _racha, 'premio': _premioRacha.json()},
            if (premiosOk && _premioTareasActivo) {'motivo': 'tareas', 'valor': _tareasMes, 'premio': _premioTareas.json()},
          ],
        },
      },
      'perfil': {
        'usuario': _usuario.text.trim(),
        'nombreDerby': _derby.text.trim(),
        'numeroDerby': _numeroDerby.text.trim(),
        'pronombres': _pronombres.join(', '),
        'roles': [
          for (final r in _roles)
            if (_misRoles.contains(r)) r,
        ],
        if (_nacimiento != null) 'fechaNac': _fecha(_nacimiento!),
      },
    };
  }

  Future<void> _crear() async {
    final u = _usuario.text.trim();
    if (!RegExp(r"^[a-zA-ZáéíóúÁÉÍÓÚñÑüÜ\s'\-]{2,40}$").hasMatch(u)) {
      return setState(() => _error = 'Tu nombre de usuario solo puede tener letras y espacios.');
    }
    if (_nacimiento == null) {
      return setState(() {
        _faltaNacimiento = true;
        _error = 'Elige tu fecha de nacimiento.';
      });
    }
    _ocupar();
    try {
      // `datos` va como JSON: antes viajaba como texto de Dart y el servidor
      // respondía «Faltan los datos de la liga» (2026-12-03).
      await s.crearLiga({
        'datos': jsonEncode(_datos()),
        if (_idToken != null) 'idToken': _idToken else ...{'email': _email, 'registroToken': _registroToken},
      });
      if (_avanzado && _armarEntrenamientos == true) await CrearEventoScreen.pedirEntrenamientos();
      if (_perfilCompleto) await CompletarPerfil.pedir();
      if (!_avanzado) await SugerenciaReglas.marcarPendiente();
      if (_validar(_Paso.herramientas) != null) await marcarPerfilLigaPendiente(true);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        RutaPivot(
          builder: (_) => ListoLiga(liga: _nombre.text.trim(), rapido: !_avanzado, sesion: s),
        ),
      );
    } on LoginFallido catch (x) {
      _fallo(x.mensaje);
    } on ApiException catch (x) {
      _fallo(x.message);
    } catch (_) {
      _fallo('No se pudo crear la liga. Revisa tu conexión e inténtalo de nuevo.');
    }
  }

  // ─── Pantalla ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _pasos;
    final i = l.indexOf(_paso);
    final avanzadoActual = _pasosAvanzados.contains(_paso);
    final botonPrincipal = _paso != _Paso.cuenta && _paso != _Paso.modo;
    return PopScope(
      canPop: i == 0,
      onPopInvokedWithResult: (hecho, _) {
        if (!hecho && !_ocupado) _atras();
      },
      child: Scaffold(
        // Misma cabecera que todos los asistentes (mockup «Asistente»,
        // 2026-12-11): atrás redondo flotante y los pasos en un pill de vidrio.
        // El fondo con brillo lo pone `FondoPivot` (desde la ruta).
        // El paso pasa por detrás de la cabecera (Victor, 2026-12-11).
        extendBodyBehindAppBar: true,
        appBar: CabeceraAsistente(indice: i, total: l.length, alAtras: _atras, ocupado: _ocupado, nombre: _nombrePaso(_paso)),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(20, aireArriba(context), 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Crea tu liga y cuenta',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.textoSecundario),
                      ),
                    ),
                    AnimatedSwitcher(
                      duration: duracionAsistente,
                      child: avanzadoActual
                          ? TextButton(key: const ValueKey('terminar'), onPressed: () => _ir(_Paso.resumen), child: const Text('Terminar ahora'))
                          : const SizedBox(height: 40),
                    ),
                  ],
                ),
              ),
              Expanded(
                // Eje compartido de Material (Victor, 2026-12-05): primero sale
                // el paso anterior y después entra el nuevo, sin encimarse.
                child: PageTransitionSwitcher(
                  duration: duracionAsistente,
                  reverse: !_adelante,
                  transitionBuilder: Movimiento.pasoAsistente,
                  child: KeyedSubtree(
                    key: ValueKey(_paso),
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(20, 2, 20, 24 + MediaQuery.paddingOf(context).bottom),
                      children: [
                        ..._contenido(context),
                        AnimatedSize(
                          duration: duracionAsistente,
                          curve: curvaAsistente,
                          child: _error == null
                              ? const SizedBox(width: double.infinity)
                              : Padding(
                                  padding: const EdgeInsets.only(top: 14),
                                  child: Text(
                                    _error!,
                                    style: TextStyle(color: p.marcaTexto, fontWeight: FontWeight.w600),
                                  ),
                                ),
                        ),
                        const SizedBox(height: 20),
                        if (botonPrincipal)
                          FilledButton(
                            style: EstiloBoton.principal,
                            onPressed: _ocupado ? null : (_paso == _Paso.perfil ? _crear : _siguiente),
                            child: _ocupado
                                ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: p.sobreMarca))
                                : Text(switch (_paso) {
                                    _Paso.resumen => 'Seguir con tu perfil',
                                    _Paso.perfil => 'Crear mi liga',
                                    _ => 'Siguiente',
                                  }),
                          ),
                        if (avanzadoActual) TextButton(onPressed: _ocupado ? null : _saltar, child: const Text('Omitir')),
                      ],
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

  Widget _titulo(String t, [String? sub]) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            t,
            style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, height: 1.1, color: p.texto),
          ),
          if (sub != null) ...[const SizedBox(height: 6), Text(sub, style: TextStyle(fontSize: 15, height: 1.4, color: p.textoSecundario))],
        ],
      ),
    );
  }

  Widget _abrir(bool v, List<Widget> hijos) => AnimatedSize(
    duration: duracionAsistente,
    curve: curvaAsistente,
    alignment: Alignment.topCenter,
    child: v ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: hijos) : const SizedBox(width: double.infinity),
  );

  /// Card del código enviado (Victor, 2026-12-16): fondo informativo, ícono y
  /// texto legible en lugar de un texto suelto.
  Widget _avisoCodigo(String texto) {
    final p = context.pivot;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: PivotExpresivo.informativa(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.mark_email_read_rounded, size: 20, color: p.sobreSuave),
          const SizedBox(width: 10),
          Expanded(
            child: Text(texto, style: TextStyle(fontSize: 14, height: 1.4, color: p.sobreSuave)),
          ),
        ],
      ),
    );
  }

  TextField _montoCampo(TextEditingController c, String etiqueta, {String? sufijo, bool conMoneda = true}) => TextField(
    controller: c,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    onChanged: (_) {
      if (_error != null) setState(() => _error = null);
    },
    decoration: InputDecoration(labelText: etiqueta, prefixText: conMoneda ? '$_monedaSimbolo ' : null, suffixText: sufijo),
  );

  /// Pregunta de sí o no con opciones grandes.
  List<Widget> _siNo(bool? valor, ValueChanged<bool> elegir, {required (IconData, String, String?) si, required (IconData, String, String?) no}) => [
    OpcionGrande(icono: si.$1, titulo: si.$2, detalle: si.$3, elegida: valor == true, alTocar: () => setState(() => elegir(true))),
    OpcionGrande(icono: no.$1, titulo: no.$2, detalle: no.$3, elegida: valor == false, alTocar: () => setState(() => elegir(false))),
  ];

  Widget _botonSecundario(String t, VoidCallback? f, {IconData? icono}) => OutlinedButton.icon(
    style: EstiloBoton.secundario(context.pivot),
    onPressed: f,
    icon: icono == null ? const SizedBox.shrink() : Icon(icono),
    label: Text(t, textAlign: TextAlign.center),
  );

  List<Widget> _contenido(BuildContext context) => switch (_paso) {
    _Paso.cuenta => _pasoCuenta(),
    _Paso.basico => _pasoBasico(),
    _Paso.modo => _pasoModo(),
    _Paso.equipos => _pasoEquipos(),
    _Paso.cobran => _pasoCobran(),
    _Paso.cobros => _pasoCobros(),
    _Paso.equipamiento => _pasoEquipamiento(),
    _Paso.cambios => _pasoCambios(),
    _Paso.medios => _pasoMedios(),
    _Paso.entrenamientos => _pasoEntrenamientos(),
    _Paso.asistencia => _pasoAsistencia(),
    _Paso.roles => _pasoRoles(),
    _Paso.herramientas => [
      _titulo(
        'Tu liga en Pivot',
        'El equipo técnico arma los entrenamientos y sigue el avance de cada persona. Las cuentas de la liga muestran ingresos, gastos y saldos.',
      ),
      ...preguntasPerfilLiga(_perfilLiga, simbolo: _monedaSimbolo, futuro: true, hayCobros: _algunoPaga, alCambiar: () => setState(() => _error = null)),
    ],
    _Paso.premios => _pasoPremios(),
    _Paso.resumen => _pasoResumen(),
    _Paso.perfilNombre => _pasoPerfilNombre(),
    _Paso.perfilDatos => _pasoPerfilDatos(),
    _Paso.perfil => _pasoPerfil(),
  };

  List<Widget> _pasoCuenta() {
    final p = context.pivot;
    if (_yaTieneCuenta) {
      return [
        _titulo(_motivoCuenta == 'lleno' ? 'Tu cuenta ya está en 3 ligas' : 'Con este correo ya creaste una liga', _email.isEmpty ? null : _email),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: PivotExpresivo.informativa(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Symbols.info_rounded, color: p.sobreSuave),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _motivoCuenta == 'lleno'
                      ? 'Cada cuenta puede estar en hasta 3 ligas. Para crear otra, sal de una de tus ligas o usa otro correo.'
                      : 'Cada cuenta puede crear una sola liga. Entra con esa cuenta para usar tu liga, o crea esta con otro correo.',
                  style: TextStyle(height: 1.4, color: p.sobreSuave),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(style: EstiloBoton.principal, onPressed: () => Navigator.of(context).maybePop(), child: const Text('Entrar con esa cuenta')),
        const SizedBox(height: 10),
        _botonSecundario('Usar otro correo', _otroCorreo, icono: Symbols.alternate_email_rounded),
      ];
    }
    if (_cuentaLista) {
      return [
        _titulo(
          'Tu cuenta está lista',
          _otraLiga
              ? 'Tu cuenta ya está en otra liga: esta será una liga más. Podrás pasar de una a otra desde Mi perfil, sin cerrar sesión.'
              : 'Con ella entrarás a Pivot.',
        ),
        Material(
          color: p.tarjeta,
          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
          child: ListTile(
            leading: Icon(Symbols.verified_rounded, color: p.marcaTexto),
            title: Text(_email.isEmpty ? 'Cuenta de Google' : _email, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(_idToken != null ? 'Con Google' : 'Correo verificado'),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(style: EstiloBoton.principal, onPressed: _siguiente, child: const Text('Siguiente')),
        const SizedBox(height: 10),
        _botonSecundario('Usar otro correo', _otroCorreo, icono: Symbols.alternate_email_rounded),
      ];
    }
    return [
      _titulo(
        'Primero, tu cuenta',
        'Con ella entrarás a Pivot y quedarás como Pivot de tu liga. Pivot es un administrador de la liga: organiza equipos, pagos y entrenamientos.',
      ),
      BotonGoogle(alTocar: _ocupado ? null : _conGoogle, cargando: _ocupado),
      const SizedBox(height: 18),
      // Sin líneas a los lados (DISENO.md 5: nada de divisores).
      Text(
        'o con tu correo',
        textAlign: TextAlign.center,
        style: TextStyle(fontWeight: FontWeight.w600, color: p.textoSecundario),
      ),
      const SizedBox(height: 14),
      TextField(
        controller: _correo,
        enabled: !_codigoEnviado && !_ocupado,
        keyboardType: TextInputType.emailAddress,
        autocorrect: false,
        onSubmitted: (_) => _enviarCodigo(),
        decoration: const InputDecoration(labelText: 'Correo'),
      ),
      _abrir(_codigoEnviado, [
        const SizedBox(height: 12),
        _avisoCodigo('Te enviamos un código a $_email. Si no aparece, revisa la carpeta de spam.'),
        const SizedBox(height: 10),
        TextField(
          controller: _codigo,
          keyboardType: TextInputType.number,
          // El largo lo define Supabase (6 dígitos como mínimo): se aceptan de 6 a 10.
          // Vence a los 10 minutos y admite 5 intentos (Victor, 2026-12-13).
          maxLength: 10,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, letterSpacing: 4, fontWeight: FontWeight.w700),
          onSubmitted: (_) => _verificarCodigo(),
          decoration: const InputDecoration(labelText: 'Código', counterText: ''),
        ),
      ]),
      const SizedBox(height: 14),
      FilledButton(
        style: EstiloBoton.principal,
        onPressed: _ocupado ? null : (_codigoEnviado ? _verificarCodigo : _enviarCodigo),
        child: _ocupado
            ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: p.sobreMarca))
            : Text(_codigoEnviado ? 'Verificar código' : 'Enviarme un código'),
      ),
      _abrir(_codigoEnviado, [
        const SizedBox(height: 10),
        _botonSecundario(
          _reenviarEn > 0 ? 'Reenviar código en $_reenviarEn s' : 'Reenviar código',
          _ocupado || _reenviarEn > 0 ? null : () => _enviarCodigo(reenvio: true),
          icono: Symbols.refresh_rounded,
        ),
        const SizedBox(height: 10),
        _botonSecundario('Usar otro correo', _ocupado ? null : _otroCorreo, icono: Symbols.alternate_email_rounded),
      ]),
    ];
  }

  List<Widget> _pasoBasico() {
    final p = context.pivot;
    final pais = Paises.porCodigo(_pais);
    final (monedaNombre, simbolo) = monedaInfo(_monedaCodigo);
    return [
      _titulo('Tu liga', 'El país y la ciudad sirven para la moneda, la hora de los entrenamientos y para que otras personas encuentren tu liga.'),
      TextField(
        controller: _nombre,
        textCapitalization: TextCapitalization.words,
        onChanged: (_) {
          _avisoRepetida = false;
          if (_error != null) setState(() => _error = null);
        },
        decoration: const InputDecoration(labelText: 'Nombre de tu liga'),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: _deporte,
        // A lo ancho y con la flecha redondeada como País: sin esto, el
        // deporte más largo («· Próximamente») desbordaba en teléfonos angostos.
        isExpanded: true,
        icon: const Icon(Symbols.expand_more_rounded),
        decoration: const InputDecoration(labelText: 'Deporte'),
        items: [
          for (final d in _deportes)
            DropdownMenuItem(
              value: d.$1,
              enabled: d.$1 == 'roller_derby',
              child: Text(
                d.$1 == 'roller_derby' ? d.$2 : '${d.$2} · Próximamente',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: d.$1 == 'roller_derby' ? null : p.apagado),
              ),
            ),
        ],
        onChanged: (v) => setState(() => _deporte = v ?? 'roller_derby'),
      ),
      const SizedBox(height: 12),
      // Todos los países, con la misma lista que Mi perfil › Identidad.
      InkWell(
        borderRadius: BorderRadius.circular(PivotRadios.chip),
        onTap: () async {
          final x = await elegirPais(context, paisEquipo: _pais, actual: pais, titulo: 'País de tu liga');
          if (x != null && mounted) {
            setState(() {
              _pais = x.codigo;
              _zona = zonaDePais(x.codigo);
            });
          }
        },
        child: InputDecorator(
          decoration: const InputDecoration(labelText: 'País', suffixIcon: Icon(Symbols.expand_more_rounded)),
          child: Row(
            children: [
              BanderaPais(pais: pais, alto: 18),
              const SizedBox(width: 10),
              Expanded(child: Text(pais.nombre, overflow: TextOverflow.ellipsis)),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _ciudad,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Ciudad'),
      ),
      const SizedBox(height: 16),
      BannerAyuda(
        clave: 'ayuda_crear_liga_paso1',
        key: ValueKey('moneda-$_pais'),
        titulo: 'Moneda $_monedaCodigo · Hora de ${etiquetaZona(_zona)}',
        texto: 'Se eligen solas según el país de tu liga.',
        pasos: [
          (Symbols.payments_rounded, 'Moneda: $monedaNombre ($simbolo). Es la que se usa en el pago mensual, las clases y los demás pagos.'),
          (Symbols.schedule_rounded, 'Hora: ${zonaLarga(_zona)}. Con ella se ven los entrenamientos y los avisos.'),
          (Symbols.settings_rounded, 'Puedes cambiarlas cuando quieras en Ajustes de la liga.'),
        ],
      ),
    ];
  }

  static String zonaLarga(String z) => zonasHorarias[z] ?? etiquetaZona(z);

  List<Widget> _pasoModo() => [
    _titulo('Configuración', 'Empieza con lo básico o deja todo listo ahora. Podrás cambiarlo cuando quieras más adelante.'),
    TarjetaCamino(
      icono: Symbols.bolt_rounded,
      titulo: 'Rápido',
      texto: 'Tu liga queda lista en pocos pasos. Nada se configura por ti: las reglas de cada equipo las armas cuando quieras en Liga, en Reglas.',
      pasos: '2 preguntas: tus equipos y si cobran',
      queSeCrea: [
        (Symbols.groups_rounded, 'Tus equipos, cada uno con su enlace de invitación.'),
        (Symbols.payments_rounded, 'Si cobran o no; los montos se completan después.'),
        (Symbols.event_busy_rounded, 'Sin entrenamientos: los creas después en el calendario.'),
        (Symbols.badge_rounded, 'Los roles de siempre del deporte.'),
        (Symbols.toggle_off_rounded, 'Puntos, recompensas y cambios de equipo apagados hasta que los actives.'),
      ],
      alElegir: () {
        setState(() => _avanzado = false);
        _siguiente();
      },
    ),
    TarjetaCamino(
      icono: Symbols.tune_rounded,
      titulo: 'Paso a paso',
      texto: 'Haz que Pivot se ajuste a tu liga hasta el último detalle. Cada pregunta explica para qué sirve.',
      pasos: 'Preguntas cortas, más el resumen y tu perfil',
      queSeCrea: [
        (Symbols.groups_rounded, 'Tus equipos.'),
        (Symbols.payments_rounded, 'Cómo paga cada equipo: por mes, por clase o sin pago.'),
        (Symbols.account_balance_rounded, 'Formas de pago, si cobran.'),
        (Symbols.inventory_2_rounded, 'Si la liga presta equipamiento.'),
        (Symbols.star_outline_rounded, 'Puntos por asistencia y cambios de equipo.'),
        (Symbols.tune_rounded, 'Equipo técnico y cuentas de la liga.'),
        (Symbols.emoji_events_rounded, 'Recompensas, si las usan.'),
        (Symbols.badge_rounded, 'Roles de jugadores y del personal de liga.'),
      ],
      alElegir: () {
        setState(() => _avanzado = true);
        _siguiente();
      },
    ),
  ];

  List<Widget> _pasoEquipos() {
    final p = context.pivot;
    final conNombre = _equiposConNombre;
    return [
      _titulo('Tus equipos', 'Cada equipo tiene su calendario, sus reglas y su enlace para sumar personas. Después puedes agregar más.'),
      for (var i = 0; i < _equipos.length; i++)
        Padding(
          key: ValueKey('equipo-${_equipos[i].id}'),
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _equipos[i].nombre,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) => setState(() => _error = null),
                  decoration: InputDecoration(labelText: 'Nombre del equipo ${i + 1}'),
                ),
              ),
              if (_equipos.length > 1)
                IconButton(
                  tooltip: 'Quitar',
                  onPressed: () => setState(() {
                    final e = _equipos.removeAt(i);
                    WidgetsBinding.instance.addPostFrameCallback((_) => e.dispose());
                  }),
                  icon: const Icon(Symbols.close_rounded),
                ),
            ],
          ),
        ),
      if (_equipos.length < 12)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(() => _equipos.add(_Equipo(_sigId++))),
            icon: const Icon(Symbols.add_rounded),
            label: const Text('Agregar equipo'),
          ),
        ),
      const SizedBox(height: 8),
      Text(
        conNombre.length > 1
            ? 'Cada equipo tiene su propio enlace de invitación: quien entra con el enlace de un equipo queda en ese equipo.'
            : 'Tu equipo tiene su enlace de invitación para sumar a las personas.',
        style: TextStyle(height: 1.4, color: p.textoSecundario),
      ),
    ];
  }

  List<Widget> _pasoCobran() => [
    _titulo('¿Cobran?'),
    const PreguntaPaso(
      '¿Las personas pagan por entrenar?',
      detalle: 'Pivot registra los pagos de cada persona, avisa cuándo vencen y lleva las cuentas de la liga. Si cobran, también puedes dar descuentos y recompensas por pagar a tiempo.',
    ),
    ..._siNo(
      _cobraRapido,
      (v) => _cobraRapido = v,
      si: (Symbols.payments_rounded, 'Sí, cobramos', 'Los montos y fechas los completas después en Liga, en Reglas.'),
      no: (Symbols.money_off_rounded, 'No cobramos', 'Si algún día cobran, se activa en Liga, en Reglas.'),
    ),
  ];

  List<Widget> _pasoCobros() {
    final p = context.pivot;
    final equipos = _equiposConNombre;
    final varios = equipos.length > 1;
    final lista = _cobroIgual || !varios ? equipos.take(1) : equipos;
    return [
      _titulo(
        'Cobros',
        'Pivot registra los pagos de cada persona, avisa cuándo vencen y lleva las cuentas de la liga. Si cobran, también puedes dar descuentos y recompensas por pagar a tiempo.',
      ),
      if (varios) ...[
        GrupoConectado<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: true, label: Text('Lo mismo para todos los equipos')),
            ButtonSegment(value: false, label: Text('Distinto por equipo')),
          ],
          selected: {_cobroIgual},
          onSelectionChanged: (v) => setState(() {
            _cobroIgual = v.first;
            _error = null;
          }),
        ),
        const SizedBox(height: 12),
      ],
      for (final e in lista) ...[
        PreguntaPaso(_cobroIgual || !varios ? '¿Cómo pagan las personas de la liga?' : '¿Cómo pagan las personas de ${e.nombre.text.trim()}?'),
        for (final (v, t, i, d) in _modosCobro)
          OpcionGrande(
            icono: i,
            titulo: t,
            detalle: d,
            elegida: e.modo == v,
            alTocar: () => setState(() {
              e.modo = v;
              _error = null;
            }),
          ),
        _abrir(e.modo == 'mes' || e.modo == 'elige', [const SizedBox(height: 6), _montoCampo(e.cuota, 'Pago mensual')]),
        _abrir(e.modo == 'clase' || e.modo == 'elige', [const SizedBox(height: 6), _montoCampo(e.precioClase, 'Precio por clase')]),
        const SizedBox(height: 10),
      ],
      _abrir(_cobra == true, [
        const SizedBox(height: 4),
        Contador(etiqueta: 'El pago mensual vence el día', valor: _vence, min: 1, max: 28, alCambiar: (v) => setState(() => _vence = v)),
        Text('de cada mes. Pivot avisa antes a quien no pagó.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
        const PreguntaPaso('¿Hay recargo por pagar tarde?'),
        ..._siNo(_recargo, (v) => _recargo = v, si: (Symbols.more_time_rounded, 'Sí, hay recargo', null), no: (Symbols.check_rounded, 'No hay recargo', null)),
        _abrir(_recargo == true, [
          const SizedBox(height: 6),
          GrupoConectado<String>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 'fijo', label: Text('Monto fijo')),
              ButtonSegment(value: 'porcentaje', label: Text('Porcentaje')),
            ],
            selected: {_recargoTipo},
            onSelectionChanged: (v) => setState(() => _recargoTipo = v.first),
          ),
          const SizedBox(height: 10),
          _montoCampo(_recargoMonto, 'Recargo', sufijo: _recargoTipo == 'porcentaje' ? '%' : null, conMoneda: _recargoTipo == 'fijo'),
        ]),
      ]),
    ];
  }

  List<Widget> _pasoEquipamiento() => [
    _titulo('Equipamiento', 'Si la liga presta equipamiento, Pivot lleva el inventario, los préstamos y quién tiene qué.'),
    const PreguntaPaso('¿La liga presta equipamiento para entrenar?'),
    ..._siNo(
      _presta,
      (v) => _presta = v,
      si: (
        Symbols.inventory_2_rounded,
        'Sí, prestamos equipamiento',
        'Cada persona indica en su perfil qué equipamiento tiene y qué necesita. El inventario lo completas después en Liga, en Inventario.',
      ),
      no: (Symbols.do_not_disturb_on_rounded, 'No prestamos', 'Cada persona trae lo suyo. Se puede activar después.'),
    ),
  ];

  List<Widget> _pasoMedios() {
    final p = context.pivot;
    return [
      _titulo('¿Cómo les pagan?', 'Aparecen al pagar el mes o una clase. Los datos de cada cuenta se completan después en Ajustes.'),
      for (var i = 0; i < _medios.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: p.tarjeta,
            borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
            child: ListTile(
              leading: Icon(switch (_medios[i]['tipo']) {
                'efectivo' => Symbols.payments_rounded,
                'billetera' => Symbols.account_balance_wallet_rounded,
                _ => Symbols.account_balance_rounded,
              }, color: p.marcaTexto),
              title: Text('${_medios[i]['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(switch (_medios[i]['tipo']) {
                'efectivo' => 'Efectivo',
                'billetera' => 'Billetera virtual',
                _ => 'Transferencia bancaria',
              }),
              trailing: IconButton(tooltip: 'Quitar', icon: const Icon(Symbols.close_rounded), onPressed: () => setState(() => _medios.removeAt(i))),
            ),
          ),
        ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ActionChip(
            avatar: const Icon(Symbols.add_rounded, size: 18),
            label: const Text('Transferencia bancaria'),
            onPressed: () => _nuevoMedio('transferencia'),
          ),
          ActionChip(avatar: const Icon(Symbols.add_rounded, size: 18), label: const Text('Billetera virtual'), onPressed: () => _nuevoMedio('billetera')),
          if (!_medios.any((m) => m['tipo'] == 'efectivo'))
            ActionChip(
              avatar: const Icon(Symbols.add_rounded, size: 18),
              label: const Text('Efectivo'),
              onPressed: () => setState(() => _medios.add({'tipo': 'efectivo', 'nombre': 'Efectivo'})),
            ),
        ],
      ),
    ];
  }

  List<Widget> _pasoEntrenamientos() => [
    _titulo('Entrenamientos', 'Se repiten solos en el calendario, todas las semanas.'),
    const BannerAyuda(
      clave: 'ayuda_crear_liga_paso2',
      titulo: '¿Cómo se arman?',
      texto: 'Con el mismo asistente del calendario, apenas se cree tu liga.',
      pasos: [
        (Symbols.place_rounded, 'Lugar con su ubicación en el mapa.'),
        (Symbols.event_repeat_rounded, 'Días de la semana y horario.'),
        (Symbols.confirmation_number_rounded, 'Si se reserva lugar antes de ir.'),
      ],
    ),
    ..._siNo(
      _armarEntrenamientos,
      (v) => _armarEntrenamientos = v,
      si: (Symbols.event_available_rounded, 'Armarlos al terminar', 'Se abre el asistente apenas se cree la liga.'),
      no: (Symbols.schedule_rounded, 'Los creo después', 'Desde el calendario, con el botón +.'),
    ),
  ];

  List<Widget> _pasoAsistencia() {
    return [
      _titulo('Puntos', 'Cada vez que alguien viene suma puntos. Sirven para premiar la constancia: dar recompensas y ver quién viene más.'),
      const PreguntaPaso('¿Usarán puntos por asistencia?'),
      ..._siNo(
        _usaPuntos,
        (v) => _usaPuntos = v,
        si: (Symbols.star_outline_rounded, 'Sí, usaremos puntos', null),
        no: (Symbols.remove_circle_outline_rounded, 'No usaremos puntos', null),
      ),
      _abrir(_usaPuntos == true, [
        const SizedBox(height: 4),
        Contador(etiqueta: 'Puntos por asistencia', valor: _puntosAsistencia, min: 1, max: 10, alCambiar: (v) => setState(() => _puntosAsistencia = v)),
        const PreguntaPaso('¿Y si alguien llega tarde?'),
        for (final (v, t) in [('igual', 'Suma los mismos puntos'), ('mitad', 'Suma la mitad'), ('nada', 'No suma puntos')])
          OpcionGrande(icono: Symbols.schedule_rounded, titulo: t, elegida: _tarde == v, alTocar: () => setState(() => _tarde = v)),
      ]),
      const SizedBox(height: 10),
      const PreguntaPaso(
        'Llegar tarde, ¿cuenta como clase?',
        detalle: 'Sirve para contar las clases de cada persona, por ejemplo para los cambios de equipo y las rachas.',
      ),
      ..._siNo(
        _tardeCuenta,
        (v) => _tardeCuenta = v,
        si: (Symbols.check_circle_outline_rounded, 'Sí, cuenta como clase', null),
        no: (Symbols.schedule_rounded, 'No, solo cuenta llegar a tiempo', null),
      ),
    ];
  }

  /// Orden en que se revisan los equipos: los que piden clases primero.
  List<_Equipo> get _ordenCambios {
    final l = _equiposConNombre;
    return [...l.where((e) => e.minClases > 0), ...l.where((e) => e.minClases == 0)];
  }

  List<Widget> _pasoCambios() {
    final p = context.pivot;
    final orden = _ordenCambios;
    return [
      _titulo('Cambios de equipo', 'Sirve para que cada persona esté en el equipo que va con su constancia, sin que un Pivot tenga que llevar la cuenta.'),
      const PreguntaPaso('¿Las personas pueden pasar de un equipo a otro según su asistencia?'),
      ..._siNo(
        _cambiosEquipo,
        (v) => _cambiosEquipo = v,
        si: (Symbols.swap_vert_rounded, 'Sí, según su asistencia', null),
        no: (Symbols.lock_outline_rounded, 'No', 'Un Pivot cambia a alguien de equipo a mano cuando haga falta.'),
      ),
      _abrir(_cambiosEquipo == true, [
        const SizedBox(height: 6),
        for (final e in _equiposConNombre) ...[
          Contador(
            etiqueta: 'Clases al mes para estar en ${e.nombre.text.trim()}',
            valor: e.minClases,
            min: 0,
            max: 30,
            alCambiar: (v) => setState(() {
              e.minClases = v;
              _error = null;
            }),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(() {
              if (e.minClases == 0) return 'Sin mínimo: cualquier persona puede estar en ${e.nombre.text.trim()}.';
              final i = orden.indexOf(e);
              final destino = i >= 0 && i < orden.length - 1 ? orden[i + 1].nombre.text.trim() : null;
              return 'Para estar en ${e.nombre.text.trim()} hay que venir al menos ${e.minClases} ${e.minClases == 1 ? 'clase' : 'clases'} al mes${destino == null ? '.' : '; si no, pasa a $destino.'}';
            }(), style: TextStyle(height: 1.4, color: p.textoSecundario)),
          ),
        ],
        Text(
          'Si un mes hubo menos clases que el mínimo (feriados, clases canceladas), alcanza con venir a todas las que hubo. Pivot revisa cada mes y te propone los cambios; tú los apruebas.',
          style: TextStyle(fontSize: 13, height: 1.4, color: p.textoSecundario),
        ),
      ]),
    ];
  }

  List<Widget> _pasoRoles() {
    return [
      _titulo('Roles', 'Establece qué roles se usarán en la liga. Luego, en Ajustes, podrás agregar, editar o crear nuevos.'),
      const PreguntaPaso('Roles de jugadores'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final r in _rolesJugadores)
            FilterChip(label: Text(r), selected: _jugadores.contains(r), onSelected: (v) => setState(() => v ? _jugadores.add(r) : _jugadores.remove(r))),
        ],
      ),
      const SizedBox(height: 14),
      // Sin el aviso de que el equipo técnico siempre está (Victor, 2026-12-05: no agrega).
      const PreguntaPaso('Personal de liga'),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final r in _rolesPersonal)
            FilterChip(label: Text(r), selected: _personal.contains(r), onSelected: (v) => setState(() => v ? _personal.add(r) : _personal.remove(r))),
          for (final r in _otrosRoles) InputChip(label: Text(r), onDeleted: () => setState(() => _otrosRoles.remove(r))),
          ActionChip(avatar: const Icon(Symbols.add_rounded, size: 18), label: const Text('Otro'), onPressed: _nuevoRol),
        ],
      ),
    ];
  }

  /// Qué se recibe por un premio (puntos, clase gratis, saldo a favor…).
  Widget _editorPremio(_Premio x, {bool conMensualidad = false}) {
    _ajustarPremios();
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (x.usaPuntos) FilterChip(label: const Text('Puntos extra'), selected: x.puntos, onSelected: (v) => setState(() => x.puntos = v)),
              FilterChip(label: const Text('Clase gratis'), selected: x.claseGratis, onSelected: (v) => setState(() => x.claseGratis = v)),
              FilterChip(label: const Text('Saldo a favor'), selected: x.saldo, onSelected: (v) => setState(() => x.saldo = v)),
              if (conMensualidad && x.usaMensual)
                FilterChip(label: const Text('Mensualidad gratis'), selected: x.mensualidad, onSelected: (v) => setState(() => x.mensualidad = v)),
              FilterChip(label: const Text('Descuento en %'), selected: x.descuento, onSelected: (v) => setState(() => x.descuento = v)),
            ],
          ),
          _abrir(x.descuento, [
            const SizedBox(height: 4),
            Contador(
              etiqueta: 'Descuento en su próximo pago',
              valor: x.porcentaje,
              min: 5,
              max: 100,
              sufijo: ' %',
              alCambiar: (v) => setState(() => x.porcentaje = v),
            ),
          ]),
          _abrir(x.puntos && x.usaPuntos, [
            const SizedBox(height: 4),
            Contador(etiqueta: 'Puntos extra', valor: x.cuantosPuntos, min: 1, max: 10, alCambiar: (v) => setState(() => x.cuantosPuntos = v)),
          ]),
          _abrir(x.saldo, [const SizedBox(height: 8), _montoCampo(x.monto, 'Saldo a favor (descuento en su próximo pago)')]),
        ],
      ),
    );
  }

  List<Widget> _pasoPremios() {
    final p = context.pivot;
    final cobra = _cobra == true;
    return [
      _titulo(
        'Recompensas',
        'Pequeños empujones para pagar a tiempo y venir seguido. Elige por qué se recompensa y qué se recibe. Lo que no elijas queda apagado.',
      ),
      OpcionGrande(
        icono: Symbols.event_available_rounded,
        titulo: 'Pagar a tiempo',
        detalle: cobra ? 'Al hacer el pago mensual hasta el día $_vence.' : 'Solo si hay pago mensual.',
        elegida: cobra && _premioPagoActivo,
        habilitada: cobra,
        alTocar: () => setState(() => _premioPagoActivo = !_premioPagoActivo),
      ),
      _abrir(cobra && _premioPagoActivo, [_editorPremio(_premioPago)]),
      OpcionGrande(
        icono: Symbols.calendar_month_rounded,
        titulo: 'Asistencia completa del mes',
        detalle: 'Venir a todos los entrenamientos del mes.',
        elegida: _premioMesActivo,
        alTocar: () => setState(() => _premioMesActivo = !_premioMesActivo),
      ),
      _abrir(_premioMesActivo, [_editorPremio(_premioMes, conMensualidad: cobra)]),
      OpcionGrande(
        icono: Symbols.local_fire_department_rounded,
        titulo: 'Racha de asistencias',
        detalle: 'Venir $_racha veces seguidas.',
        elegida: _premioRachaActivo,
        alTocar: () => setState(() => _premioRachaActivo = !_premioRachaActivo),
      ),
      _abrir(_premioRachaActivo, [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Contador(etiqueta: 'Asistencias seguidas', valor: _racha, min: 2, max: 60, alCambiar: (v) => setState(() => _racha = v)),
        ),
        _editorPremio(_premioRacha, conMensualidad: cobra),
      ]),
      OpcionGrande(
        icono: Symbols.task_alt_rounded,
        titulo: 'Tareas cumplidas',
        detalle: 'Cumplir $_tareasMes ${_tareasMes == 1 ? 'tarea' : 'tareas'} en el mes (aprobadas por un Pivot).',
        elegida: _premioTareasActivo,
        alTocar: () => setState(() => _premioTareasActivo = !_premioTareasActivo),
      ),
      _abrir(_premioTareasActivo, [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Contador(etiqueta: 'Tareas en el mes', valor: _tareasMes, min: 1, max: 30, alCambiar: (v) => setState(() => _tareasMes = v)),
        ),
        _editorPremio(_premioTareas, conMensualidad: cobra),
      ]),
      Text(
        'Las recompensas se pueden cambiar o sumar después en Ajustes de la liga, en Recompensas.',
        style: TextStyle(fontSize: 13, color: p.textoSecundario),
      ),
    ];
  }

  // ─── Resumen ───────────────────────────────────────────────────────────

  String _plata(String t) => '$_monedaSimbolo ${t.trim()}';

  /// Cambiar algo del resumen; si es del paso a paso, se pasa a ese camino.
  void _editar(_Paso p) {
    if (_pasosAvanzados.contains(p) && !_avanzado) setState(() => _avanzado = true);
    // Un paso que ya no existe no se abre (QA-003: el índice daba -1).
    if (!_pasos.contains(p)) return;
    _ir(p);
  }

  /// Los premios siguen lo que se respondió en Asistencia y Pago mensual
  /// (QA-006). Sin puntos, un premio que solo tenía puntos pasa a clase gratis.
  void _ajustarPremios() {
    final puntos = !(_avanzado && _usaPuntos == false);
    final mensual = _cobra == true;
    for (final x in [_premioPago, _premioMes, _premioRacha, _premioTareas]) {
      x.usaPuntos = puntos;
      x.usaMensual = mensual;
      if (!puntos && x.puntos && !x.alguno) x.claseGratis = true;
    }
  }

  String get _textoEquipos {
    final n = _equiposConNombre;
    if (n.isEmpty) return 'Equipo principal.';
    return '${n.map((e) => e.nombre.text.trim()).join(', ')}. Cada equipo tiene su enlace de invitación.';
  }

  String _textoCobroDe(_Equipo e) {
    final d = _datosCobroDe(e);
    return switch (_modoDe(e)) {
      'mes' => '${_plata(d.cuota.text)} al mes',
      'clase' => '${_plata(d.precioClase.text)} por clase',
      'elige' => '${_plata(d.cuota.text)} al mes o ${_plata(d.precioClase.text)} por clase',
      _ => 'no pagan',
    };
  }

  String get _textoCuota {
    if (!_avanzado) {
      return switch (_cobraRapido) {
        true => 'Sí cobran. Montos y fechas se completan después en Liga, en Reglas.',
        _ => 'No cobran.',
      };
    }
    if (_validar(_Paso.cobros) != null) return 'Sin configurar. Se completa después en Liga, en Reglas.';
    final n = _equiposConNombre;
    final cuanto = _cobroIgual || n.length < 2
        ? 'Para todos los equipos: ${_textoCobroDe(n.first)}.'
        : n.map((e) => 'En ${e.nombre.text.trim()}: ${_textoCobroDe(e)}.').join('\n');
    if (_cobra != true) return cuanto;
    final recargo = _recargo == true
        ? 'Si se paga tarde, recargo de ${_recargoTipo == 'fijo' ? _plata(_recargoMonto.text) : '${_recargoMonto.text.trim()} %'}.'
        : 'Sin recargo por pagar tarde.';
    return '$cuanto\nEl pago mensual vence el día $_vence de cada mes. $recargo';
  }

  String get _textoPuntos {
    if (!_avanzado || _usaPuntos == null) return 'Sin puntos por asistencia. Se activan en Liga, en Reglas.';
    if (_usaPuntos == false) return 'Sin puntos por asistencia.';
    final tarde = switch (_tarde) {
      'igual' => 'llegar tarde suma lo mismo',
      'nada' => 'llegar tarde no suma',
      _ => 'llegar tarde suma la mitad',
    };
    final clase = _tardeCuenta == false ? ' Llegar tarde no cuenta como clase.' : '';
    return '$_puntosAsistencia ${_puntosAsistencia == 1 ? 'punto' : 'puntos'} por asistencia; $tarde.$clase';
  }

  String get _textoPremios {
    _ajustarPremios();
    if (!_avanzado || _validar(_Paso.premios) != null) return 'Apagadas. Se activan en Ajustes de la liga, en Recompensas.';
    final l = [
      if (_premioPagoActivo && _cobra == true) 'Pagar a tiempo: ${_premioPago.texto(_monedaSimbolo)}',
      if (_premioMesActivo) 'Asistencia completa del mes: ${_premioMes.texto(_monedaSimbolo)}',
      if (_premioRachaActivo) '$_racha asistencias seguidas: ${_premioRacha.texto(_monedaSimbolo)}',
      if (_premioTareasActivo) '$_tareasMes ${_tareasMes == 1 ? 'tarea cumplida' : 'tareas cumplidas'} en el mes: ${_premioTareas.texto(_monedaSimbolo)}',
    ];
    return l.isEmpty ? 'Apagadas. Se activan en Ajustes de la liga, en Recompensas.' : l.join('\n');
  }

  List<Widget> _pasoResumen() {
    final pais = Paises.porCodigo(_pais);
    final (monedaNombre, simbolo) = monedaInfo(_monedaCodigo);
    final medios = _avanzado ? _medios : const <Map<String, dynamic>>[];
    return [
      _titulo('Resumen', 'Revisa cada dato antes de crear tu liga.'),
      FilaResumen(titulo: 'Nombre', valor: _nombre.text.trim(), alEditar: () => _ir(_Paso.basico)),
      FilaResumen(titulo: 'Deporte', valor: _nombreDeporte(_deporte), alEditar: () => _ir(_Paso.basico)),
      FilaResumen(titulo: 'País y ciudad', valor: [_ciudad.text.trim(), pais.nombre].where((x) => x.isNotEmpty).join(', '), alEditar: () => _ir(_Paso.basico)),
      FilaResumen(titulo: 'Moneda y hora', valor: '$monedaNombre ($simbolo) · ${etiquetaZona(_zona)}', alEditar: () => _ir(_Paso.basico)),
      FilaResumen(
        titulo: 'Cómo se arma',
        valor: _avanzado ? 'Paso a paso' : 'Rápido: las reglas de cada equipo las armas cuando quieras en Liga, en Reglas',
        alEditar: () => _ir(_Paso.modo),
      ),
      FilaResumen(titulo: 'Equipos', valor: _textoEquipos, alEditar: () => _editar(_Paso.equipos)),
      FilaResumen(titulo: 'Cobros', valor: _textoCuota, alEditar: () => _editar(_avanzado ? _Paso.cobros : _Paso.cobran)),
      if (_avanzado)
        FilaResumen(
          titulo: 'Equipamiento',
          valor: switch (_presta) {
            true => 'La liga presta equipamiento. El inventario se completa en Liga, en Inventario.',
            false => 'La liga no presta equipamiento.',
            null => 'Sin configurar.',
          },
          alEditar: () => _editar(_Paso.equipamiento),
        ),
      if (_avanzado && _algunoPaga)
        FilaResumen(
          titulo: 'Formas de pago',
          valor: medios.isEmpty ? 'Ninguna por ahora. Se agregan en Ajustes de la liga, en Pagos.' : medios.map((m) => '${m['nombre']}').join(', '),
          alEditar: () => _editar(_Paso.medios),
        ),
      // Entrenamientos ya no es un paso: se ofrecen al terminar (QA-003, sin lápiz).
      const FilaResumen(titulo: 'Entrenamientos', valor: 'Al terminar te ofrecemos armarlos; también se crean en el calendario.'),
      FilaResumen(titulo: 'Puntos por asistencia', valor: _textoPuntos, alEditar: () => _editar(_Paso.asistencia)),
      if (_equiposConNombre.length > 1)
        FilaResumen(
          titulo: 'Cambios de equipo',
          valor: _avanzado && _cambiosEquipo == true
              ? [
                  for (final e in _equiposConNombre)
                    if (e.minClases > 0) 'Para estar en ${e.nombre.text.trim()}: ${e.minClases} ${e.minClases == 1 ? 'clase' : 'clases'} al mes.',
                  'Pivot propone los cambios cada mes y un Pivot los aprueba.',
                ].join('\n')
              : 'Un Pivot cambia a alguien de equipo a mano cuando haga falta.',
          alEditar: () => _editar(_Paso.cambios),
        ),
      FilaResumen(titulo: 'Roles', valor: _roles.map((r) => r == 'Coach' ? 'Coach (equipo técnico)' : r).join(', '), alEditar: () => _editar(_Paso.roles)),
      FilaResumen(
        titulo: 'Equipo técnico, cuentas y personal',
        valor: _avanzado && _validar(_Paso.herramientas) == null
            ? _perfilLiga.resumen(_monedaSimbolo)
            : 'Sin configurar. Se completa después en Ajustes de la liga.',
        alEditar: () => _editar(_Paso.herramientas),
      ),
      if (!_avanzado || _hayRecompensas) FilaResumen(titulo: 'Recompensas', valor: _textoPremios, alEditar: () => _editar(_Paso.premios)),
      const FilaResumen(titulo: 'Inicio de sesión', valor: 'Con Google o con un código por correo.'),
      const FilaResumen(titulo: 'Solicitudes para ser Pivot', valor: 'Se aprueban automáticamente. Se cambia en Ajustes de la liga.'),
      FilaResumen(titulo: 'Atención médica', valor: 'Vacía: se completa después en Ajustes de la liga, en Salud y seguros.'),
    ];
  }

  List<Widget> _pasoPerfilNombre() {
    return [
      _titulo('Tu perfil, 1 de 3', 'Así te verán en la liga.'),
      const BannerAyuda(
        clave: 'ayuda_crear_liga_resumen',
        titulo: 'Al crear tu cuenta serás Pivot de tu liga',
        texto: 'Es un administrador de la liga: la organiza en la app, con todos los permisos.',
        pasos: [
          (Symbols.tune_rounded, 'Configura pagos, reglas, equipos y entrenamientos.'),
          (Symbols.fact_check_rounded, 'Aprueba pagos, inscripciones y cambios de equipo.'),
          (Symbols.group_add_rounded, 'Suma más Pivots y reparte las áreas: finanzas, asistencia, equipamiento…'),
          (Symbols.person_outline_rounded, 'También es parte de la liga: tiene su perfil, sus roles y su asistencia.'),
        ],
      ),
      TextField(
        controller: _usuario,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          labelText: 'Nombre de usuario',
          helperText: _otraLiga
              ? 'Tu usuario en esta liga. Debe ser distinto del de tu otra liga: por ejemplo, agrega tu ciudad.'
              : 'Con él entras a Pivot. Solo letras y espacios.',
          helperMaxLines: 2,
        ),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _derby,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: _deporte == 'roller_derby' ? 'Nombre derby (opcional)' : 'Apodo (opcional)'),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _numeroDerby,
        decoration: const InputDecoration(labelText: 'Número (opcional)'),
      ),
    ];
  }

  List<Widget> _pasoPerfilDatos() {
    final p = context.pivot;
    return [
      _titulo('Tu perfil, 2 de 3', 'La fecha de nacimiento confirma que tienes 18 años o más. Los pronombres se usan cuando la app habla de ti.'),
      Material(
        color: p.tarjeta,
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(Symbols.cake_rounded, color: _faltaNacimiento && _nacimiento == null ? p.marcaTexto : null),
          title: Text(
            _nacimiento == null ? 'Fecha de nacimiento' : '${_nacimiento!.day}/${_nacimiento!.month}/${_nacimiento!.year}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            'Obligatoria. Pivot es para mayores de 18 años.',
            style: TextStyle(color: _faltaNacimiento && _nacimiento == null ? p.marcaTexto : null),
          ),
          trailing: const Icon(Symbols.edit_calendar_rounded),
          onTap: () async {
            final hoy = DateTime.now();
            final d = await elegirFecha(
              context: context,
              initialDate: _nacimiento,
              firstDate: DateTime(1920),
              lastDate: DateTime(hoy.year - 18, hoy.month, hoy.day),
            );
            if (d != null && mounted) {
              setState(() {
                _nacimiento = d;
                _error = null;
              });
            }
          },
        ),
      ),
      const SizedBox(height: 14),
      const PreguntaPaso('Pronombres'),
      Wrap(
        spacing: 8,
        children: [
          for (final x in const ['Ella', 'Él', 'Elle'])
            FilterChip(label: Text(x), selected: _pronombres.contains(x), onSelected: (v) => setState(() => v ? _pronombres.add(x) : _pronombres.remove(x))),
        ],
      ),
    ];
  }

  List<Widget> _pasoPerfil() => [
    _titulo('Tu perfil, 3 de 3', 'Tus roles en la liga. Lo que no completes ahora lo agregas después en Mi perfil.'),
    const PreguntaPaso('Tus roles'),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final r in _roles)
          FilterChip(label: Text(r), selected: _misRoles.contains(r), onSelected: (v) => setState(() => v ? _misRoles.add(r) : _misRoles.remove(r))),
      ],
    ),
    const SizedBox(height: 14),
    const PreguntaPaso('¿Cómo quieres tu perfil?', detalle: 'Lo que no completes ahora lo puedes agregar después en Mi perfil.'),
    OpcionGrande(
      icono: Symbols.bolt_rounded,
      titulo: 'Solo lo básico',
      detalle: 'Nombre, fecha de nacimiento, pronombres y roles. Lo justo para empezar.',
      elegida: !_perfilCompleto,
      alTocar: () => setState(() => _perfilCompleto = false),
    ),
    OpcionGrande(
      icono: Symbols.assignment_ind_rounded,
      titulo: 'Perfil completo',
      detalle: 'Salud, emergencia y equipamiento.',
      elegida: _perfilCompleto,
      alTocar: () => setState(() => _perfilCompleto = true),
    ),
  ];

  // ─── Formularios ───────────────────────────────────────────────────────

  Widget _tituloFormulario(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Text(t, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
  );

  Future<void> _nuevoMedio(String tipo) async {
    final nombre = TextEditingController();
    final billetera = tipo == 'billetera';
    final ok = await abrirFormulario<bool>(
      context,
      builder: (c) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _tituloFormulario(billetera ? 'Billetera virtual' : 'Transferencia bancaria'),
            TextField(
              controller: nombre,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: billetera ? 'Nombre de la billetera' : 'Nombre del banco',
                hintText: billetera ? 'Por ejemplo, Deuna' : null,
                helperText: 'El número de cuenta y los demás datos se completan después en Ajustes.',
                helperMaxLines: 2,
              ),
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder(
              valueListenable: nombre,
              builder: (_, v, _) => FilledButton(
                style: EstiloBoton.principal,
                onPressed: v.text.trim().isEmpty ? null : () => Navigator.of(c).pop(true),
                child: const Text('Agregar'),
              ),
            ),
          ],
        ),
      ),
    );
    if (ok == true && nombre.text.trim().isNotEmpty && mounted) {
      setState(() => _medios.add({'tipo': tipo, 'nombre': nombre.text.trim()}));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => nombre.dispose());
  }

  Future<void> _nuevoRol() async {
    final c = TextEditingController();
    final r = await abrirFormulario<String>(
      context,
      builder: (f) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _tituloFormulario('Otro rol del personal de liga'),
            TextField(
              controller: c,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nombre del rol'),
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder(
              valueListenable: c,
              builder: (_, v, _) => FilledButton(
                style: EstiloBoton.principal,
                onPressed: v.text.trim().isEmpty ? null : () => Navigator.of(f).pop(v.text.trim()),
                child: const Text('Agregar'),
              ),
            ),
          ],
        ),
      ),
    );
    if (r != null && r.isNotEmpty && !_roles.any((x) => x.toLowerCase() == r.toLowerCase()) && mounted) {
      setState(() => _otrosRoles.add(r.length > 30 ? r.substring(0, 30) : r));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
  }
}

/// Bienvenida como Pivot, después de crear la liga.
/// «¡Listo!» al terminar de crear la liga (Victor, 17-12-2026): un momento
/// para celebrar antes de la bienvenida, con el ícono que entra animado.
class ListoLiga extends StatelessWidget {
  const ListoLiga({super.key, required this.liga, required this.rapido, this.sesion});
  final String liga;
  final bool rapido;
  final Sesion? sesion;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: Movimiento.cambioFondo,
                    curve: Curves.easeOutBack,
                    builder: (context, v, child) => Opacity(
                      opacity: v.clamp(0.0, 1.0),
                      child: Transform.scale(scale: 0.6 + 0.4 * v, child: child),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        DecoratedBox(
                          decoration: BoxDecoration(color: PivotExpresivo.activo(p), borderRadius: PivotRadios.forma),
                          child: SizedBox(width: 120, height: 120, child: Icon(Symbols.check_rounded, size: 72, fill: 1, color: PivotExpresivo.sobreActivo(p))),
                        ),
                        const SizedBox(height: 28),
                        Text(
                          '¡Listo! Tu liga ya está creada',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 28, height: 1.15, fontWeight: FontWeight.w800, color: p.texto),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '$liga ya está en Pivot y tu perfil también. Ahora te mostramos lo básico para empezar.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 16, height: 1.45, color: p.textoSecundario),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              FilledButton(
                style: EstiloBoton.principal,
                onPressed: () => Navigator.of(context).pushReplacement(
                  RutaPivot(
                    builder: (_) => BienvenidaPivot(liga: liga, rapido: rapido, sesion: sesion),
                  ),
                ),
                child: const Text('Entrar a mi liga'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class BienvenidaPivot extends StatefulWidget {
  const BienvenidaPivot({super.key, required this.liga, required this.rapido, this.sesion});
  final String liga;
  final bool rapido;

  /// Para traer los enlaces de invitación de los equipos (Victor, 2026-12-12).
  final Sesion? sesion;
  @override
  State<BienvenidaPivot> createState() => _BienvenidaPivotState();
}

class _BienvenidaPivotState extends State<BienvenidaPivot> {
  final _pag = PageController();
  int _i = 0;

  /// Equipos con su enlace de inscripción: (nombre, enlace).
  late final Future<List<(String, String)>> _enlaces = _traerEnlaces();

  Future<List<(String, String)>> _traerEnlaces() async {
    final s = widget.sesion;
    if (s == null) return const [];
    try {
      final r = await s.api.get('getTiers', {'adminToken': s.adminToken});
      return [
        for (final t in (r['tiers'] as List? ?? const []))
          if (t is Map && '${t['codigo_invitacion'] ?? ''}'.isNotEmpty)
            ('${t['nombre'] ?? ''}', '${ApiConfig.webAppUrl}/inscripcion/?equipo=${t['codigo_invitacion']}'),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// Enlaces de cada equipo para compartir o copiar, en la tarjeta de invitar.
  Widget _enlacesEquipos(PivotPaleta p) => FutureBuilder<List<(String, String)>>(
    future: _enlaces,
    builder: (context, snap) {
      final l = snap.data;
      if (l == null) {
        return const Padding(
          padding: EdgeInsets.all(12),
          child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)),
        );
      }
      if (l.isEmpty) {
        return Text(
          'Los enlaces de cada equipo están en Liga, en Equipos.',
          textAlign: TextAlign.center,
          style: TextStyle(color: p.textoSecundario),
        );
      }
      return Column(
        children: [
          for (final (nombre, enlace) in l)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Material(
                color: PivotExpresivo.secundaria(p),
                borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          nombre,
                          style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copiar enlace',
                        icon: const Icon(Symbols.content_copy_rounded),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: enlace));
                          if (context.mounted) Avisos(context).mostrar('Enlace copiado');
                        },
                      ),
                      IconButton(
                        tooltip: 'Compartir enlace',
                        icon: const Icon(Symbols.share_rounded),
                        onPressed: () => SharePlus.instance.share(ShareParams(text: 'Únete a $nombre en Pivot: $enlace')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );

  @override
  void dispose() {
    _pag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final tarjetas = <(IconData, String, String)>[
      (
        Symbols.celebration_rounded,
        '¡${widget.liga} ya está en Pivot!',
        'Ahora eres Pivot. Es un administrador de la liga: crea los eventos, aprueba pagos y tareas, y ajusta las reglas.',
      ),
      (
        Symbols.settings_rounded,
        'Todo se cambia en Ajustes de la liga',
        'En Liga, con "Más sobre la liga", están los ajustes, los pagos, las reglas y los datos de la liga.',
      ),
      (
        Symbols.rule_rounded,
        'Las reglas, cuando quieras',
        'En Liga, en Reglas, ves lo que ya está configurado y lo que falta. Lo que no configures queda apagado y no le aparece a nadie.',
      ),
      (Symbols.qr_code_2_rounded, 'Invita a quien quieras', 'Comparte el enlace de cada equipo: quien entra por ahí queda en ese equipo.'),
      (
        Symbols.group_add_rounded,
        'No lo hagas sin ayuda',
        'Pivot está pensada como una app colaborativa de equipo. Suma más Pivots en Liga y repártanse las áreas y tareas. De todo lo demás se encarga Pivot.',
      ),
    ];
    final ultima = _i == tarjetas.length - 1;
    // Estilo nuevo (punto 27, 2026-12-11): el brillo de `FondoPivot` (desde
    // la ruta), cada mensaje en una tarjeta de vidrio con el ícono en una
    // forma suave en el tono activo, y el botón principal redondo de 56.
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pag,
                onPageChanged: (i) => setState(() => _i = i),
                children: [
                  for (final t in tarjetas)
                    Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: DecoratedBox(
                          decoration: BoxDecoration(gradient: PivotExpresivo.tarjetaVidrio(p), borderRadius: BorderRadius.circular(PivotRadios.grande)),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                DecoratedBox(
                                  decoration: BoxDecoration(color: PivotExpresivo.activo(p), borderRadius: PivotRadios.forma),
                                  child: SizedBox(width: 104, height: 104, child: Icon(t.$1, size: 56, fill: 1, color: PivotExpresivo.sobreActivo(p))),
                                ),
                                const SizedBox(height: 26),
                                Text(
                                  t.$2,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 26, height: 1.15, fontWeight: FontWeight.w800, color: p.texto),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  t.$3,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 16, height: 1.45, color: p.textoSecundario),
                                ),
                                if (t.$1 == Symbols.qr_code_2_rounded) ...[const SizedBox(height: 12), _enlacesEquipos(p)],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < tarjetas.length; i++)
                  AnimatedContainer(
                    duration: Movimiento.corto,
                    margin: const EdgeInsets.all(4),
                    width: i == _i ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(color: i == _i ? p.marca : PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.chip)),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    style: EstiloBoton.principal,
                    onPressed: () =>
                        ultima ? Navigator.of(context).popUntil((r) => r.isFirst) : _pag.nextPage(duration: Movimiento.largo, curve: Movimiento.curva),
                    child: Text(ultima ? '¡Listo!' : 'Siguiente'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
