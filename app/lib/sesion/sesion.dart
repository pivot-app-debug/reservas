import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:latlong2/latlong.dart';

import '../core/api.dart';
import '../push/push.dart';
import '../core/moneda.dart';
import '../core/instalar_web.dart' show limpiarEnlace;
import '../core/geocodificacion.dart';

/// Resultado de un intento de inicio de sesión que no terminó en sesión.
class LoginFallido implements Exception {
  LoginFallido(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

/// Sesión de la persona logueada. Mismo modelo que la web: un token de
/// `sessions` (30 días) para las acciones de usuario y, si es admin, un
/// `adminToken` aparte. Se guarda cifrado en el teléfono.
class Sesion extends ChangeNotifier {
  Sesion(this.api);

  final Api api;
  final _almacen = const FlutterSecureStorage();

  String? nombre; // username
  String? _adminToken;
  String? get adminToken => _adminToken;
  // La Api también lo necesita para las escrituras que antes iban directo a la base.
  set adminToken(String? v) {
    _adminToken = v;
    api.adminToken = v;
  }

  bool _esAdmin = false;

  /// Pivot con solo el área de fiestas y eventos sociales (Victor, 2026-11-20):
  /// para la app es una persona más, con la opción de crear esos eventos. Se
  /// recuerda en el teléfono para que no aparezcan las herramientas de Pivot
  /// un momento al abrir la app.
  bool soloSociales = false;

  /// Pivot con herramientas de Pivot (no cuenta a quien es solo de fiestas).
  bool get esAdmin => _esAdmin && !soloSociales;
  set esAdmin(bool v) => _esAdmin = v;

  /// Puede crear fiestas y eventos sociales: Pivots con esa área.
  bool get puedeCrearSocial => _esAdmin && adminToken != null && (areasPivot.isEmpty || areasPivot.contains('sociales'));

  /// Áreas de este Pivot (Mi Liga → Pivots y permisos). Vacío = aún no se
  /// cargaron: se asume todas para no esconder nada por un fallo de red; el
  /// servidor igual bloquea lo que no corresponde.
  List<String> areasPivot = const [];
  bool tieneArea(String a) => esAdmin && adminToken != null && (areasPivot.isEmpty || areasPivot.contains(a));

  Future<void> cargarAreas() async {
    if (!_esAdmin || adminToken == null) return;
    try {
      if (await _almacen.read(key: 'pivot.soloSociales.$nombre') == '1' && !soloSociales) {
        soloSociales = true;
        notifyListeners();
      }
    } catch (_) {}
    try {
      final r = await api.get('adminPivots', {'adminToken': adminToken, 'accion': 'misAreas'});
      if (r['exito'] != false) {
        areasPivot = [for (final a in (r['misAreas'] as List? ?? const [])) '$a'];
        soloSociales = areasPivot.length == 1 && areasPivot.first == 'sociales';
        notifyListeners();
        try {
          await _almacen.write(key: 'pivot.soloSociales.$nombre', value: soloSociales ? '1' : '');
        } catch (_) {}
      }
    } catch (_) {}
  }

  /// Coach (Victor, 2026-11-16): 'pendiente', 'aprobado', 'rechazado' o null.
  /// Aprobado, aparece la pestaña Coach. Se recuerda en el teléfono para que
  /// la pestaña no salte sin señal.
  String? coachEstado;
  List<String> coachEquipos = const [];
  bool get esCoach => coachEstado == 'aprobado';

  Future<void> cargarCoach() async {
    if (nombre == null) return;
    final clave = 'coach.$nombre';
    if (coachEstado == null) {
      try {
        final g = await _almacen.read(key: clave);
        if (g != null && g.isNotEmpty) {
          coachEstado = g;
          notifyListeners();
        }
      } catch (_) {}
    }
    try {
      final r = await api.get('getMiCoach');
      if (r['exito'] == false) return;
      coachEstado = r['estado'] as String?;
      coachEquipos = [for (final e in (r['equipos'] as List? ?? const [])) '$e'];
      notifyListeners();
      await _almacen.write(key: clave, value: coachEstado ?? '');
    } catch (_) {}
  }

  Map<String, dynamic> datos = const {};
  bool cargando = true;

  bool get activa => api.token != null && nombre != null;

  String get nombreDerby => (datos['nombreDerby'] ?? '').toString();
  String get nombreMostrar => nombreDerby.trim().isNotEmpty ? nombreDerby.trim() : (nombre ?? '');
  String get fotoPerfil => (datos['fotoPerfil'] ?? '').toString();

  /// Restaura la sesión guardada (equivalente a `restaurarSesion` de la web).
  Future<void> restaurar() async {
    try {
      // Web: al terminar la inscripción se llega con la sesión en el enlace
      // (inscripcion/ con Google: ?nuevx=1&token=<idToken>; registro-express/:
      // ?registro=1&token=<sesión>), igual que en la web vieja.
      if (kIsWeb && await _entrarDesdeEnlace()) return;
      final guardado = await _almacen.read(key: 'sesion');
      if (guardado == null) return;
      final s = jsonDecode(guardado) as Map<String, dynamic>;
      api.token = s['token'] as String?;
      nombre = s['nombre'] as String?;
      if (!activa) return;
      final res = await api.get('restaurarSesion');
      if (res['valido'] != true) {
        await cerrar(avisarBackend: false);
        return;
      }
      _aplicar(res);
    } catch (_) {
      // Sin conexión: se conserva lo guardado; los datos se recargan luego.
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  Future<bool> _entrarDesdeEnlace() async {
    final q = Uri.base.queryParameters;
    final t = q['token'] ?? '';
    if (t.isEmpty || (q['nuevx'] != '1' && q['registro'] != '1')) return false;
    limpiarEnlace();
    try {
      if (q['nuevx'] == '1') {
        final res = await api.post('loginGoogle', {'idToken': t});
        if (res['valido'] != true || res['token'] == null) return false;
        await _guardar(res);
        return true;
      }
      api.token = t;
      final res = await api.get('restaurarSesion');
      if (res['valido'] != true) {
        api.token = null;
        return false;
      }
      await _guardar({...res, 'token': t});
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> conGoogle() async {
    final gs = GoogleSignIn.instance;
    await _iniciarGoogle();
    final GoogleSignInAccount cuenta;
    try {
      cuenta = await gs.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) throw LoginFallido('');
      throw LoginFallido('No se pudo iniciar sesión con Google (${e.code.name}).');
    }
    await _entrarConCuentaGoogle(cuenta);
  }

  /// Web: el botón oficial de Google avisa por `authenticationEvents`.
  /// Devuelve las cuentas que van entrando para que la pantalla las procese.
  static bool _googleWebListo = false;
  Future<Stream<GoogleSignInAuthenticationEvent>> prepararGoogleWeb() async {
    final gs = GoogleSignIn.instance;
    if (!_googleWebListo) {
      await _iniciarGoogle(web: true);
      _googleWebListo = true;
    }
    return gs.authenticationEvents;
  }

  Future<void> _entrarConCuentaGoogle(GoogleSignInAccount cuenta) async {
    final gs = GoogleSignIn.instance;
    final idToken = cuenta.authentication.idToken;
    if (idToken == null) throw LoginFallido('Google no devolvió la identidad de la cuenta.');
    final res = await api.post('loginGoogle', {'idToken': idToken});
    if (res['noRegistrado'] == true) {
      await gs.signOut();
      throw LoginFallido('Esta cuenta de Google no está registrada en el equipo. Pide tu enlace de inscripción.');
    }
    if (res['valido'] != true) throw LoginFallido((res['error'] ?? 'No se pudo iniciar sesión.').toString());
    if (res['token'] == null) {
      throw LoginFallido('Esta cuenta es solo de administración. Por ahora úsala desde la web.');
    }
    await _guardar(res);
  }

  Future<void> conCuentaGoogle(GoogleSignInAccount cuenta) => _entrarConCuentaGoogle(cuenta);

  // ─── Crear una liga (Victor, 2026-11-17) ────────────────────────────────
  /// En la web, mientras el asistente de crear liga espera la cuenta de
  /// Google, el inicio de sesión no la usa para entrar.
  static void Function(GoogleSignInAccount cuenta)? capturaGoogle;

  /// Identidad de Google para crear la liga (teléfono), sin iniciar sesión.
  Future<String> idTokenGoogle() async {
    final gs = GoogleSignIn.instance;
    await _iniciarGoogle();
    try {
      final cuenta = await gs.authenticate();
      final t = cuenta.authentication.idToken;
      if (t == null) throw LoginFallido('Google no devolvió la identidad de la cuenta.');
      return t;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) throw LoginFallido('');
      throw LoginFallido('No se pudo usar Google (${e.code.name}).');
    }
  }

  /// Verifica el código del correo sin entrar: devuelve el token para crear
  /// la cuenta, o un error si ese correo ya tiene cuenta.
  Future<String> registroDeCorreo(String email, String codigo) async {
    final res = await api.post('verificarCodigoCorreo', {'email': email.trim().toLowerCase(), 'codigo': codigo.trim()});
    if (res['noRegistrado'] == true) return '${res['registroToken']}';
    if (res['valido'] == true) throw LoginFallido('Ese correo ya tiene una cuenta en Pivot. Entra con él desde el inicio.');
    throw LoginFallido('${res['error'] ?? 'No se pudo verificar el código.'}');
  }

  /// Crea la liga con todo lo elegido y entra como su Pivot.
  Future<Map<String, dynamic>> crearLiga(Map<String, Object?> cuerpo) async {
    final res = await api.post('crearLiga', cuerpo);
    if (res['exito'] != true) throw LoginFallido('${res['error'] ?? 'No se pudo crear la liga.'}');
    await _guardar(res);
    return res;
  }

  // ─── Inicio y cuenta con correo (preparado; se activa desde el servidor) ──
  /// ¿El servidor ya permite entrar con correo? (`login_correo`).
  Future<bool> loginCorreoActivo() async {
    try {
      final r = await api.get('getOpcionesLogin');
      return r['correo'] == true;
    } catch (_) {
      return false;
    }
  }

  Future<void> enviarCodigoCorreo(String email) async {
    final r = await api.post('enviarCodigoCorreo', {'email': email.trim().toLowerCase()});
    if (r['exito'] != true) throw LoginFallido('${r['error'] ?? 'No se pudo enviar el código.'}');
  }

  /// Devuelve null si entró; si el correo no tiene cuenta, el token para crearla.
  Future<String?> verificarCodigoCorreo(String email, String codigo) async {
    final res = await api.post('verificarCodigoCorreo', {'email': email.trim().toLowerCase(), 'codigo': codigo.trim()});
    if (res['noRegistrado'] == true) return '${res['registroToken']}';
    if (res['valido'] != true) throw LoginFallido('${res['error'] ?? 'No se pudo verificar el código.'}');
    if (res['token'] == null) throw LoginFallido('Esta cuenta es solo de administración. Por ahora úsala desde la web.');
    await _guardar(res);
    // Entró con el correo verificado: durante una hora puede crear una
    // contraseña nueva sin escribir la actual (olvidé mi contraseña, 17-12-2026).
    correoVerificado = res['registroToken'] is String ? res['registroToken'] as String : null;
    correoVerificadoHasta = DateTime.now().add(const Duration(minutes: 55));
    return null;
  }

  /// Crea la cuenta con el correo ya verificado (mismo alta que la inscripción web).
  Future<void> crearCuentaCorreo({
    required String email,
    required String registroToken,
    required String nombre,
    required String prefijo,
    required String telefono,
  }) async {
    final res = await api.post('inscribirPersona', {
      'nombre': nombre.trim(),
      'email': email.trim().toLowerCase(),
      'registroToken': registroToken,
      'prefijo': prefijo,
      'telefono': telefono.trim(),
      'necesitaPatines': 'No',
      'necesitaProtecciones': 'No',
    });
    if (res['exito'] != true) throw LoginFallido('${res['error'] ?? 'No se pudo crear la cuenta.'}');
    await _guardar(res);
  }

  /// Inicio con contraseña o PIN. El PIN usa el mismo hash que la web,
  /// sha256(pin + '|' + username); la contraseña viaja en el cuerpo (POST),
  /// nunca en la URL, y el servidor la prueba primero si la persona tiene una.
  Future<void> conPin(String identificador, String clave) async {
    final r = await api.get('resolverNombre', {'identificador': identificador.trim()});
    if (r['encontrado'] != true) throw LoginFallido('No encontramos a nadie con ese nombre o correo.');
    final usuario = r['nombre'] as String;
    final hash = sha256.convert(utf8.encode('$clave|$usuario')).toString();
    final res = await api.post('validarPin', {'nombre': usuario, 'pinHash': hash, 'password': clave});
    if (res['bloqueado'] == true) throw LoginFallido('Demasiados intentos. Espera 15 minutos e inténtalo de nuevo.');
    if (res['pinRetirado'] == true) {
      throw LoginFallido('El PIN ya no sirve para entrar. Entra con Google o con un código por correo y crea tu contraseña en Mi perfil, en Cuenta y acceso.');
    }
    if (res['pinNeedsReset'] == true) throw LoginFallido('Tu PIN fue reiniciado. Entra con Google para configurar uno nuevo.');
    if (res['valido'] != true) throw LoginFallido('Contraseña o PIN incorrecto.');
    res['nombre'] = usuario;
    await _guardar(res);
  }

  /// Cierra la sesión. QA 2026-11-18 (web/PWA no deslogueaba): en la web
  /// `GoogleSignIn.signOut()` espera a que Google se haya inicializado, y si la
  /// sesión se restauró al abrir la app (sin pasar por el inicio) eso nunca
  /// pasa: el `await` quedaba colgado para siempre y no se avisaba a la
  /// pantalla. Además, en la web pedir el token de push puede no responder.
  /// Ahora lo externo va con tiempo límite, lo local se limpia siempre y
  /// Google solo se cierra si se usó, sin esperar.
  Future<void> cerrar({bool avisarBackend = true}) async {
    final usuario = nombre;
    if (avisarBackend && api.token != null) {
      try {
        await Push.desregistrar(api).timeout(const Duration(seconds: 4));
      } catch (_) {}
      try {
        await api.get('cerrarSesion').timeout(const Duration(seconds: 6));
      } catch (_) {}
    }
    api.token = null;
    nombre = null;
    adminToken = null;
    esAdmin = false;
    soloSociales = false;
    coachEstado = null;
    coachEquipos = const [];
    areasPivot = const [];
    datos = const {};
    miEquipoLiga = null;
    _miEquipoLigaEnCurso = null;
    _generacionMiEquipo++;
    _limpiarPuntosDireccion();
    _limpiarMisLigas();
    _limpiarDirectorio();
    try {
      await _almacen.delete(key: 'sesion');
      if (usuario != null) await _almacen.delete(key: 'coach.$usuario');
    } catch (_) {}
    cargando = false;
    notifyListeners();
    // Web: además apaga el ingreso automático de Google (disableAutoSelect).
    if (_googleIniciado) {
      unawaited(GoogleSignIn.instance.signOut().timeout(const Duration(seconds: 5)).catchError((Object _) {}));
    }
  }

  /// Si Google ya se inicializó en esta sesión de la app (ver [cerrar]).
  static bool _googleIniciado = false;

  /// Google se inicia una sola vez por sesión de la app (Victor, 2026-12-05:
  /// el botón fallaba de a ratos porque se iniciaba en cada toque y la
  /// segunda vez el paquete lo rechaza).
  static Future<void>? _inicioGoogle;
  static Future<void> _iniciarGoogle({bool web = false}) {
    return _inicioGoogle ??= GoogleSignIn.instance
        .initialize(clientId: web ? ApiConfig.googleWebClientId : null, serverClientId: web ? null : ApiConfig.googleWebClientId)
        .then((_) => _googleIniciado = true)
        .catchError((Object e) {
          _inicioGoogle = null;
          throw e;
        });
  }

  Future<void> _guardar(Map<String, dynamic> res) async {
    api.token = res['token'] as String;
    nombre = res['nombre'] as String;
    _aplicar(res);
    await _almacen.write(key: 'sesion', value: jsonEncode({'token': api.token, 'nombre': nombre}));
    cargando = false;
    notifyListeners();
  }

  // ─── Ajustes: guardar datos propios ─────────────────────────────────────
  // Lo guardado se mezcla en `datos` (solo en memoria: nada sensible se
  // escribe en el teléfono).

  Map<String, dynamic> _ok(Map<String, dynamic> r, String error) {
    if (r['exito'] == false || r['error'] != null && r['exito'] != true) throw ApiException('${r['error'] ?? error}');
    return r;
  }

  /// Campos de `actualizarDatosPersona` (lista blanca del servidor).
  /// Devuelve un aviso del servidor, si hay (ej. Coach queda en revisión).
  Future<String?> guardarDatos(Map<String, String> cambios) async {
    final r = _ok(await api.post('actualizarDatosPersona', {'nombre': nombre, 'datos': jsonEncode(cambios)}), 'No se pudo guardar.');
    final aviso = r['aviso'] as String?;
    var c = cambios;
    // Coach pendiente: no queda en tu ficha hasta que un Pivot lo apruebe.
    if (aviso != null && c['roles'] != null) {
      c = {...c, 'roles': c['roles']!.split(',').map((x) => x.trim()).where((x) => x.isNotEmpty && x != 'Coach').join(',')};
      cargarCoach();
    }
    datos = {...datos, ...c};
    notifyListeners();
    return aviso;
  }

  /// Patines y protecciones. Devuelve true si pasó de Quindes a Mirlxs.
  Future<bool> guardarEquipamiento({required String patines, required String talla, required String protecciones}) async {
    final r = _ok(
      await api.post('actualizarEquipamientoPersona', {'nombre': nombre, 'necesitaPatines': patines, 'talla': talla, 'necesitaProtecciones': protecciones}),
      'No se pudo guardar tu equipamiento.',
    );
    datos = {
      ...datos,
      'necesitaPatines': patines,
      'talla': talla,
      'necesitaProtecciones': protecciones,
      if (r['categoria'] != null) 'categoria': r['categoria'],
    };
    notifyListeners();
    return r['categoriaCambiada'] == true;
  }

  // ─── Mi equipamiento (Victor, 2026-12-16) ───────────────────────────────
  // `getMiEquipoLiga` se pide al abrir Mi perfil y la sección lo toma al
  // instante, sin esqueleto ni pedido duplicado. Solo en memoria y se limpia
  // al cambiar de cuenta o de liga.
  Map<String, dynamic>? miEquipoLiga;
  Future<Map<String, dynamic>>? _miEquipoLigaEnCurso;
  int _generacionMiEquipo = 0;

  Future<Map<String, dynamic>> cargarMiEquipoLiga({bool forzar = false}) {
    if (forzar) miEquipoLiga = null;
    final listo = miEquipoLiga;
    if (listo != null) return Future.value(listo);
    final enCurso = _miEquipoLigaEnCurso;
    if (enCurso != null) return enCurso;
    final generacion = _generacionMiEquipo;
    late final Future<Map<String, dynamic>> f;
    f = () async {
      try {
        final r = await api.get('getMiEquipoLiga');
        if (generacion == _generacionMiEquipo) miEquipoLiga = r;
        return r;
      } finally {
        if (identical(_miEquipoLigaEnCurso, f)) _miEquipoLigaEnCurso = null;
      }
    }();
    _miEquipoLigaEnCurso = f;
    return f;
  }

  Future<void> precargarMiEquipoLiga() async {
    try {
      await cargarMiEquipoLiga();
    } catch (_) {}
  }

  /// Lo que usas de la liga: {listaId: talla, piezas o ''} (Victor, 2026-11-17).
  /// Devuelve el equipo nuevo si cambiaste de equipo por eso.
  Future<String?> guardarEquipoLiga(Map<String, String> equipo) async {
    final r = _ok(await api.post('guardarMiEquipoLiga', {'equipo': jsonEncode(equipo)}), 'No se pudo guardar tu equipamiento.');
    miEquipoLiga = null;
    if (r['datos'] is Map<String, dynamic>) {
      datos = {...datos, ...(r['datos'] as Map<String, dynamic>)};
    } else {
      datos = {...datos, 'equipoLiga': equipo, if (r['categoria'] != null) 'categoria': r['categoria']};
    }
    notifyListeners();
    return r['categoriaCambiada'] == true ? '${r['categoria']}' : null;
  }

  /// Fecha de nacimiento y qué ve el resto (web `guardarPermisos()`).
  Future<void> guardarPrivacidad({required String fechaNacimiento, required bool fechaPublica, required bool edadPublica}) async {
    final f = fechaPublica ? 'Sí' : 'No', e = edadPublica ? 'Sí' : 'No';
    _ok(
      await api.post('actualizarPerfilGoogle', {'fechaNac': fechaNacimiento, 'guardarFecha': 'si', 'fechaPublica': f, 'edadPublica': e}),
      'No se pudo guardar tu privacidad.',
    );
    datos = {...datos, 'fechaNacimiento': fechaNacimiento, 'fechaPublica': f, 'edadPublica': e, 'permisosConfigurados': true};
    notifyListeners();
  }

  /// Foto de perfil (JPEG ya reducido). Vacío = quitar la foto.
  Future<void> subirFoto(List<int>? jpeg) async {
    final r = _ok(
      await api.post('subirFotoPerfil', {'base64Data': jpeg == null ? '' : 'data:image/jpeg;base64,${base64Encode(jpeg)}'}),
      'No se pudo subir la foto.',
    );
    // El servidor ya devuelve la URL con ?v= para no mostrar la foto vieja en caché.
    datos = {...datos, 'fotoPerfil': '${r['url'] ?? ''}'};
    notifyListeners();
  }

  /// Cambia el nombre de usuario (si está libre). La sesión sigue valiendo.
  Future<void> cambiarUsuario(String nuevo) async {
    final r = _ok(await api.post('cambiarUsuario', {'nuevo': nuevo}), 'No se pudo cambiar el usuario.');
    nombre = '${r['username'] ?? nuevo}';
    await _almacen.write(key: 'sesion', value: jsonEncode({'token': api.token, 'nombre': nombre}));
    notifyListeners();
  }

  /// Crea o cambia la contraseña ([actual] solo si ya tiene una).
  /// Prueba de correo verificado al entrar con código (dura una hora).
  String? correoVerificado;
  DateTime? correoVerificadoHasta;
  bool get puedeRestablecer => correoVerificado != null && (correoVerificadoHasta?.isAfter(DateTime.now()) ?? false);

  Future<void> cambiarPassword({String actual = '', required String nueva}) async {
    _ok(
      await api.post('cambiarPassword', {'actual': actual, 'nueva': nueva, if (actual.isEmpty && puedeRestablecer) 'registroToken': correoVerificado}),
      'No se pudo guardar la contraseña.',
    );
    datos = {...datos, 'tienePassword': true};
    notifyListeners();
  }

  /// País del equipo (ISO, ej. 'EC'): prefijo y documento por defecto.
  String paisEquipo = 'EC';

  /// Cómo paga su equipo ('mes', 'clase', 'elige', 'segun_equipamiento',
  /// 'sin_cobro'); null hasta cargarlo (se usa el criterio de siempre).
  String? modoCobro;
  bool _paisCargado = false;
  Future<void>? _paisEnCurso;
  int _generacionPais = 0;

  /// Una sola carga a la vez (Victor, 2026-12-16): Mi perfil y la sección de
  /// identidad la piden al abrir y las dos esperan la misma respuesta.
  Future<void> cargarPaisEquipo() {
    if (_paisCargado) return Future.value();
    final actual = _paisEnCurso;
    if (actual != null) return actual;
    final generacion = _generacionPais;
    late final Future<void> buscando;
    buscando = _cargarPaisEquipo(generacion).whenComplete(() {
      if (generacion == _generacionPais) _paisEnCurso = null;
    });
    _paisEnCurso = buscando;
    return buscando;
  }

  Future<void> _cargarPaisEquipo(int generacion) async {
    try {
      final r = await api.get('getConfigEquipo');
      if (generacion != _generacionPais) return;
      if (r['exito'] == true) {
        paisEquipo = '${r['paisEquipo'] ?? 'EC'}';
        modoCobro = r['modoCobro'] as String?;
        if (r['moneda'] is String) Moneda.s = r['moneda'] as String;
      }
      _paisCargado = true;
      notifyListeners();
    } catch (_) {}
  }

  // ─── Pin de la dirección propia (Victor, 2026-12-16) ───────────────────
  // Al abrir Mi perfil se busca el punto de tu dirección en paralelo; la
  // sección de identidad lo toma al instante y no lo pide otra vez. Se guarda
  // solo en memoria y se limpia al cambiar de cuenta o de liga.

  final Map<String, LatLng?> _puntosDireccion = {};
  final Map<String, Future<LatLng?>> _puntosDireccionEnCurso = {};
  int _generacionDireccion = 0;

  /// ¿Ya se buscó el punto de esa dirección (aunque no se encontrara)?
  bool tienePuntoDireccion(String clave) => _puntosDireccion.containsKey(clave);

  /// Punto encontrado, para mostrarlo sin esperar (null = no se encontró).
  LatLng? puntoDireccionListo(String clave) => _puntosDireccion[clave];

  /// Busca la dirección con geocodificación una sola vez (Victor, 2026-12-16):
  /// quien la pida dos veces espera la misma búsqueda. [intentos] va de lo más
  /// preciso a lo más general, como antes.
  Future<LatLng?> puntoDeDireccion(String clave, List<String> intentos) {
    if (_puntosDireccion.containsKey(clave)) return Future.value(_puntosDireccion[clave]);
    final enCurso = _puntosDireccionEnCurso[clave];
    if (enCurso != null) return enCurso;
    final generacion = _generacionDireccion;
    final f = () async {
      // La búsqueda usa el país del equipo: si todavía no llegó, se espera.
      await cargarPaisEquipo();
      for (final q in intentos) {
        final p = await Geocodificacion.buscar(q, pais: paisEquipo);
        if (p != null) return p;
      }
      return null;
    }();
    _puntosDireccionEnCurso[clave] = f;
    return f.then(
      (p) {
        if (generacion == _generacionDireccion) {
          _puntosDireccion[clave] = p;
          _puntosDireccionEnCurso.remove(clave);
        }
        return p;
      },
      onError: (Object _) {
        if (generacion == _generacionDireccion) _puntosDireccionEnCurso.remove(clave);
        return null;
      },
    );
  }

  void _limpiarPuntosDireccion() {
    _generacionDireccion++;
    _puntosDireccion.clear();
    _puntosDireccionEnCurso.clear();
  }

  /// PIN de 4 dígitos, mismo hash que la web: sha256(pin + '|' + username).
  Future<void> cambiarPin(String pin) async {
    final hash = sha256.convert(utf8.encode('$pin|$nombre')).toString();
    _ok(await api.post('actualizarPin', {'nombre': nombre, 'pinHash': hash}), 'No se pudo cambiar el PIN.');
  }

  /// Borra los datos personales y cierra la sesión (web `mecConfirmar()`).
  Future<void> eliminarCuenta() async {
    _ok(await api.post('eliminarCuenta'), 'No se pudo eliminar la cuenta.');
    await cerrar(avisarBackend: false);
  }

  // ─── Varias ligas (Victor, 2026-12-04) ─────────────────────────────────

  /// Tus ligas: id, nombre, logo, ciudad, usuario y si es la actual.
  /// Se piden una vez por sesión y quedan en memoria (Victor, 2026-12-17):
  /// al reabrir "Mis ligas" no se vuelve a pedir al servidor. Se refresca con
  /// [forzar] o al cambiar de cuenta o de liga (igual que el equipo en memoria).
  List<Map<String, dynamic>>? _misLigas;
  Future<List<Map<String, dynamic>>>? _misLigasEnCurso;
  int _generacionMisLigas = 0;

  Future<List<Map<String, dynamic>>> cargarMisLigas({bool forzar = false}) {
    if (forzar) _misLigas = null;
    final listo = _misLigas;
    if (listo != null) return Future.value(listo);
    final enCurso = _misLigasEnCurso;
    if (enCurso != null) return enCurso;
    final generacion = _generacionMisLigas;
    late final Future<List<Map<String, dynamic>>> f;
    f = () async {
      try {
        final r = _ok(await api.post('misLigas', {}), 'No se pudieron cargar tus ligas.');
        final ligas = [for (final l in (r['ligas'] as List? ?? const [])) Map<String, dynamic>.from(l as Map)];
        if (generacion == _generacionMisLigas) _misLigas = ligas;
        return ligas;
      } finally {
        if (identical(_misLigasEnCurso, f)) _misLigasEnCurso = null;
      }
    }();
    _misLigasEnCurso = f;
    return f;
  }

  void _limpiarMisLigas() {
    _generacionMisLigas++;
    _misLigas = null;
    _misLigasEnCurso = null;
  }

  /// "Ligas en Pivot" (directorio): la lista de ligas y el canal propio. Se
  /// piden una vez por sesión y quedan en memoria (Victor, 2026-12-17): al
  /// reabrir el directorio no se vuelve a pedir al servidor. Se refresca con
  /// [forzar] (al guardar lo que muestra tu liga) o al cambiar de cuenta/liga.
  Map<String, dynamic>? _directorio;
  Future<Map<String, dynamic>>? _directorioEnCurso;
  int _generacionDirectorio = 0;

  Future<Map<String, dynamic>> cargarDirectorioLigas({bool forzar = false}) {
    if (forzar) _directorio = null;
    final listo = _directorio;
    if (listo != null) return Future.value(listo);
    final enCurso = _directorioEnCurso;
    if (enCurso != null) return enCurso;
    final generacion = _generacionDirectorio;
    late final Future<Map<String, dynamic>> f;
    f = () async {
      try {
        final r = await api.get('getDirectorioLigas', {'adminToken': ?adminToken});
        if (generacion == _generacionDirectorio) _directorio = r;
        return r;
      } finally {
        if (identical(_directorioEnCurso, f)) _directorioEnCurso = null;
      }
    }();
    _directorioEnCurso = f;
    return f;
  }

  void _limpiarDirectorio() {
    _generacionDirectorio++;
    _directorio = null;
    _directorioEnCurso = null;
  }

  /// Entra a otra de tus ligas sin cerrar sesión (cada liga tiene tu ficha).
  Future<void> cambiarLiga(String ligaId) async {
    final r = _ok(await api.post('cambiarLiga', {'liga': ligaId}), 'No se pudo cambiar de liga.');
    if (r['token'] == null) throw ApiException('No se pudo cambiar de liga.');
    await _guardar(r);
  }

  void _aplicar(Map<String, dynamic> res) {
    if (res['datos'] is Map<String, dynamic>) datos = res['datos'] as Map<String, dynamic>;
    esAdmin = res['esAdmin'] == true;
    adminToken = res['adminToken'] as String?;
    cargarAreas();
    cargarCoach();
    miEquipoLiga = null;
    _miEquipoLigaEnCurso = null;
    _generacionMiEquipo++;
    _limpiarPuntosDireccion();
    _limpiarMisLigas();
    _limpiarDirectorio();
    _paisCargado = false;
    _generacionPais++;
    _paisEnCurso = null;
    cargarPaisEquipo();
  }
}
