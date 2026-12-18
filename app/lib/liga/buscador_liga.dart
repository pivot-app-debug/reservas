import '../core/fechas.dart';
import '../equipo/buscador_equipo.dart';
import '../equipo/equipo_modelos.dart';

/// Un canal de Comunicación (grupo de WhatsApp, Signal, Instagram…).
class CanalLiga {
  const CanalLiga({required this.red, required this.nombre, required this.url});
  final String red, nombre, url;
}

/// Secciones de la app a las que lleva el buscador de Liga.
enum AccesoLiga {
  comunicacion,
  inventario,
  tuEquipamiento,
  emergencia,
  finanzas,
  misPagos,
  tareas,
  cursos,
  progreso,
  reglasLiga,
  reglamento,
  ajustes,
  ajustesLiga,
  pivots,
  archivadas,
}

/// Qué secciones puede abrir quien busca (mismas reglas que el resto de Liga).
class PermisosBuscador {
  const PermisosBuscador({this.finanzas = false, this.pivot = false, this.inventario = true, this.reglamento = true});

  /// La liga usa el Reglamento (interruptor por liga, 17-12-2026).
  final bool reglamento;

  /// Pivot con el área de Finanzas y la función activa en la liga.
  final bool finanzas;

  /// Pivot con sesión de administración.
  final bool pivot;

  /// Se muestra la sección Inventario (Victor, 2026-12-15): para quien no es
  /// Pivot puede quedar oculta si no tiene algo del equipo y la liga no presta.
  final bool inventario;

  bool permite(AccesoLiga a) => switch (a) {
    AccesoLiga.finanzas => finanzas,
    AccesoLiga.inventario || AccesoLiga.emergencia => inventario,
    AccesoLiga.ajustesLiga || AccesoLiga.archivadas => pivot,
    AccesoLiga.reglamento => reglamento,
    _ => true,
  };
}

/// Todo lo que encontró el buscador de Liga, por tipo.
class ResultadosLiga {
  const ResultadosLiga({
    this.personas = const [],
    this.cumpleanos = const [],
    this.accesos = const [],
    this.canales = const [],
    this.conWhatsapp = false,
    this.resumen,
  });

  /// Personas que coinciden (nombre, rol, equipo, pronombres…).
  final List<ResultadoBusqueda> personas;

  /// Cumpleaños que coinciden, del más próximo al más lejano.
  final List<ResultadoBusqueda> cumpleanos;
  final List<AccesoLiga> accesos;
  final List<CanalLiga> canales;

  /// Se buscó «whatsapp»: cada persona lleva su botón para escribirle.
  final bool conWhatsapp;

  /// Frase arriba de las personas ("6 jammers encontradxs").
  final String? resumen;

  bool get vacio => personas.isEmpty && cumpleanos.isEmpty && accesos.isEmpty && canales.isEmpty;
}

/// Buscador de la pantalla Liga (Victor, 2026-12-03). Sobre el de personas
/// (`BuscadorEquipo`: nombres, roles, meses, «15 de abril», pronombres,
/// equipos…) suma accesos a secciones, canales de Comunicación, cumpleaños
/// y WhatsApp directo. Sin tildes ni mayúsculas y con coincidencias
/// parciales («inven» → Inventario). Nunca muestra lo que quien busca no
/// puede abrir.
class BuscadorLiga {
  BuscadorLiga._();

