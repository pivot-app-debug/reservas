import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/fechas.dart';
import '../core/tema.dart';
import '../sesion/sesion.dart';
import 'componentes.dart' show guardarConAviso;
import 'cuenta.dart' show HojaContrasena, fechaRetiroPin;

/// Retiro del PIN (Victor, 2026-12-04): quien entra con PIN y no tiene
/// contraseña ve un aviso una vez por día durante 30 días; desde la fecha de
/// retiro (`pinVence`, la manda el servidor), una pantalla que no se cierra
/// hasta crear la contraseña.
class RetiroPin {
  RetiroPin._();

  static Future<void> siCorresponde(BuildContext context, Sesion s) async {
    final vence = DateTime.tryParse('${s.datos['pinVence'] ?? ''}');
    if (vence == null || s.datos['tienePassword'] == true) return;
    if (!Fechas.hoy().isBefore(vence)) {
      await Navigator.of(context, rootNavigator: true).push<void>(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 300),
          pageBuilder: (_, _, _) => _PantallaRetiroPin(sesion: s),
          transitionsBuilder: (_, a, _, h) => FadeTransition(opacity: a, child: h),
        ),
      );
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final hoy = Fechas.iso(Fechas.hoy());
    if (!context.mounted || prefs.getString('pin.aviso_dia') == hoy) return;
    await prefs.setString('pin.aviso_dia', hoy);
    if (!context.mounted) return;
    final crear = await showModalBottomSheet<bool>(
      useRootNavigator: true,
      context: context,
      showDragHandle: true,
      builder: (h) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.key_rounded, size: 36, color: h.pivot.marcaTexto),
              const SizedBox(height: 10),
              Text(
                'Crea tu contraseña antes del ${fechaRetiroPin(s.datos['pinVence'])}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'Desde ese día el PIN ya no sirve para entrar. Con una contraseña tu cuenta queda más segura. Toma un minuto.',
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.4, color: h.pivot.textoSecundario),
              ),
              const SizedBox(height: 18),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: () => Navigator.of(h).pop(true),
                child: const Text('Crear ahora'),
              ),
              TextButton(onPressed: () => Navigator.of(h).pop(false), child: const Text('Después')),
            ],
          ),
        ),
      ),
    );
    if (crear == true && context.mounted) await crearContrasena(context, s);
  }

  /// Abre la hoja de contraseña y la guarda. true si quedó creada.
  static Future<bool> crearContrasena(BuildContext context, Sesion s) async {
    final r = await showModalBottomSheet<(String, String)>(
      useRootNavigator: true,
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const HojaContrasena(tieneActual: false),
    );
    if (r == null || !context.mounted) return false;
    return guardarConAviso(context, () => s.cambiarPassword(nueva: r.$2), ok: 'Contraseña creada');
  }
}

class _PantallaRetiroPin extends StatelessWidget {
  const _PantallaRetiroPin({required this.sesion});
  final Sesion sesion;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.lock_reset_rounded, size: 56, color: p.marcaTexto),
                const SizedBox(height: 16),
                const Text(
                  'Crea tu contraseña para seguir',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 10),
                Text(
                  'El PIN ya no sirve para entrar a Pivot. Crea una contraseña segura con letras y números: con ella entras con tu usuario o tu correo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(height: 1.45, color: p.textoSecundario),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: () async {
                    final ok = await RetiroPin.crearContrasena(context, sesion);
                    if (ok && context.mounted) Navigator.of(context).pop();
                  },
                  child: const Text('Crear contraseña'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    sesion.cerrar();
                  },
                  child: const Text('Cerrar sesión'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
