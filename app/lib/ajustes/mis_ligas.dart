import 'package:flutter/material.dart';

import '../core/api.dart';
import '../core/banner_ayuda.dart';
import '../core/tema.dart';
import '../eventos/widgets_comunes.dart' show AvatarPersona;
import '../liga/directorio_screen.dart' show DirectorioLigasScreen;
import '../sesion/sesion.dart';
import 'componentes.dart' show SubAjustes;
import '../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/asistente.dart' show EstiloBoton;
import '../core/esqueleto.dart';
import '../core/vidrio.dart';
import '../core/espacio_barra.dart';

/// Mis ligas (varias ligas por cuenta, Victor 2026-12-04): tus ligas, la
/// actual marcada; tocar otra entra a esa liga sin cerrar sesión. Cada liga
/// tiene tu ficha propia (equipo, cuota, roles y puntos de esa liga).
class MisLigasScreen extends StatefulWidget {
  const MisLigasScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<MisLigasScreen> createState() => _MisLigasScreenState();
}

class _MisLigasScreenState extends State<MisLigasScreen> {
  List<Map<String, dynamic>>? _ligas;
  String? _error;
  String? _cambiando;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final l = await widget.sesion.misLigas();
      if (mounted) setState(() => _ligas = l);
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'No se pudieron cargar tus ligas. Revisa tu conexión.');
    }
  }

  Future<void> _entrar(Map<String, dynamic> l) async {
    setState(() => _cambiando = '${l['id']}');
    final nav = Navigator.of(context, rootNavigator: true);
    final m = ScaffoldMessenger.of(context);
    try {
      await widget.sesion.cambiarLiga('${l['id']}');
      // La app se arma de nuevo en la otra liga (con un fundido).
      nav.popUntil((r) => r.isFirst);
      m.showSnackBar(SnackBar(content: Text('Ahora estás en ${l['nombre']}.')));
    } catch (e) {
      if (!mounted) return;
      setState(() => _cambiando = null);
      m.showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'No se pudo cambiar de liga. Revisa tu conexión.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final l = _ligas;
    return Scaffold(
      // Sin borde duro arriba: el contenido pasa por detrás de la barra
      // (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(title: const Text('Mis ligas')),
      body: SafeArea(
        top: false,
        bottom: false,
        child: AnimatedSwitcher(
          duration: Movimiento.medio,
          child: l == null
              ? (_error == null
                    ? const Esqueleto(key: ValueKey('c'))
                    : Center(
                        key: const ValueKey('e'),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(_error!, textAlign: TextAlign.center),
                        ),
                      ))
              : ListView(
                  key: const ValueKey('l'),
                  padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, aireAbajo(context)),
                  children: [
                    const BannerAyuda(
                      clave: 'ayuda_mis_ligas',
                      titulo: '¿Cómo funcionan varias ligas?',
                      texto:
                          'Con una misma cuenta puedes estar en hasta 3 ligas. En cada una tienes tu propia ficha: equipo, cuota, roles, puntos y asistencia.',
                      pasos: [
                        (Symbols.swap_horiz_rounded, 'Toca una liga para entrar en ella, sin cerrar sesión.'),
                        (Symbols.notifications_rounded, 'Te llegan los avisos de todas tus ligas.'),
                        (Symbols.group_add_rounded, 'Para sumarte a otra liga usa su enlace de inscripción o búscala en "Ligas en Pivot".'),
                      ],
                    ),
                    for (final x in l)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: x['actual'] == true ? PivotExpresivo.activo(p) : p.tarjeta,
                          borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                            leading: AvatarPersona(nombre: '${x['nombre']}', foto: '${x['logo'] ?? ''}', tamano: 44),
                            title: Text('${x['nombre']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text([if ('${x['ciudad'] ?? ''}'.isNotEmpty) '${x['ciudad']}', 'Tu usuario: @${x['usuario']}'].join(' · ')),
                            trailing: x['actual'] == true
                                ? Icon(Symbols.check_circle_rounded, color: p.marcaTexto)
                                : (_cambiando == '${x['id']}'
                                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                                      : const Icon(Symbols.chevron_right_rounded)),
                            onTap: x['actual'] == true || _cambiando != null ? null : () => _entrar(x),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    if (l.length < 3)
                      OutlinedButton.icon(
                        style: EstiloBoton.secundario(p),
                        onPressed: () => SubAjustes.abrir(context, DirectorioLigasScreen(sesion: widget.sesion)),
                        icon: const Icon(Symbols.travel_explore_rounded),
                        label: const Text('Buscar otra liga en Pivot'),
                      )
                    else
                      Text(
                        'Ya estás en 3 ligas, el máximo por ahora.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.textoSecundario),
                      ),
                  ],
                ),
        ),
      ),
    );
  }
}
