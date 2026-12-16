import 'dart:async';

import 'package:coach/ajustes/componentes.dart';
import 'package:coach/ajustes/identidad_screen.dart';
import 'package:coach/ajustes/salud_screen.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/banner_ayuda.dart';
import 'package:coach/core/esqueleto.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/anticipada.dart';
import 'package:coach/eventos/anticipada_screen.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/sesion/sesion.dart';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Mi perfil (Victor, 2026-12-16): la credencial solo aparece completa y los
/// datos se cargan en las filas, la ficha de salud reúne todo dentro de la
/// tarjeta roja, la tarjeta de restricciones no dice que la dieta suma un
/// plato y el aviso de ausencia no ofrece «Asistiré».
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TarjetasOcultas.instancia.reiniciar();
  });

  tearDown(TarjetasOcultas.instancia.reiniciar);

  testWidgets('Documento sin completar: la credencial no se ve y los datos se llenan en las filas', (t) async {
    _pantallaGrande(t);
    final s = Sesion(_ApiFalsa());
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: IdentidadScreen(sesion: s),
      ),
    );
    await t.pumpAndSettle();

    // Sin completar, la credencial decorativa no se ve (Victor, 2026-12-16).
    expect(find.byKey(const ValueKey('credencial')), findsNothing);
    expect(find.text('Documento'), findsNothing);
    expect(find.text('Complétalo abajo.'), findsNothing);
    expect(find.text('Tu documento'), findsNothing);
    // Las filas de identidad y el grupo Dirección con mapa están para llenar
    // (Victor, 2026-12-16).
    expect(find.text('Nombre legal'), findsOneWidget);
    expect(find.text('País de emisión'), findsOneWidget);
    expect(find.text('Dirección'), findsOneWidget);
    expect(find.text('Ubicar en el mapa'), findsOneWidget);
    expect(find.byType(FilaAjuste), findsNWidgets(9));
    expect(find.text('Sin completar'), findsNWidgets(9));

    // Tocar una fila abre la edición del dato en el momento
    // (Victor, 2026-12-16).
    await t.tap(find.text('Nombre legal'));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Documento completo: aparece la credencial y las filas siguen para editar', (t) async {
    _pantallaGrande(t);
    final s = Sesion(_ApiFalsa())
      ..datos = {
        'nombreLegal': 'Ana Pérez',
        'tipoDocumento': 'Cédula',
        'numeroDocumento': '123456',
        'callePrincipal': 'Calle 1',
        'numeracion': '10',
        'calleSecundaria': 'Calle 2',
        'sector': 'Centro',
        'canton': 'Quito',
        'direccionLat': '0.1',
        'direccionLng': '-78.5',
      };
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: IdentidadScreen(sesion: s),
      ),
    );
    await t.pumpAndSettle();

    expect(find.byKey(const ValueKey('credencial')), findsOneWidget);
    expect(find.text('CÉDULA'), findsOneWidget);
    expect(find.text('Tu documento'), findsNothing);
    // Las filas siguen debajo para corregir cualquier dato, con el pin puesto
    // (Victor, 2026-12-16).
    expect(find.byType(FilaAjuste), findsNWidgets(9));
    expect(find.text('Mover el pin'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Salud: la tarjeta de restricciones ya no dice que la dieta suma un plato', (t) async {
    _pantallaGrande(t);
    final s = Sesion(_ApiFalsa())..datos = {'alergias': 'No', 'medicamentos': 'No'};
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: SaludEmergenciaScreen(sesion: s),
      ),
    );
    await t.pumpAndSettle();

    final banner = t.widget<BannerAyuda>(find.byWidgetPredicate((w) => w is BannerAyuda && w.clave == 'ayuda.restricciones'));
    expect(banner.texto, 'En fiestas y reuniones, quien lleva comida ve un aviso con las restricciones de quienes van, sin tu nombre.');
    expect(banner.texto, isNot(contains('Tu dieta suma un plato')));
    // Contactos y antecedentes viven dentro de la ficha roja; fuera solo
    // queda la sección de comida (dos filas: dieta y restricciones)
    // (Victor, 2026-12-16).
    expect(find.text('Tu ficha de emergencia'), findsOneWidget);
    expect(find.text('Contactos de emergencia'), findsOneWidget);
    expect(find.text('Antecedentes'), findsOneWidget);
    expect(find.text('Otros datos de salud'), findsNothing);
    expect(find.text('Agrega tu contacto principal'), findsOneWidget);
    expect(find.text('Agrega un segundo contacto'), findsOneWidget);
    expect(find.byType(FilaAjuste), findsNWidgets(2));
    expect(t.takeException(), isNull);
  });

  testWidgets('Avisar que estarás fuera: el asistente se muestra desde el primer cuadro, sin esqueleto ni Asistencia anticipada', (t) async {
    _pantallaGrande(t);
    final api = _ApiLenta();
    final repo = EventosRepo(Sesion(api)..datos = {'categoria': 'Quindes'});
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: Scaffold(
          body: Builder(
            builder: (c) => Center(
              child: TextButton(
                onPressed: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => AnticipadaScreen(repo: repo, soloAusencias: true))),
                child: const Text('Abrir aviso de ausencia'),
              ),
            ),
          ),
        ),
      ),
    );

    await t.tap(find.text('Abrir aviso de ausencia'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    // Con las reglas todavía cargando, el asistente ya se ve: no aparece el
    // esqueleto ni la lista de Asistencia anticipada (Victor, 2026-12-16).
    expect(find.text('Avisar que estarás fuera'), findsOneWidget);
    expect(find.text('Motivo'), findsOneWidget);
    expect(find.byType(Esqueleto), findsNothing);
    expect(find.text('Asistencia anticipada'), findsNothing);

    api.listo.complete();
    await t.pumpAndSettle();
    expect(find.text('De viaje'), findsOneWidget);
    expect(find.byType(Esqueleto), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Avisar que estarás fuera: abre el asistente en Motivo, sin Asistiré, y cierra a donde se abrió', (t) async {
    _pantallaGrande(t);
    final repo = EventosRepo(Sesion(_ApiFalsa())..datos = {'categoria': 'Quindes'});
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: Scaffold(
          body: Builder(
            builder: (c) => Center(
              child: TextButton(
                onPressed: () => Navigator.of(c).push(MaterialPageRoute(builder: (_) => AnticipadaScreen(repo: repo, soloAusencias: true))),
                child: const Text('Abrir aviso de ausencia'),
              ),
            ),
          ),
        ),
      ),
    );

    await t.tap(find.text('Abrir aviso de ausencia'));
    await t.pumpAndSettle();

    expect(find.text('Avisar que estarás fuera'), findsOneWidget);
    expect(find.text('Motivo'), findsOneWidget);
    expect(find.text('De viaje'), findsOneWidget);
    expect(find.text('Asistiré'), findsNothing);
    expect(find.text('No jugador'), findsNothing);
    // No pasa por la pantalla de Asistencia anticipada.
    expect(find.text('Asistencia anticipada'), findsNothing);

    await t.tap(find.byTooltip('Cerrar'));
    await t.pumpAndSettle();
    expect(find.text('Abrir aviso de ausencia'), findsOneWidget);
    expect(find.text('Motivo'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('Asistencia anticipada normal sigue ofreciendo Asistiré', (t) async {
    _pantallaGrande(t);
    final repo = EventosRepo(Sesion(_ApiFalsa())..datos = {'categoria': 'Quindes'});
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: AnticipadaAsistente(
          repo: repo,
          cuota: Cuota(datos: const {'categoria': 'Quindes'}, esAdmin: false, nombre: 'X', reservas: const [], excepciones: const []),
          reglas: const [],
        ),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Asistiré'), findsOneWidget);
    expect(find.text('No asistiré'), findsOneWidget);
    expect(find.text('No jugador'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}

void _pantallaGrande(WidgetTester t) {
  t.view.physicalSize = const Size(700 * 3, 1800 * 3);
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

class _ApiLenta extends _ApiFalsa {
  final listo = Completer<void>();

  @override
  Future<List<dynamic>> restGet(String ruta) async {
    await listo.future;
    return super.restGet(ruta);
  }
}

class _ApiFalsa extends Api {
  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    switch (action) {
      case 'getConfigEquipo':
        return {'exito': true, 'paisEquipo': 'EC'};
      case 'getConfigLiga':
        return {'exito': true, 'reglas': <String, dynamic>{}};
      case 'getMiCuotaMeses':
        return {'exito': true, 'meses': <String, dynamic>{}, 'pagosManuales': <dynamic>[]};
      case 'listarExcepcionesCuota':
        return {'exito': true, 'excepciones': <dynamic>[]};
    }
    return {'exito': true};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async => {'exito': true};

  @override
  Future<List<dynamic>> getLista(String action, [Map<String, Object?> params = const {}]) async => [];

  @override
  Future<List<dynamic>> restGet(String ruta) async => [];
}
