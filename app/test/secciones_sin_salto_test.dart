import 'package:coach/core/secciones_fijas.dart';
import 'package:coach/core/tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final cual in ['Recurrentes', 'Archivadas']) {
    testWidgets('SeccionesFijas: con todo cerrado, abrir $cual no salta (Victor, 18-12-2026)', (t) async {
      t.view.physicalSize = const Size(400, 800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final abierta = ValueNotifier<String>('');
      Widget filas(String id, int n) => Column(children: [for (var i = 0; i < n; i++) SizedBox(height: 90, child: Text('$id$i'))]);
      await t.pumpWidget(
        MaterialApp(
          theme: construirTema(Brightness.light),
          home: Scaffold(
            body: SeccionesFijas(
              abierta: abierta,
              margenArriba: 80,
              flotante: FloatingActionButton(onPressed: () {}),
              arriba: const [SizedBox(height: 120, child: Text('banner'))],
              secciones: [
                SeccionFija(id: 'tomar', titulo: 'Para tomar', hijo: filas('t', 4)),
                SeccionFija(id: 'mias', titulo: 'Tus tareas', hijo: filas('m', 3)),
                SeccionFija(id: 'archivadas', titulo: 'Archivadas', hijo: filas('a', 20)),
                SeccionFija(id: 'recurrentes', titulo: 'Recurrentes', hijo: filas('r', 2)),
              ],
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text(cual));
      double? prev;
      final ys = <String>[];
      for (var f = 0; f < 60; f++) {
        await t.pump(const Duration(milliseconds: 16));
        final y = t.getTopLeft(find.text(cual)).dy;
        final b = find.text('banner').evaluate().isEmpty ? double.nan : t.getTopLeft(find.text('banner')).dy;
        ys.add('${y.toStringAsFixed(0)}/${b.toStringAsFixed(0)}');
        if (prev != null && (y - prev).abs() > 40) ys.add('<<SALTO ${(y - prev).toStringAsFixed(0)}>>');
        prev = y;
      }
      expect(ys.where((x) => x.startsWith('<<SALTO')), isEmpty, reason: ys.join(' '));
    });
  }
}
