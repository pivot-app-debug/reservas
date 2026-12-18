import 'package:flutter/material.dart';

import '../liga/directorio_screen.dart';
import '../core/sincroniza.dart';

import '../ajustes/campos.dart';
import '../ajustes/componentes.dart';
import '../core/api.dart';
import '../core/config_liga.dart';
import '../core/hoja_vidrio.dart';
import '../core/tema.dart';
import '../core/zonas_horarias.dart';
import '../core/paises.dart';
import '../sesion/sesion.dart';
import '../core/vidrio.dart';
import '../core/flotante.dart';
import 'buscador_liga.dart';
import 'editores_liga.dart';
import '../equipo/equipo_repo.dart';
import 'salud_liga_screen.dart';
import 'categorias_screen.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/espacio_barra.dart';
import '../core/toast.dart';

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

  /// Los equipos de la liga en el orden del servidor, con su logo
  /// (Victor, 2026-12-12).
  List<Map<String, dynamic>> get _equipos => [for (final t in EquipoRepo.de(sesion).tiers.values) t];

  /// El logo con el que se ve la liga y de quién es (Victor, 2026-12-12).
  ({String url, String equipo}) _logo(ConfigLiga c) => logoDeLaLiga(propio: c.logo, elegido: c.logoEquipo, equipos: _equipos);

  /// Fila Logo: qué logo se ve y de dónde sale (Victor, 2026-12-12).
  Widget _filaLogo(ConfigLiga c) {
    final p = context.pivot;
    final logo = _logo(c);
    final valor = c.logo.trim().isNotEmpty ? 'Tu logo propio' : (logo.equipo.isEmpty ? 'Sin logo' : 'El logo de ${logo.equipo}');
    return FilaAjuste(
      icono: Symbols.image_rounded,
      seccion: 'identidad',
      titulo: 'Logo',
      valor: valor,
      alTocar: () => _elegirLogo(c),
      // Si hay logo, va en lugar del ícono a la izquierda y no a la derecha
      // (Victor, 2026-12-17).
      leading: logo.url.isNotEmpty ? LogoEquipo(nombre: 'Liga', url: logo.url, tamano: 36) : null,
      derecha: Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
    );
  }

  Future<void> _elegirLogo(ConfigLiga c) async {
    if (await elegirLogoDeLaLiga(context, sesion, c, _equipos) && mounted) setState(() {});
  }

  /// Fila Nombre de la liga (Victor, 2026-12-16): debajo del logo.
  Widget _filaNombre(ConfigLiga c) => FilaAjuste(
    icono: Symbols.badge_rounded,
    seccion: 'identidad',
    titulo: 'Nombre de la liga',
    valor: c.nombreLiga.isEmpty ? 'Sin definir' : c.nombreLiga,
    alTocar: () => _elegirNombre(c),
  );

  Future<void> _elegirNombre(ConfigLiga c) async {
    await elegirNombreDeLaLiga(context, sesion, c, _equipos);
    if (mounted) setState(() {});
  }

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
              title: pestana && c.logoLiga.isNotEmpty
                  ? Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TituloFlotante(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            LogoEquipo(nombre: 'Liga', url: c.logoLiga, tamano: 32),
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
                    if (_pivot) Resaltable(id: 'logo', resaltado: _resaltado, child: _filaLogo(c)),
                    if (_pivot) Resaltable(id: 'nombre', resaltado: _resaltado, child: _filaNombre(c)),
                  ],
                ),
                if (_pivot) FilasDirectorio(sesion: sesion),
                GrupoAjustes(
                  titulo: 'PAÍS Y REGIÓN',
                  filas: [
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
                          if (p != null && p.codigo != c.pais && context.mounted) await cambiarPaisLiga(context, c, p.codigo);
                        },
                      ),
                    ),
                    Resaltable(
                      id: 'ciudad',
                      resaltado: _resaltado,
                      child: FilaAjuste(
                        icono: Symbols.location_city_rounded,
                        seccion: 'identidad',
                        titulo: 'Ciudad',
                        valor: c.ciudad.isEmpty ? 'Sin definir' : c.ciudad,
                        alTocar: () async {
                          final v = await elegirCiudad(context, pais: c.pais, actual: c.ciudad, titulo: 'Ciudad de la liga');
                          if (v != null && v != c.ciudad && context.mounted) await guardarLiga(context, c, {'ciudad': v});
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
                // Eliminar la liga (Victor, 18-12-2026): solo Pivots a cargo de la liga.
                if (sesion.tieneArea('liga'))
                  GrupoAjustes(
                    filas: [
                      FilaAjuste(
                        icono: Symbols.delete_forever_rounded,
                        titulo: 'Eliminar la liga',
                        peligro: true,
                        alTocar: () => eliminarLaLiga(context, sesion, c.nombreLiga),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Elige el logo de la liga (Victor, 2026-12-12): subir uno propio o usar el de
/// cualquiera de sus equipos. El propio manda; si no hay, se usa el del equipo
/// elegido y, sin elegir, el del primero en el orden de Equipos. Devuelve true
/// si guardó algo.
Future<bool> elegirLogoDeLaLiga(BuildContext context, Sesion sesion, ConfigLiga c, List<Map<String, dynamic>> equipos) async {
  final p = context.pivot;
  final actual = logoDeLaLiga(propio: c.logo, elegido: c.logoEquipo, equipos: equipos);
  final ahora = c.logo.trim().isNotEmpty
      ? 'Ahora usa tu logo propio.'
      : (actual.equipo.isEmpty ? 'Ahora no hay logo: ningún equipo tiene el suyo.' : 'Ahora usa el logo de ${actual.equipo}.');
  final opcion = await abrirHoja<String>(
    context,
    builder: (s) => ListView(
      shrinkWrap: true,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              LogoEquipo(nombre: 'Liga', url: actual.url, tamano: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Logo de la liga', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(ahora, style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                  ],
                ),
              ),
            ],
          ),
        ),
        ListTile(
          leading: const Icon(Symbols.add_photo_alternate_rounded),
          title: const Text('Subir un logo propio'),
          onTap: () => Navigator.of(s).pop('subir'),
        ),
        if (c.logo.trim().isNotEmpty)
          ListTile(leading: const Icon(Symbols.hide_image_rounded), title: const Text('Quitar el logo propio'), onTap: () => Navigator.of(s).pop('quitar')),
        if (equipos.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
            child: Text(
              'Usar el logo de un equipo',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.4, color: p.textoSecundario),
            ),
          ),
          for (final t in equipos)
            ListTile(
              leading: LogoEquipo(nombre: '${t['nombre']}', url: '${t['logo'] ?? ''}', tamano: 36),
              title: Text('${t['nombre']}'),
              subtitle: '${t['logo'] ?? ''}'.trim().isEmpty ? const Text('Todavía no tiene logo') : null,
              selected: c.logo.trim().isEmpty && actual.equipo.isNotEmpty && actual.equipo == '${t['nombre']}',
              onTap: () => Navigator.of(s).pop('equipo:${t['id'] ?? ''}'),
            ),
          if (c.logo.trim().isNotEmpty && equipos.any((t) => '${t['logo'] ?? ''}'.trim().isNotEmpty))
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Text(
                'Al elegir un equipo se quita el logo propio: el del equipo elegido es el que se ve.',
                style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
              ),
            ),
          if (c.logoEquipo.trim().isNotEmpty)
            ListTile(
              leading: const Icon(Symbols.restart_alt_rounded),
              title: const Text('Volver al logo del primer equipo'),
              onTap: () => Navigator.of(s).pop('primero'),
            ),
        ],
      ],
    ),
  );
  if (opcion == null || !context.mounted) return false;
  try {
    if (opcion == 'subir') {
      final url = await elegirYSubirLogo(context, sesion, 'liga');
      if (url == null || url.isEmpty || !context.mounted) return false;
      await guardarLiga(context, c, {'logo': url});
    } else if (opcion == 'quitar') {
      await guardarLiga(context, c, {'logo': ''});
    } else if (opcion == 'primero') {
      await guardarLiga(context, c, {'logo': '', 'logoEquipo': ''});
    } else if (opcion.startsWith('equipo:')) {
      // El logo de ese equipo pasa a ser el de la liga: se quita el propio para
      // que se vea (el equipo queda elegido y vuelve si se quita el propio).
      await guardarLiga(context, c, {'logo': '', 'logoEquipo': opcion.substring('equipo:'.length)});
    }
  } catch (e) {
    if (context.mounted) {
      Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo guardar el logo. Revisa tu conexión.', error: true);
    }
    return false;
  }
  return true;
}

