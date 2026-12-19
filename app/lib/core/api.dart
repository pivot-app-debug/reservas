import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Configuración pública del backend (la misma que usa la web en
/// js/config.js). La anon key de Supabase es pública por diseño: solo
/// satisface el gateway; la autorización real es el token de sesión.
class ApiConfig {
  static const backend = 'https://uusbnreitoobqssizbfq.supabase.co/functions/v1/api';
  static const rest = 'https://uusbnreitoobqssizbfq.supabase.co/rest/v1';
  static const recordAttendance = 'https://uusbnreitoobqssizbfq.supabase.co/functions/v1/record-attendance';
  static const anonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InV1c2JucmVpdG9vYnFzc2l6YmZxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODYwNDg2NDgsImV4cCI6MjEwMTYyNDY0OH0.1LkHIpmhaA8pY_BKFGMiKK4VHoNzQcVAX05DC1BV4Wk';

  /// Client ID web de Google (mismo GOOGLE_CLIENT_ID que valida el backend
  /// en `_verificarGoogleToken()`): el idToken nativo debe tener este `aud`.
  static const googleWebClientId = '632992894668-gnbb5cclsmfdcnve0g34kmue1c72h73q.apps.googleusercontent.com';

  static const webAppUrl = 'https://pivot-d65f4.web.app';
}

class ApiException implements Exception {
  ApiException(String message, {this.deRed = false}) : message = _sinMarcaPro(message);
  final String message;

  /// Límite del plan gratis (Victor, 19-12-2026): la base lo marca con PRO:
  /// y se muestra solo el texto.
  static String _sinMarcaPro(String m) {
    final i = m.indexOf('PRO:');
    return i < 0 ? m : m.substring(i + 4).trim().split('\n').first;
  }

  /// El servidor no respondió como debía (502/503, HTML en vez de JSON): se
  /// trata como falta de red y lo que esté en cola se reintenta (QA-021).
  final bool deRed;
  @override
  String toString() => message;
}

/// Cliente del Edge Function `api`. Mismo contrato que `api()`/`apiPost()`
/// de la web: `action` + parámetros, token de sesión en `token`.
class Api {
  Api({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  String? token;

  /// Sesión de Pivot, para `escrituraDirecta` (la pone Sesion).
  String? adminToken;

  static const _timeout = Duration(seconds: 20);

  /// La pone la app: la liga de esta sesión fue eliminada.
  static void Function(String mensaje)? alLigaEliminada;

  Map<String, String> get _headers => {'apikey': ApiConfig.anonKey, 'Authorization': 'Bearer ${ApiConfig.anonKey}'};

  Map<String, String> _conToken(Map<String, Object?> params) {
    final out = <String, String>{};
    params.forEach((k, v) {
      if (v != null) out[k] = v.toString();
    });
    if (token != null && !out.containsKey('token')) out['token'] = token!;
    return out;
  }

  // ── Sin conexión (Victor, 2026-12-04) ──────────────────────────────────
  // Calendario, fiestas y Progreso funcionan sin señal: estas lecturas se
  // guardan en el teléfono y, si no hay red, se devuelve lo último guardado.
  // Liga y Perfil siguen necesitando conexión.
  static const _lecturasGuardadas = {
    'socialGet', 'socialEquipo', 'socialSinRespuesta', //
    'getCoach', 'getFichaDeportiva', 'getPlanEvento', 'getHabilidades', 'getCursos', 'getTiers', 'coachPruebas', 'coachFeedbackEvento',
    // Reglas de la liga: se ven sin conexión con la última respuesta guardada
    // (Victor, 2026-12-11). No son datos sensibles.
    'reglasLiga', 'getReglasLiga',
  };

  /// Escrituras que, sin red, quedan en la cola y se suben solas después.
  static bool _encolable(String action, Map<String, Object?> p) => switch (action) {
    'coachGuardar' => const {'evaluar', 'nota', 'plan', 'nivel'}.contains('${p['accion']}'),
    'coachPruebas' => '${p['accion']}' == 'marca',
    // socialDejaDeIr: lo del amigo secreto y la comida al dejar de ir a una fiesta sin señal (QA-025).
    'socialAnotarComida' ||
    'socialQuitarAporte' ||
    'socialParticipar' ||
    'socialAnotarTraer' ||
    'socialQuitarTraer' ||
    'socialMensaje' ||
    'socialDejaDeIr' => true,
    _ => false,
  };

  /// La pone EventosRepo: deja una escritura en la cola sin conexión.
  Future<void> Function(String action, Map<String, Object?> params, String clave)? encolarSinRed;

  /// Se mostraron datos guardados porque no había conexión (la franja de
  /// abajo lo avisa, QA-024).
  final usoGuardado = ValueNotifier<bool>(false);

  /// Una copia guardada más vieja que esto ya no se muestra (QA-024).
  static const _vidaGuardado = Duration(days: 14);

  String _claveGuardado(String action, Map<String, Object?> params) {
    final p = Map<String, Object?>.of(params)..removeWhere((k, v) => v == null || k == 'token' || k == 'adminToken');
    final orden = p.keys.toList()..sort();
    return 'api.guardado.${(token ?? '').hashCode}.$action.${orden.map((k) => '$k=${p[k]}').join('&')}';
  }

  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    final uri = Uri.parse(ApiConfig.backend).replace(queryParameters: _conToken({'action': action, ...params}));
    final guardar = _lecturasGuardadas.contains(action);
    final http.Response resp;
    try {
      resp = await _client.get(uri, headers: _headers).timeout(_timeout);
    } catch (e) {
      if (guardar) {
        final raw = (await SharedPreferences.getInstance()).getString(_claveGuardado(action, params));
        if (raw != null) {
          final m = Map<String, dynamic>.from(jsonDecode(raw) as Map);
          final en = DateTime.tryParse('${m['_guardadoEn'] ?? ''}');
          if (en != null && DateTime.now().difference(en) <= _vidaGuardado) {
            usoGuardado.value = true;
            return m..remove('_guardadoEn');
          }
        }
      }
      rethrow;
    }
    final r = _decodificar(resp);
    if (guardar && r['exito'] != false) {
      usoGuardado.value = false;
      final copia = {...r, '_guardadoEn': DateTime.now().toIso8601String()};
      unawaited(SharedPreferences.getInstance().then((pr) => pr.setString(_claveGuardado(action, params), jsonEncode(copia))).catchError((_) => false));
    }
    return r;
  }

  /// [sinCola]: la usa la propia cola al subir (para no volver a encolar).
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    // Cada anotación de comida lleva su id: un reintento no la duplica (QA-023)
    // y dos anotaciones iguales sin señal no se pisan en la cola (QA-026).
    if (action == 'socialAnotarComida' && params['uid'] == null) {
      params = {...params, 'uid': '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 30)}'};
    }
    final http.Response resp;
    try {
      resp = await _client
          .post(
            Uri.parse(ApiConfig.backend),
            headers: {..._headers, 'Content-Type': 'application/x-www-form-urlencoded'},
            body: _conToken({'action': action, ...params}),
          )
          .timeout(_timeout);
    } catch (e) {
      final encolar = encolarSinRed;
      if (!sinCola && encolar != null && _encolable(action, params)) {
        final p = Map<String, Object?>.of(params)..removeWhere((k, v) => v == null);
        final orden = p.keys.toList()..sort();
        await encolar(action, p, '$action:${orden.map((k) => '$k=${p[k]}').join('&')}');
        return {'exito': true, 'enCola': true};
      }
      rethrow;
    }
    return _decodificar(resp);
  }

  /// Lectura directa de PostgREST (mismo mecanismo que la web para venues,
  /// temporadas de descanso y la edición de eventos).
  /// Lecturas con el formato de PostgREST (`tabla?col=eq.valor`). Pasan por
  /// el servidor (`lecturaDirecta`) con la sesión y la liga de quien pide: la
  /// clave pública ya no lee estas tablas (QA-100, 2026-12-12).
  ///
  /// Mientras sigan las políticas viejas (pregunta 38 del doc), si el servidor
  /// no responde a esta lectura se usa la de antes para no dejar el calendario
  /// sin lugares ni temporadas. Se quita junto con las políticas.
  Future<List<dynamic>> restGet(String ruta) async {
    // Solo por el servidor, con la sesión y la liga (QA-100): sin la
    // lectura directa con la clave pública.
    return await getLista('lecturaDirecta', {'ruta': ruta, 'adminToken': adminToken});
  }

  /// Acciones que devuelven una lista en vez de un objeto (ej. getReservasPersona).
  Future<List<dynamic>> getLista(String action, [Map<String, Object?> params = const {}]) async {
    final uri = Uri.parse(ApiConfig.backend).replace(queryParameters: _conToken({'action': action, ...params}));
    final resp = await _client.get(uri, headers: _headers).timeout(_timeout);
    final data = jsonDecode(utf8.decode(resp.bodyBytes));
    if (data is List) return data;
    if (data is Map && data['error'] is String) throw ApiException(data['error'] as String);
    return const [];
  }

  // Escrituras: ya no van directo a la base (la clave pública no puede
  // escribir desde 2026-11-13). Pasan por `escrituraDirecta`, que valida
  // quién escribe, con la misma ruta de PostgREST.
  Future<List<dynamic>> _escribir(String ruta, String metodo, [Object? cuerpo]) async {
    final r = await post('escrituraDirecta', {'ruta': ruta, 'metodo': metodo, 'cuerpo': cuerpo == null ? null : jsonEncode(cuerpo), 'adminToken': adminToken});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo guardar.'}');
    return (r['filas'] as List?) ?? const [];
  }

  Future<void> restPost(String ruta, Map<String, Object?> cuerpo) => _escribir(ruta, 'POST', cuerpo);

  /// POST que devuelve la fila creada.
  Future<Map<String, dynamic>> restPostDevolver(String ruta, Map<String, Object?> cuerpo) async {
    final d = await _escribir(ruta, 'POST', cuerpo);
    return d.isNotEmpty ? Map<String, dynamic>.from(d.first as Map) : <String, dynamic>{};
  }

  Future<void> restDelete(String ruta) => _escribir(ruta, 'DELETE');

  Future<void> restPatch(String ruta, Map<String, Object?> cuerpo) => _escribir(ruta, 'PATCH', cuerpo);

  Map<String, dynamic> _decodificar(http.Response resp) {
    Map<String, dynamic> data;
    try {
      data = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException('Respuesta inesperada del servidor (${resp.statusCode}).', deRed: true);
    }
    if (resp.statusCode >= 500 && data['error'] == null) throw ApiException('El servidor no respondió (${resp.statusCode}).', deRed: true);
    // La liga fue eliminada (Victor, 18-12-2026): la app avisa y cierra la sesión.
    if (data['ligaEliminada'] == true) alLigaEliminada?.call('${data['error'] ?? 'La liga fue eliminada.'}');
    if (data['error'] is String && (data['error'] as String).isNotEmpty) {
      throw ApiException(data['error'] as String);
    }
    return data;
  }
}
