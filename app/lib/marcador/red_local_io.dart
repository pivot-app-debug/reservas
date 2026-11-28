import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

bool get redLocalDisponible => true;

/// Pide al anfitrión (http://ip:puerto/sync).
Future<Map<String, dynamic>> pedirLocal(String host, Map<String, Object?> cuerpo) async {
  final destino = host.contains(':') ? host : '$host:8787';
  final cliente = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  try {
    final req = await cliente.postUrl(Uri.parse('http://$destino/sync')).timeout(const Duration(seconds: 4));
    req.headers.contentType = ContentType.json;
    req.add(utf8.encode(jsonEncode(cuerpo)));
    final res = await req.close().timeout(const Duration(seconds: 4));
    final texto = await res.transform(utf8.decoder).join();
    return (jsonDecode(texto) as Map).cast<String, dynamic>();
  } finally {
    cliente.close(force: true);
  }
}

class _Ev {
  _Ev(this.json, this.id, this.subido);
  final Map<String, Object?> json;
  final int id;
  bool subido;
}

/// Anfitrión: guarda el registro, lo reparte por el Wi-Fi y, cuando hay
/// internet, lo sube a Pivot (y baja lo que anoten desde otras redes).
class ServidorMarcadorLocal {
  ServidorMarcadorLocal({required this.nube, required this.ahora, required this.partido});
  final Future<Map<String, dynamic>> Function(int desde, List<Map<String, Object?>> eventos) nube;
  final DateTime Function() ahora;
  final Map<String, dynamic> Function() partido;

  String? ip;
  int puerto = 8787;
  final String codigo = '${1000 + Random().nextInt(9000)}';
  bool nubeConectada = false;
  HttpServer? _http;
  Timer? _subida;
  bool _subiendo = false;
  int _desdeNube = 0;
  final _porUid = <String, _Ev>{};
  final _lista = <_Ev>[];

  int get sinSubir => _lista.where((e) => !e.subido).length;

  void _agregar(Map m, {required bool subido}) {
    final uid = '${m['uid']}';
    if (uid.isEmpty || uid == 'null') return;
    final ya = _porUid[uid];
    if (ya != null) {
      if (subido) ya.subido = true;
      return;
    }
    final json = <String, Object?>{'uid': uid, 'tipo': m['tipo'], 'datos': m['datos'] ?? const {}, 't': m['t'], if (m['autor'] != null) 'autor': m['autor']};
    final e = _Ev(json, _lista.length + 1, subido);
    _porUid[uid] = e;
    _lista.add(e);
  }

  Map<String, dynamic> procesar(Map d) {
    if ('${d['codigo']}' != codigo) return {'exito': false, 'error': 'El código no coincide con el del anfitrión.'};
    for (final e in (d['eventos'] as List? ?? const [])) {
      if (e is Map) _agregar(e, subido: false);
    }
    final desde = (d['desde'] as num?)?.toInt() ?? 0;
    return {
      'exito': true,
      'ahora': ahora().toIso8601String(),
      'puedeAnotar': true,
      'partido': partido(),
      'eventos': [
        for (final e in _lista)
          if (e.id > desde) {...e.json, 'id': e.id},
      ],
    };
  }

  Future<void> iniciar() async {
    _http = await HttpServer.bind(InternetAddress.anyIPv4, puerto, shared: true);
    _http!.listen(_atender, onError: (_) {});
    ip = await _ipLocal();
    _subida = Timer.periodic(const Duration(seconds: 3), (_) => _subir());
  }

  Future<void> detener() async {
    _subida?.cancel();
    await _http?.close(force: true);
    _http = null;
  }

  Future<void> _atender(HttpRequest req) async {
    final res = req.response;
    res.headers
      ..set('Access-Control-Allow-Origin', '*')
      ..set('Access-Control-Allow-Headers', 'content-type')
      ..contentType = ContentType.json;
    try {
      if (req.method == 'OPTIONS') {
        res.statusCode = 204;
      } else if (req.method == 'POST' && req.uri.path == '/sync') {
        final texto = await utf8.decoder.bind(req).join();
        res.write(jsonEncode(procesar(jsonDecode(texto) as Map)));
      } else {
        res.statusCode = 404;
      }
    } catch (_) {
      res.statusCode = 400;
    }
    await res.close();
  }

  // Sube de a 50 lo que falta y baja lo que haya en Pivot.
  Future<void> _subir() async {
    if (_subiendo) return;
    _subiendo = true;
    try {
      final salen = _lista.where((e) => !e.subido).take(50).toList();
      final r = await nube(_desdeNube, [for (final e in salen) e.json]);
      if (r['exito'] != true) throw Exception(r['error']);
      for (final e in salen) {
        e.subido = true;
      }
      for (final m in (r['eventos'] as List? ?? const [])) {
        if (m is! Map) continue;
        _agregar(m, subido: true);
        final id = (m['id'] as num?)?.toInt() ?? 0;
        if (id > _desdeNube) _desdeNube = id;
      }
      nubeConectada = true;
    } catch (_) {
      nubeConectada = false;
    } finally {
      _subiendo = false;
    }
  }

  static Future<String?> _ipLocal() async {
    try {
      final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
      String? cualquiera;
      for (final i in interfaces) {
        for (final a in i.addresses) {
          final ip = a.address;
          final privada = ip.startsWith('192.168.') || ip.startsWith('10.') || RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(ip);
          if (privada && (i.name.startsWith('wlan') || i.name.startsWith('ap') || i.name.startsWith('swlan'))) return ip;
          if (privada) cualquiera ??= ip;
        }
      }
      return cualquiera;
    } catch (_) {
      return null;
    }
  }
}
