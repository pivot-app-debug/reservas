import '../sesion/sesion.dart';

/// Niveles de habilidades de la liga (Victor, 2026-11-27): una lista en orden
/// que arma cada liga (antes eran fijos: básicas y avanzadas). El servidor los
/// manda con getCoach, getHabilidades y getFichaDeportiva; aquí queda la
/// última lista vista para nombrarlos en toda la app.
class NivelCoach {
  const NivelCoach(this.clave, this.nombre);
  final String clave, nombre;

  factory NivelCoach.de(Map m) => NivelCoach('${m['clave']}', '${m['nombre']}');

  /// Cómo se completa (logros por grupo, Victor 2026-11-27): un nivel y cada
  /// uno de sus grupos se completan al lograr todas sus habilidades.
  String get textoRegla => 'Cada grupo y el nivel se completan al lograr todas sus habilidades.';
}

class NivelesCoach {
  static const _porDefecto = [NivelCoach('basica', 'Habilidades básicas'), NivelCoach('avanzada', 'Habilidades avanzadas')];

  /// La lista se guarda por liga/sesión (Victor, 2026-12-16): al cambiar de
  /// liga cambia la clave y no se mezclan los niveles de una con los de otra.
  static final Map<String, List<NivelCoach>> _porClave = {};
  static List<NivelCoach> _lista = _porDefecto;
  static String? _clave;

  static String claveDe(Sesion s) => '${s.api.token ?? ''}|${s.nombre ?? ''}';

  /// Usa la lista ya guardada de esta sesión, sin esperar a otra consulta
  /// (Victor, 2026-12-16).
  static void activar(Sesion s) {
    final k = claveDe(s);
    if (_clave == k) return;
    _clave = k;
    _lista = _porClave[k] ?? _porDefecto;
  }

  static void actualizar(Object? l, Sesion s) {
    final k = claveDe(s);
    _clave = k;
    final nueva = [
      for (final x in (l is List ? l : const []))
        if (x is Map) NivelCoach.de(x),
    ];
    if (nueva.isEmpty) {
      _lista = _porClave[k] ?? _porDefecto;
      return;
    }
    _porClave[k] = nueva;
    _lista = nueva;
  }

  static List<NivelCoach> get lista => _lista;

  static set lista(List<NivelCoach> l) {
    _lista = l;
    final k = _clave;
    if (k != null) _porClave[k] = l;
  }

  static String get primero => lista.isEmpty ? 'basica' : lista.first.clave;

  static String nombre(String clave) => lista.where((n) => n.clave == clave).firstOrNull?.nombre ?? clave;
}

/// Nivel de una persona → nombre: 'sin' y las claves de los niveles (las
/// claves viejas 'basicas' y 'avanzadas' también).
Map<String, String> get nivelesCoach => {
  'sin': 'Aprendiendo lo básico',
  for (final n in NivelesCoach.lista) n.clave: n.nombre,
  if (NivelesCoach.lista.any((n) => n.clave == 'basica')) 'basicas': NivelesCoach.nombre('basica'),
  if (NivelesCoach.lista.any((n) => n.clave == 'avanzada')) 'avanzadas': NivelesCoach.nombre('avanzada'),
};

/// Para elegir: sin las claves viejas repetidas.
Map<String, String> get nivelesCoachElegibles => {'sin': 'Aprendiendo lo básico', for (final n in NivelesCoach.lista) n.clave: n.nombre};
