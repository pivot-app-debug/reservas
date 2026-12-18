import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/banner_ayuda.dart';
import '../core/tema.dart';
import '../equipo/equipo_repo.dart';
import '../sesion/sesion.dart';
import 'mis_ligas.dart';
import 'componentes.dart';
import '../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/dialogo.dart';
import '../core/toast.dart';

/// Cuenta y acceso (Victor, 2026-11-07): con qué entras (usuario y correo o
/// Google, que no se cambian), la contraseña (crear o cambiar; reemplaza al
/// PIN), el tour y, al final, cerrar sesión y eliminar la cuenta.
class CuentaScreen extends StatelessWidget {
  const CuentaScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: sesion,
      builder: (context, _) {
        final p = context.pivot;
        final d = sesion.datos;
        final conFicha = d.isNotEmpty;
        final tienePassword = d['tienePassword'] == true;
        final tienePin = d['tienePin'] == true;
        final email = '${d['email'] ?? ''}'.trim();
        void fijo(String t, {bool error = false}) => Avisos(context).mostrar(t, error: error);
        final candado = Icon(Symbols.lock_outline_rounded, size: 18, color: p.textoSecundario);
        return SubAjustes(
          titulo: 'Cuenta y acceso',
          hijos: [
            if (conFicha && !tienePassword)
              Container(
                margin: const EdgeInsets.only(bottom: 18),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: PivotExpresivo.informativa(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Symbols.key_rounded, color: p.sobreSuave),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tienePin
                            ? 'Crea una contraseña segura: desde el ${fechaRetiroPin(d['pinVence'])} el PIN ya no sirve para entrar.'
                            : 'Crea una contraseña para entrar también sin tu cuenta de Google.',
                        style: TextStyle(fontSize: 13.5, height: 1.35, color: p.sobreSuave),
                      ),
                    ),
                  ],
                ),
              ),
            GrupoAjustes(
              filas: [
                FilaAjuste(
                  icono: Symbols.alternate_email_rounded,
                  titulo: 'Usuario',
                  valor: '@${sesion.nombre ?? ''}',
                  alTocar: conFicha ? () => CuentaScreen.editarUsuario(context, sesion) : null,
                ),
                if (email.isNotEmpty)
                  FilaAjuste(
                    icono: Symbols.mail_outline_rounded,
                    titulo: 'Correo',
                    valor: email,
                    derecha: candado,
                    alTocar: () => fijo('El correo de tu cuenta no se puede cambiar.'),
                  ),
                if (conFicha)
                  FilaAjuste(
                    icono: Symbols.key_rounded,
                    titulo: tienePassword ? 'Cambiar contraseña' : 'Crear contraseña',
                    valor: tienePassword ? 'Contraseña creada' : null,
                    pendiente: !tienePassword,
                    alTocar: () => CuentaScreen.editarContrasena(context, sesion),
                  ),
              ],
            ),
            // Cambiar de liga (varias ligas por cuenta, Victor 2026-12-04).
            GrupoAjustes(
              filas: [
                FilaAjuste(
                  icono: Symbols.swap_horiz_rounded,
                  titulo: 'Cambiar de liga',
                  valor: 'Tus ligas y sumarte a otra',
                  alTocar: () => SubAjustes.abrir(context, MisLigasScreen(sesion: sesion)),
                ),
              ],
            ),
            GrupoAjustes(
              filas: [
                FilaAjuste(
                  icono: Symbols.restart_alt_rounded,
                  titulo: 'Ver de nuevo los tours guiados',
                  alTocar: () async {
                    final m = Avisos(context);
                    final prefs = await SharedPreferences.getInstance();
                    // Todos los tours (Calendario, evento, Equipo, ficha, Mi perfil, Mi Liga, Bandeja).
                    for (final k in prefs.getKeys().where((k) => k.startsWith('tour.')).toList()) {
                      await prefs.remove(k);
                    }
                    m.mostrar('Tours guiados restablecidos');
                  },
                ),
                FilaAjuste(
                  icono: Symbols.visibility_off_rounded,
                  titulo: 'Restablecer tarjetas informativas',
                  valor: 'Vuelve a mostrar las que ocultaste',
                  alTocar: () async {
                    await TarjetasOcultas.instancia.restablecer();
                    if (context.mounted) {
                      Avisos(context).mostrar('Tarjetas informativas restablecidas');
                    }
                  },
                ),
              ],
            ),
            GrupoAjustes(
              filas: [
                FilaAjuste(icono: Symbols.logout_rounded, titulo: 'Cerrar sesión', peligro: true, alTocar: () => _cerrarSesion(context)),
                if (conFicha)
                  FilaAjuste(icono: Symbols.delete_outline_rounded, titulo: 'Eliminar cuenta', peligro: true, alTocar: () => _eliminarCuenta(context)),
              ],
            ),
          ],
        );
      },
    );
  }

  /// Cambiar el nombre de usuario. Público para que el buscador de Mi perfil
  /// abra directo esta edición (Victor, 2026-12-11).
  static Future<void> editarUsuario(BuildContext context, Sesion sesion) async {
    final nuevo = await editarTexto(
      context,
      titulo: 'Nombre de usuario',
      valor: sesion.nombre ?? '',
      ayuda: 'Con él entras a Pivot. Si ya lo usa otra persona, no se podrá guardar.',
      maxLength: 30,
      validar: (v) {
        if (v.length < 2) return 'Usa al menos 2 caracteres.';
        if (!RegExp(r"^[\p{L}\p{N} ._-]+$", unicode: true).hasMatch(v)) return 'Solo letras, números, espacios, punto, guion y guion bajo.';
        return null;
      },
    );
    if (nuevo == null || nuevo == sesion.nombre || !context.mounted) return;
    final ok = await guardarConAviso(context, () => sesion.cambiarUsuario(nuevo), ok: 'Usuario actualizado');
    if (ok) unawaited(EquipoRepo.de(sesion).cargar(forzar: true));
  }

  /// Crear o cambiar la contraseña. Público por el buscador de Mi perfil.
  static Future<void> editarContrasena(BuildContext context, Sesion sesion) async {
    // Entró con un código por correo: crea una nueva sin pedir la actual (17-12-2026).
    final tiene = sesion.datos['tienePassword'] == true && !sesion.puedeRestablecer;
    final r = await abrirFormulario<(String, String)>(context, pieFijo: true, builder: (_) => HojaContrasena(tieneActual: tiene));
    if (r == null || !context.mounted) return;
    await guardarConAviso(
      context,
      () => sesion.cambiarPassword(actual: r.$1, nueva: r.$2),
      ok: tiene ? 'Contraseña actualizada' : 'Contraseña creada',
    );
  }

  Future<void> _cerrarSesion(BuildContext context) async {
    final si = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: const Text('Para volver a entrar usa tu cuenta de Google, tu contraseña o un código por correo.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Volver')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Cerrar sesión')),
        ],
      ),
    );
    if (si == true) {
      if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
      await sesion.cerrar();
    }
  }

  /// Pide escribir el nombre de usuario para confirmar (web `mecValidar()`).
  Future<void> _eliminarCuenta(BuildContext context) async {
    final si = await abrirFormulario<bool>(context, pieFijo: true, builder: (_) => _HojaEliminar(usuario: sesion.nombre ?? ''));
    if (si != true || !context.mounted) return;
    final nav = Navigator.of(context);
    final ok = await guardarConAviso(context, sesion.eliminarCuenta, ok: 'Tu cuenta fue eliminada');
    if (ok) nav.popUntil((r) => r.isFirst);
  }
}

