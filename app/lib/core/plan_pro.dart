import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../ajustes/bienvenida_pro.dart';
import '../ajustes/componentes.dart' show SubAjustes;
import '../sesion/sesion.dart';
import 'api.dart';
import 'config_liga.dart';
import 'fechas.dart';
import 'hoja_vidrio.dart';
import 'tema.dart';
import 'toast.dart';

/// Plan gratis y Pro (Victor, 19-12-2026). Gratis: un equipo, un Pivot, hasta
/// 15 personas, entrenamientos y tomar asistencia. Lo demás es Pro: todo el
/// mundo lo ve con candado y al tocarlo se explica en dos líneas de qué va. El
/// Pivot puede probar Pro gratis 30 días, una vez por liga.
enum FuncionPro {
  reglas(Symbols.rule_rounded, 'Reglas', 'Arma las reglas de tu liga: cuotas, puntos por asistencia, rachas, cambios de equipo y más.'),
  finanzas(Symbols.account_balance_wallet_rounded, 'Finanzas', 'Cuotas, clases sueltas, cuentas y movimientos de la liga en un solo lugar.'),
  inventario(Symbols.inventory_2_rounded, 'Inventario', 'El equipamiento de la liga y quién lo tiene prestado.'),
  progreso(Symbols.trending_up_rounded, 'Progreso', 'Habilidades, pruebas y notas del equipo técnico para que cada persona vea en qué mejora.'),
  equipos(Symbols.groups_rounded, 'Más equipos', 'Divide la liga en varios equipos, cada uno con sus propias reglas.'),
  pivots(Symbols.admin_panel_settings_rounded, 'Más Pivots', 'Comparte la organización de la liga con más Pivots y reparte las áreas.'),
  personas(Symbols.person_add_rounded, 'Más de 15 personas', 'La versión gratis llega hasta 15 personas. Con Pro no hay límite.'),
  eventos(Symbols.event_rounded, 'Más tipos de evento', 'Partidos, torneos, reuniones y eventos sociales, además de los entrenamientos.'),
  anticipada(Symbols.event_available_rounded, 'Asistencia anticipada', 'Cada persona avisa antes si va a ir, así la liga sabe con cuántas personas cuenta.'),
  roles(Symbols.badge_rounded, 'Equipo técnico y personal de liga', 'Nombra al equipo técnico y al personal de liga, y usa los roles que tu liga necesite.'),
  tareas(Symbols.task_alt_rounded, 'Tareas', 'Reparte las tareas de la liga y sigue quién hace qué.'),
  salud(Symbols.emergency_rounded, 'Salud y emergencia', 'Contactos de emergencia, seguro y ficha médica, para que la liga sepa qué hacer si pasa algo.'),
  identidad(Symbols.badge_rounded, 'Identidad y dirección', 'Documento y dirección de cada persona, guardados para trámites de la liga.'),
  privacidad(Symbols.lock_rounded, 'Privacidad', 'Cada persona elige qué datos suyos ve el resto del equipo.'),
  whatsapp(Symbols.chat_rounded, 'WhatsApp', 'Botones para escribir por WhatsApp y grupos de WhatsApp en Comunidad.'),
  avisos(Symbols.campaign_rounded, 'Notificaciones a la liga', 'Manda avisos a toda la liga desde Comunidad.');

  const FuncionPro(this.icono, this.titulo, this.texto);
  final IconData icono;
  final String titulo, texto;
}

/// La liga tiene Pro.
bool esPro(Sesion s) => ConfigLiga.de(s).pro;

/// Quien puede activar Pro: un Pivot.
bool _puedeActivar(Sesion? s) => s != null && s.esAdmin && s.adminToken != null;

/// Texto de qué hacer según quién mira y si la prueba ya se usó.
String _queHacer(Sesion? s) {
  if (s == null) return 'Es parte de Pro. Al terminar de crear tu liga puedes probar Pro gratis 30 días.';
  if (!_puedeActivar(s)) return 'Es parte de Pro. Un Pivot de tu liga lo puede activar.';
  if (!ConfigLiga.de(s).pruebaUsada) return 'Es parte de Pro. Puedes probar Pro gratis durante 30 días, sin pagar nada.';
  return 'Es parte de Pro. Tu liga ya usó la prueba gratis; la suscripción a Pro todavía no está disponible.';
}

