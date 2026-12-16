import 'dart:io';

import 'package:coach/core/iconos_marca.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/sesion/boton_google.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Botón de Google igual en todas partes (Victor, 2026-12-16): rojo de marca,
/// con la G de Google, en inicio de sesión y en crear liga; en la web se ve
/// igual porque el botón oficial de Google va invisible encima.
void main() {
  Widget app(BotonGoogle boton) => MaterialApp(
    theme: construirTema(Brightness.light),
    home: Scaffold(
      body: Center(child: SizedBox(width: 320, child: boton)),
    ),
  );

  testWidgets('es el botón rojo con la G de Google y llama al inicio de sesión', (t) async {
    var tocadas = 0;
    await t.pumpWidget(app(BotonGoogle(alTocar: () => tocadas++)));
    await t.pumpAndSettle();

    expect(find.text('Continuar con Google'), findsOneWidget);
    expect(find.byIcon(IconosMarca.google), findsOneWidget);
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await t.tap(find.text('Continuar con Google'));
    expect(tocadas, 1);
  });

  testWidgets('mientras carga muestra el indicador y no deja tocar', (t) async {
    var tocadas = 0;
    await t.pumpWidget(app(BotonGoogle(alTocar: () => tocadas++, cargando: true)));
    await t.pump(const Duration(milliseconds: 300));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await t.tap(find.byType(BotonGoogle), warnIfMissed: false);
    expect(tocadas, 0);
  });

  test('inicio de sesión y crear liga usan el mismo botón', () {
    for (final ruta in ['lib/sesion/login_screen.dart', 'lib/liga/crear_liga_screen.dart']) {
      final codigo = File(ruta).readAsStringSync();
      expect(codigo, contains('BotonGoogle('), reason: ruta);
      expect(codigo, isNot(contains('account_circle_rounded')), reason: ruta);
      expect(codigo, isNot(contains('botonGoogleWeb')), reason: ruta);
    }
  });
}
