import 'dart:async';

import 'package:coach/core/fondo_pivot.dart';

/// Se corre antes de cada archivo de tests: el fondo con brillo queda quieto
/// para que `pumpAndSettle` pueda terminar.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  FondoPivot.moverse = false;
  await testMain();
}