  static const titulos = {
    AccesoLiga.comunicacion: ('Comunidad', 'Grupos, redes y enlaces de la liga'),
    AccesoLiga.inventario: ('Inventario', 'Equipamiento de la liga y préstamos'),
    AccesoLiga.tuEquipamiento: ('Tu equipamiento', 'Cambia tu talla o lo que usas de la liga'),
    AccesoLiga.emergencia: ('Equipamiento de emergencia', 'Pide equipamiento de la liga si el tuyo no está disponible'),
    AccesoLiga.finanzas: ('Finanzas', 'Cuentas, cuotas y movimientos de la liga'),
    AccesoLiga.misPagos: ('Mis pagos', 'Tus cuotas, pagos y reservas'),
    AccesoLiga.tareas: ('Tareas', 'Tus tareas y las disponibles'),
    AccesoLiga.cursos: ('Cursos', 'Los cursos de la liga'),
    AccesoLiga.progreso: ('Progreso', 'Habilidades, pruebas y tu avance'),
    AccesoLiga.reglasLiga: ('Reglas de la liga', 'Cuota, puntos, equipos, premios y ausencias'),
    AccesoLiga.reglamento: ('Reglamento', 'Reglas del deporte y libro de casos'),
    AccesoLiga.ajustes: ('Ajustes', 'Tu perfil, notificaciones y privacidad'),
    AccesoLiga.ajustesLiga: ('Ajustes de la liga', 'Reglas, cuotas, equipos y funciones'),
    AccesoLiga.pivots: ('Pivots', 'Quién gestiona cada área de la liga'),
    AccesoLiga.archivadas: ('Personas inactivas', 'Quienes ya no están en la liga'),
  };

  /// Palabras que llevan a cada sección (sin tildes).
  static const _claves = {
    AccesoLiga.comunicacion: ['comunidad', 'comunicacion', 'redes', 'redes sociales', 'canales', 'grupos y redes', 'enlaces'],
    AccesoLiga.inventario: ['inventario', 'equipamiento', 'equipamiento de la liga', 'patines', 'protecciones', 'prestamo', 'prestamos', 'prestar', 'material'],
    AccesoLiga.tuEquipamiento: [
      'talla',
      'tallas',
      'mi talla',
      'cambiar talla',
      'patines',
      'protecciones',
      'equipamiento',
      'mi equipamiento',
      'tu equipamiento',
      'cambiar equipamiento',
    ],
    AccesoLiga.emergencia: ['emergencia', 'equipamiento de emergencia', 'prestamo de emergencia', 'se me rompio'],
    AccesoLiga.finanzas: ['finanzas', 'tesoreria', 'cuentas', 'cuota', 'cuotas', 'pagos', 'cobros', 'dinero', 'gastos', 'ingresos', 'movimientos'],
    AccesoLiga.misPagos: ['mis pagos', 'pagos', 'pagar', 'cuota', 'cuotas', 'mi cuota', 'mis reservas'],
    AccesoLiga.tareas: ['tareas', 'tarea', 'voluntariado'],
    AccesoLiga.cursos: ['cursos', 'curso', 'talleres', 'capacitacion'],
    AccesoLiga.progreso: ['progreso', 'pruebas', 'habilidades', 'entrenamiento', 'entreno'],
    AccesoLiga.reglasLiga: ['reglas de la liga', 'reglas', 'normas', 'recargo', 'vencimiento', 'premios', 'gracia'],
    AccesoLiga.reglamento: ['reglamento', 'reglas', 'normas', 'faltas', 'libro de casos'],
    AccesoLiga.ajustes: ['ajustes', 'configuracion', 'perfil', 'mi perfil', 'notificaciones', 'privacidad'],
    AccesoLiga.ajustesLiga: ['ajustes de la liga', 'ajustes', 'configuracion de la liga', 'reglas de la liga', 'equipos', 'cuotas', 'precios', 'funciones'],
    AccesoLiga.pivots: ['pivots', 'permisos', 'admins', 'administracion'],
    AccesoLiga.archivadas: ['inactivas', 'inactivos', 'personas inactivas', 'archivadas', 'archivo'],
  };

  /// Palabras de cada red de Comunicación.
  static const _redes = {
    'whatsapp': ['whatsapp', 'wasap', 'whats', 'wsp', 'grupo de whatsapp', 'grupos de whatsapp'],
    'signal': ['signal'],
    'telegram': ['telegram'],
    'correo': ['correo', 'email', 'mail', 'e-mail', 'correo electronico'],
    'instagram': ['instagram', 'insta', 'ig'],
    'web': ['web', 'sitio web', 'pagina web', 'sitio', 'pagina'],
    'facebook': ['facebook', 'fb'],
    'messenger': ['messenger'],
    'discord': ['discord'],
    'tiktok': ['tiktok'],
    'youtube': ['youtube', 'videos'],
  };

