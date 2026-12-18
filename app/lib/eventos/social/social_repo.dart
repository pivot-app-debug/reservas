import 'dart:convert';

import '../../core/api.dart';

/// Acceso a las acciones `social*` del backend (evento Social, NAVIQUINDE.md).
/// Sirve para una cuenta del equipo (token de sesión + `idEvento`) y para unx
/// invitadx +1 sin cuenta (`invitadoToken`). Nada se guarda en el teléfono:
/// las pistas, la wishlist y el amigo secreto se piden cada vez.
class SocialRepo {
  SocialRepo.miembro(this.api, {required String idEvento, String? adminToken}) : _base = {'idEvento': idEvento, 'adminToken': adminToken}, esInvitado = false;

  SocialRepo.invitado(this.api, String invitadoToken) : _base = {'invitadoToken': invitadoToken}, esInvitado = true;

  final Api api;
  final Map<String, Object?> _base;
  final bool esInvitado;

  Future<Map<String, dynamic>> _post(String accion, [Map<String, Object?> extra = const {}]) async {
    final r = await api.post(accion, {..._base, ...extra});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo guardar.'}');
    return r;
  }

  Future<EstadoSocial> cargar() async {
    final r = await api.get('socialGet', _base);
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo cargar el evento.'}');
    return EstadoSocial(r);
  }

  Future<Map<String, dynamic>> guardarConfig(Map<String, Object?> config, List<Map<String, Object?>> categorias) =>
      _post('socialGuardarConfig', {'config': jsonEncode(config), 'categorias': jsonEncode(categorias)});

  /// Cuánto come y toma cada persona en promedio (cambia las secciones de comida y bebida).
  /// Quien organiza pasa lo que alguien anotó a otra sección (Victor, 18-12-2026).
  Future<void> moverAporte(String aporteId, String categoriaId) =>
      _post('socialComidaEditar', {'accion': 'mover', 'aporteId': aporteId, 'categoriaId': categoriaId});
  Future<void> editarConsumo({num? porciones, num? litros}) => _post('socialComidaEditar', {'accion': 'consumo', 'porciones': ?porciones, 'litros': ?litros});

  /// Deja de ir a la fiesta (Victor, 2026-11-22). amigo: 'sigue' | 'sale';
  /// comida: 'quitar' | 'enviar'.
  Future<void> dejaDeIr({String? amigo, String? comida}) => _post('socialDejaDeIr', {'amigo': ?amigo, 'comida': ?comida});

  /// ¿Participa del amigo secreto y del regalo robado? (Victor, 2026-11-20).
  Future<void> participar({bool? amigo, bool? robado}) => _post('socialParticipar', {'amigo': ?amigo, 'robado': ?robado});

  /// ¿Come y bebe en la fiesta? (Victor, 18-12-2026). [para]: usuario o
  /// 'inv:<id>' (quien organiza o quien invitó); sin él, lo propio.
  Future<void> comeBebe({required bool come, required bool bebe, String? para}) => _post('socialComeBebe', {'come': come, 'bebe': bebe, 'para': ?para});

  /// Editar una tarjeta sin pasar por el asistente (Victor, 2026-11-20):
  /// 'amigo', 'robado', 'playlist', 'dress' o 'invitados'.
  Future<void> editarPieza(String pieza, Map<String, Object?> datos) => _post('socialEditarPieza', {'pieza': pieza, 'datos': jsonEncode(datos)});

  /// Regalo robado en vivo (Victor, 2026-11-20): 'ver', 'iniciar', 'mio', 'dejo',
  /// 'sortear', 'empezar', 'abrir', 'robar', 'siguiente', 'final', 'deshacer', 'reiniciar'.
  Future<Map<String, dynamic>> juego(String accion, [Map<String, Object?> extra = const {}]) => _post('socialJuego', {'accion': accion, ...extra});

  /// Preguntas anónimas al amigo secreto (Victor, 2026-12-06).
  Future<void> preguntarAmigo(String pregunta) => _post('socialPreguntarAmigo', {'pregunta': pregunta});

  /// Responde una pregunta recibida. También puede responder el anfitrión de
  /// unx invitadx sobre las preguntas de su +1 (Victor, 2026-12-16).
  Future<void> responderAmigo(String id, String respuesta) => _post('socialResponderAmigo', {'id': id, 'respuesta': respuesta});

  /// Preguntas de unx invitadx propio (anfitrión), sin decir quién pregunta
  /// (Victor, 2026-12-16).
  Future<Map<String, dynamic>> preguntasInvitadx(String invitadxId) => _post('socialPreguntasInvitadx', {'invitadxId': invitadxId});

  /// El +1 escribe su nombre al abrir su enlace.
  Future<void> nombrarme(String nombre) => _post('socialInvitadoNombre', {'nombre': nombre});

  /// El +1 guarda sus restricciones alimentarias desde su enlace
  /// (Victor, 2026-12-17). Vacío las borra.
  Future<void> guardarRestricciones(String restricciones) => _post('socialInvitadoRestricciones', {'restricciones': restricciones});

  Future<Map<String, dynamic>> agregarInvitado(String nombre, String contacto) async {
    final r = await _post('socialAgregarInvitado', {'nombre': nombre, 'contacto': contacto});
    return Map<String, dynamic>.from(r['invitado'] as Map);
  }

  Future<void> quitarInvitado(String id) => _post('socialQuitarInvitado', {'id': id});

  /// Cambia la asistencia de un +1 (Victor, 2026-12-16): true/false es
  /// decisión manual y null vuelve a seguir la asistencia de quien lx invitó.
  /// Devuelve la asistencia efectiva que quedó.
  Future<bool> asistenciaInvitado(String invitadoId, bool? asiste) async {
    final r = await _post('socialAsistenciaInvitado', {'invitadoId': invitadoId, 'asiste': asiste});
    return r['asiste'] == true;
  }

  Future<PerfilSocial> guardarPerfil(PerfilSocial p) async {
    final r = await _post('socialGuardarPerfil', {'perfil': jsonEncode(p.aJson())});
    return PerfilSocial.desde(r['perfil']);
  }

  Future<FichaAmigo> revelar() async {
    final r = await _post('socialRevelar');
    return FichaAmigo(Map<String, dynamic>.from(r['ficha'] as Map));
  }

  /// [paraInvitado]: id de tu invitadx, para anotarle comida (Victor, 18-12-2026).
  Future<void> anotarComida(String categoriaId, num cantidad, String detalle, {bool? paraTodxs, String? paraInvitado}) => _post('socialAnotarComida', {
    'categoriaId': categoriaId,
    'cantidad': cantidad,
    'detalle': detalle,
    'paraTodxs': ?paraTodxs,
    'paraInvitado': ?paraInvitado,
  });

  Future<void> quitarAporte(String id) => _post('socialQuitarAporte', {'id': id});

  /// Quien está a cargo de la comida: agrega, cambia o quita una categoría,
  /// marca "Hace falta" y deja sugerencias (Victor, 2026-11-20).
  Future<void> editarComida({
    String? categoriaId,
    String? nombre,
    String? unidad,
    num? porPersona,
    bool? falta,
    List<String>? sugerencias,
    String? modo,
    num? total,
    String? cupoTipo,
    num? cupo,
    String? tipoPlato,
    bool borrar = false,
  }) => _post('socialComidaEditar', {
    'tipoPlato': ?tipoPlato,
    'modo': ?modo,
    'cupoTipo': ?cupoTipo,
    'cupo': ?cupo,
    'total': ?total,
    'categoriaId': ?categoriaId,
    'nombre': ?nombre,
    'unidad': ?unidad,
    'porPersona': ?porPersona,
    'falta': ?falta,
    if (sugerencias != null) 'sugerencias': jsonEncode(sugerencias),
    if (borrar) 'accion': 'borrar',
  });

  /// Nombre, portada y canciones de la playlist (solo Spotify). Se recuerda
  /// por enlace para mostrar el nombre en la tarjeta y en la barra.
  Future<Map<String, dynamic>> vistaPlaylist(String link) => vistasPlaylist[link] ??= api
      .get('playlistVistaPrevia', {'link': link})
      .then(
        (r) {
          if (r['exito'] == true && '${r['nombre'] ?? ''}'.trim().isNotEmpty) nombresPlaylist[link] = '${r['nombre']}'.trim();
          return r;
        },
        onError: (Object e) {
          vistasPlaylist.remove(link);
          throw e;
        },
      );

  static final vistasPlaylist = <String, Future<Map<String, dynamic>>>{};
  static final nombresPlaylist = <String, String>{};

  Future<Map<String, dynamic>> sortear({bool rehacer = false}) => _post('socialSortear', {'rehacer': rehacer});

  /// Guarda lo que se editó en el asistente ("Social o fiesta"). `reenviar`:
  /// vuelve a mandarlo a aprobar después de que un Pivot pidió cambios.
  Future<Map<String, dynamic>> guardar(Map<String, Object?> datos, {bool reenviar = false}) =>
      _post('socialGuardarConfig', {'datos': jsonEncode(datos), 'reenviar': reenviar});

  Future<void> anotarTraer(String item, String detalle) => _post('socialAnotarTraer', {'item': item, 'detalle': detalle});

  Future<void> quitarTraer(String id) => _post('socialQuitarTraer', {'id': id});

  /// Mensaje para una persona homenajeada (vacío lo borra).
  Future<void> mensaje(String para, String texto) => _post('socialMensaje', {'para': para, 'texto': texto});

  /// Regalo entre todxs: solo anota cuánto aportas (0 lo quita). No pasa por Finanzas.
  Future<void> aportarRegalo(num monto) => _post('socialAportarRegalo', {'monto': monto});

  Future<void> liberarMensajes() => _post('socialLiberarMensajes');

  /// Crea un "Social o fiesta" (cualquier persona de la liga). Devuelve el
  /// id del evento, si quedó publicado y el mensaje para mostrar.
  static Future<Map<String, dynamic>> crear(Api api, Map<String, Object?> datos, {String? adminToken}) async {
    final r = await api.post('socialCrear', {'datos': jsonEncode(datos), 'adminToken': ?adminToken});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo crear el evento.'}');
    return r;
  }

  /// Personas y equipos de la liga para elegir a quién invitar, homenajear o sumar como encargadx.
  static Future<EquipoSocial> equipo(Api api, {String? adminToken}) async {
    final r = await api.get('socialEquipo', {'adminToken': ?adminToken});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo cargar la liga.'}');
    return EquipoSocial(r);
  }
}

