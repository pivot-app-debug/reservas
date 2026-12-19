import 'package:coach/coach/estadisticas_bloque.dart';
import 'package:coach/core/api.dart';
import 'package:coach/equipo/equipo_modelos.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter_test/flutter_test.dart';

/// Prueba de la visibilidad de «La liga» en las estadísticas de Progreso
/// (Victor, 2026-12-09): el modo no se muestra sin permiso y el equipo técnico
/// no ve al personal de liga.

Integrante _p(String u, {bool personal = false, List<String> roles = const []}) => Integrante({
  'username': u,
  'nombreDerby': u,
  'rol': 'Mirlxs',
  'roles': roles,
  'personalLiga': personal,
  'estado': 'Activx',
  'ultimaAsistencia': DateTime.now().toIso8601String().substring(0, 10),
});

Sesion _s({bool pivot = false, bool coach = false, bool personal = false}) {
  final s = Sesion(Api());
  s.nombre = 'yo';
  s.esAdmin = pivot;
  s.coachEstado = coach ? 'aprobado' : null;
  s.datos = {'personalLiga': personal};
  return s;
}

void main() {
  final gente = [
    _p('ana', roles: ['Jammer']),
    _p('bruno', roles: ['Coach']),
    _p('caro', personal: true, roles: ['NSO']),
  ];
  List<String> nombres(Sesion s) => [for (final p in personasDeLaLiga(s, gente)) p.username];

  test('Un jugador sin rol no ve «La liga»', () {
    final s = _s();
    expect(verLaLiga(s), isFalse);
    expect(personasDeLaLiga(s, gente), isEmpty);
  });

  test('Un Pivot ve a todas las personas', () {
    final s = _s(pivot: true);
    expect(verLaLiga(s), isTrue);
    expect(nombres(s), ['ana', 'bruno', 'caro']);
  });

  test('El equipo técnico no ve personal de liga ni a quien no juega', () {
    final s = _s(coach: true);
    // Con la pestaña Personas, la liga se ve ahí y no en Resumen (Victor, 18-12-2026).
    expect(verLaLiga(s), !tienePestanaPersonas(s));
    expect(nombres(s), ['ana', 'bruno']);
  });

  test('El personal de liga ve a todas las personas', () {
    final s = _s(personal: true);
    expect(verLaLiga(s), isTrue);
    expect(nombres(s), ['ana', 'bruno', 'caro']);
  });
}
