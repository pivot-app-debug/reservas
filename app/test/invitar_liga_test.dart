import 'package:coach/coach/coach_screen.dart' show NombrarCoachScreen;
import 'package:coach/core/api.dart';
import 'package:coach/core/tabs_flotantes.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/equipo/equipo_repo.dart';
import 'package:coach/equipo/equipo_screen.dart';
import 'package:coach/pivots/categorias_screen.dart' show NuevoEquipoScreen, PersonalLigaScreen;
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Invitar desde Liga (Victor, 2026-12-17): el FAB de la hoja del selector
/// ofrece "Invitar a <equipo>" (o al grupo que se está mirando) y "Crear un
/// equipo". Ya no hay pills de Invitar en el desplegable ni arriba de la lista.
const _canalShare = MethodChannel('dev.fluttercommunity.plus/share');

List<Map<String, dynamic>> _tiers() => [
  {'id': 'q', 'nombre': 'Quindes', 'logo': '', 'codigo_invitacion': 'codq', 'es_default': true, 'orden': 1, 'requisitos': <String, dynamic>{}},
  {'id': 'm', 'nombre': 'Mirlxs', 'logo': '', 'codigo_invitacion': 'codm', 'es_default': false, 'orden': 2, 'requisitos': <String, dynamic>{}},
];

List<Map<String, dynamic>> _personas() => [
  {
    'username': 'ana',
    'nombreDerby': 'Ana',
    'rol': 'Quindes',
    'roles': ['Blocker'],
    'estado': 'Activx',
    'ultimaAsistencia': DateTime.now().toIso8601String().substring(0, 10),
  },
];

class _ApiLiga extends Api {
  _ApiLiga({this.codigoPersonal = 'per123'});
  final String codigoPersonal;
  final llamadasGet = <String>[];
  final llamadasPost = <String>[];

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    llamadasGet.add(action);
    switch (action) {
      case 'getEquipo':
        return {'exito': true, 'personas': _personas()};
      case 'getTiers':
        return {'exito': true, 'tiers': _tiers(), 'listasEntrenar': const []};
      case 'getEquipoPublico':
        return {
          'exito': true,
          'tiers': [
            for (final t in _tiers()) {...t}..remove('codigo_invitacion'),
          ],
        };
      case 'getRolesEquipo':
        return {
          'exito': true,
          'roles': ['Blocker'],
          'enUso': const <String, int>{},
        };
      default:
        return {'exito': true};
    }
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    llamadasPost.add(action);
    if (action == 'adminPersonalLiga') return {'exito': true, 'codigo': codigoPersonal};
    if (action == 'adminCoaches') return {'exito': true, 'coaches': const []};
    return {'exito': true};
  }

  @override
  Future<List<dynamic>> getLista(String action, [Map<String, Object?> params = const {}]) async => const [];

  @override
  Future<List<dynamic>> restGet(String ruta) async => const [];
}

Sesion _sesion(_ApiLiga api, {required bool pivot, required String token, String nombre = 'ana'}) {
  final s = Sesion(api)
    ..nombre = nombre
    ..datos = {'personalLiga': false};
  if (pivot) {
    s
      ..esAdmin = true
      ..adminToken = token;
  }
  return s;
}

Future<void> _abrir(WidgetTester t, {required bool pivot, required String token, String nombre = 'ana'}) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = const Size(420, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final s = _sesion(_ApiLiga(), pivot: pivot, token: token, nombre: nombre);
  await t.pumpWidget(
    MaterialApp(
      theme: construirTema(Brightness.light),
      home: EquipoScreen(repo: EquipoRepo.de(s)),
    ),
  );
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
  await t.pumpAndSettle();
}

Future<void> _abrirHoja(WidgetTester t, String equipo) async {
  await t.tap(find.descendant(of: find.byType(TabsFlotantes), matching: find.text(equipo)));
  await t.pumpAndSettle();
}

/// Elige una vista en la hoja del selector.
Future<void> _elegirVista(WidgetTester t, String actual, String nueva) async {
  await _abrirHoja(t, actual);
  await t.tap(find.text(nueva));
  await t.pumpAndSettle();
}

/// Abre el menú del FAB ("Invitar a …" y "Crear un equipo").
Future<void> _abrirFab(WidgetTester t) async {
  await t.tap(find.byTooltip('Invitar o crear'));
  await t.pumpAndSettle();
}

/// Deja correr el recordatorio del perfil de la liga y cierra la pantalla para
/// que no queden temporizadores pendientes al terminar el test.
Future<void> _cerrar(WidgetTester t) async {
  await t.pump(const Duration(seconds: 3));
  await t.pumpWidget(const SizedBox());
  await t.pump();
}

List<String> _capturarCompartir() {
  final enviados = <String>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_canalShare, (llamada) async {
    if (llamada.method == 'share') {
      final args = llamada.arguments;
      if (args is Map) enviados.add('${args['text'] ?? ''}');
    }
    return null;
  });
  addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_canalShare, null));
  return enviados;
}