class PersonaSocial {
  const PersonaSocial({required this.username, required this.nombre, this.equipo = '', this.foto = ''});
  final String username, nombre, equipo, foto;
}

class EquipoSocial {
  EquipoSocial(Map<String, dynamic> r)
    : personas = [
        for (final x in (r['personas'] as List? ?? const []))
          if (x is Map) PersonaSocial(username: '${x['username']}', nombre: '${x['nombre']}', equipo: '${x['equipo'] ?? ''}', foto: '${x['foto'] ?? ''}'),
      ],
      equipos = [for (final x in (r['equipos'] as List? ?? const [])) '$x'],
      yo = r['yo'] as String?,
      miEquipo = r['miEquipo'] as String?;

  final List<PersonaSocial> personas;
  final List<String> equipos;
  final String? yo, miEquipo;

  String nombreDe(String u) => personas.where((p) => p.username == u).firstOrNull?.nombre ?? u;
}

/// Respuesta de `socialGet`, con lecturas tipadas de lo que usa la interfaz.
class EstadoSocial {
  EstadoSocial(this.raw);
  final Map<String, dynamic> raw;

  Map<String, dynamic>? get social => raw['social'] is Map ? Map<String, dynamic>.from(raw['social'] as Map) : null;
  bool get configurado => social != null;
  Map<String, dynamic> get evento => Map<String, dynamic>.from((raw['evento'] as Map?) ?? const {});

