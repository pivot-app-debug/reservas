import 'package:flutter/material.dart';

import '../liga/directorio_screen.dart';
import '../core/sincroniza.dart';

import '../ajustes/campos.dart';
import '../ajustes/componentes.dart';
import '../core/config_liga.dart';
import '../core/zonas_horarias.dart';
import '../core/paises.dart';
import '../sesion/sesion.dart';
import '../core/vidrio.dart';
import '../core/flotante.dart';
import 'buscador_liga.dart';
import 'reglas_liga_screen.dart';
import 'editores_liga.dart';
import '../equipo/equipo_repo.dart';
import 'salud_liga_screen.dart';
import 'categorias_screen.dart';
import 'pivots_screen.dart';
import '../liga/perfil_liga.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/espacio_barra.dart';

/// Mi perfil → Ajustes de la liga (solo Pivots, Victor 2026-11-13): un solo
/// lugar para lo que configura la liga. Los roles se editan desde la hoja de
/// "Roles en el equipo" (botón "Agregar o editar roles").
class AjustesLigaScreen extends StatefulWidget {
  const AjustesLigaScreen({super.key, required this.sesion, this.pestana = false, this.embebida = false});
  final Sesion sesion;

  /// Pestaña Mi Liga dentro de Liga (Victor, 2026-11-22): sin barra propia;
  /// el buscador va arriba de la lista.
  final bool embebida;

  /// Mi Liga como pestaña de la barra de abajo (Victor, 2026-11-13).
  final bool pestana;

  @override
  State<AjustesLigaScreen> createState() => _AjustesLigaScreenState();

  static const zonas = {
    'America/Guayaquil': 'Ecuador (UTC−5)',
    'America/Bogota': 'Colombia (UTC−5)',
    'America/Lima': 'Perú (UTC−5)',
    'America/Panama': 'Panamá (UTC−5)',
    'America/Mexico_City': 'México, centro (UTC−6)',
    'America/Caracas': 'Venezuela (UTC−4)',
    'America/La_Paz': 'Bolivia (UTC−4)',
    'America/Santiago': 'Chile',
    'America/Argentina/Buenos_Aires': 'Argentina (UTC−3)',
    'America/Montevideo': 'Uruguay (UTC−3)',
    'America/Asuncion': 'Paraguay',
    'America/Sao_Paulo': 'Brasil, São Paulo (UTC−3)',
    'America/New_York': 'Estados Unidos, este',
    'America/Los_Angeles': 'Estados Unidos, pacífico',
    'Europe/Madrid': 'España',
  };
}

class _AjustesLigaScreenState extends State<AjustesLigaScreen> {
  Sesion get sesion => widget.sesion;
  static const zonas = AjustesLigaScreen.zonas;

  /// Fila que el buscador pidió resaltar.
  final _resaltado = ValueNotifier<String?>(null);

  /// Solo Pivots pueden tocar ajustes sensibles como invitar al equipo.
  bool get _pivot => sesion.esAdmin && sesion.adminToken != null;

  @override
  void dispose() {
    _resaltado.dispose();
    super.dispose();
  }

  // ─── Inicio de Mi Liga (Victor, 2026-11-14): Equipos, Tesorería, Pivots,
  // Reglas, Comunicación y Datos de la liga.

  @override
  void initState() {
    super.initState();
    _cargarInicio();
    // Tours guiados solo en Calendario (QA 2026-11-27).
  }

  Future<void> _cargarInicio() async => EquipoRepo.de(sesion).cargar();

  Future<void> _abrir(Widget w) async {
    await SubAjustes.abrir(context, w);
    if (mounted) _cargarInicio();
  }