/// Si la liga no tiene Pro, explica la función y devuelve true (bloqueado).
Future<bool> bloqueadoPro(BuildContext context, Sesion s, FuncionPro f) async {
  if (esPro(s)) return false;
  await abrirCandadoPro(context, f, sesion: s);
  return !esPro(s);
}

/// Hoja corta: nombre, de qué va y, para el Pivot, probar Pro.
Future<void> abrirCandadoPro(BuildContext context, FuncionPro f, {Sesion? sesion}) async {
  final puedeProbar = _puedeActivar(sesion) && !ConfigLiga.de(sesion!).pruebaUsada;
  final probar = await abrirHoja<bool>(
    context,
    builder: (h) {
      final p = h.pivot;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(f.icono, size: 28, color: p.marcaTexto),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(f.titulo, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  ),
                  const EtiquetaPro(),
                ],
              ),
              const SizedBox(height: 12),
              Text(f.texto, style: TextStyle(height: 1.4, color: p.textoSecundario)),
              const SizedBox(height: 8),
              Text(_queHacer(sesion), style: TextStyle(height: 1.4, color: p.textoSecundario)),
              const SizedBox(height: 16),
              if (puedeProbar) ...[
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: () => Navigator.of(h).pop(true),
                  child: const Text('Probar Pro gratis 30 días'),
                ),
                TextButton(onPressed: () => Navigator.of(h).pop(false), child: const Text('Ahora no')),
              ] else
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: () => Navigator.of(h).pop(false),
                  child: const Text('Entendido'),
                ),
            ],
          ),
        ),
      );
    },
  );
  if (probar == true && sesion != null && context.mounted) await activarPruebaPro(context, sesion);
}

/// Activa la prueba de 30 días y abre la bienvenida a Pro.
Future<void> activarPruebaPro(BuildContext context, Sesion s) async {
  final avisos = Avisos(context);
  try {
    final r = await s.api.post('activarPruebaPro', {'adminToken': s.adminToken});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo activar la prueba.'}');
    await ConfigLiga.de(s).cargar();
    if (context.mounted) await SubAjustes.abrir<void>(context, BienvenidaProScreen(sesion: s, recienActivado: true));
  } catch (e) {
    avisos.mostrar(e is ApiException ? e.message : 'No se pudo activar la prueba. Revisa tu conexión.', error: true);
  }
}

/// Hasta cuándo dura Pro, para mostrarlo en una fila.
String textoVencePro(Sesion s) {
  final h = ConfigLiga.de(s).proHasta;
  if (h == null) return 'Pro activo';
  return 'Prueba de Pro hasta el ${h.day} de ${Fechas.mes(h)}';
}

/// Pill Pro con candado, para filas y tarjetas.
class EtiquetaPro extends StatelessWidget {
  const EtiquetaPro({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Symbols.lock_rounded, size: 14, color: p.sobreSuave),
          const SizedBox(width: 4),
          Text(
            'Pro',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.sobreSuave),
          ),
        ],
      ),
    );
  }
}

/// Pantalla completa de una función Pro (por ejemplo, la pestaña Progreso).
class PantallaPro extends StatelessWidget {
  const PantallaPro({super.key, required this.funcion, required this.sesion});
  final FuncionPro funcion;
  final Sesion sesion;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final puedeProbar = _puedeActivar(sesion) && !ConfigLiga.de(sesion).pruebaUsada;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(funcion.icono, size: 56, color: p.marcaTexto),
              const SizedBox(height: 12),
              Text(funcion.titulo, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const EtiquetaPro(),
              const SizedBox(height: 12),
              Text(
                funcion.texto,
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.4, color: p.textoSecundario),
              ),
              const SizedBox(height: 8),
              Text(
                _queHacer(sesion),
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.4, color: p.textoSecundario),
              ),
              if (puedeProbar) ...[
                const SizedBox(height: 20),
                FilledButton(onPressed: () => activarPruebaPro(context, sesion), child: const Text('Probar Pro gratis 30 días')),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