  /// Id del evento (el servidor lo manda como idEvento).
  String get idEvento => '${evento['idEvento'] ?? evento['id'] ?? raw['idEvento'] ?? ''}';
  Map<String, dynamic> get yo => Map<String, dynamic>.from((raw['yo'] as Map?) ?? const {});
  Map<String, dynamic> get conteo => Map<String, dynamic>.from((raw['conteo'] as Map?) ?? const {});
  Map<String, dynamic>? get admin => raw['admin'] is Map ? Map<String, dynamic>.from(raw['admin'] as Map) : null;
  bool get esPivot => raw['esPivot'] == true;

  /// Quien creó el evento, sus encargadxs o un Pivot (que no esté en las listas de la sorpresa).
  bool get organiza => raw['organiza'] == true;

  /// Puede administrar la comida: organiza y (crea el evento, es Pivot o está a cargo de la comida).
  bool get puedeComida => puedeArea('comida');

  /// Alergias e intolerancias de quienes van, sin nombres (para la comida).
  List<String> get comidaAlergias => [for (final x in (raw['comidaAlergias'] as List? ?? const [])) '$x'];

  /// Organiza y está a cargo de esa área ('amigo', 'comida', 'extras', 'invitados'…).
  bool puedeArea(String area) {
    if (!organiza) return false;
    final m = editable?['misPermisos'];
    return m is! List || m.contains(area);
  }

