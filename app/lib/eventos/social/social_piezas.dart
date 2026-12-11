import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/tema.dart';
import '../widgets_comunes.dart';
import 'social_repo.dart';
import 'social_widgets.dart';
import '../../core/movimiento.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../../core/dialogo.dart';

/// Piezas nuevas del "Social o fiesta" (Victor, 2026-11-20): encabezado,
/// playlist, dress code, qué traer, homenaje (mensajes y regalo entre todxs),
/// premios y los mensajes para la persona homenajeada. Lo que cada quien ve ya
/// viene filtrado del servidor (la vista neutral no trae nada del homenaje).

/// Nombre, "Sorpresa para X", descripción y estado de la aprobación.
class EncabezadoSocial extends StatelessWidget {
  const EncabezadoSocial({super.key, required this.estado});
  final EstadoSocial estado;

  /// Sin tarjeta ni botón de editar (Victor, 2026-11-20: se edita desde el
  /// botón del evento): solo avisos de sorpresa y de aprobación, si los hay.
  /// La descripción ya está en el detalle del evento.
  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final e = estado;
    final aprobacion = switch (e.estadoAprobacion) {
      'por_aprobar' => 'Esperando la aprobación de un Pivot. Solo quienes organizan lo ven por ahora.',
      'rechazado' => 'Un Pivot pidió cambios${e.rechazoMotivo.isEmpty ? '' : ': ${e.rechazoMotivo}'}. Edítalo y envíalo de nuevo.',
      _ => null,
    };
    if (e.sorpresa == null && aprobacion == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (aprobacion != null) Text(aprobacion, style: TextStyle(color: p.sobreSuave)),
          if (aprobacion != null && e.sorpresa != null) const SizedBox(height: 8),
          if (e.sorpresa != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Symbols.visibility_off_rounded, size: 20, color: p.marcaTexto),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${e.sorpresa}. Las personas homenajeadas y quienes no deben enterarse lo ven con otro nombre. No le cuentes.',
                    style: TextStyle(color: p.sobreSuave),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

Future<void> _abrir(BuildContext context, String link) async {
  final u = Uri.tryParse(link);
  if (u == null || !await launchUrl(u, mode: LaunchMode.externalApplication)) {
    if (context.mounted) avisarSocial(context, 'No se pudo abrir el enlace.');
  }
}

class PlaylistTarjeta extends StatefulWidget {
  const PlaylistTarjeta({super.key, required this.datos, this.alEditar, this.vista});
  final Map<String, dynamic> datos;

  /// Lápiz para quien organiza (Victor, 2026-11-20).
  final VoidCallback? alEditar;

  /// Carga nombre, portada y canciones (solo Spotify; Victor, 2026-12-05).
  final Future<Map<String, dynamic>> Function(String link)? vista;

  @override
  State<PlaylistTarjeta> createState() => _PlaylistTarjetaState();
}

class _PlaylistTarjetaState extends State<PlaylistTarjeta> {
  Map<String, dynamic>? _vista;
  bool _todas = false;
  String _cargado = '';

  void _cargar() {
    final link = '${widget.datos['link'] ?? ''}';
    if (link.isEmpty || widget.vista == null || link == _cargado) return;
    _cargado = link;
    widget.vista!(link).then((r) {
      if (mounted && r['exito'] == true) setState(() => _vista = r);
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    _cargar();
    final p = context.pivot;
    final link = '${widget.datos['link'] ?? ''}';
    final nota = '${widget.datos['nota'] ?? ''}';
    final v = _vista;
    final canciones = [for (final c in (v?['canciones'] as List? ?? const [])) Map<String, dynamic>.from(c as Map)];
    // En su subsección se ve toda la lista y las acciones van fijas en la barra (Victor, 2026-12-05).
    final subseccion = SinMarcoSocial.de(context);
    final visibles = _todas || subseccion ? canciones : canciones.take(5).toList();
    final portada = '${v?['portada'] ?? ''}';
    final servicio = servicioPlaylist(link);
    final escuchar = servicio == null ? 'Escuchar' : 'Escuchar en $servicio';
    void compartir() => SharePlus.instance.share(ShareParams(text: '¡Agrega tus canciones a la playlist de la fiesta! $link'));
    // En la barra solo el lápiz; agregar, escuchar, compartir e info van junto
    // a la portada, en una cabecera fija que se achica al bajar (Victor, 2026-12-06).
    final barra = widget.alEditar == null ? null : botonRedondoSocial(icono: Symbols.edit_rounded, alTocar: widget.alEditar, tooltip: 'Editar');
    final marco = SinMarcoSocial.marco(context);
    if (subseccion && marco?.cabecera != null && link.isNotEmpty) {
      Widget cabecera(bool compacta) {
        final tam = compacta ? 44.0 : 72.0;
        // Tarjeta flotante, sin franja de fondo (estilo expresivo, 2026-12-11).
        // Va dentro de la lista de la subsección (ya tiene su margen lateral),
        // así se desplaza con las canciones (Victor, 2026-12-11).
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Container(
            decoration: BoxDecoration(color: p.tarjeta, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            padding: EdgeInsets.fromLTRB(12, compacta ? 6 : 10, 4, compacta ? 6 : 10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(PivotRadios.chip),
                  child: AnimatedContainer(
                    duration: Movimiento.medio,
                    curve: Movimiento.curva,
                    width: tam,
                    height: tam,
                    color: p.suave,
                    child: portada.isEmpty
                        ? Icon(Symbols.queue_music_rounded, color: p.sobreSuave)
                        : Image.network(
                            portada,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Icon(Symbols.queue_music_rounded, color: p.sobreSuave),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // El nombre ya está en la barra (Victor, 2026-12-06).
                      Text(
                        v == null ? (servicio ?? 'Playlist') : '${canciones.length} ${canciones.length == 1 ? 'canción' : 'canciones'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: compacta ? 14 : 15, fontWeight: FontWeight.w700, color: p.texto),
                      ),
                    ],
                  ),
                ),
                IconButton(tooltip: 'Agregar canciones', icon: const Icon(Symbols.playlist_add_rounded), onPressed: () => _abrir(context, link)),
                IconButton(tooltip: escuchar, icon: const Icon(Symbols.play_circle_rounded), onPressed: () => _abrir(context, link)),
                IconButton(tooltip: 'Compartir', icon: const Icon(Symbols.ios_share_rounded), onPressed: compartir),
              ],
            ),
          ),
        );
      }

      WidgetsBinding.instance.addPostFrameCallback((_) => marco!.cabecera!.value = cabecera);
    }
    final notaTexto = nota.isEmpty ? null : Text(nota, style: TextStyle(height: 1.4, color: p.texto));
    return TarjetaSocial(
      titulo: v?['nombre'] == null ? 'Playlist colaborativa' : 'Playlist ${v!['nombre']}',
      icono: Symbols.queue_music_rounded,
      accion: subseccion
          ? barra
          : (widget.alEditar == null ? null : botonRedondoSocial(icono: Symbols.edit_rounded, alTocar: widget.alEditar, tooltip: 'Editar')),
      children: [
        if (!subseccion) ?notaTexto,
        if (link.isEmpty)
          Text('Quien organiza todavía no compartió el enlace.', style: TextStyle(color: p.textoSecundario))
        else ...[
          if (v == null && servicio != 'Spotify' && subseccion)
            Text(
              'La lista de canciones de esta playlist no se puede mostrar aquí. Ábrela con el botón de escuchar.',
              style: TextStyle(color: p.textoSecundario),
            ),
          AnimatedSize(
            duration: Movimiento.medio,
            curve: Movimiento.curva,
            alignment: Alignment.topCenter,
            child: v == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!subseccion)
                          Row(
                            children: [
                              if (portada.isNotEmpty)
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(PivotRadios.chip),
                                  child: Image.network(portada, width: 56, height: 56, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(width: 56)),
                                ),
                              if (portada.isNotEmpty) const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${v['nombre'] ?? ''}',
                                      style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                                    ),
                                    Text(
                                      canciones.isEmpty
                                          ? 'Todavía no tiene canciones'
                                          : '${canciones.length} ${canciones.length == 1 ? 'canción' : 'canciones'}',
                                      style: TextStyle(fontSize: 13, color: p.textoSecundario),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        // El aviso va en una tarjeta chica arriba de la primera
                        // canción y se pierde al bajar (Victor, 2026-12-06).
                        if (subseccion)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                            decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Symbols.info_rounded, size: 18, color: p.sobreSuave),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'La playlist debe ser pública y colaborativa para que todxs puedan agregar canciones. Si no puedes agregar, contacta a quien la creó.',
                                    style: TextStyle(fontSize: 12.5, height: 1.35, color: p.sobreSuave),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 6),
                        // Tocar una canción abre la playlist (Victor, 2026-12-06).
                        for (final (i, c) in visibles.indexed)
                          InkWell(
                            borderRadius: BorderRadius.circular(PivotRadios.chip),
                            onTap: () => _abrir(context, link),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 28,
                                    child: Text('${i + 1}', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                                  ),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${c['titulo']}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(color: p.texto),
                                        ),
                                        Text(
                                          '${c['artista']}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 12.5, color: p.textoSecundario),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (!subseccion && canciones.length > 5)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: () => setState(() => _todas = !_todas),
                              child: Text(_todas ? 'Ver menos' : 'Ver las ${canciones.length} canciones'),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
          if (subseccion) ...[
            // El texto de quien organiza va después de la última canción.
            if (notaTexto != null) ...[const SizedBox(height: 14), notaTexto],
          ] else ...[
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: FilledButton.icon(
                onPressed: () => _abrir(context, link),
                icon: const Icon(Symbols.playlist_add_rounded),
                label: const Text('Agregar canciones'),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(onPressed: () => _abrir(context, link), icon: const Icon(Symbols.play_arrow_rounded), label: Text(escuchar)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(onPressed: compartir, icon: const Icon(Symbols.ios_share_rounded), label: const Text('Compartir')),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'La playlist debe ser pública y colaborativa. Si no puedes agregar canciones, contacta a quien la creó.',
              style: TextStyle(fontSize: 12, color: p.textoSecundario),
            ),
          ],
        ],
      ],
    );
  }
}

/// Nombre del servicio de música del enlace, para «Escuchar en …».
String? servicioPlaylist(String link) {
  final l = link.toLowerCase();
  if (l.contains('spotify')) return 'Spotify';
  if (l.contains('music.youtube')) return 'YouTube Music';
  if (l.contains('youtube') || l.contains('youtu.be')) return 'YouTube';
  if (l.contains('music.apple') || l.contains('itunes.apple')) return 'Apple Music';
  if (l.contains('deezer')) return 'Deezer';
  if (l.contains('tidal')) return 'Tidal';
  if (l.contains('soundcloud')) return 'SoundCloud';
  if (l.contains('music.amazon') || l.contains('amazon.')) return 'Amazon Music';
  return null;
}

class DressTarjeta extends StatelessWidget {
  const DressTarjeta({super.key, required this.texto, this.alEditar});
  final String texto;
  final VoidCallback? alEditar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return TarjetaSocial(
      titulo: 'Dress code',
      icono: Symbols.checkroom_rounded,
      accion: alEditar == null ? null : botonRedondoSocial(icono: Symbols.edit_rounded, alTocar: alEditar, tooltip: 'Editar'),
      children: [Text(texto.isEmpty ? 'Ven como quieras.' : texto, style: TextStyle(color: p.texto))],
    );
  }
}

/// Lista de qué traer: cada quien se anota (lxs +1 solo ven lo suyo).
class TraerTarjeta extends StatelessWidget {
  const TraerTarjeta({super.key, required this.repo, required this.estado, required this.alCambiar});
  final SocialRepo repo;
  final EstadoSocial estado;
  final VoidCallback alCambiar;

  Future<void> _anotar(BuildContext context, Map<String, dynamic> it) async {
    final detalle = TextEditingController();
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: Text('Llevo: ${it['texto']}'),
        content: TextField(
          controller: detalle,
          autofocus: true,
          maxLength: 80,
          decoration: const InputDecoration(labelText: 'Detalle (opcional)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Anotarme')),
        ],
      ),
    );
    final t = detalle.text;
    detalle.dispose();
    if (ok != true || !context.mounted) return;
    try {
      await repo.anotarTraer('${it['id']}', t);
      alCambiar();
    } catch (e) {
      if (context.mounted) avisarSocial(context, e.toString());
    }
  }

  Future<void> _quitar(BuildContext context, String id) async {
    try {
      await repo.quitarTraer(id);
      alCambiar();
    } catch (e) {
      if (context.mounted) avisarSocial(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final items = estado.traer;
    return TarjetaSocial(
      titulo: 'Qué traer',
      icono: Symbols.checklist_rtl_rounded,
      children: [
        if (!estado.asiste) Text('Confirma tu asistencia para anotarte.', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
        if (items.isEmpty) Text('La lista está vacía por ahora.', style: TextStyle(color: p.textoSecundario)),
        for (final it in items)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${it['texto']}',
                        style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
                      ),
                    ),
                    if (it['cantidad'] != null) Text('${it['anotados']} / ${it['cantidad']}', style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                  ],
                ),
                for (final a in (it['personas'] as List? ?? const []).cast<Map>())
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${a['mio'] == true ? 'Tú' : a['nombre']}${'${a['detalle']}'.isEmpty ? '' : ' · ${a['detalle']}'}',
                          style: TextStyle(fontSize: 13, color: p.texto),
                        ),
                      ),
                      if (a['mio'] == true)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Quitar',
                          icon: const Icon(Symbols.close_rounded, size: 18),
                          onPressed: () => _quitar(context, '${a['id']}'),
                        ),
                    ],
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: it['completo'] == true
                      ? Etiqueta(texto: 'Completado', icono: Symbols.check_circle_rounded)
                      : (it['personas'] as List? ?? const []).any((a) => a is Map && a['mio'] == true)
                      ? const SizedBox.shrink()
                      : TextButton.icon(
                          onPressed: estado.asiste ? () => _anotar(context, it) : null,
                          icon: const Icon(Symbols.add_rounded),
                          label: const Text('Lo llevo'),
                        ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class PremiosTarjeta extends StatelessWidget {
  const PremiosTarjeta({super.key, required this.lista});
  final List<Map<String, dynamic>> lista;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return TarjetaSocial(
      titulo: 'Premios y reconocimientos',
      icono: Symbols.emoji_events_rounded,
      children: [
        if (lista.isEmpty) Text('Todavía no hay premios.', style: TextStyle(color: p.textoSecundario)),
        for (final x in lista)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: Icon(Symbols.star_outline_rounded, color: p.marcaTexto),
            title: Text('${x['premio']}'),
            subtitle: Text('${x['para'] ?? ''}'.isEmpty ? 'Por decidir' : '${x['para']}'),
          ),
      ],
    );
  }
}

