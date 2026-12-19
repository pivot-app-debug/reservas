import 'package:flutter/material.dart';

import '../pivots/editores_liga.dart' show repasarCambio, TarjetaAjuste;

import '../core/api.dart';
import '../core/config_liga.dart';
import '../core/tema.dart';
import '../sesion/sesion.dart';
import 'componentes.dart';
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/toast.dart';

/// Funciones que cada liga activa o desactiva (Victor, 2026-11-19): Finanzas
/// y Coach salieron de la barra de abajo y viven en Ajustes → Herramientas de
/// la liga. Se guardan en `reglas_liga` (`finanzasActiva`, `coachActivo`);
/// sin guardar, están activas.
class FuncionesLiga {
  FuncionesLiga._();

  static bool finanzas(Sesion s) => ConfigLiga.de(s).reglas['finanzasActiva'] != false;
  static bool coach(Sesion s) => ConfigLiga.de(s).reglas['coachActivo'] != false;

  /// Inventario de la liga (Victor, 18-12-2026): apagado se oculta con sus
  /// reglas de préstamo.
  static bool inventario(Sesion s) => ConfigLiga.de(s).reglas['inventarioActivo'] != false;

  /// Interruptor con la hoja de confirmar y qué cambia (Victor, 18-12-2026).
  static Future<void> alternarConRepaso(BuildContext context, Sesion s, {required String clave, required String nombre, required bool valor}) async {
    final (cambia, efecto) = switch (clave) {
      'finanzasActiva' =>
        valor
            ? (
                ['Vuelven Finanzas, los cobros y sus reglas: cuotas, clases sueltas, fecha límite, recompensas por pagar y pago al equipo técnico.'],
                'Lo que ya estaba registrado sigue igual.',
              )
            : (
                [
                  'Se ocultan Finanzas y todas las reglas con dinero: cuotas, clases sueltas, fecha límite, recompensas por pagar y pago al equipo técnico.',
                  'Nadie ve cobros ni recordatorios de pago.',
                ],
                'No se borra nada: al activar de nuevo vuelve todo como estaba.',
              ),
      _ =>
        valor
            ? (['Vuelven el Inventario y sus reglas de préstamo en cada equipo.'], 'Lo que ya estaba registrado sigue igual.')
            : (
                ['Se ocultan el Inventario y sus reglas de préstamo, también en las reglas de cada equipo.', 'Nadie puede pedir equipamiento prestado.'],
                'No se borra nada: al activar de nuevo vuelve todo como estaba.',
              ),
    };
    final ok = await repasarCambio(
      context,
      cambia: cambia,
      efecto: efecto,
      titulo: valor ? 'Antes de activar' : 'Antes de desactivar',
      boton: valor ? 'Activar $nombre' : 'Desactivar $nombre',
    );
    if (ok && context.mounted) await cambiar(context, s, clave, valor);
  }

  /// Secciones que se prenden por liga (beta, Victor 13-12-2026): Progreso
  /// está prendido salvo que la liga lo apague (las ligas nuevas nacen con
  /// `progresoActivo: false`); Partidos y Reglamento solo si se prenden.
  static bool progreso(Sesion s) => ConfigLiga.de(s).reglas['progresoActivo'] != false;
  static bool partidos(Sesion s) => ConfigLiga.de(s).reglas['partidosActivo'] == true;
  static bool reglamento(Sesion s) => ConfigLiga.de(s).reglas['reglamentoActivo'] == true;

  /// Coach aprobadx y la liga usa Coach: ve las herramientas de coach
  /// (Habilidades en Equipo, Evaluar en los entrenamientos, Coach en Ajustes).
  static bool usaCoach(Sesion s) => s.esCoach && coach(s);

  /// Un Pivot puede activar o desactivar Coach para la liga.
  static bool puedeCambiarCoach(Sesion s) => s.esAdmin && s.adminToken != null;

  /// Guarda la activación. Si el servidor no la recuerda, avisa y devuelve false.
  static Future<bool> cambiar(BuildContext context, Sesion s, String clave, bool valor) async {
    final m = Avisos(context);
    final config = ConfigLiga.de(s);
    try {
      await config.guardarReglas({clave: valor});
      if ((config.reglas[clave] != false) != valor) {
        m.mostrar('No se pudo guardar este cambio todavía. Inténtalo más tarde.', error: true);
        return false;
      }
      m.mostrar(valor ? 'Activado para toda la liga.' : 'Desactivado para toda la liga.');
      return true;
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
      return false;
    }
  }
}