  /// Lo que come y toma cada persona en promedio.
  num get consumoPorciones => ((social?['consumo'] as Map?)?['porciones'] as num?) ?? 1;
  num get consumoLitros => ((social?['consumo'] as Map?)?['litros'] as num?) ?? 1;

  /// Cuántxs +1 puede sumar cada persona (lo elige quien organiza).
  int get maxInvitados => (social?['maxInvitados'] as num?)?.toInt() ?? 1;

  /// Opciones del regalo robado en vivo (robosMax, devolver, turnoFinal, describir).
  Map<String, dynamic> get juegoOpciones => Map<String, dynamic>.from((social?['juegoOpciones'] as Map?) ?? const {});

  /// Reglas escritas por quien organiza (vacío = las de la plantilla).
  String get reglasPropias => '${social?['reglasPropias'] ?? ''}';

  bool get esInvitadx => raw['tipo'] == 'invitado';

  /// 'organiza' | 'completa' | 'neutral' (homenajeadx o "no debe enterarse": lo ve como un evento normal).
  String get vista => '${raw['vista'] ?? 'completa'}';
  String get titulo => '${social?['titulo'] ?? ''}';
  String? get sorpresa => social?['sorpresa'] as String?;
  String get descripcion => '${social?['descripcion'] ?? ''}';

