import 'package:coach/core/api.dart';
import 'package:coach/core/asistente.dart';
import 'package:coach/core/datos_pendientes.dart';
import 'package:coach/core/navegacion.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Recordatorio «Completa tu perfil» (Victor, 2026-12-13): tampoco aparece
/// encima de un asistente abierto dentro de la pestaña que se ve; espera a
/// que la persona vuelva al inicio de la pestaña.
void main() {
  testWidgets('no aparece encima de un asistente abierto en la pestaña', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sesion = Sesion(Api()..token = 'prueba')
      ..nombre = 'victor'
      ..datos = const {'telefono': '0999999999'};

    // Como `InicioShell`: la pestaña que se ve tiene su propio navegador.
    final navPestana = GlobalKey<NavigatorState>();
    late BuildContext inicio;
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: Scaffold(
          body: Builder(
            builder: (c) {
              inicio = c;
              return Navigator(
                key: navPestana,
                onGenerateRoute: (_) => MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: Center(child: Text('Inicio de la pestaña'))),
                ),
              );
            },
          ),
        ),
      ),
    );
    Navegacion.navPestana = navPestana;
    addTearDown(() => Navegacion.navPestana = null);

    // Un asistente abierto dentro de la pestaña, como «Nuevo evento».
    navPestana.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => Asistente(
          titulo: 'Nuevo evento',
          indice: 0,
          total: 2,
          tituloPaso: 'Lugar',
          clavePaso: 'lugar',
          adelante: true,
          alAtras: () {},
          cuerpo: const SizedBox(),
          textoBoton: 'Siguiente',
          alContinuar: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Lugar'), findsOneWidget);

    final claves = <String>[];
    final recordatorio = DatosPendientes.recordarSiCorresponde(inicio, sesion, abrir: claves.add);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Completa tu perfil'), findsNothing);

    // Vuelve al inicio de la pestaña: sale la hoja.
    navPestana.currentState!.maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Lugar'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Completa tu perfil'), findsOneWidget);

    // «Recordarme en 30 días» cierra sin abrir ninguna pantalla.
    Navigator.of(inicio, rootNavigator: true).pop('posponer');
    await tester.pumpAndSettle();
    await recordatorio;
    expect(claves, isEmpty);
  });
}
