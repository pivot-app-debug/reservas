import 'package:coach/eventos/nuevo_lugar_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lee el punto de enlaces de Google Maps', () {
    expect(NuevoLugarScreen.puntoDe('https://www.google.com/maps/search/?api=1&query=-0.180653,-78.467834')?.latitude, closeTo(-0.180653, 1e-6));
    expect(NuevoLugarScreen.puntoDe('https://www.google.com/maps/@-0.2,-78.5,15z')?.longitude, closeTo(-78.5, 1e-6));
    expect(NuevoLugarScreen.puntoDe('https://maps.app.goo.gl/abc'), isNull);
    expect(NuevoLugarScreen.puntoDe(null), isNull);
  });
}