/// Homenaje: mensajes de todxs para cada persona homenajeada y el regalo
/// entre todxs (solo se anota quién aporta cuánto; no pasa por Finanzas).
class HomenajeTarjeta extends StatelessWidget {
  const HomenajeTarjeta({super.key, required this.repo, required this.estado, required this.alCambiar, this.alLiberar, this.simbolo});
  final SocialRepo repo;
  final EstadoSocial estado;
  final VoidCallback alCambiar;

  /// Solo para quien organiza: liberar los mensajes antes del evento.
  final VoidCallback? alLiberar;
  final String? simbolo;

  Future<void> _escribir(BuildContext context, Map<String, dynamic> persona, String actual) async {
    final c = TextEditingController(text: actual);
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: Text('Para ${persona['nombre']}'),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 1000,
          maxLines: 6,
          minLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Escribe tu mensaje'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Guardar')),
        ],
      ),
    );
    final t = c.text;
    c.dispose();
    if (ok != true || !context.mounted) return;
    try {
      await repo.mensaje('${persona['username']}', t);
      if (context.mounted) avisarSocial(context, t.trim().isEmpty ? 'Mensaje borrado.' : 'Mensaje guardado. Lo leerá después del evento.');
      alCambiar();
    } catch (e) {
      if (context.mounted) avisarSocial(context, e.toString());
    }
  }

  Future<void> _aportar(BuildContext context, num? actual, num? falta) async {
    final c = TextEditingController(text: actual == null ? '' : cantidadSocial(actual));
    final ok = await mostrarDialogo<bool>(
      context: context,
      builder: (d) => AlertDialog(
        scrollable: true,
        title: const Text('¿Cuánto aportas?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: c,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(prefixText: simbolo, hintText: '0 para quitar tu aporte'),
            ),
            const SizedBox(height: 8),
            Text(
              '${falta == null ? '' : 'Faltan ${montoSocial(falta, simbolo)}. '}Solo se anota: se lo das a quien compra.',
              style: TextStyle(fontSize: 13, color: d.pivot.textoSecundario),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Guardar')),
        ],
      ),
    );
    final n = num.tryParse(c.text.trim().replaceAll(',', '.')) ?? 0;
    c.dispose();
    if (ok != true || !context.mounted) return;
    try {
      await repo.aportarRegalo(n);
      alCambiar();
    } catch (e) {
      if (context.mounted) avisarSocial(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final h = estado.homenaje!;
    final personas = [for (final x in (h['personas'] as List? ?? const [])) Map<String, dynamic>.from(x as Map)];
    final conteo = Map<String, dynamic>.from((h['conteo'] as Map?) ?? const {});
    final mios = Map<String, dynamic>.from((h['mios'] as Map?) ?? const {});
    final regalo = h['regalo'] is Map ? Map<String, dynamic>.from(h['regalo'] as Map) : null;
    return TarjetaSocial(
      titulo: 'Homenaje',
      icono: Symbols.favorite_border_rounded,
      children: [
        Text('Para ${personas.map((x) => x['nombre']).join(', ')}.', style: TextStyle(color: p.texto)),
        if (h['mensajes'] == true) ...[
          const SizedBox(height: 12),
          Text(
            'Mensajes',
            style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
          ),
          Text(
            h['liberados'] == true ? 'Ya los pueden leer.' : 'Los leen después del evento o cuando quien organiza los libere.',
            style: TextStyle(fontSize: 13, color: p.textoSecundario),
          ),
          for (final x in personas)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(mios.containsKey(x['username']) ? Symbols.mark_email_read_rounded : Symbols.edit_note_rounded, color: p.marcaTexto),
              title: Text('${x['nombre']}'),
              subtitle: Text(
                '${conteo[x['username']] ?? 0} ${(conteo[x['username']] ?? 0) == 1 ? 'mensaje' : 'mensajes'}${mios.containsKey(x['username']) ? ' · ya escribiste el tuyo' : ''}',
              ),
              trailing: const Icon(Symbols.chevron_right_rounded),
              onTap: () => _escribir(context, x, '${mios[x['username']] ?? ''}'),
            ),
          if (alLiberar != null && h['liberados'] != true)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(onPressed: alLiberar, icon: const Icon(Symbols.lock_open_rounded), label: const Text('Liberar los mensajes ahora')),
            ),
        ],
        if (regalo != null) ...[
          const SizedBox(height: 12),
          Text(
            'Regalo entre todxs',
            style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
          ),
          if ('${regalo['nota'] ?? ''}'.isNotEmpty) Text('${regalo['nota']}', style: TextStyle(color: p.texto)),
          Text(
            [
              'Juntado: ${montoSocial(regalo['total'] as num? ?? 0, simbolo)}${regalo['tope'] != null ? ' de ${montoSocial(regalo['tope'] as num, simbolo)}' : ''}',
              if (regalo['compra'] is Map) 'Compra: ${(regalo['compra'] as Map)['nombre']}',
            ].join(' · '),
            style: TextStyle(fontSize: 13, color: p.textoSecundario),
          ),
          if (regalo['tope'] != null) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(PivotRadios.chip),
              child: TweenAnimationBuilder<double>(
                tween: Tween(
                  begin: 0,
                  end: ((regalo['tope'] as num) <= 0 ? 0 : ((regalo['total'] as num? ?? 0) / (regalo['tope'] as num))).clamp(0, 1).toDouble(),
                ),
                duration: const Duration(milliseconds: 600),
                curve: Movimiento.curva,
                builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 8, backgroundColor: p.suave, color: p.marca),
              ),
            ),
          ],
          for (final a in (regalo['aportes'] as List? ?? const []).cast<Map>())
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${a['mio'] == true ? 'Tú' : a['nombre']}: ${montoSocial(a['monto'] as num, simbolo)}',
                style: TextStyle(fontSize: 13, color: p.texto),
              ),
            ),
          Builder(
            builder: (context) {
              final mio = (regalo['aportes'] as List? ?? const []).cast<Map>().where((a) => a['mio'] == true).firstOrNull;
              final tope = regalo['tope'] as num?;
              final falta = tope == null ? null : math.max(0, tope - (regalo['total'] as num? ?? 0) + ((mio?['monto'] as num?) ?? 0));
              return Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => _aportar(context, mio?['monto'] as num?, falta),
                  icon: Icon(mio == null ? Symbols.add_rounded : Symbols.edit_rounded),
                  label: Text(mio == null ? 'Aporto' : 'Cambiar mi aporte'),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}

/// Lo que ve la persona homenajeada cuando se liberan sus mensajes.
class ParaTiTarjeta extends StatelessWidget {
  const ParaTiTarjeta({super.key, required this.mensajes});
  final List<Map<String, dynamic>> mensajes;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return TarjetaSocial(
      titulo: 'Mensajes para ti',
      icono: Symbols.favorite_rounded,
      children: [
        if (mensajes.isEmpty) Text('Todavía no hay mensajes.', style: TextStyle(color: p.textoSecundario)),
        for (final m in mensajes)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${m['texto']}', style: TextStyle(color: p.sobreSuave)),
                const SizedBox(height: 4),
                Text(
                  '— ${m['nombre']}',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.sobreSuave),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
