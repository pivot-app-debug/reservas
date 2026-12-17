import 'package:coach/ajustes/componentes.dart' show abrirFormulario;
import 'package:coach/core/api.dart';
import 'package:coach/core/datos_pendientes.dart';
import 'package:coach/core/tema.dart';
import 'package:coach/sesion/sesion.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Recordatorio «Completa tu perfil» (Victor, 2026-12-13): no aparece encima
/// de un formulario o asistente; espera a que la persona vuelva al inicio y
/// entonces sí sale, sin perderse.
void main() {
  testWidgets('no aparece dentro de un formulario y sí al volver al inicio', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sesion = Sesion(Api()..token = 'prueba')
      ..nombre = 'victor'
      ..datos = const {'telefono': '0999999999'};

    late BuildContext inicio;
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.dark),
        home: Scaffold(
          body: Builder(
            builder: (c) {
              inicio = c;
              return Center(
                child: TextButton(
                  onPressed: () => abrirFormulario<void>(
                    c,
                    builder: (_) => const Padding(padding: EdgeInsets.all(20), child: TextField()),
                  ),
                  child: const Text('Editar algo'),
                ),
              );
            },
          ),
        ),
      ),
    );

    // La persona está editando algo: el recordatorio no debe salir encima.
    await tester.tap(find.text('Editar algo'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);

    final claves = <String>[];
    final recordatorio = DatosPendientes.recordarSiCorresponde(inicio, sesion, abrir: claves.add);
    await tester.pump();
    expect(find.text('Completa tu perfil'), findsNothing);
    // Aunque pasen los segundos, adentro del formulario sigue sin aparecer.
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text('Completa tu perfil'), findsNothing);

    // Vuelve al inicio: sale la hoja y no se perdió el recordatorio.
    tester.state<NavigatorState>(find.byType(Navigator)).maybePop();
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Completa tu perfil'), findsOneWidget);
    // Sin el párrafo de subtítulo (Victor, 2026-12-17): quedan el ícono, el
    // título, la lista de datos y los botones.
    expect(find.textContaining('Para que el equipo te reconozca y, por tu seguridad'), findsNothing);
    expect(find.byIcon(Symbols.person_pin_rounded), findsOneWidget);
    expect(find.text('Contacto de emergencia'), findsOneWidget);
    // Los botones siguen al final de la lista.
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    expect(find.text('Completar ahora'), findsOneWidget);
    expect(find.text('Recordarme en 30 días'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 1000));
    await tester.pumpAndSettle();

    // Tocar un dato de la hoja lleva a la pantalla que lo completa.
    await tester.tap(find.text('Contacto de emergencia'));
    await tester.pumpAndSettle();
    await recordatorio;
    expect(claves, ['contactos']);
  });
}