  /// Traen todos los canales.
  static const _todosLosCanales = ['grupo', 'grupos', 'canal', 'canales', 'redes', 'redes sociales', 'comunicacion', 'comunidad', 'enlaces', 'links'];

  static const _palabrasWhatsapp = {'whatsapp', 'wasap', 'whats', 'wsp'};
  static const _relleno = {'de', 'del', 'la', 'el', 'los', 'las', 'en', 'y', 'por', 'a', 'escribir', 'escribirle', 'mensaje', 'contactar'};

  static String _limpiar(String s) => BuscadorEquipo.normalizar(s).replaceAll(RegExp(r'\s+'), ' ');

  /// Puntaje de [clave] para la consulta [n]; 0 = no coincide.
  static int _puntaje(String n, String clave) {
    if (n == clave) return 100;
    // Palabras de una o dos letras («ig», «fb») solo exactas.
    if (clave.length >= 3 && ' $n '.contains(' $clave ')) return 50 + clave.length;
    if (n.length >= 3 && clave.startsWith(n)) return 20 + n.length;
    if (n.length >= 3 && clave.split(' ').any((w) => w.length > 3 && w.startsWith(n))) return 10;
    return 0;
  }

  static int _mejor(String n, List<String> claves) => claves.fold(0, (m, c) {
    final p = _puntaje(n, c);
    return p > m ? p : m;
  });

  /// Enlace de WhatsApp (wa.me) al teléfono de la persona; null sin teléfono.
  /// El servidor solo manda el teléfono a quien puede verlo.
  static String? whatsapp(Integrante p, {String prefijoPais = '593'}) {
    final tel = p.telefono;
    if (tel.isEmpty) return null;
    final pre = p.prefijo.isEmpty ? prefijoPais : p.prefijo;
    return 'https://wa.me/$pre${tel.startsWith('0') ? tel.substring(1) : tel}';
  }

  static List<ResultadoLigaAcceso> _accesos(String n, PermisosBuscador permisos) {
    final l = <ResultadoLigaAcceso>[
      for (final e in _claves.entries)
        if (permisos.permite(e.key)) ResultadoLigaAcceso(e.key, _mejor(n, e.value)),
    ]..removeWhere((x) => x.puntaje == 0);
    // Estable: a igual puntaje, el orden del catálogo.
    final orden = AccesoLiga.values;
    l.sort((a, b) => a.puntaje != b.puntaje ? b.puntaje.compareTo(a.puntaje) : orden.indexOf(a.acceso).compareTo(orden.indexOf(b.acceso)));
    return l;
  }

  static List<CanalLiga> _canales(String n, List<CanalLiga> canales) {
    if (canales.isEmpty) return const [];
    final palabras = n.split(' ');
    if (_mejor(n, _todosLosCanales) >= 50 && !palabras.any((w) => _redes.values.expand((x) => x).contains(w))) return canales;
    final redes = <String>{
      for (final e in _redes.entries)
        if (_mejor(n, e.value) > 0) e.key,
    };
    return [
      for (final c in canales)
        if (redes.contains(c.red) || (n.length >= 3 && (_limpiar(c.nombre).contains(n) || _limpiar(c.url).contains(n)))) c,
    ];
  }

