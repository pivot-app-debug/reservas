import 'package:coach/core/api.dart';
import 'package:coach/core/banner_ayuda.dart';
import 'package:coach/core/config_liga.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/equipo/comunidad_screen.dart';
import 'package:coach/pivots/bandeja_repo.dart';
import 'package:coach/pivots/bandeja_screen.dart';
import 'package:coach/pivots/salud_liga_screen.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Explicaciones nuevas de Salud y seguros, Comunidad y la X de
/// «Te recomendamos» en Novedades (Victor, 2026-12-16).
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    TarjetasOcultas.instancia.reiniciar();
  });

  tearDown(() {
    TarjetasOcultas.instancia.api = null;
    TarjetasOcultas.instancia.reiniciar();
  });

  testWidgets('Salud y seguros: la tarjeta informativa explica qué es y quién ve la ficha', (t) async {
    _pantallaGrande(t);
    final api = _ApiFalsa({
      'atencionMedica': ['MSP (Ministerio de Salud Pública)', 'Seguro Privado'],
      'segurosPrivados': ['Saludsa'],
    });
    final s = Sesion(api)..adminToken = 'x';
    final c = ConfigLiga.de(s);
    await c.cargar();

    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: SaludLigaScreen(config: c),
      ),
    );
    await t.pumpAndSettle();

    final banner = t.widget<BannerAyuda>(find.byType(BannerAyuda));
    expect(banner.clave, 'ayuda.salud_liga');
    expect(find.text('¿Para qué sirven la salud y los seguros?'), findsOneWidget);
    // La ficha de emergencia, el botón y quién ve los datos se explican al abrirla (Victor, 2026-12-16).
    await t.tap(find.text('¿Para qué sirven la salud y los seguros?'));
    await t.pumpAndSettle();
    expect(find.textContaining('La ficha de emergencia la abren solo los Pivots'), findsOneWidget);
    expect(find.textContaining('cambiar el país no las cambia solo'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Comunidad: la tarjeta informativa explica el canal y quién ve las comunidades', (t) async {
    _pantallaGrande(t);
    final s = Sesion(_ApiFalsa({}))..nombre = 'ana';
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: ComunidadScreen(repo: ComunidadRepo.de(s)),
      ),
    );
    await t.pumpAndSettle();

    final banner = t.widget<BannerAyuda>(find.byType(BannerAyuda));
    expect(banner.clave, 'ayuda.comunidad');
    expect(find.text('¿Qué hay en Comunidad?'), findsOneWidget);
    await t.tap(find.text('¿Qué hay en Comunidad?'));
    await t.pumpAndSettle();
    expect(find.textContaining('Canal de comunicación: es la app con la que se abre'), findsOneWidget);
    expect(find.textContaining('Solo los Pivots pueden agregarlos'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Te recomendamos: la X oculta la recomendación y la guarda en el servidor', (t) async {
    _pantallaGrande(t);
    final api = _ApiFalsa({})..token = 'token-de-prueba';
    TarjetasOcultas.instancia.api = api;
    final s = Sesion(api)..nombre = 'ana';

    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: BandejaPivotsScreen(repo: BandejaRepo.de(s)),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('TE RECOMENDAMOS'), findsOneWidget);
    expect(find.text('Agrega tu foto'), findsOneWidget);
    await t.tap(find.byTooltip('Ocultar recomendación'));
    await t.pumpAndSettle();
    expect(find.text('¿Ocultar esta recomendación?'), findsOneWidget);
    await t.tap(find.text('Ocultar'));
    await t.pumpAndSettle();

    expect(find.text('Agrega tu foto'), findsNothing);
    expect(find.text('TE RECOMENDAMOS'), findsNothing);
    expect(TarjetasOcultas.instancia.oculta('recomendacion.foto'), isTrue);
    // La clave estable de la recomendación se sube al servidor junto con las
    // tarjetas ocultas (acción `tarjetasOcultas`) (Victor, 2026-12-16).
    final subida = api.llamadas.where((c) => c.$1 == 'tarjetasOcultas' && '${c.$2['lista']}'.contains('recomendacion.foto'));
    expect(subida, isNotEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('Te recomendamos: cada tarjeta muestra su tema en una pill', (t) async {
    _pantallaGrande(t);
    final api = _ApiFalsa({})..token = 'token-de-prueba';
    final s = Sesion(api)..nombre = 'ana';

    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: BandejaPivotsScreen(repo: BandejaRepo.de(s)),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('Agrega tu foto'), findsOneWidget);
    // La clave `foto` queda bajo el tema «Tu perfil» (Victor, 2026-12-17).
    expect(find.text('Tu perfil'), findsOneWidget);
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
  final llamadas = <(String, Map<String, Object?>)>[];

  @override
  Future<Map<String, dynamic>> get(String action, [Map<String, Object?> params = const {}]) async {
    if (action == 'getConfigLiga') return {'exito': true, 'reglas': reglas};
    if (action == 'getComunidad') return {'exito': true, 'enlaces': []};
    if (action == 'getMiBandeja') {
      return {
        'exito': true,
        'solicitudes': [],
        'novedades': [],
        'recomendaciones': [
          {'clave': 'foto', 'titulo': 'Agrega tu foto', 'texto': 'Así el equipo te reconoce en las listas.'},
        ],
      };
    }
    return {'exito': true};
  }

  @override
  Future<Map<String, dynamic>> post(String action, [Map<String, Object?> params = const {}, bool sinCola = false]) async {
    llamadas.add((action, Map.of(params)));
    if (action == 'tarjetasOcultas') return {'exito': true, 'lista': []};
    return {'exito': true};
  }
}
