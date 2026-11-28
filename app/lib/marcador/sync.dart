import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../sesion/sesion.dart';
import 'motor.dart';
import 'red_local.dart';

/// Sincroniza el registro del marcador entre pantallas (Victor, 2026-11-28).
/// Las acciones se aplican al instante en este teléfono y se mandan al
/// servidor; cada segundo llegan las de los demás. Si no hay conexión, se
/// guardan en cola y salen apenas vuelve.
class SyncMarcador extends ChangeNotifier {
  SyncMarcador(this.sesion, this.id);
  final Sesion sesion;
  final String id;

  final _confirmados = <String, EventoMarcador>{};
  final _pendientes = <EventoMarcador>[];
  final _mios = <String>[];
  int _ultimo = 0;
  Duration _desfase = Duration.zero;
  Timer? _reloj;
  bool _enviando = false;
  bool conectado = true;
  bool puedeAnotar = false;
  Map<String, dynamic> partido = const {};
  ConfigMarcador config = const ConfigMarcador();
  EstadoMarcador? _estado;
  static final _azar = Random();
  final dispositivo = 'd${Random().nextInt(1 << 32).toRadixString(36)}';

  /// Red local (etapa 3): este teléfono es anfitrión, o está conectado a uno.
  ServidorMarcadorLocal? anfitrion;
  String? hostLocal, codigoLocal;
  String? errorLocal;
  String get modo => anfitrion != null ? 'anfitrion' : (hostLocal != null ? 'cliente' : 'nube');

  String nombreEquipo(int i) => '${((partido['equipos'] as List?)?.elementAtOrNull(i) as Map?)?['nombre'] ?? (i == 0 ? 'Local' : 'Visitante')}';
  List<Map<String, dynamic>> roster(int i) => [
    for (final r in (((partido['equipos'] as List?)?.elementAtOrNull(i) as Map?)?['roster'] as List? ?? const [])) (r as Map).cast<String, dynamic>(),
  ];

  /// Hora del servidor (todas las pantallas ven los mismos relojes).
  DateTime get ahora => DateTime.now().toUtc().add(_desfase);

  EstadoMarcador get estado => _estado ??= reconstruir([..._confirmados.values, ..._pendientes], config);

  void empezar() {
    _leerPartidoGuardado();
    _sincronizar();
    _reloj ??= Timer.periodic(const Duration(seconds: 1), (_) => _sincronizar());
  }

  @override
  void dispose() {
    _reloj?.cancel();
    anfitrion?.detener();
    super.dispose();
  }

  String _uid() => '$dispositivo-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${_azar.nextInt(1 << 20).toRadixString(36)}';

  /// Anota una acción.
  String anotar(String tipo, [Map<String, dynamic> datos = const {}]) {
    final e = EventoMarcador(uid: _uid(), tipo: tipo, datos: datos, t: ahora);
    _pendientes.add(e);
    _mios.add(e.uid);
    _estado = null;
    notifyListeners();
    _sincronizar();
    return e.uid;
  }

  /// Deshace la última acción de este teléfono que todavía vale.
  bool deshacer() {
    final anulados = {
      for (final e in [..._confirmados.values, ..._pendientes])
        if (e.tipo == 'anular') '${e.datos['uid']}',
    };
    for (final uid in _mios.reversed) {
      final e = _confirmados[uid] ?? _pendientes.where((x) => x.uid == uid).firstOrNull;
      if (e == null || e.tipo == 'anular' || anulados.contains(uid)) continue;
      anotar('anular', {'uid': uid});
      return true;
    }
    return false;
  }

  /// Última acción propia que se puede deshacer (para el botón).
  String? get ultimaPropia {
    final anulados = {
      for (final e in [..._confirmados.values, ..._pendientes])
        if (e.tipo == 'anular') '${e.datos['uid']}',
    };
    for (final uid in _mios.reversed) {
      final e = _confirmados[uid] ?? _pendientes.where((x) => x.uid == uid).firstOrNull;
      if (e != null && e.tipo != 'anular' && !anulados.contains(uid)) return e.tipo;
    }
    return null;
  }

  int get enCola => _pendientes.length;

  Future<void> guardarDatos(Map<String, Object?> datos) async {
    await sesion.api.post('marcador', {'accion': 'datos', 'id': id, 'adminToken': sesion.adminToken, 'datos': jsonEncode(datos)});
    _ultimo = 0;
    _confirmados.clear();
    await _sincronizar();
  }

