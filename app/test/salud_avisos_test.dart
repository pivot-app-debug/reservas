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

  testWidgets('Salud y seguros sin nada configurado muestra una sola TarjetaCrear', (t) async {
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

    expect(find.byType(TarjetaCrear), findsOneWidget);
    expect(find.text('Todavía no hay sistemas de atención ni seguros'), findsOneWidget);
    expect(find.text('Agregar un sistema de atención'), findsOneWidget);
    expect(find.text('SISTEMAS DE ATENCIÓN'), findsNothing);
    expect(find.text('SEGUROS PRIVADOS'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Salud y seguros con algo configurado mantiene sus dos secciones', (t) async {
    _pantallaGrande(t);
    final s = Sesion(
      _ApiFalsa({
        'atencionMedica': ['MSP (Ministerio de Salud Pública)', 'Seguro Privado'],
        'segurosPrivados': [],
      }),
    )..adminToken = 'x';
    final c = ConfigLiga.de(s);
    await c.cargar();

    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: SaludLigaScreen(config: c),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('SISTEMAS DE ATENCIÓN'), findsOneWidget);
    expect(find.text('SEGUROS PRIVADOS'), findsOneWidget);
    expect(find.byType(TarjetaCrear), findsOneWidget);
    expect(find.text('Todavía no hay seguros privados'), findsOneWidget);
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

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    if (action == 'getConfigLiga') return {'exito': true, 'reglas': reglas};
    return {'exito': true};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    if (action == 'adminAvisosProgramados') return {'exito': true, 'programados': [], 'enviados': []};
    if (action == 'adminReglasLiga') return {'exito': true, 'reglas': reglas};
    return {'exito': true};
  }
}