  /// 'publicado' | 'por_aprobar' | 'rechazado'.
  String get estadoAprobacion => '${social?['estado'] ?? 'publicado'}';
  String get rechazoMotivo => '${social?['rechazoMotivo'] ?? ''}';
  Map<String, dynamic>? get playlist => social?['playlist'] is Map ? Map<String, dynamic>.from(social!['playlist'] as Map) : null;
  Map<String, dynamic>? get dress => social?['dress'] is Map ? Map<String, dynamic>.from(social!['dress'] as Map) : null;
  List<Map<String, dynamic>>? get premios =>
      social?['premios'] is List ? [for (final x in social!['premios'] as List) Map<String, dynamic>.from(x as Map)] : null;
  String get reglasRobado => '${social?['reglasRobado'] ?? ''}';
  bool get reglasPorDefecto => social?['reglasPorDefecto'] != false;
  List<Map<String, dynamic>> get traer => [for (final x in (raw['traer'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];

  /// Quien organiza y lxs encargadxs, con su contacto (solo gente de la liga).
  List<Map<String, dynamic>> get aCargo => [for (final x in (raw['aCargo'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];

  Map<String, dynamic>? get homenaje => raw['homenaje'] is Map ? Map<String, dynamic>.from(raw['homenaje'] as Map) : null;
  List<Map<String, dynamic>>? get paraTi => raw['paraTi'] is List ? [for (final x in raw['paraTi'] as List) Map<String, dynamic>.from(x as Map)] : null;

  /// Configuración completa para editar (solo quien organiza).
  Map<String, dynamic>? get editable => raw['editable'] is Map ? Map<String, dynamic>.from(raw['editable'] as Map) : null;
  bool get asiste => yo['asiste'] == true;

  /// Lo que anotó para llevar antes de pasar a No asistiré (queda en pausa).
  List<Map<String, dynamic>> get aportesPausados => [for (final x in (yo['aportesPausados'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];

  /// Participa del amigo secreto / del regalo robado (sin responder = sí).
  Map<String, dynamic> get _participa => Map<String, dynamic>.from((yo['participa'] as Map?) ?? const {});
  bool get participaAmigo => _participa['amigo'] != false;
  bool get participaRobado => _participa['robado'] != false;
  bool get respondioParticipa => _participa['respondio'] == true;

  /// Si come y bebe (Victor, 18-12-2026). Sin responder = come y bebe.
  ComeBebe get miComeBebe => ComeBebe.desde(yo['comeBebe']);
  bool get respondioComeBebe => yo['comeBebeRespondio'] == true;
  ComeBebe comeBebeDe(String clave) => ComeBebe.desde((raw['comeBebe'] as Map?)?[clave]);

  /// +1 que todavía no escribió su nombre.
  bool get necesitaNombre => yo['necesitaNombre'] == true;

  /// Restricciones alimentarias que escribió el invitadx (Victor, 2026-12-17).
  String get restricciones => '${yo['restricciones'] ?? ''}';

  bool modulo(String k) => social?[k] == true;
  bool get sorteado => social?['sorteado'] == true;
  bool get inscripcionAbierta => social?['inscripcionAbierta'] == true;
  DateTime? get cierre => DateTime.tryParse('${social?['cierre'] ?? ''}');
  num? get topeAmigo => social?['topeAmigo'] as num?;
  num? get topeRobado => social?['topeRobado'] as num?;

  /// Regalo robado en vivo: fase (null = no empezó), si dirijo el juego y si es el día.
  Map<String, dynamic> get juegoRobado => Map<String, dynamic>.from((raw['juegoRobado'] as Map?) ?? const {});
  String get recordatorioRobado => '${social?['recordatorioRobado'] ?? ''}';

  /// +1 de quienes van: nombre, anfitrion (nombre a mostrar) y confirmado.
  List<Map<String, dynamic>> get invitadosAsistencia => [
    for (final x in (raw['invitadosAsistencia'] as List? ?? const [])) Map<String, dynamic>.from(x as Map),
  ];

  /// Cuántxs +1 suman al número de asistentes de un evento (Victor, 2026-12-13):
  /// los confirmados que no están ya contados en [yaCuentan] (usuarios y nombres
  /// de quienes dijeron que van), para no contar dos veces a quien es invitadx y
  /// además asiste. Sin la lista de invitadxs (una sesión de Pivot sin cuenta) se
  /// usa el conteo del servidor: no hay nombres para comparar.
  int invitadosQueSuman(Iterable<String> yaCuentan) {
    if (raw['invitadosAsistencia'] is! List) return (conteo['invitados'] as num?)?.toInt() ?? 0;
    final ya = {for (final n in yaCuentan) n.trim().toLowerCase()};
    var suman = 0;
    for (final i in invitadosAsistencia) {
      if (i['confirmado'] != true) continue;
      // Asistencia manual del +1 (Victor, 2026-12-16): si marcó "No asiste",
      // no suma aunque haya escrito su nombre. Sin el campo, sigue como antes.
      if (i['asiste'] is bool && i['asiste'] != true) continue;
      final nombre = '${i['nombre'] ?? ''}'.trim().toLowerCase();
      if (nombre.isEmpty || ya.contains(nombre)) continue;
      suman++;
    }
    return suman;
  }

  List<Map<String, dynamic>> get misInvitados => [for (final x in (raw['misInvitados'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];

  /// Mis invitadxs que ya entraron y vienen: les puedo anotar comida
  /// (Victor, 18-12-2026).
  List<Map<String, dynamic>> get invitadxsParaAnotar => [
    for (final x in misInvitados)
      if (x['entro'] == true && x['asiste'] == true && '${x['nombre'] ?? ''}'.trim().isNotEmpty) x,
  ];

  /// "Zafiro (invitadx de Pechugas)" para lo anotado a nombre de un +1.
  String nombreAporte(Map a) {
    final id = '${a['invitadoId'] ?? ''}';
    if (id.isEmpty) return '${a['nombre'] ?? ''}';
    final i = invitadosAsistencia.where((x) => '${x['id']}' == id).firstOrNull;
    final de = '${i?['anfitrion'] ?? ''}'.trim();
    return de.isEmpty ? '${a['nombre'] ?? ''}' : '${a['nombre'] ?? ''} (invitadx de $de)';
  }

  PerfilSocial get perfil => PerfilSocial.desde(raw['perfil']);
  String get estadoAmigo => '${(raw['amigo'] as Map?)?['estado'] ?? ''}';

  /// A quien le regalas no va a la fiesta: le entregas el regalo después.
  bool get amigoEntregaDespues => (raw['amigo'] as Map?)?['entregaDespues'] == true;

  /// Preguntas anónimas: las que hice a quien me tocó y las que me hicieron.
  List<Map<String, dynamic>> get preguntasHechas => [
    for (final x in ((raw['preguntasAmigo'] as Map?)?['hechas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map),
  ];
  List<Map<String, dynamic>> get preguntasRecibidas => [
    for (final x in ((raw['preguntasAmigo'] as Map?)?['recibidas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map),
  ];

  /// Preguntas que me hicieron y todavía no respondo: cuenta las de
  /// [preguntasRecibidas] con la respuesta vacía (Victor, 2026-12-16).
  int get preguntasSinResponder => preguntasRecibidas.where((x) => '${x['respuesta'] ?? ''}'.trim().isEmpty).length;

  /// Mis +1 (invitadxs sin cuenta) con preguntas del amigo secreto sin
  /// responder (Victor, 2026-12-16). Solo llega a miembros y nunca dice quién
  /// pregunta.
  List<Map<String, dynamic>> get invitadxsConPreguntas => [
    for (final x in (raw['invitadxsConPreguntas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map),
  ];

  FichaAmigo? get ficha => (raw['amigo'] as Map?)?['ficha'] is Map ? FichaAmigo(Map<String, dynamic>.from((raw['amigo'] as Map)['ficha'] as Map)) : null;
  List<CategoriaComida> get comida => [for (final x in (raw['comida'] as List? ?? const [])) CategoriaComida(Map<String, dynamic>.from(x as Map))];
}

class CategoriaComida {
  CategoriaComida(this.raw);
  final Map<String, dynamic> raw;
  String get id => '${raw['id']}';
  String get nombre => '${raw['nombre']}';
  String get unidad => '${raw['unidad']}';
  num get porPersona => (raw['porPersona'] as num?) ?? 0;
  num get meta => (raw['meta'] as num?) ?? 0;
  num get aportado => (raw['aportado'] as num?) ?? 0;
  bool get cerrada => raw['cerrada'] == true;
  bool get falta => raw['falta'] == true;

  /// 'meta' | 'cada' (cada persona lleva N cosas) | 'total' | 'libre'.
  String get modo => '${raw['modo'] ?? 'meta'}';
  num? get total => raw['total'] as num?;

  /// Lo mío: cosas anotadas (cada/libre) o cantidad (meta/total).
  num get mias => (raw['mias'] as num?) ?? 0;
  bool get porCosa => modo == 'cada' || modo == 'libre';

  /// Sección creada sola por la dieta de quienes van (vegetariana, vegana…).
  bool get dieta => raw['dieta'] == true;

  /// Cupo de las cosas (Victor, 2026-11-20): 'fijo' (máximo de cosas),
  /// 'persona' (1 cosa por cada [cupo] personas) o '' sin límite. [limite] lo
  /// calcula el servidor; 0 = sin límite. Comida y bebida no tienen cupo.
  String get cupoTipo => '${raw['cupoTipo'] ?? ''}';
  num? get cupo => raw['cupo'] as num?;
  num get limite => (raw['limite'] as num?) ?? 0;
  bool get llena => limite > 0 && aportado >= limite;

  /// Tipo de plato de la comida en porciones (17-12-2026): 'entrada',
  /// 'principal', 'acompanamiento' o 'postre'. El servidor lo deduce del
  /// nombre si nadie lo eligió.
  String? get tipoPlato => raw['tipoPlato'] as String?;

  /// Comida que se mide en porciones: se pregunta para cuántas personas alcanza.
  bool get enPorciones => !porCosa && unidad.toLowerCase().contains('porci');

  /// Bebida que se mide en litros.
  bool get liquida => !porCosa && RegExp(r'^(litros?|l|lts?)$').hasMatch(unidad.trim().toLowerCase());
  List<String> get sugerencias => [for (final x in (raw['sugerencias'] as List? ?? const [])) '$x'];
  double get avance => meta <= 0 ? 0 : (aportado / meta).clamp(0, 1).toDouble();
  List<Map<String, dynamic>> get aportes => [for (final x in (raw['aportes'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
}

class ItemDeseo {
  ItemDeseo({required this.texto, this.nota = '', this.link = '', this.favorito = false});
  String texto, nota, link;
  bool favorito;

  factory ItemDeseo.desde(Map m) =>
      ItemDeseo(texto: '${m['texto'] ?? ''}', nota: '${m['nota'] ?? ''}', link: '${m['link'] ?? ''}', favorito: m['favorito'] == true);
  Map<String, Object?> aJson() => {'texto': texto, 'nota': nota, 'link': link, 'favorito': favorito};
}

/// Pistas sobre mí + tallas + wishlist. Quedan guardadas para el año siguiente.
class PerfilSocial {
  PerfilSocial({
    List<String>? gustos,
    List<String>? sobreMi,
    List<String>? noRegalar,
    Map<String, String>? tallas,
    List<ItemDeseo>? wishlist,
    this.wishlistLink = '',
  }) : gustos = gustos ?? [],
       sobreMi = sobreMi ?? [],
       noRegalar = noRegalar ?? [],
       tallas = tallas ?? {},
       wishlist = wishlist ?? [];

  final List<String> gustos, sobreMi, noRegalar;
  final Map<String, String> tallas;
  final List<ItemDeseo> wishlist;

  /// Wishlist externa opcional (Wishdeck, Amazon u otra).
  String wishlistLink;

  static List<String> _l(Object? v) => [for (final x in (v as List? ?? const [])) '$x'];

  factory PerfilSocial.desde(Object? v) {
    final m = v is Map ? v : const {};
    return PerfilSocial(
      gustos: _l(m['gustos']),
      sobreMi: _l(m['sobreMi']),
      noRegalar: _l(m['noRegalar']),
      tallas: {for (final e in ((m['tallas'] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'},
      wishlist: [for (final x in (m['wishlist'] as List? ?? const [])) ItemDeseo.desde(x as Map)],
      wishlistLink: '${m['wishlistLink'] ?? ''}',
    );
  }

  bool get vacio => gustos.isEmpty && sobreMi.isEmpty && noRegalar.isEmpty && tallas.isEmpty && wishlist.isEmpty && wishlistLink.isEmpty;

  Map<String, Object?> aJson() => {
    'gustos': gustos,
    'sobreMi': sobreMi,
    'noRegalar': noRegalar,
    'tallas': tallas,
    'wishlist': [for (final w in wishlist) w.aJson()],
    'wishlistLink': wishlistLink,
  };
}

/// Ficha de la persona que te tocó en el amigo secreto.
class FichaAmigo {
  FichaAmigo(this.raw);
  final Map<String, dynamic> raw;
  String get nombre => '${raw['nombre'] ?? ''}';
  String get foto => '${raw['foto'] ?? ''}';
  String? get invitadxDe => raw['invitadxDe'] as String?;
  PerfilSocial get perfil => PerfilSocial.desde(raw);
}

/// Tipos de plato y cuánto se pide de cada uno respecto del plato principal
/// (Victor, 17-12-2026): no todo se come en la misma cantidad.
const tiposPlato = [
  ('entrada', 'Entrada o snack', 0.5),
  ('principal', 'Plato principal', 1.0),
  ('acompanamiento', 'Acompañamiento', 1.0),
  ('postre', 'Postre', 0.5),
];

/// El tipo de plato que parece un texto (igual que el servidor), o null si no
/// se reconoce. Sirve para avisar si algo quedó en otra sección.
String? tipoPlatoDe(String texto) {
  const tildes = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u'};
  final n = texto.toLowerCase().split('').map((ch) => tildes[ch] ?? ch).join();
  if (RegExp(r'cake salado|snack|bocad|picar|piqueo|aperitiv|canape|nacho|chips|tabla|empanad').hasMatch(n)) return 'entrada';
  if (RegExp(r'postre|pastel|torta|dulce|helado|galleta|brownie|cupcake|chocolate|tarta|flan|gelatina|pudding|pudin|budin|cake').hasMatch(n)) return 'postre';
  if (RegExp(r'ensalad|acompa|guarnic|arroz|pure|papas|papitas|vegetal|verdura|menestra').hasMatch(n)) return 'acompanamiento';
  if (RegExp(r'pollo|pavo|pernil|carne|cerdo|lomo|pescado|lasa|pasta|plato|asado|chancho|hornado|salado').hasMatch(n)) return 'principal';
  return null;
}

/// Si alguien come y bebe en la fiesta (Victor, 18-12-2026).
class ComeBebe {
  const ComeBebe(this.come, this.bebe);
  factory ComeBebe.desde(Object? v) => v is Map ? ComeBebe(v['come'] != false, v['bebe'] != false) : const ComeBebe(true, true);
  final bool come;
  final bool bebe;
  bool get todo => come && bebe;

  static const opciones = [ComeBebe(true, true), ComeBebe(false, true), ComeBebe(true, false), ComeBebe(false, false)];

  String get texto => switch ((come, bebe)) {
    (true, true) => 'Como y bebo',
    (false, true) => 'Solo bebo',
    (true, false) => 'Solo como',
    _ => 'Solo voy a estar',
  };

  /// Igual, en tercera persona (para otra persona).
  String get textoDe => switch ((come, bebe)) {
    (true, true) => 'Come y bebe',
    (false, true) => 'Solo bebe',
    (true, false) => 'Solo come',
    _ => 'Solo va a estar',
  };

  @override
  bool operator ==(Object o) => o is ComeBebe && o.come == come && o.bebe == bebe;
  @override
  int get hashCode => Object.hash(come, bebe);
}
