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

  testWidgets('Campo vacío: el selector abre en el año', (t) async {
    await t.pumpWidget(app(null));
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    final dialogo = t.widget<DatePickerDialog>(find.byType(DatePickerDialog));
    expect(dialogo.initialCalendarMode, DatePickerMode.year);
    expect(dialogo.initialDate, isNull);
    Navigator.of(t.element(find.byType(DatePickerDialog))).pop();
    await t.pumpAndSettle();
  });

  testWidgets('Campo vacío con un rango que termina antes de hoy: arranca en el año permitido', (t) async {
    final limite = DateTime(2008, 12, 31);
    await t.pumpWidget(app(null, firstDate: DateTime(1940), lastDate: limite));
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    final dialogo = t.widget<DatePickerDialog>(find.byType(DatePickerDialog));
    expect(dialogo.initialCalendarMode, DatePickerMode.year);
    expect(dialogo.initialDate, limite);
    Navigator.of(t.element(find.byType(DatePickerDialog))).pop();
    await t.pumpAndSettle();
  });

  testWidgets('Campo con fecha: el selector abre en el día', (t) async {
    await t.pumpWidget(app(DateTime(2026, 5, 10)));
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    final dialogo = t.widget<DatePickerDialog>(find.byType(DatePickerDialog));
    expect(dialogo.initialCalendarMode, DatePickerMode.day);
    expect(dialogo.initialDate, DateTime(2026, 5, 10));
    Navigator.of(t.element(find.byType(DatePickerDialog))).pop();
    await t.pumpAndSettle();
  });
}