/// Grupo "Herramientas de la liga" en Ajustes: Mi Liga, Finanzas y Coach,
/// cada una solo para quien le corresponde.
class GrupoHerramientasLiga extends StatelessWidget {
  const GrupoHerramientasLiga({super.key, required this.sesion});
  final Sesion sesion;

  /// Hay algo que mostrar para esta persona.
  static bool visible(Sesion s) => (s.esAdmin && s.adminToken != null) || s.tieneArea('finanzas');

  Future<void> _activar(BuildContext context, String clave, String nombre, String que) async {
    final ok = await abrirHoja<bool>(
      context,
      builder: (h) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('¿Activar $nombre?', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(que, style: TextStyle(height: 1.35, color: h.pivot.textoSecundario)),
              const SizedBox(height: 16),
              FilledButton(onPressed: () => Navigator.of(h).pop(true), child: Text('Activar $nombre')),
            ],
          ),
        ),
      ),
    );
    if (ok == true && context.mounted) await FuncionesLiga.cambiar(context, sesion, clave, true);
  }

  @override
  Widget build(BuildContext context) {
    // En Mi Liga (Victor, 2026-11-22): activar o no Finanzas y Coach para la
    // liga. Salió de Mi perfil; Finanzas se abre desde la pestaña de Liga.
    return ListenableBuilder(
      listenable: Listenable.merge([sesion, ConfigLiga.de(sesion)]),
      builder: (context, _) {
        if (!FuncionesLiga.puedeCambiarCoach(sesion)) return const SizedBox.shrink();
        final finanzas = FuncionesLiga.finanzas(sesion);
        final coach = FuncionesLiga.coach(sesion);
        const textoFinanzas = 'Tesorería, cuotas, cobros y comprobantes de la liga, para quienes gestionan finanzas.';
        const textoCoach = 'El equipo técnico sigue las habilidades de cada persona, evalúa los entrenamientos y arma cursos.';
        return GrupoAjustes(
          pie: 'Si la liga no las usa, se ocultan para todo el mundo.',
          filas: [
            FilaAjuste(
              icono: Symbols.account_balance_wallet_rounded,
              seccion: 'recaudacion',
              titulo: 'Finanzas',
              valor: finanzas ? 'Activada' : 'Desactivada',
              alTocar: finanzas ? null : () => _activar(context, 'finanzasActiva', 'Finanzas', textoFinanzas),
              derecha: Switch(value: finanzas, onChanged: (v) => FuncionesLiga.cambiar(context, sesion, 'finanzasActiva', v)),
            ),
            FilaAjuste(
              icono: Symbols.trending_up_rounded,
              seccion: 'entrenamientos',
              titulo: 'Progreso',
              valor: coach ? 'Activado' : 'Desactivado',
              alTocar: coach ? null : () => _activar(context, 'coachActivo', 'Progreso', textoCoach),
              derecha: Switch(value: coach, onChanged: (v) => FuncionesLiga.cambiar(context, sesion, 'coachActivo', v)),
            ),
          ],
        );
      },
    );
  }
}

/// Interruptor de una función dentro de su propia sección, en una tarjeta
/// aparte (Victor, 19-12-2026: antes vivía en Más sobre la liga).
class TarjetaFuncionActiva extends StatefulWidget {
  const TarjetaFuncionActiva({super.key, required this.sesion, required this.clave, required this.nombre, required this.texto, this.alCambiar});
  final Sesion sesion;
  final String clave, nombre, texto;
  final VoidCallback? alCambiar;

  @override
  State<TarjetaFuncionActiva> createState() => _TarjetaFuncionActivaState();
}

class _TarjetaFuncionActivaState extends State<TarjetaFuncionActiva> {
  bool get _activa => ConfigLiga.de(widget.sesion).reglas[widget.clave] != false;

  @override
  Widget build(BuildContext context) => TarjetaAjuste(
    titulo: _activa ? '${widget.nombre} activado' : '${widget.nombre} desactivado',
    detalle: _activa ? widget.texto : 'Está oculto para toda la liga. Al activarlo vuelve todo como estaba.',
    derecha: Switch(
      value: _activa,
      onChanged: (v) async {
        await FuncionesLiga.alternarConRepaso(context, widget.sesion, clave: widget.clave, nombre: widget.nombre, valor: v);
        if (!mounted) return;
        setState(() {});
        widget.alCambiar?.call();
      },
    ),
  );
}