  @override
  Widget build(BuildContext context) {
    final c = ConfigLiga.de(sesion);
    final pestana = widget.pestana;
    final arriba = widget.embebida ? aireArriba(context) : MediaQuery.paddingOf(context).top + BarraPivot.alto;
    return Scaffold(
      // Estilo expresivo (2026-12-11): barra flotante, sin franja.
      extendBodyBehindAppBar: true,
      appBar: widget.embebida
          ? null
          : BarraPivot(
              title: pestana && c.logo.isNotEmpty
                  ? Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TituloFlotante(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            LogoEquipo(nombre: 'Liga', url: c.logo, tamano: 32),
                            const SizedBox(width: 10),
                            const Text('Ajustes', style: TextStyle(fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    )
                  : const Text('Ajustes'),
            ),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) => Sincroniza(
          edgeOffset: arriba,
          onRefresh: _cargarInicio,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, arriba, 16, aireAbajo(context)),
            // Todo construido: el buscador puede llevar a cualquier fila.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Sin buscador (Victor, 2026-12-07): hay tan poco que no hace falta.
                // Liga recién creada: lo que conviene hacer primero.
                PrimerosPasos(
                  pasos: [
                    if (_pivot)
                      ('invitar', Symbols.qr_code_2_rounded, 'Invita a tu gente con el enlace de cada equipo', () => _abrir(CategoriasScreen(sesion: sesion))),
                    if (_pivot)
                      ('perfil', Symbols.quiz_rounded, 'Responde el perfil de la liga para ajustar Pivot', () => _abrir(PerfilLigaScreen(sesion: sesion))),
                    (
                      'reglas',
                      Symbols.rule_rounded,
                      'Revisa las reglas de la liga: cuota, asistencia y estados',
                      () => _abrir(ReglasLigaScreen(sesion: sesion)),
                    ),
                    ('pivots', Symbols.group_add_rounded, 'Suma otro Pivot y reparte las áreas', () => _abrir(PivotsScreen(sesion: sesion))),
                  ],
                ),
                // Equipos, Pivots, Coaches, Personas archivadas y Avisos viven en
                // Liga → Equipos y Comunicación (Victor, QA 2026-11-26); el
                // buscador de arriba sigue llevando a cada uno.
                // Equipos y puntos visible de nuevo: ahí se crean equipos (Victor, 2026-11-28).
                // Equipos y puntos, Reglas y Perfil de la liga pasaron a Liga ›
                // «Más sobre la liga» (Victor, 2026-12-05).
                // Finanzas y Progreso se prenden o apagan en Perfil de la liga (Victor, 2026-12-05).
                // Sin título ni texto de abajo (Victor, 2026-12-07): hay pocas filas.
                GrupoAjustes(
                  filas: [
                    Resaltable(
                      id: 'salud',
                      resaltado: _resaltado,
                      child: FilaAjuste(
                        icono: Symbols.health_and_safety_rounded,
                        seccion: 'salud',
                        titulo: 'Salud y seguros',
                        valor: '${c.atencionMedica.length} opciones de atención · ${c.segurosPrivados.length} seguros privados',
                        alTocar: () => _abrir(SaludLigaScreen(config: c)),
                      ),
                    ),
                    Resaltable(
                      id: 'pais',
                      resaltado: _resaltado,
                      child: FilaAjuste(
                        icono: Symbols.flag_rounded,
                        seccion: 'identidad',
                        titulo: 'País',
                        valor: Paises.porCodigo(c.pais).nombre,
                        alTocar: () async {
                          final p = await elegirPais(context, paisEquipo: c.pais, actual: Paises.porCodigo(c.pais), titulo: 'País de la liga');
                          if (p != null && p.codigo != c.pais && context.mounted) await guardarLiga(context, c, {'pais': p.codigo});
                        },
                      ),
                    ),
                    Resaltable(
                      id: 'zona',
                      resaltado: _resaltado,
                      child: FilaAjuste(
                        icono: Symbols.schedule_rounded,
                        seccion: 'identidad',
                        titulo: 'Zona horaria',
                        valor: zonasHorarias[c.zonaHoraria] ?? zonas[c.zonaHoraria] ?? c.zonaHoraria,
                        alTocar: () => elegirZonaLiga(context, c),
                      ),
                    ),
                    Resaltable(
                      id: 'moneda',
                      resaltado: _resaltado,
                      child: FilaAjuste(
                        icono: Symbols.payments_rounded,
                        seccion: 'identidad',
                        titulo: 'Moneda',
                        valor: textoMonedaLiga(c),
                        alTocar: () => elegirMonedaLiga(context, c),
                      ),
                    ),
                  ],
                ),
                // Ligas en Pivot y el panel pasaron a Comunidad (Victor, 2026-12-05).
              ],
            ),
          ),
        ),
      ),
    );
  }
}
