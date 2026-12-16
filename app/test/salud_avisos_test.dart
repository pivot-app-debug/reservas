import 'package:coach/ajustes/salud_screen.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/banner_ayuda.dart';
import 'package:coach/core/config_liga.dart';
import 'package:coach/core/encabezado_seccion.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/pivots/avisos_screen.dart';
import 'package:coach/pivots/salud_liga_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Salud, seguros y avisos (Victor, 2026-12-15).
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TarjetasOcultas.instancia.reiniciar();
  });

  tearDown(TarjetasOcultas.instancia.reiniciar);

  testWidgets('Salud y seguros sin nada configurado muestra las dos cards vacías', (t) async {
    _pantallaGrande(t);
    final s = Sesion(_ApiFalsa({'atencionMedica': [], 'segurosPrivados': []}))..adminToken = 'x';
    final c = ConfigLiga.de(s);
    await c.cargar();

    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: SaludLigaScreen(config: c),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Salud pública'), findsOneWidget);
    expect(find.text('Obra social pública, seguridad social o ministerio de salud pública'), findsOneWidget);
    expect(find.text('Seguros privados'), findsOneWidget);
    expect(find.text('Prestadoras de servicios de salud que no sean de instituciones públicas'), findsOneWidget);
    expect(find.text('Todavía no hay'), findsNWidgets(2));
    expect(find.text('Agregar'), findsNWidgets(2));
    expect(find.byType(TarjetaCrear), findsNothing);
    expect(find.text('SISTEMAS DE ATENCIÓN'), findsNothing);
    expect(find.text('SEGUROS PRIVADOS'), findsNothing);
    // El aviso de que quitar una opción no cambia lo elegido vive en la
    // tarjeta informativa, no como párrafo suelto al final (Victor, 2026-12-16).
    expect(find.text('Quitar una opción no cambia lo que ya eligió cada persona.'), findsNothing);
    await t.tap(find.text('¿Para qué sirven la salud y los seguros?'));
    await t.pumpAndSettle();
    expect(find.text('Quitar una opción no cambia lo que ya eligió cada persona.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('Una liga sin salud pública guardada arranca sin sistemas', () async {
    final s = Sesion(_ApiFalsa({}))..adminToken = 'x';
    final c = ConfigLiga.de(s);
    await c.cargar();
    // Ya no se agregan sistemas por defecto: cada Pivot carga los suyos
    // (Victor, 2026-12-16).
    expect(c.atencionMedica, isEmpty);
  });

  testWidgets('Salud y seguros muestra la salud pública sin la marca fija de Seguro Privado', (t) async {
    _pantallaGrande(t);
    final s = Sesion(
      _ApiFalsa({
        'atencionMedica': ['MSP (Ministerio de Salud Pública)', 'Seguro Privado'],
        'segurosPrivados': [],
      }),
    )..adminToken = 'x';
    final c = ConfigLiga.de(s);
    await c.cargar();

    // La marca vieja sigue guardada en la liga, pero no es una opción de
    // salud pública (Victor, 2026-12-16).
    expect(c.atencionMedica, ['MSP (Ministerio de Salud Pública)']);

    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: SaludLigaScreen(config: c),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Salud pública'), findsOneWidget);
    expect(find.text('MSP (Ministerio de Salud Pública)'), findsOneWidget);
    expect(find.text('Seguro Privado'), findsNothing);
    expect(find.text('Seguro privado'), findsNothing);
    expect(find.byTooltip('Editar'), findsOneWidget);
    expect(find.byTooltip('Quitar'), findsOneWidget);
    expect(find.text('Todavía no hay'), findsOneWidget);
    expect(find.text('Agregar'), findsNWidgets(2));
    expect(find.text('SISTEMAS DE ATENCIÓN'), findsNothing);
    expect(find.text('SEGUROS PRIVADOS'), findsNothing);

    // Quitar la fila la saca de la liga (Victor, 2026-12-16).
    await t.tap(find.byTooltip('Quitar'));
    await t.pumpAndSettle();
    expect(find.text('MSP (Ministerio de Salud Pública)'), findsNothing);
    expect(find.text('Todavía no hay'), findsNWidgets(2));
    expect(t.takeException(), isNull);
  });

  testWidgets('Dónde te atiendes muestra Seguro privado aparte y después la lista de aseguradoras', (t) async {
    _pantallaGrande(t);
    final api = _ApiFalsa({
      'atencionMedica': ['MSP (Ministerio de Salud Pública)'],
      'segurosPrivados': ['Saludsa'],
    });
    final s = Sesion(api)
      ..adminToken = 'x'
      ..datos = {'atencionMedica': 'MSP (Ministerio de Salud Pública)'};
    final c = ConfigLiga.de(s);
    await c.cargar();

    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: SaludEmergenciaScreen(sesion: s),
      ),
    );
    await t.pumpAndSettle();

    await t.tap(find.text('Atención'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'MSP (Ministerio de Salud Pública)'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Seguro privado'), findsOneWidget);
    expect(find.text('Saludsa'), findsNothing);

    // Al elegirlo, se abre la lista de aseguradoras (Victor, 2026-12-16).
    await t.tap(find.widgetWithText(ChoiceChip, 'Seguro privado'));
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(s.datos['atencionMedica'], 'Seguro Privado');
    expect(find.text('Saludsa'), findsOneWidget);
    await t.tap(find.text('Saludsa'));
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(s.datos['seguro'], 'Saludsa');
    expect(t.takeException(), isNull);
  });

  testWidgets('Dónde te atiendes sin aseguradoras no muestra Seguro privado y conserva la elección vieja', (t) async {
    _pantallaGrande(t);
    final api = _ApiFalsa({
      'atencionMedica': ['MSP (Ministerio de Salud Pública)'],
      'segurosPrivados': [],
    });
    final s = Sesion(api)
      ..adminToken = 'x'
      ..datos = {'atencionMedica': 'Seguro Privado', 'seguro': 'Saludsa'};
    final c = ConfigLiga.de(s);
    await c.cargar();

    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: SaludEmergenciaScreen(sesion: s),
      ),
    );
    await t.pumpAndSettle();

    await t.tap(find.text('Atención'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'MSP (Ministerio de Salud Pública)'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Seguro privado'), findsNothing);

    // Guardar sin elegir no borra lo que la persona ya había elegido ni abre
    // una lista de aseguradoras que la liga no tiene (Victor, 2026-12-16).
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    expect(s.datos['atencionMedica'], 'Seguro Privado');
    expect(find.text('Otro (opcional)'), findsNothing);
    expect(api.llamadas.where((x) => x == 'actualizarDatosPersona'), isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('La ficha de emergencia no muestra seguros si la liga no configuró salud ni seguros', (t) async {
    _pantallaGrande(t);
    final s = Sesion(_ApiFalsa({'atencionMedica': [], 'segurosPrivados': []}))
      ..adminToken = 'x'
      ..datos = {'atencionMedica': 'Seguro Privado', 'seguro': 'Saludsa', 'seguroContacto': '0991234567'};
    final c = ConfigLiga.de(s);
    await c.cargar();

    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: SaludEmergenciaScreen(sesion: s),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Seguro privado'), findsNothing);
    expect(find.text('Contacto del seguro'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('La ficha de emergencia muestra seguros si la liga los configuró', (t) async {
    _pantallaGrande(t);
    final s =
        Sesion(
            _ApiFalsa({
              'atencionMedica': ['MSP (Ministerio de Salud Pública)', 'Seguro Privado'],
              'segurosPrivados': ['Saludsa'],
            }),
          )
          ..adminToken = 'x'
          ..datos = {'atencionMedica': 'Seguro Privado', 'seguro': 'Saludsa', 'seguroContacto': '0991234567'};
    final c = ConfigLiga.de(s);
    await c.cargar();

    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: SaludEmergenciaScreen(sesion: s),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Seguro privado'), findsOneWidget);
    expect(find.text('Contacto del seguro'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Avisos al equipo: la explicación va en BannerAyuda con clave', (t) async {
    _pantallaGrande(t);
    final s = Sesion(_ApiFalsa({'atencionMedica': [], 'segurosPrivados': []}))..adminToken = 'x';

    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: AvisosScreen(sesion: s),
      ),
    );
    await t.pumpAndSettle();

    final banner = t.widget<BannerAyuda>(find.byType(BannerAyuda));
    expect(banner.clave, 'ayuda_avisos_equipo');
    expect(find.text('Un mensaje para todo el equipo o para algunas personas, ahora o a una hora elegida. Llega por la app y por la web.'), findsNothing);

    await t.tap(find.text('¿Cómo funcionan los avisos?'));
    await t.pumpAndSettle();
    expect(find.text('Un mensaje para todo el equipo o para algunas personas, ahora o a una hora elegida. Llega por la app y por la web.'), findsOneWidget);
    expect(find.text('Los enviados se borran solos a los 30 días.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}

void _pantallaGrande(WidgetTester t) {
  t.view.physicalSize = const Size(700 * 3, 1200 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

class _ApiFalsa extends Api {
  _ApiFalsa(this.reglas);
  final Map<String, Object?> reglas;
  final llamadas = <String>[];

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    if (action == 'getConfigLiga') return {'exito': true, 'reglas': reglas};
    return {'exito': true};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    llamadas.add(action);
    if (action == 'adminAvisosProgramados') return {'exito': true, 'programados': [], 'enviados': []};
    if (action == 'adminReglasLiga') return {'exito': true, 'reglas': reglas};
    return {'exito': true};
  }
}