/// Actual (si ya hay una), nueva y repetir; con requisitos a la vista.
/// «3 de enero» a partir de 'aaaa-mm-dd'.
String fechaRetiroPin(Object? iso) {
  final f = DateTime.tryParse('${iso ?? ''}');
  if (f == null) return '3 de enero';
  const meses = ['enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre'];
  return '${f.day} de ${meses[f.month - 1]}';
}

class HojaContrasena extends StatefulWidget {
  const HojaContrasena({super.key, required this.tieneActual});
  final bool tieneActual;

  @override
  State<HojaContrasena> createState() => _HojaContrasenaState();
}

class _HojaContrasenaState extends State<HojaContrasena> {
  final _actual = TextEditingController(), _nueva = TextEditingController(), _repetir = TextEditingController();
  bool _ver = false;

  /// Los requisitos se muestran solo como aviso al intentar guardar, no
  /// siempre debajo de los campos (Victor, 2026-12-11).
  bool _intentado = false;
  @override
  void dispose() {
    _actual.dispose();
    _nueva.dispose();
    _repetir.dispose();
    super.dispose();
  }

  bool get _largo => _nueva.text.length >= 8;
  bool get _mezcla => RegExp(r'[A-Za-zÁÉÍÓÚÑáéíóúñ]').hasMatch(_nueva.text) && RegExp(r'[0-9]').hasMatch(_nueva.text);
  bool get _iguales => _nueva.text.isNotEmpty && _nueva.text == _repetir.text;

