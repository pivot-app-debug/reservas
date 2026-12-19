import '../core/plan_pro.dart';

import 'dart:convert';

import 'package:flutter/material.dart';

import '../core/encabezado_seccion.dart' show TarjetaCrear;

import '../core/vidrio.dart' show altoBarra, aireArriba;

import '../core/banner_ayuda.dart';
import '../core/config_liga.dart';
import '../pivots/editores_liga.dart';
import '../pivots/avisos_screen.dart';
import '../ajustes/componentes.dart' show SubAjustes, abrirFormulario;

import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/iconos_marca.dart';
import '../core/tema.dart';
import '../sesion/sesion.dart';
import '../core/esqueleto.dart';
import '../core/movimiento.dart';
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

/// Un enlace de la comunidad (grupo de WhatsApp, Instagram…).
class EnlaceComunidad {
  const EnlaceComunidad(this.red, this.nombre, this.url);
  final String red, nombre, url;
  Map<String, String> get json => {'red': red, 'nombre': nombre, 'url': url};

  static final redes = {
    'whatsapp': ('WhatsApp', IconosMarca.whatsapp),
    'instagram': ('Instagram', IconosMarca.instagram),
    'facebook': ('Facebook', IconosMarca.facebook),
    'messenger': ('Messenger', IconosMarca.messenger),
    'telegram': ('Telegram', IconosMarca.telegram),
    'signal': ('Signal', IconosMarca.signal),
    'discord': ('Discord', IconosMarca.discord),
    'tiktok': ('TikTok', IconosMarca.tiktok),
    'youtube': ('YouTube', IconosMarca.youtube),
    'web': ('Sitio web', Symbols.public_rounded),
    'correo': ('Correo', Symbols.mail_outline_rounded),
    'otro': ('Otro', Symbols.link_rounded),
  };
  IconData get icono => (redes[red] ?? redes['otro']!).$2;
  String get nombreRed => (redes[red] ?? redes['otro']!).$1;
  String get accion => red == 'whatsapp' ? 'Unirse' : 'Abrir';

  /// Nombre a mostrar: sin el genérico "Grupo de WhatsApp" de los que se
  /// guardaron antes (Victor, 2026-12-07); si no queda nada, el de la red.
  String get nombreVisible {
    var t = nombre.replaceFirst(RegExp(r'^\s*grupo de whatsapp\s*[:\-·]?\s*', caseSensitive: false), '').trim();
    t = t.replaceFirst(RegExp(r'^\s*de\s+', caseSensitive: false), '').trim();
    return t.isEmpty ? nombreRed : t;
  }

  /// Del texto que se comparte ("Abre este enlace para unirte a mi grupo de
  /// WhatsApp: https://chat.whatsapp.com/…") se queda solo con el enlace.
  static String limpiar(String v) {
    final t = v.trim();
    final m = RegExp(r'https?://\S+', caseSensitive: false).allMatches(t).toList();
    return m.isEmpty ? t : m.last.group(0)!;
  }

  /// Reconoce la red por el enlace pegado (Victor, 2026-11-12).
  static String detectar(String url) {
    final u = url.toLowerCase();
    if (u.contains('whatsapp.com') || u.contains('wa.me') || esTelefono(url)) return 'whatsapp';
    if (u.contains('t.me/') || u.contains('telegram.')) return 'telegram';
    if (u.contains('signal.group') || u.contains('signal.me')) return 'signal';
    if (u.contains('discord.gg') || u.contains('discord.com')) return 'discord';
    if (u.contains('instagram.com')) return 'instagram';
    if (u.contains('m.me/') || u.contains('messenger.com')) return 'messenger';
    if (u.contains('facebook.com') || u.contains('fb.com') || u.contains('fb.me')) return 'facebook';
    if (u.contains('tiktok.com')) return 'tiktok';
    if (u.contains('youtube.com') || u.contains('youtu.be')) return 'youtube';
    if (u.contains('@') && !u.contains('/')) return 'correo';
    if (u.contains('.')) return 'web';
    return 'otro';
  }

  /// Un número de teléfono suelto (ej. +593 99 869 0423 o 0998690423).
  static bool esTelefono(String v) {
    final d = v.replaceAll(RegExp(r'[\s\-().]'), '');
    return RegExp(r'^\+?\d{8,15}$').hasMatch(d);
  }