/// Elige el nombre visible de la liga (Victor, 2026-12-16): el de uno de sus
/// equipos o uno escrito a mano. Si no se guarda nada, queda el de creación.
Future<void> elegirNombreDeLaLiga(BuildContext context, Sesion sesion, ConfigLiga c, List<Map<String, dynamic>> equipos) async {
  final p = context.pivot;
  final actual = c.nombreLiga;
  final opcion = await abrirHoja<String>(
    context,
    builder: (s) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Nombre de la liga', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(actual.isEmpty ? 'Ahora no tiene nombre.' : 'Ahora se llama $actual.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
              ],
            ),
          ),
          ListTile(leading: const Icon(Symbols.edit_rounded), title: const Text('Escribir un nombre'), onTap: () => Navigator.of(s).pop('texto')),
          if (equipos.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
              child: Text(
                'Usar el nombre de un equipo',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.4, color: p.textoSecundario),
              ),
            ),
            for (final t in equipos)
              ListTile(
                leading: Icon(Symbols.groups_rounded, color: p.textoSecundario),
                title: Text('${t['nombre']}'),
                trailing: actual == '${t['nombre']}' ? Icon(Symbols.check_rounded, color: p.marcaTexto) : null,
                onTap: () => Navigator.of(s).pop('equipo:${t['nombre']}'),
              ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (opcion == null || !context.mounted) return;
  String? nombre;
  if (opcion == 'texto') {
    nombre = await editarTexto(
      context,
      titulo: 'Nombre de la liga',
      valor: actual,
      maxLength: 60,
      ayuda: 'Este es el nombre que se ve en Mis ligas y en Ligas en Pivot.',
      validar: (v) => v.trim().isEmpty ? 'Escribe el nombre de la liga.' : null,
    );
  } else if (opcion.startsWith('equipo:')) {
    nombre = opcion.substring('equipo:'.length);
  }
  if (nombre == null || !context.mounted) return;
  nombre = nombre.trim();
  if (nombre.isEmpty || nombre == c.nombreLiga) return;
  await guardarLiga(context, c, {'nombreLiga': nombre});
}