  // El partido queda guardado para abrir el marcador sin internet.
  Future<void> _leerPartidoGuardado() async {
    try {
      final t = (await SharedPreferences.getInstance()).getString('marcador.partido.$id');
      if (t == null || partido.isNotEmpty) return;
      partido = (jsonDecode(t) as Map).cast<String, dynamic>();
      config = ConfigMarcador.desde(partido['config'] as Map?);
      _estado = null;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _guardarPartido() async {
    try {
      (await SharedPreferences.getInstance()).setString('marcador.partido.$id', jsonEncode(partido));
    } catch (_) {}
  }

  /// Vuelve a mandar todo lo que conoce este teléfono al nuevo destino: así
  /// cualquier teléfono puede tomar el lugar del anfitrión sin perder nada.
  void _reenviarTodo() {
    final yaEnCola = {for (final e in _pendientes) e.uid};
    _pendientes.insertAll(0, [
      for (final e in _confirmados.values)
        if (!yaEnCola.contains(e.uid)) EventoMarcador(uid: e.uid, tipo: e.tipo, datos: e.datos, t: e.t, autor: e.autor),
    ]);
    _confirmados.clear();
    _ultimo = 0;
    _estado = null;
    errorLocal = null;
    notifyListeners();
    _sincronizar();
  }

  Future<Map<String, dynamic>> _pedirNube(int desde, List<Map<String, Object?>> eventos) => sesion.api.post('marcador', {
    'accion': 'sync',
    'id': id,
    'adminToken': sesion.adminToken,
    'datos': jsonEncode({'desde': desde, 'dispositivo': dispositivo, 'eventos': eventos}),
  });

  Future<Map<String, dynamic>> _pedir(int desde, List<EventoMarcador> salen) {
    final cuerpo = {
      'desde': desde,
      'dispositivo': dispositivo,
      'eventos': [for (final e in salen) e.json()],
    };
    final a = anfitrion;
    if (a != null) return Future.value(a.procesar({...cuerpo, 'codigo': a.codigo}));
    final h = hostLocal;
    if (h != null) return pedirLocal(h, {...cuerpo, 'codigo': codigoLocal});
    return _pedirNube(desde, [for (final e in salen) e.json()]);
  }

  /// Este teléfono pasa a ser el anfitrión en el Wi-Fi.
  Future<String?> serAnfitrion() async {
    if (partido.isEmpty) return 'Abre el marcador una vez con internet para tener los equipos.';
    hostLocal = null;
    final a = ServidorMarcadorLocal(nube: _pedirNube, ahora: () => ahora, partido: () => partido);
    try {
      await a.iniciar();
    } catch (e) {
      return 'No se pudo abrir la red local: $e';
    }
    anfitrion = a;
    _reenviarTodo();
    return null;
  }

  /// Se conecta al anfitrión (IP que muestra su pantalla y su código).
  Future<void> conectarA(String host, String codigo) async {
    await anfitrion?.detener();
    anfitrion = null;
    hostLocal = host.trim();
    codigoLocal = codigo.trim();
    _reenviarTodo();
  }

  /// Deja la red local y vuelve a sincronizar por internet.
  Future<void> usarInternet() async {
    await anfitrion?.detener();
    anfitrion = null;
    hostLocal = null;
    codigoLocal = null;
    _reenviarTodo();
  }

  Future<void> _sincronizar() async {
    if (_enviando) return;
    _enviando = true;
    // El servidor guarda hasta 50 por vez; el resto sale en la próxima vuelta.
    final salen = _pendientes.take(50).toList();
    final antes = DateTime.now().toUtc();
    try {
      final r = await _pedir(_ultimo, salen);
      final despues = DateTime.now().toUtc();
      if (r['exito'] != true) {
        if (modo == 'cliente') errorLocal = '${r['error'] ?? 'El anfitrión no respondió.'}';
        throw Exception(r['error']);
      }
      errorLocal = null;
      // Desfase con el servidor (mitad del viaje de ida y vuelta).
      final servidor = DateTime.tryParse('${r['ahora']}');
      if (servidor != null) {
        final medio = antes.add(Duration(microseconds: despues.difference(antes).inMicroseconds ~/ 2));
        final nuevo = servidor.difference(medio);
        _desfase = _desfase == Duration.zero ? nuevo : Duration(microseconds: (_desfase.inMicroseconds * 0.7 + nuevo.inMicroseconds * 0.3).round());
      }
      puedeAnotar = r['puedeAnotar'] == true;
      if (r['partido'] is Map) {
        partido = (r['partido'] as Map).cast<String, dynamic>();
        config = ConfigMarcador.desde(partido['config'] as Map?);
        if (modo == 'nube') _guardarPartido();
      }
      final uids = {for (final e in salen) e.uid};
      _pendientes.removeWhere((e) => uids.contains(e.uid));
      for (final m in (r['eventos'] as List? ?? const [])) {
        final e = EventoMarcador.desde(m as Map);
        _confirmados[e.uid] = e;
        if ((e.id ?? 0) > _ultimo) _ultimo = e.id!;
      }
      conectado = true;
      _estado = null;
      notifyListeners();
    } catch (_) {
      if (conectado) {
        conectado = false;
        notifyListeners();
      }
    } finally {
      _enviando = false;
    }
  }
}
