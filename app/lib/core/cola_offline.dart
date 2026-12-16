import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api.dart';

/// Modo sin conexión (Victor, 2026-11-08): las respuestas Asistiré / No
/// asistiré y las marcas de asistencia que se hacen sin señal se guardan en el
/// teléfono y se suben solas cuando vuelve la conexión (al abrir la app, al
/// volver a ella, después de cualquier carga que funcione y cada 30 s
/// mientras quede algo pendiente).
///
/// - Se guarda cifrado (FlutterSecureStorage): lleva el token de admin.
/// - Una acción por `clave` (evento + persona): si se marca dos veces sin
///   señal, solo vale la última, en el orden en que se hicieron.
/// - Si el servidor rechaza una (ej. el evento se canceló), se descarta y queda
///   en `rechazos`, que la franja de abajo muestra hasta que la persona la
///   cierra (QA-019); si es la red otra vez, se reintenta más tarde.
/// - Cada acción guarda el token de quien la hizo y se sube con ese token; si
///   en el teléfono entró otra cuenta, lo de la cuenta anterior se descarta
///   (QA-020).
class ColaOffline extends ChangeNotifier {
  ColaOffline(this.api);
  final Api api;

  static const _llave = 'cola_offline';
  static const _llaveRechazos = 'cola_offline_rechazos';
  static const _almacen = FlutterSecureStorage();

  final List<Map<String, dynamic>> _items = [];
  bool _cargada = false;
  Future<void>? _cargando;
  bool _subiendo = false;
  Timer? _reintento;
  int _secuencia = 0;
  Future<void> _guardando = Future<void>.value();

  /// Hay acciones esperando conexión.
  int get pendientes => _items.length;

  /// Mensajes de cambios guardados sin conexión que no se pudieron subir.
  /// Se muestran en la franja de abajo hasta que la persona los cierra.
  final List<String> rechazos = [];

  /// La persona leyó el aviso de lo que no se pudo subir.
  Future<void> cerrarRechazos() async {
    rechazos.clear();
    try {
      await _almacen.delete(key: _llaveRechazos);
    } catch (_) {}
    notifyListeners();
  }

  /// La última petición falló por falta de red.
  bool sinConexion = false;

  /// ¿Es un error de red (no de la app)? Un servidor caído (502, HTML) también.
  static bool esDeRed(Object e) => e is! ApiException || e.deRed;

  /// La carga se hace una sola vez; quien llegue mientras tanto espera a la
  /// misma carga para no leer ni escribir la cola a medias (Victor, 2026-12-16).
  Future<void> cargar() {
    if (_cargada) return Future<void>.value();
    return _cargando ??= _cargarDeAlmacen();
  }

  Future<void> _cargarDeAlmacen() async {
    try {
      final raw = await _almacen.read(key: _llave);
      if (raw != null && raw.isNotEmpty) {
        _items.addAll((jsonDecode(raw) as List).whereType<Map<String, dynamic>>());
      }
      final rech = await _almacen.read(key: _llaveRechazos);
      if (rech != null && rech.isNotEmpty) rechazos.addAll((jsonDecode(rech) as List).map((e) => '$e'));
    } catch (_) {}
    _cargada = true;
    if (rechazos.isNotEmpty) notifyListeners();
    if (_items.isNotEmpty) {
      notifyListeners();
      unawaited(sincronizar());
    }
  }

  /// Guarda en orden: si dos toques se cruzan, la última escritura es la que
  /// queda en el teléfono (Victor, 2026-12-16).
  Future<void> _guardar() {
    _guardando = _guardando.then((_) async {
      try {
        await _almacen.write(key: _llave, value: jsonEncode(_items));
        await _almacen.write(key: _llaveRechazos, value: jsonEncode(rechazos));
      } catch (_) {}
    });
    return _guardando;
  }