void main() {
  testWidgets('Un solo FAB ofrece Invitar al equipo que se está mirando y Crear un equipo', (t) async {
    await _abrir(t, pivot: true, token: 'tok-fab-1');
    expect(find.byType(FloatingActionButton), findsOneWidget);
    await _abrirFab(t);
    expect(find.text('Invitar a Quindes'), findsOneWidget);
    expect(find.text('Crear un equipo'), findsOneWidget);
    await _cerrar(t);
  });

  testWidgets('Invitar a Quindes ofrece registro rápido o completo y comparte el elegido', (t) async {
    final enviados = _capturarCompartir();
    await _abrir(t, pivot: true, token: 'tok-equipo-1');
    await _abrirFab(t);
    await t.tap(find.text('Invitar a Quindes'));
    await t.pumpAndSettle();
    expect(find.text('Registro rápido'), findsOneWidget);
    expect(find.text('Registro completo'), findsOneWidget);
    await t.tap(find.byTooltip('Compartir').last);
    await t.pumpAndSettle();
    expect(enviados, ['Únete a Quindes en Pivot: https://pivot-d65f4.web.app/inscripcion/?equipo=codq']);
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    await _cerrar(t);
  });

  testWidgets('El desplegable ya no tiene pills de Invitar y la vista del equipo tampoco', (t) async {
    await _abrir(t, pivot: true, token: 'tok-sinpills-1');
    expect(find.text('Invitar'), findsNothing);
    await _abrirHoja(t, 'Quindes');
    expect(find.text('Invitar'), findsNothing);
    await _cerrar(t);
  });

  testWidgets('Invitar a Equipo técnico abre directo a quién sumar', (t) async {
    await _abrir(t, pivot: true, token: 'tok-coach-1');
    await _elegirVista(t, 'Quindes', 'Equipo técnico');
    // Vista vacía: el FAB ya está expandido y dice a quién invita (Victor, 18-12-2026).
    expect(find.text('Invitar a Equipo técnico'), findsOneWidget);
    await t.tap(find.text('Invitar a Equipo técnico'));
    await t.pumpAndSettle();
    // Directo a elegir a quién sumar (Victor, 18-12-2026).
    expect(find.byType(NombrarCoachScreen), findsOneWidget);
    await _cerrar(t);
  });

  testWidgets('Invitar a Personal de liga ofrece alguien de la liga o de afuera', (t) async {
    await _abrir(t, pivot: true, token: 'tok-personal-1');
    await _elegirVista(t, 'Quindes', 'Personal de liga');
    expect(find.text('Invitar a Personal de liga'), findsOneWidget);
    await t.tap(find.text('Invitar a Personal de liga'));
    await t.pumpAndSettle();
    // Una hoja: alguien de la liga o de afuera (Victor, 18-12-2026).
    expect(find.text('Alguien de la liga'), findsOneWidget);
    expect(find.text('Alguien de afuera'), findsOneWidget);
    await t.tapAt(const Offset(10, 10));
    await t.pumpAndSettle();
    await _cerrar(t);
  });

  testWidgets('En Pivots el FAB ofrece Nombrar Pivot y Crear un equipo', (t) async {
    await _abrir(t, pivot: true, token: 'tok-pivots-1');
    await _elegirVista(t, 'Quindes', 'Pivots');
    await _abrirFab(t);
    expect(find.text('Nombrar Pivot'), findsOneWidget);
    expect(find.text('Crear un equipo'), findsOneWidget);
    await t.tap(find.text('Crear un equipo'));
    await t.pumpAndSettle();
    expect(find.byType(NuevoEquipoScreen), findsOneWidget);
    await _cerrar(t);
  });

  testWidgets('Quien no es Pivot no tiene FAB ni Invitar', (t) async {
    await _abrir(t, pivot: false, token: 'tok-nopivot-1');
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Invitar'), findsNothing);
    await _cerrar(t);
  });

  test('El repo pide getTiers para Pivots y arma el enlace del equipo', () async {
    final api = _ApiLiga();
    final s = _sesion(api, pivot: true, token: 'tok-repo-1');
    final repo = EquipoRepo.de(s);
    await repo.cargarEquipos();
    expect(api.llamadasGet, contains('getEquipoPublico'));

    await repo.cargarCodigosInvitacion();
    expect(api.llamadasGet, contains('getTiers'));
    expect(repo.enlaceInvitacionEquipo('Quindes'), 'https://pivot-d65f4.web.app/inscripcion/?equipo=codq');
    expect(repo.enlaceInvitacionEquipo('No existe'), isNull);
  });

  test('El repo reutiliza los códigos y los vuelve a pedir si se fuerza', () async {
    final api = _ApiLiga();
    final s = _sesion(api, pivot: true, token: 'tok-repo-3');
    final repo = EquipoRepo.de(s);
    await repo.cargarCodigosInvitacion();
    await repo.cargarCodigosInvitacion();
    expect(api.llamadasGet.where((a) => a == 'getTiers'), hasLength(1));

    await repo.cargarCodigosInvitacion(forzar: true);
    expect(api.llamadasGet.where((a) => a == 'getTiers'), hasLength(2));
  });

  test('El repo no pide getTiers para quien no es Pivot y no da enlace', () async {
    final api = _ApiLiga();
    final s = _sesion(api, pivot: false, token: 'tok-repo-2');
    final repo = EquipoRepo.de(s);
    await repo.cargarEquipos();
    await repo.cargarCodigosInvitacion();

    expect(api.llamadasGet, contains('getEquipoPublico'));
    expect(api.llamadasGet, isNot(contains('getTiers')));
    expect(repo.enlaceInvitacionEquipo('Quindes'), isNull);
  });

  test('El enlace de Personal de liga sale de adminPersonalLiga y se reutiliza', () async {
    final api = _ApiLiga(codigoPersonal: 'per456');
    final s = _sesion(api, pivot: true, token: 'tok-personal-unit-1');

    expect(await PersonalLigaScreen.enlaceDeInvitacion(s), 'https://pivot-d65f4.web.app/inscripcion/?personal=per456');
    expect(await PersonalLigaScreen.enlaceDeInvitacion(s), 'https://pivot-d65f4.web.app/inscripcion/?personal=per456');
    expect(api.llamadasPost.where((a) => a == 'adminPersonalLiga'), hasLength(1));
  });
}
