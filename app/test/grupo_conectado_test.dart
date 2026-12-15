import 'package:coach/core/grupo_conectado.dart';
import 'package:coach/core/movimiento.dart';
import 'package:coach/core/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// El elegido de un grupo conectado queda a tamaño completo y los demás se
/// achican, con animación, como la barra de abajo (Victor, 2026-12-15).
void main() {
  testWidgets('GrupoConectado: el elegido se agranda y los demás se achican al cambiar', (t) async {
    var elegido = 'a';
    await t.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: Center(
              child: GrupoConectado<String>(
                segments: const [
                  ButtonSegment(value: 'a', label: Text('Error')),
                  ButtonSegment(value: 'b', label: Text('Idea')),
                  ButtonSegment(value: 'c', label: Text('Otro')),
                ],
                selected: {elegido},
                onSelectionChanged: (v) => setState(() => elegido = v.first),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    List<AnimatedScale> escalas() =>
        t.widgetList<AnimatedScale>(find.descendant(of: find.byWidgetPredicate((w) => w is GrupoConectado), matching: find.byType(AnimatedScale))).toList();
    List<double> valores() => [for (final e in escalas()) e.scale];
    expect(valores(), [1.0, 0.9, 0.9]);
    expect(escalas().every((e) => e.duration == Movimiento.medio), isTrue);

    await t.tap(find.text('Idea'));
    await t.pump();
    expect(valores(), [0.9, 1.0, 0.9]);
    await t.pumpAndSettle();
    expect(valores(), [0.9, 1.0, 0.9]);
  });
}
