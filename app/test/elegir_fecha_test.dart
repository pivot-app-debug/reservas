import 'package:coach/core/dialogo.dart';
import 'package:coach/core/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Campos de fecha vacíos (Victor, 2026-12-15): el selector abre en el año y
/// no en el día de hoy. Con una fecha ya elegida sigue abriendo en el día.
void main() {
  Widget app(DateTime? inicial, {DateTime? firstDate, DateTime? lastDate}) => MaterialApp(
    theme: construirTema(Brightness.light),
    home: Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => elegirFecha(context: context, initialDate: inicial, firstDate: firstDate ?? DateTime(1950), lastDate: lastDate ?? DateTime(2030)),
            child: const Text('Abrir'),
          ),
        ),
      ),
    ),
  );

  // Selector propio (Victor, 18-12-2026): la fecha elegida grande arriba y el
  // mes y el año visibles, cada uno con su botón.
  testWidgets('Campo vacío: abre eligiendo el año y no deja aceptar sin un día', (t) async {
    await t.pumpWidget(app(null));
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    expect(find.text('Todavía no elegiste'), findsOneWidget);
    expect(find.byIcon(Icons.expand_less_rounded), findsOneWidget, reason: 'El botón del año está abierto');
    final aceptar = t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Aceptar'));
    expect(aceptar.onPressed, isNull);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
  });

  testWidgets('Campo vacío con un rango que termina antes de hoy: arranca en el año permitido', (t) async {
    await t.pumpWidget(app(null, firstDate: DateTime(1940), lastDate: DateTime(2008, 12, 31)));
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    expect(find.text('2008'), findsWidgets);
    expect(find.text('Diciembre'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
  });

  testWidgets('Campo con fecha: muestra la fecha completa y el mes y año en que está', (t) async {
    await t.pumpWidget(app(DateTime(2026, 5, 10)));
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    expect(find.text('Domingo 10 de mayo de 2026'), findsOneWidget);
    expect(find.text('Mayo'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    await t.tap(find.text('12'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Martes 12 de mayo de 2026'), findsOneWidget);
    await t.tap(find.text('Cancelar'));
    await t.pumpAndSettle();
  });
}