  static ResultadosLiga buscar(
    String consulta,
    List<Integrante> personas, {
    List<CanalLiga> canales = const [],
    PermisosBuscador permisos = const PermisosBuscador(),
    Set<String> favoritos = const {},
    String? yo,
    DateTime? hoy,
  }) {
    final h = hoy ?? Fechas.hoy();
    final n = _limpiar(consulta);
    if (n.isEmpty) return const ResultadosLiga();
    final palabras = n.split(' ');

    final accesos = _accesos(n, permisos);
    final canalesEnc = _canales(n, canales);

    // WhatsApp directo: «whatsapp» (o «whatsapp jammer»), no «grupo whatsapp».
    final pideWhatsapp = palabras.any(_palabrasWhatsapp.contains);
    final soloGrupos = palabras.any((w) => w == 'grupo' || w == 'grupos');
    if (pideWhatsapp && !soloGrupos) {
      final resto = palabras.where((w) => !_palabrasWhatsapp.contains(w) && !_relleno.contains(w)).join(' ');
      final base = resto.isEmpty
          ? [for (final p in personas) ResultadoBusqueda(p, const [], 0)]
          : BuscadorEquipo.buscar(_frases(resto), personas, favoritos: favoritos, esAdmin: permisos.pivot, hoy: h);
      final conTel = [
        for (final r in base)
          if (whatsapp(r.persona) != null && r.persona.username.toLowerCase() != yo?.toLowerCase()) r,
      ];
      if (resto.isEmpty) {
        conTel.sort((a, b) => BuscadorEquipo.normalizar(a.persona.nombreMostrar).compareTo(BuscadorEquipo.normalizar(b.persona.nombreMostrar)));
      }
      return ResultadosLiga(
        personas: conTel,
        canales: canalesEnc,
        accesos: const [],
        conWhatsapp: true,
        resumen: conTel.isEmpty ? null : (conTel.length == 1 ? 'Escríbele por WhatsApp' : 'Escríbeles por WhatsApp (${conTel.length} personas)'),
      );
    }
    if (soloGrupos && canalesEnc.isNotEmpty) return ResultadosLiga(canales: canalesEnc);

    // Personas (y cumpleaños).
    final frase = _frases(n);
    var gente = BuscadorEquipo.buscar(frase, personas, favoritos: favoritos, esAdmin: permisos.pivot, hoy: h);
    // Si la consulta es justo el nombre de una sección o red («finanzas»,
    // «instagram»), no se muestran nombres que se le parecen.
    final exacta = accesos.any((a) => a.puntaje >= 100) || _redes.values.any((l) => l.contains(n)) || _todosLosCanales.contains(n);
    if (exacta) gente = gente.where((r) => r.motivos.isNotEmpty).toList();
    bool esCumple(ResultadoBusqueda r) => r.motivos.any((m) => m.startsWith('Cumple') || m.startsWith('¡Cumple'));
    final cumpleanos = gente.where(esCumple).toList();
    int dias(ResultadoBusqueda r) {
      final c = r.persona.proximoCumple(h);
      return c == null ? 1 << 20 : Fechas.diasEntre(h, c);
    }

    cumpleanos.sort(
      (a, b) => dias(a) != dias(b)
          ? dias(a).compareTo(dias(b))
          : BuscadorEquipo.normalizar(a.persona.nombreMostrar).compareTo(BuscadorEquipo.normalizar(b.persona.nombreMostrar)),
    );
    final resto = gente.where((r) => !esCumple(r)).toList();

    String? resumen;
    if (frase.trim() == 'tecnico' && resto.isNotEmpty) {
      resumen = resto.length == 1 ? '1 persona en el equipo técnico' : '${resto.length} personas en el equipo técnico';
    } else {
      resumen = BuscadorEquipo.resumen(frase, gente, hoy: h);
    }

    return ResultadosLiga(personas: resto, cumpleanos: cumpleanos, accesos: [for (final a in accesos) a.acceso], canales: canalesEnc, resumen: resumen);
  }

  /// Frases de varias palabras que el buscador de personas entiende como una.
  static String _frases(String n) => n.replaceAll(RegExp(r'\bequipo tecnico\b'), 'tecnico').replaceAll(RegExp(r'\bpersonal de (la )?liga\b'), 'personal');
}

/// Un acceso con su puntaje (para ordenarlos).
class ResultadoLigaAcceso {
  const ResultadoLigaAcceso(this.acceso, this.puntaje);
  final AccesoLiga acceso;
  final int puntaje;
}
