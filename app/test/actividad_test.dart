import 'package:coach/actividad/actividad_screen.dart';
import 'package:coach/core/api.dart';
import 'package:coach/core/banner_ayuda.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/eventos/eventos_repo.dart';
import 'package:coach/pivots/bandeja_repo.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:coach/tareas/tareas_repo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Novedades: lista única y Fiestas sin crear para quien no es Pivot de fiestas', (t) async {
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(360 * 3, 760 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final s = Sesion(Api());
    final repo = EventosRepo(s);
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: ActividadScreen(eventos: repo, bandeja: BandejaRepo.de(s), tareas: TareasRepo.de(s), verClases: true),
      ),
    );
    await t.pump(const Duration(seconds: 1));
    // Que termine de abrirse la tarjeta informativa antes de medir.
    await t.pumpAndSettle();
    // Título según la pestaña; pestañas con íconos.
    // Novedades: primero los próximos eventos, después las notificaciones.
    // Novedades: una sola lista con pills a Tareas y Pagos (2026-11-26).
    expect(find.text('Novedades'), findsOneWidget);
    // Títulos en mayúsculas desde 2026-12-05.
    expect(find.text('PRÓXIMOS 7 DÍAS'), findsOneWidget);
    expect(find.text('No hay eventos en los próximos 7 días.'), findsOneWidget);
    expect(find.text('Crear un evento'), findsNothing);
    expect(find.text('Pagos'), findsWidgets);
    // La tarjeta informativa queda a 12 px de la sección de abajo (Victor,
    // 2026-12-11: en Novedades quedaba muy lejos). Se mide desde el borde de
    // abajo de la tarjeta (su encabezado, cerrada) hasta el título.
    final tarjeta = t.getRect(find.descendant(of: find.byType(BannerAyuda), matching: find.byType(InkWell)).first);
    final seccion = t.getRect(find.text('PRÓXIMOS 7 DÍAS'));
    expect((seccion.top - tarjeta.bottom).round(), 12);
    expect(s.puedeCrearSocial, isFalse);
    // Un Pivot solo de fiestas no ve las herramientas de Pivot.
    s
      ..esAdmin = true
      ..adminToken = 'x'
      ..areasPivot = ['sociales']
      ..soloSociales = true;
    expect(s.esAdmin, isFalse);
    expect(s.puedeCrearSocial, isTrue);
    expect(t.takeException(), isNull);
  });
}