/// Eliminar la liga (Victor, 18-12-2026): se confirma escribiendo el nombre.
/// Nadie puede volver a entrar; a los 30 días se borra todo.
Future<void> eliminarLaLiga(BuildContext context, Sesion sesion, String nombre) async {
  // Solo si no queda nadie más (Victor, 18-12-2026): se pregunta antes de
  // pedir el nombre.
  try {
    await sesion.api.post('eliminarLiga', {'adminToken': sesion.adminToken, 'verificar': true});
  } on ApiException catch (e) {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('No se puede eliminar todavía'),
        content: Text('${e.message}\n\nLas ligas que dejan de usarse se archivan solas.'),
        actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('Entendido'))],
      ),
    );
    return;
  } catch (_) {
    if (context.mounted) Avisos(context).mostrar('No se pudo revisar la liga. Revisa tu conexión.');
    return;
  }
  if (!context.mounted) return;
  final si = await abrirFormulario<bool>(context, pieFijo: true, builder: (_) => _HojaEliminarLiga(nombre: nombre));
  if (si != true || !context.mounted) return;
  try {
    final r = await sesion.api.post('eliminarLiga', {'adminToken': sesion.adminToken, 'confirmacion': nombre});
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo eliminar la liga.'}');
    if (!context.mounted) return;
    Navigator.of(context).popUntil((r) => r.isFirst);
    await sesion.cerrar();
  } catch (e) {
    if (context.mounted) Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo eliminar la liga. Revisa tu conexión.');
  }
}

class _HojaEliminarLiga extends StatefulWidget {
  const _HojaEliminarLiga({required this.nombre});
  final String nombre;

  @override
  State<_HojaEliminarLiga> createState() => _HojaEliminarLigaState();
}

class _HojaEliminarLigaState extends State<_HojaEliminarLiga> {
  String _texto = '';

  @override
  Widget build(BuildContext context) {
    final ok = _texto.trim().toLowerCase() == widget.nombre.trim().toLowerCase();
    return HojaBase(
      titulo: 'Eliminar la liga',
      ayuda:
          'A los 30 días se borran todos los datos (personas, pagos, asistencias, eventos). Hasta entonces se puede recuperar escribiendo a Pivot.\n\n'
          'Para confirmar, escribe el nombre de la liga: ${widget.nombre}',
      hayCambios: _texto.isNotEmpty,
      accion: ('Eliminar la liga', ok ? () => Navigator.of(context).pop(true) : null),
      child: TextField(
        autofocus: true,
        autocorrect: false,
        onChanged: (v) => setState(() => _texto = v),
        decoration: const InputDecoration(labelText: 'Nombre de la liga'),
      ),
    );
  }
}