  /// Deja una acción para subir después. Reemplaza la anterior con la misma clave.
  /// [marcarSinConexion] en false cuando todavía no se intentó subir: así el
  /// aviso muestra "Subiendo" y no "Sin conexión" si hay red (Victor, 2026-12-16).
  Future<void> encolar(
    String accion,
    Map<String, Object?> params, {
    required String clave,
    Map<String, Object?>? despues,
    bool marcarSinConexion = true,
  }) async {
    await cargar();
    _items.removeWhere((x) => x['clave'] == clave);
    _items.add({
      'accion': accion,
      'params': params,
      'clave': clave,
      'uid': '${DateTime.now().microsecondsSinceEpoch}-${++_secuencia}',
      'despues': ?despues,
      'token': ?api.token,
      'creado': DateTime.now().toIso8601String(),
    });
    if (marcarSinConexion) sinConexion = true;
    await _guardar();
    notifyListeners();
    _programar();
  }

  /// Valores encolados cuyas claves empiezan con [prefijo], en orden.
  List<Map<String, dynamic>> pendientesCon(String prefijo) => [
    for (final x in _items)
      if ('${x['clave']}'.startsWith(prefijo)) Map<String, dynamic>.from(x['params'] as Map),
  ];

  /// Valor encolado para una clave (para mostrarlo en la app sin conexión).
  Map<String, dynamic>? pendiente(String clave) {
    for (final x in _items.reversed) {
      if (x['clave'] == clave) return Map<String, dynamic>.from(x['params'] as Map);
    }
    return null;
  }

  void _programar() {
    _reintento?.cancel();
    if (_items.isEmpty) return;
    _reintento = Timer(const Duration(seconds: 30), sincronizar);
  }

  /// Sube lo pendiente en orden. Corta al primer error de red.
  Future<void> sincronizar() async {
    await cargar();
    if (_subiendo || _items.isEmpty) return;
    _subiendo = true;
    var cambio = false;
    try {
      while (_items.isNotEmpty) {
        final x = _items.first;
        final uid = x['uid'];
        // Quita solo lo que se subió: si mientras tanto hubo otro toque con la
        // misma clave, el nuevo queda en la cola y se sube después (Victor, 2026-12-16).
        void quitarX() => _items.removeWhere((y) => identical(y, x) || (uid != null && y['uid'] == uid));
        // Lo guardó otra cuenta que ya no está en este teléfono: no se sube con
        // la sesión de quien entró ahora (QA-020).
        final tokenDe = x['token'];
        if (tokenDe is String && api.token != null && tokenDe != api.token) {
          quitarX();
          cambio = true;
          continue;
        }
        try {
          final params = Map<String, Object?>.from(x['params'] as Map);
          if (tokenDe is String) params['token'] ??= tokenDe;
          final r = await api.post('${x['accion']}', params, true);
          if (r['exito'] == false) rechazos.add('${r['error'] ?? 'Un cambio guardado sin conexión no se pudo subir.'}');
          // Aviso secundario (ej. notificar el cambio de asistencia): sin reintentos.
          final despues = x['despues'];
          if (despues is Map && r['exito'] != false) {
            unawaited(api.post('${despues['accion']}', Map<String, Object?>.from(despues['params'] as Map)).catchError((_) => <String, dynamic>{}));
          }
          quitarX();
          cambio = true;
          sinConexion = false;
        } catch (e) {
          if (esDeRed(e)) {
            sinConexion = true;
            break;
          }
          rechazos.add(e.toString());
          quitarX();
          cambio = true;
        }
      }
    } finally {
      _subiendo = false;
      await _guardar();
      if (cambio || rechazos.isNotEmpty) subidas++;
      notifyListeners();
      _programar();
    }
  }

  /// Cuenta de tandas subidas (la app recarga cuando cambia).
  int subidas = 0;

  /// Algo funcionó contra el servidor: hay red, se intenta subir lo pendiente.
  void hayConexion() {
    if (sinConexion) {
      sinConexion = false;
      notifyListeners();
    }
    if (_items.isNotEmpty) unawaited(sincronizar());
  }

  @override
  void dispose() {
    _reintento?.cancel();
    super.dispose();
  }
}