  /// WhatsApp: grupos (chat.whatsapp.com), wa.me o un número → enlace que abre
  /// el chat. En Ecuador, 09… pasa a 5939… (Victor, 2026-11-13).
  static String normalizarWhatsapp(String v, {String prefijoPais = '593'}) {
    final t = v.trim();
    if (!esTelefono(t)) return t;
    var d = t.replaceAll(RegExp(r'[^\d]'), '');
    if (!t.startsWith('+') && d.startsWith('0')) d = '$prefijoPais${d.substring(1)}';
    return 'https://wa.me/$d';
  }

  /// Nombre sugerido para la red reconocida.
  static String nombreSugerido(String red) => switch (red) {
    // Sin nombre genérico: que se ponga el del grupo (Victor, 2026-12-06).
    'whatsapp' => '',
    'correo' => 'Correo de la liga',
    'web' => 'Sitio web',
    _ => (redes[red] ?? redes['otro']!).$1,
  };
}

/// Redes y grupos de la liga (Victor, 2026-11-08; etapa 3). Toda persona
/// con sesión los ve; Pivots los editan.
class ComunidadRepo extends ChangeNotifier {
  ComunidadRepo._(this.sesion) : _usuario = sesion.nombre;
  final Sesion sesion;
  final String? _usuario;
  static ComunidadRepo? _instancia;
  static ComunidadRepo de(Sesion s) {
    // Otra persona en el mismo navegador: nada de lo de la anterior queda en memoria.
    if (_instancia == null || !identical(_instancia!.sesion, s) || _instancia!._usuario != s.nombre) _instancia = ComunidadRepo._(s);
    return _instancia!;
  }

  bool get esPivot => sesion.esAdmin && sesion.adminToken != null;
  List<EnlaceComunidad> enlaces = [];
  bool cargado = false;
  String? error;

  Future<void> cargar() async {
    try {
      final r = await sesion.api.get('getComunidad', {if (esPivot) 'adminToken': sesion.adminToken});
      enlaces = [
        for (final e in (r['enlaces'] as List? ?? const []))
          if (e is Map) EnlaceComunidad('${e['red']}', '${e['nombre']}', '${e['url']}'),
      ];
      cargado = true;
      error = null;
    } catch (e) {
      error = e is ApiException ? e.message : 'No se pudo cargar. Revisa tu conexión.';
    }
    notifyListeners();
  }

  Future<void> guardar(List<EnlaceComunidad> lista) async {
    final r = await sesion.api.post('adminGuardarComunidad', {
      'adminToken': sesion.adminToken,
      'enlaces': jsonEncode([for (final e in lista) e.json]),
    });
    if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo guardar.'}');
    await cargar();
  }
}

Future<void> abrirEnlace(BuildContext context, String url) async {
  final ok = await launchUrl(
    Uri.parse(url.startsWith('mailto:') ? url : EnlaceComunidad.limpiar(url)),
    mode: LaunchMode.externalApplication,
  ).catchError((_) => false);
  if (!ok && context.mounted) {
    Avisos(context).mostrar('No se pudo abrir el enlace.', error: true);
  }
}

/// Comunidad en Equipo (rediseño, Victor 2026-11-12): cuadrícula de 2
/// columnas con ícono y nombre; tocar abre el enlace. Pivots: siempre
/// tienen el mosaico "Agregar" y al tocar uno eligen abrir, editar o
/// eliminar (Victor, 2026-11-13: sin lápiz).
class ComunidadScreen extends StatefulWidget {
  const ComunidadScreen({super.key, required this.repo, this.embebida = false});
  final ComunidadRepo repo;

  /// Dentro de la pestaña Redes de Liga: sin barra propia.
  final bool embebida;

  @override
  State<ComunidadScreen> createState() => _ComunidadScreenState();
}

