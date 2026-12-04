import 'package:coach/coach/selector_personas.dart';
import 'package:coach/liga/buscador_liga.dart';
import 'package:coach/equipo/equipo_modelos.dart';
import 'package:flutter_test/flutter_test.dart';

Integrante _p(
  String u, {
  List<String> roles = const [],
  String? cumple,
  String cat = 'Quindes',
  String tel = '',
  String pre = '',
  bool coach = false,
  bool personal = false,
  String pron = '',
}) => Integrante({
  'username': u,
  'nombreDerby': u[0].toUpperCase() + u.substring(1),
  'rol': cat,
  'roles': roles,
  'cumple': cumple,
  'estado': 'Activx',
  'telefono': tel,
  'prefijo': pre,
  'esCoach': coach,
  'personalLiga': personal,
  'pronombres': pron,
  'ultimaAsistencia': DateTime.now().toIso8601String().substring(0, 10),
});

void main() {
  final hoy = DateTime(2026, 12, 3);
  final gente = [
    _p('lola', roles: ['Jammer'], cumple: '04-15', tel: '0998690423', pron: 'Ella'),
    _p('maru', roles: ['Blocker', 'Pivot'], cumple: '04-02', cat: 'Mirlxs'),
    _p('nina', roles: ['Coach'], coach: true, cumple: '12-10', tel: '998000111', pre: '+51'),
    _p('olga', roles: ['NSO'], personal: true, cumple: '01-20'),
    _p('pau', roles: ['Bench']),
  ];
  const canales = [
    CanalLiga(red: 'whatsapp', nombre: 'Grupo Quindes', url: 'https://chat.whatsapp.com/abc'),
    CanalLiga(red: 'signal', nombre: 'Avisos', url: 'https://signal.group/x'),
    CanalLiga(red: 'instagram', nombre: 'Instagram', url: 'https://instagram.com/liga'),
    CanalLiga(red: 'correo', nombre: 'Correo de la liga', url: 'mailto:hola@liga.org'),
    CanalLiga(red: 'web', nombre: 'Sitio web', url: 'https://liga.org'),
  ];
  ResultadosLiga b(String q, {bool finanzas = false, bool pivot = false}) => BuscadorLiga.buscar(
    q,
    gente,
    canales: canales,
    permisos: PermisosBuscador(finanzas: finanzas, pivot: pivot),
    yo: 'pau',
    hoy: hoy,
  );
  List<String> nombres(List l) => [for (final r in l) r.persona.username as String];

  test('Mes: cumpleaños de ese mes, del más próximo al más lejano', () {
    final r = b('Abril');
    expect(nombres(r.cumpleanos), ['maru', 'lola']);
    expect(r.personas, isEmpty);
    expect(r.resumen, '2 cumpleaños en abril');
  });

  test('«cumpleaños» y «cumple»: todos, por el próximo', () {
    expect(nombres(b('cumpleaños').cumpleanos), ['nina', 'olga', 'maru', 'lola']);
    expect(nombres(b('cumple').cumpleanos), ['nina', 'olga', 'maru', 'lola']);
  });

  test('Fecha exacta y pronombres siguen funcionando', () {
    expect(nombres(b('15 de abril').cumpleanos), ['lola']);
    expect(nombres(b('ella').personas), ['lola']);
  });

  test('Roles, equipo técnico y personal de liga', () {
    expect(nombres(b('jammer').personas), ['lola']);
    expect(nombres(b('Blockers').personas), ['maru']);
    expect(nombres(b('pivot').personas), ['maru']);
    expect(nombres(b('coach').personas), ['nina']);
    expect(nombres(b('NSO').personas), ['olga']);
    expect(nombres(b('bench').personas), ['pau']);
    expect(nombres(b('equipo técnico').personas), ['nina', 'pau']);
    expect(b('equipo tecnico').resumen, '2 personas en el equipo técnico');
    expect(nombres(b('personal de liga').personas), ['olga']);
    expect(nombres(b('personal de la liga').personas), ['olga']);
  });

  test('«pivots»: personas con el rol y el acceso (toda la liga ve quiénes son Pivots)', () {
    expect(b('pivots').accesos, contains(AccesoLiga.pivots));
    expect(b('pivots', pivot: true).accesos, contains(AccesoLiga.pivots));
  });

  test('WhatsApp: personas con teléfono (sin una misma) y grupos de WhatsApp', () {
    final r = b('whatsapp');
    expect(r.conWhatsapp, isTrue);
    expect(nombres(r.personas), ['lola', 'nina']);
    expect(r.canales.map((c) => c.nombre), ['Grupo Quindes']);
    expect(nombres(b('whatsapp jammer').personas), ['lola']);
    expect(BuscadorLiga.whatsapp(gente[0]), 'https://wa.me/593998690423');
    expect(BuscadorLiga.whatsapp(gente[2]), 'https://wa.me/51998000111');
    expect(BuscadorLiga.whatsapp(gente[1]), isNull);
  });

  test('Grupos y canales', () {
    final g = b('grupo whatsapp');
    expect(g.personas, isEmpty);
    expect(g.canales.map((c) => c.red), ['whatsapp']);
    expect(b('grupos').canales.length, canales.length);
    expect(b('signal').canales.single.red, 'signal');
    expect(b('telegram').canales, isEmpty);
    expect(b('email').canales.single.red, 'correo');
    expect(b('correo').canales.single.red, 'correo');
    expect(b('Instagram').canales.single.red, 'instagram');
    expect(b('sitio web').canales.single.red, 'web');
    expect(b('web').canales.single.red, 'web');
    expect(b('quindes').canales.single.nombre, 'Grupo Quindes');
  });

  test('Accesos: Comunidad, Inventario y equipamiento', () {
    expect(b('comunidad').accesos.first, AccesoLiga.comunicacion);
    expect(b('comunidad').canales.length, canales.length);
    expect(b('talla').accesos.first, AccesoLiga.tuEquipamiento);
    expect(b('patines').accesos, containsAll([AccesoLiga.inventario, AccesoLiga.tuEquipamiento]));
    expect(b('cambiar equipamiento').accesos.first, AccesoLiga.tuEquipamiento);
    expect(b('equipamiento de emergencia').accesos.first, AccesoLiga.emergencia);
    expect(b('inventario').accesos.first, AccesoLiga.inventario);
    expect(b('INVEN').accesos.first, AccesoLiga.inventario);
  });

  test('Finanzas solo con acceso; «pagos» lleva a Mis pagos a todo el mundo', () {
    expect(b('finanzas').accesos, isEmpty);
    expect(b('finanzas', finanzas: true).accesos, [AccesoLiga.finanzas]);
    expect(b('cuota').accesos, contains(AccesoLiga.misPagos));
    expect(b('cuota').accesos, isNot(contains(AccesoLiga.finanzas)));
    expect(b('pagos', finanzas: true).accesos, containsAll([AccesoLiga.finanzas, AccesoLiga.misPagos]));
  });

  test('Otras secciones', () {
    expect(b('tareas').accesos.first, AccesoLiga.tareas);
    expect(b('cursos').accesos.first, AccesoLiga.cursos);
    expect(b('reglamento').accesos.first, AccesoLiga.reglamento);
    expect(b('ajustes').accesos, [AccesoLiga.ajustes]);
    expect(b('ajustes', pivot: true).accesos, containsAll([AccesoLiga.ajustes, AccesoLiga.ajustesLiga]));
    expect(b('archivadas').accesos, isEmpty);
  });

  test('Nombres, sin tildes y parciales; vacío sin resultados', () {
    expect(nombres(b('LOL').personas), ['lola']);
    expect(b('zzzz').vacio, isTrue);
    expect(b('  ').vacio, isTrue);
  });

  test('Selector de personas de una prueba: busca sin tildes y omite a quien ya está', () {
    final l = [
      {'username': 'ana', 'nombre': 'Ánima'},
      {'username': 'bea', 'nombre': 'Bea Animal'},
      {'username': 'cami', 'nombre': 'Cami'},
    ];
    expect(filtrarPersonas(l, 'ANI', {}).map((x) => x['username']), ['ana', 'bea']);
    expect(filtrarPersonas(l, 'ani', {'ana'}).map((x) => x['username']), ['bea']);
    expect(filtrarPersonas(l, '', {}), isEmpty);
  });
}
