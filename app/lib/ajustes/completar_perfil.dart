import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../sesion/sesion.dart';
import 'componentes.dart' show SubAjustes;
import 'datos_screens.dart' show EquipamientoScreen;
import 'salud_screen.dart' show SaludEmergenciaScreen;

/// «Perfil completo» al crear la liga (Victor, 2026-12-04): apenas entra a la
/// app, se abren Salud y emergencia y después Equipamiento. Con «Solo lo
/// básico» no se abre nada (se completa cuando quiera en Mi perfil).
class CompletarPerfil {
  CompletarPerfil._();
  static const _clave = 'perfil.completar';

  static Future<void> pedir() async => (await SharedPreferences.getInstance()).setBool(_clave, true);

  static Future<void> siCorresponde(BuildContext context, Sesion s) async {
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_clave) != true) return;
    await p.remove(_clave);
    if (!context.mounted) return;
    await SubAjustes.abrir<void>(context, SaludEmergenciaScreen(sesion: s));
    if (!context.mounted) return;
    await SubAjustes.abrir<void>(context, EquipamientoScreen(sesion: s, conPedido: false));
  }
}