class _ComunidadScreenState extends State<ComunidadScreen> {
  ComunidadRepo get repo => widget.repo;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    repo.cargar();
  }

  Future<void> _guardar(List<EnlaceComunidad> nueva) async {
    setState(() => _guardando = true);
    try {
      await repo.guardar(nueva);
    } catch (e) {
      if (mounted) {
        Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo guardar. Revisa tu conexión.', error: true);
      }
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _editar([int? i]) async {
    final r = await mostrarHojaEnlace(context, actual: i == null ? null : repo.enlaces[i]);
    if (r == null || !mounted) return;
    // Grupos de WhatsApp: solo con Pro (Victor, 19-12-2026).
    if (r.red == 'whatsapp' && await bloqueadoPro(context, repo.sesion, FuncionPro.whatsapp)) return;
    if (!mounted) return;
    final nueva = [...repo.enlaces];
    i == null ? nueva.add(r) : nueva[i] = r;
    await _guardar(nueva);
  }

  Future<void> _opciones(int i) async {
    final e = repo.enlaces[i];
    final r = await abrirHoja<String>(
      context,
      builder: (hoja) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Row(
                children: [
                  Icon(e.icono),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(e.nombre, style: Theme.of(hoja).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
            ListTile(leading: const Icon(Symbols.open_in_new_rounded), title: Text(e.accion), onTap: () => Navigator.of(hoja).pop('abrir')),
            ListTile(leading: const Icon(Symbols.edit_rounded), title: const Text('Editar'), onTap: () => Navigator.of(hoja).pop('editar')),
            ListTile(leading: const Icon(Symbols.delete_outline_rounded), title: const Text('Eliminar'), onTap: () => Navigator.of(hoja).pop('eliminar')),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (r == 'abrir') await abrirEnlace(context, e.url);
    if (r == 'editar') await _editar(i);
    if (r == 'eliminar') await _quitar(i);
  }

  Future<void> _quitar(int i) async {
    final e = repo.enlaces[i];
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('¿Eliminar "${e.nombre}"?'),
        content: const Text('Dejará de verse en Comunidad.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(d).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(d).pop(true), child: const Text('Eliminar')),
        ],
      ),
    );
    if (ok == true) await _guardar([...repo.enlaces]..removeAt(i));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      // El contenido pasa por detrás de la barra (Victor, 2026-12-11).
      extendBodyBehindAppBar: true,
      appBar: widget.embebida
          ? null
          : BarraPivot(
              title: const Text('Comunidad', style: TextStyle(fontWeight: FontWeight.w700)),
              ocupado: _guardando,
            ),
      body: ListenableBuilder(
        listenable: repo,
        builder: (context, _) {
          final Widget cuerpo;
          if (!repo.cargado && repo.error == null) {
            cuerpo = const Esqueleto(forma: FormaEsqueleto.tarjetas, key: ValueKey('c'));
          } else if (!repo.cargado) {
            cuerpo = Center(key: const ValueKey('e'), child: Text(repo.error!));
          } else {
            // Dos secciones marcadas. Ligas en Pivot y su panel viven en
            // Ajustes de la liga (Victor, 2026-12-16).
            final n = repo.enlaces.length;
            const deGrupo = {'whatsapp', 'telegram', 'signal', 'discord', 'messenger'};
            final grupos = [
              for (final (i, e) in repo.enlaces.indexed)
                if (deGrupo.contains(e.red)) (i, e),
            ];
            final redes = [
              ...grupos,
              for (final (i, e) in repo.enlaces.indexed)
                if (!deGrupo.contains(e.red)) (i, e),
            ];
            Widget titulo(String t, {Widget? accion}) => Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 0, 8),
              child: Row(
                children: [
                  Expanded(child: Text(t, style: PivotEstilos.tituloSeccion(p))),
                  ?accion,
                ],
              ),
            );
            cuerpo = ListView(
              key: const ValueKey('lista'),
              padding: EdgeInsets.fromLTRB(16, widget.embebida ? altoBarra(context) : aireArriba(context), 16, aireAbajo(context)),
              children: [
                // Explicación de Comunidad, del canal y de quién ve qué
                // (Victor, 2026-12-16).
                const BannerAyuda(
                  clave: 'ayuda.comunidad',
                  titulo: '¿Qué hay en Comunidad?',
                  texto: 'Aquí la liga reúne sus grupos y redes para que todo el equipo los encuentre en un solo lugar. Toca uno para abrirlo en su app.',
                  margenAbajo: 0,
                  pasos: [
                    (
                      Symbols.groups_2_rounded,
                      'Cada grupo o red es un enlace. Los Pivots los agregan con el botón +: pegan el enlace, Pivot reconoce la red y le ponen un nombre. Mantén presionado uno para editarlo o eliminarlo.',
                    ),
                    (
                      Symbols.visibility_rounded,
                      'Todas las personas de la liga con sesión ven los grupos y redes. Solo los Pivots pueden agregarlos, editarlos o eliminarlos.',
                    ),
                    (
                      Symbols.chat_rounded,
                      'Canal de comunicación: es la app con la que se abre el botón para escribirle a una persona desde su ficha. Si eliges WhatsApp, ese botón abre WhatsApp; si eliges Solo teléfono, abre el marcador para llamar. Así cada liga usa la app con la que ya escribe a su equipo.',
                    ),
                    (
                      Symbols.info_rounded,
                      'El canal no cambia los avisos ni lo que se ve en Comunidad: solo define con qué app se abre el contacto directo. Esa opción solo la ven y editan los Pivots.',
                    ),
                  ],
                ),
                titulo(
                  'COMUNIDADES',
                  accion: repo.esPivot
                      ? IconButton(
                          tooltip: 'Agregar un grupo o red',
                          onPressed: _guardando ? null : () => _editar(),
                          icon: Icon(Symbols.add_rounded, color: p.marcaTexto),
                        )
                      : null,
                ),
                if (n == 0)
                  repo.esPivot
                      ? TarjetaCrear(
                          icono: Symbols.groups_2_rounded,
                          titulo: 'Todavía no hay grupos ni redes',
                          texto: 'Agrega los grupos y redes de la liga para que todo el equipo los encuentre aquí.',
                          boton: 'Agregar un grupo o red',
                          alTocar: _guardando ? null : () => _editar(),
                        )
                      // Quien no es Pivot ve la misma tarjeta, sin botón
                      // (Victor, 2026-12-13).
                      : TarjetaCrear(
                          icono: Symbols.groups_2_rounded,
                          titulo: 'Todavía no hay grupos ni redes',
                          texto: 'Cuando la liga agregue sus grupos y redes, los verás aquí.',
                        )
                else ...[
                  // Por tipo (Victor, 2026-12-06): grupos en filas grandes y redes
                  // como íconos redondos, en lugar de mosaicos mezclados.
                  // Grupos y redes juntos como íconos redondos, para que ocupen poco
                  // (Victor, 2026-12-06); primero los grupos.
                  if (redes.isNotEmpty) ...[
                    // En una fila que se desliza con fade en los bordes (Victor, 2026-12-08).
                    SizedBox(
                      height: 104,
                      child: BordesDifuminados(
                        sangria: 16,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: redes.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 14),
                          itemBuilder: (_, k) {
                            final (i, e) = redes[k];
                            return InkWell(
                              borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                              onTap: _guardando ? null : () => abrirEnlace(context, e.url),
                              onLongPress: repo.esPivot && !_guardando ? () => _opciones(i) : null,
                              child: SizedBox(
                                width: 72,
                                child: Column(
                                  children: [
                                    _IconoRed(red: e.red, icono: e.icono, tamano: 56),
                                    const SizedBox(height: 6),
                                    Text(
                                      e.nombreVisible,
                                      maxLines: 2,
                                      textAlign: TextAlign.center,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12.5, height: 1.2, color: p.texto),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    if (repo.esPivot)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text('Mantén presionado un grupo o una red para editarlo.', style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
                      ),
                  ],
                ],
                // Lo de Pivots junto, en una tarjeta (Victor, 2026-12-06).
                if (repo.esPivot) ...[
                  const SizedBox(height: 16),
                  Material(
                    color: p.tarjeta,
                    borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        _FilaCanal(sesion: repo.sesion),
                        if (repo.sesion.tieneArea('liga')) ...[
                          const SizedBox(height: 2),
                          ListTile(
                            leading: Icon(Symbols.campaign_rounded, color: p.marcaTexto),
                            title: const Text('Avisos al equipo'),
                            subtitle: Text(esPro(repo.sesion) ? 'Enviar ahora o programar' : 'Disponible en Pro'),
                            trailing: esPro(repo.sesion) ? const Icon(Symbols.chevron_right_rounded) : const EtiquetaPro(),
                            onTap: () => esPro(repo.sesion)
                                ? SubAjustes.abrir<void>(context, AvisosScreen(sesion: repo.sesion))
                                : abrirCandadoPro(context, FuncionPro.avisos, sesion: repo.sesion),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            );
          }
          return AnimatedSwitcher(duration: Movimiento.medio, child: cuerpo);
        },
      ),
    );
  }
}

/// Canal con el que se escribe a las personas desde su ficha (Pivots).
class _FilaCanal extends StatelessWidget {
  const _FilaCanal({required this.sesion});
  final Sesion sesion;

  @override
  Widget build(BuildContext context) {
    final c = ConfigLiga.de(sesion);
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => ListTile(
        leading: Icon(c.icono, color: context.pivot.marcaTexto),
        title: const Text('Canal de comunicación'),
        subtitle: Text(c.nombreCanal),
        trailing: const Icon(Symbols.chevron_right_rounded),
        onTap: () => elegirLiga(
          context,
          c,
          'Canal de comunicación',
          ConfigLiga.canales,
          c.canal,
          'canal',
          ayuda: 'La app que se abre para escribirle a una persona desde su ficha. Por ejemplo, WhatsApp abre WhatsApp y Solo teléfono abre el marcador para llamar.',
        ),
      ),
    );
  }
}

/// Ícono de una red con su degradado.
class _IconoRed extends StatelessWidget {
  const _IconoRed({required this.red, required this.icono, this.tamano = 42});
  final String red;
  final IconData icono;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final (degradado, sobre) = PivotPaleta.seccion(red == 'whatsapp' ? 'notificaciones' : 'privacidad', Theme.of(context).brightness);
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        gradient: degradado,
        // Cuadrito de ícono totalmente redondo (DISENO.md 0).
        shape: BoxShape.circle,
      ),
      child: Icon(icono, color: sobre, size: tamano * 0.5),
    );
  }
}

/// Hoja para agregar o editar un enlace: se pega el enlace y la red se
/// reconoce sola; la fila de íconos solo corrige si hace falta.
Future<EnlaceComunidad?> mostrarHojaEnlace(BuildContext context, {EnlaceComunidad? actual}) {
  final url = TextEditingController(text: actual?.url.replaceFirst('mailto:', '') ?? '');
  final nombre = TextEditingController(text: actual?.nombre ?? '');
  var red = actual?.red ?? 'otro';
  var nombreTocado = actual != null;
  return abrirFormulario<EnlaceComunidad>(
    context,
    builder: (hoja) => StatefulBuilder(
      builder: (hoja, refrescar) {
        final p = hoja.pivot;
        void alCambiarEnlace(String v) {
          final r = EnlaceComunidad.detectar(v.trim());
          refrescar(() {
            red = v.trim().isEmpty ? 'otro' : r;
            if (!nombreTocado) nombre.text = v.trim().isEmpty ? '' : EnlaceComunidad.nombreSugerido(red);
          });
        }

        return Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(hoja).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(actual == null ? 'Agregar a Comunidad' : 'Editar enlace', style: Theme.of(hoja).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Pega el enlace del grupo o la red; la reconocemos sola.', style: TextStyle(color: p.textoSecundario)),
              const SizedBox(height: 16),
              TextField(
                controller: url,
                autofocus: actual == null,
                keyboardType: TextInputType.url,
                onChanged: alCambiarEnlace,
                decoration: InputDecoration(
                  labelText: 'Enlace, número o correo',
                  prefixIcon: AnimatedSwitcher(
                    duration: Movimiento.corto,
                    child: Icon((EnlaceComunidad.redes[red] ?? EnlaceComunidad.redes['otro']!).$2, key: ValueKey(red)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: nombre,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => nombreTocado = true,
                decoration: const InputDecoration(labelText: 'Nombre del grupo o la red', hintText: 'Ej. Quindes general'),
              ),
              const SizedBox(height: 14),
              Text('Red', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
              const SizedBox(height: 6),
              SizedBox(
                height: 44,
                // Se desvanece en los bordes y llega al borde de la pantalla (Victor, 2026-12-09).
                child: BordesDifuminados(
                  sangria: 20,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      for (final e in EnlaceComunidad.redes.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Tooltip(
                            message: e.value.$1,
                            child: Material(
                              color: red == e.key ? p.marca : p.suave,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () => refrescar(() => red = e.key),
                                child: SizedBox(width: 44, height: 44, child: Icon(e.value.$2, size: 20, color: red == e.key ? p.sobreMarca : p.sobreSuave)),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () {
                  if (url.text.trim().isEmpty) return;
                  final n = nombre.text.trim().isNotEmpty
                      ? nombre.text.trim()
                      : (EnlaceComunidad.nombreSugerido(red).isNotEmpty
                            ? EnlaceComunidad.nombreSugerido(red)
                            : (EnlaceComunidad.redes[red] ?? EnlaceComunidad.redes['otro']!).$1);
                  final limpio = EnlaceComunidad.limpiar(url.text);
                  final enlace = red == 'whatsapp' ? EnlaceComunidad.normalizarWhatsapp(limpio) : limpio;
                  Navigator.of(hoja).pop(EnlaceComunidad(red, n, enlace));
                },
                child: Text(actual == null ? 'Agregar' : 'Guardar'),
              ),
            ],
          ),
        );
      },
    ),
  );
}
