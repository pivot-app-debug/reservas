import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../sesion/sesion.dart';
import 'config_liga.dart';
import 'hoja_vidrio.dart';
import 'tema.dart';

/// Plan gratis y Pro (Victor, 19-12-2026). Gratis: un equipo, un Pivot, hasta
/// 15 personas, entrenamientos y tomar asistencia. Lo demás es Pro: el Pivot lo
/// ve con candado y al tocarlo se explica en dos líneas de qué va.
enum FuncionPro {
  reglas(Symbols.rule_rounded, 'Reglas', 'Arma las reglas de tu liga: cuotas, puntos por asistencia, rachas, cambios de equipo y más.'),
  finanzas(Symbols.account_balance_wallet_rounded, 'Finanzas', 'Cuotas, clases sueltas, cuentas y movimientos de la liga en un solo lugar.'),
  inventario(Symbols.inventory_2_rounded, 'Inventario', 'El equipamiento de la liga y quién lo tiene prestado.'),
  progreso(Symbols.trending_up_rounded, 'Progreso', 'Habilidades, pruebas y notas del equipo técnico para que cada persona vea en qué mejora.'),
  equipos(Symbols.groups_rounded, 'Más equipos', 'Divide la liga en varios equipos, cada uno con sus propias reglas.'),
  pivots(Symbols.admin_panel_settings_rounded, 'Más Pivots', 'Comparte la organización de la liga con más Pivots y reparte las áreas.'),
  personas(Symbols.person_add_rounded, 'Más de 15 personas', 'La versión gratis llega hasta 15 personas. Con Pro no hay límite.'),
  eventos(Symbols.event_rounded, 'Más tipos de evento', 'Partidos, torneos, reuniones y eventos sociales, además de los entrenamientos.'),
  anticipada(Symbols.event_available_rounded, 'Asistencia anticipada', 'Cada persona avisa antes si va a ir, así sabes con cuántas personas cuentas.'),
  roles(Symbols.badge_rounded, 'Roles', 'Equipo técnico, personal de liga y los roles que tu liga necesite.'),
  tareas(Symbols.task_alt_rounded, 'Tareas', 'Reparte las tareas de la liga y sigue quién hace qué.');

  const FuncionPro(this.icono, this.titulo, this.texto);
  final IconData icono;
  final String titulo, texto;
}

/// La liga tiene Pro.
bool esPro(Sesion s) => ConfigLiga.de(s).pro;

/// Error del servidor por una función Pro (lo pone la base o el servidor).
bool esErrorPro(Object? r) => r is Map && (r['pro'] == true || '${r['error'] ?? ''}'.startsWith('PRO:'));

/// Texto del error sin la marca interna.
String textoErrorPro(String e) => e.startsWith('PRO:') ? e.substring(4).trim() : e;

/// Si la liga no tiene Pro, explica la función y devuelve true (bloqueado).
Future<bool> bloqueadoPro(BuildContext context, Sesion s, FuncionPro f) async {
  if (esPro(s)) return false;
  await abrirCandadoPro(context, f);
  return true;
}

/// Hoja corta: nombre, de qué va y que es Pro.
Future<void> abrirCandadoPro(BuildContext context, FuncionPro f) => abrirHoja<void>(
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
            Text('Es parte de Pro. Muy pronto vas a poder activarlo desde aquí.', style: TextStyle(height: 1.4, color: p.textoSecundario)),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              onPressed: () => Navigator.of(h).pop(),
              child: const Text('Entendido'),
            ),
          ],
        ),
      ),
    );
  },
);

/// Pill «Pro» con candado, para filas y tarjetas.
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
  const PantallaPro({super.key, required this.funcion});
  final FuncionPro funcion;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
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
                'Muy pronto vas a poder activarlo.',
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.4, color: p.textoSecundario),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