  /// Lo que falta para poder guardar, en el orden de los campos.
  List<String> get _pendientes => [
    if (widget.tieneActual && _actual.text.isEmpty) 'Escribe tu contraseña actual',
    if (!_largo) 'Al menos 8 caracteres',
    if (!_mezcla) 'Letras y números',
    if (!_iguales) 'Las dos coinciden',
  ];

  void _guardar() {
    if (_pendientes.isNotEmpty) {
      setState(() => _intentado = true);
      return;
    }
    Navigator.of(context).pop((_actual.text, _nueva.text));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    Widget campo(TextEditingController c, String etiqueta, {bool foco = false}) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        autofocus: foco,
        obscureText: !_ver,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: TextInputType.visiblePassword,
        inputFormatters: [LengthLimitingTextInputFormatter(128)],
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: etiqueta,
          suffixIcon: IconButton(
            tooltip: _ver ? 'Ocultar' : 'Mostrar',
            icon: Icon(_ver ? Symbols.visibility_off_rounded : Symbols.visibility_rounded),
            onPressed: () => setState(() => _ver = !_ver),
          ),
        ),
      ),
    );
    // Aviso con lo que falta (solo después de intentar guardar).
    final aviso = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: PivotExpresivo.informativa(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.error_outline_rounded, size: 20, color: p.marcaTexto),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.tieneActual ? 'Falta algo para cambiar la contraseña' : 'Falta algo para crear la contraseña',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.sobreSuave),
                ),
                const SizedBox(height: 6),
                for (final t in _pendientes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(t, style: TextStyle(fontSize: 13.5, height: 1.35, color: p.sobreSuave)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    return HojaBase(
      titulo: widget.tieneActual ? 'Cambiar contraseña' : 'Crear contraseña',
      ayuda: 'Te servirá para entrar con tu usuario o correo, sin Google.',
      hayCambios: _actual.text.isNotEmpty || _nueva.text.isNotEmpty || _repetir.text.isNotEmpty,
      accion: ('Guardar', _guardar),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.tieneActual) campo(_actual, 'Contraseña actual', foco: true),
          campo(_nueva, 'Nueva contraseña', foco: !widget.tieneActual),
          campo(_repetir, 'Repite la nueva contraseña'),
          AnimatedSize(
            duration: Movimiento.corto,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: _intentado && _pendientes.isNotEmpty ? aviso : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _HojaEliminar extends StatefulWidget {
  const _HojaEliminar({required this.usuario});
  final String usuario;

  @override
  State<_HojaEliminar> createState() => _HojaEliminarState();
}

class _HojaEliminarState extends State<_HojaEliminar> {
  String _texto = '';

  @override
  Widget build(BuildContext context) {
    final ok = _texto.trim().toLowerCase() == widget.usuario.toLowerCase();
    return HojaBase(
      titulo: 'Eliminar cuenta',
      ayuda:
          'Es permanente: se borran tus datos personales y no podrás volver a iniciar sesión. '
          'Tu historial de pagos, asistencias y reservas se conserva por registro.\n\n'
          'Para confirmar, escribe tu usuario: ${widget.usuario}',
      hayCambios: _texto.isNotEmpty,
      accion: ('Eliminar mi cuenta', ok ? () => Navigator.of(context).pop(true) : null),
      child: TextField(
        autofocus: true,
        autocorrect: false,
        inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
        onChanged: (v) => setState(() => _texto = v),
        decoration: const InputDecoration(labelText: 'Tu usuario'),
      ),
    );
  }
}
