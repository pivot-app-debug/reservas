import 'package:flutter/material.dart';

import '../ajustes/componentes.dart';
import '../core/api.dart';
import '../core/fechas.dart';
import '../core/tema.dart';
import '../eventos/widgets_comunes.dart';
import 'crear_tarea_screen.dart';
import 'tareas_modelos.dart';
import 'tareas_repo.dart';
import 'tareas_screen.dart';
import '../core/vidrio.dart';
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';
import '../core/dialogo.dart';
import '../core/toast.dart';

/// Detalle de una tarea: datos, quiénes la tienen y lo que se puede hacer
/// (tomar, soltar, enviar a revisión, rescatar). Admins además editan,
/// duplican, asignan, aprueban o devuelven, archivan y eliminan.
class TareaScreen extends StatefulWidget {
  const TareaScreen({super.key, required this.repo, required this.tarea, this.mia});
  final TareasRepo repo;
  final Tarea tarea;
  final MiTarea? mia;

  @override
  State<TareaScreen> createState() => _TareaScreenState();
}

class _TareaScreenState extends State<TareaScreen> {
  TareasRepo get repo => widget.repo;
  bool _ocupado = false;

  /// Versión al día (después de cada acción el repo recarga).
  ({Tarea t, MiTarea? mia}) get _actual {
    final id = widget.tarea.id;
    for (final m in repo.mias) {
      if (m.tarea.id == id) return (t: m.tarea, mia: m);
    }
    for (final t in [...repo.tablero, ...repo.baul]) {
      if (t.id == id) return (t: t, mia: null);
    }
    return (t: widget.tarea, mia: null);
  }

  Future<void> _hacer(Future<void> Function() accion, String ok, {bool cerrar = false}) async {
    if (_ocupado) return;
    setState(() => _ocupado = true);
    final m = Avisos(context);
    final nav = Navigator.of(context);
    try {
      await accion();
      m.mostrar(ok);
      if (cerrar) nav.pop();
    } catch (e) {
      m.mostrar(e is ApiException ? e.message : 'No se pudo completar. Revisa tu conexión.', error: true);
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  Future<bool> _confirmar(String titulo, String texto, String si, {bool peligro = false}) async {
    final p = context.pivot;
    final r = await mostrarDialogo<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(
            style: peligro ? FilledButton.styleFrom(backgroundColor: p.marca, foregroundColor: p.sobreMarca) : null,
            onPressed: () => Navigator.pop(c, true),
            child: Text(si),
          ),
        ],
      ),
    );
    return r == true;
  }

  /// Recurrente: ¿solo la de este período o también las siguientes?
  Future<bool?> _alcance() => abrirHoja<bool>(
    context,
    builder: (c) => HojaBase(
      titulo: 'Editar tarea recurrente',
      ayuda: 'Esta tarea se repite sola.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(leading: const Icon(Symbols.event_rounded), title: const Text('Solo la de este mes'), onTap: () => Navigator.pop(c, false)),
          ListTile(leading: const Icon(Symbols.event_repeat_rounded), title: const Text('Esta y las siguientes'), onTap: () => Navigator.pop(c, true)),
        ],
      ),
    ),
  );

  Future<void> _editar(Tarea t) async {
    var siguientes = false;
    if (t.recurrente) {
      final r = await _alcance();
      if (r == null || !mounted) return;
      siguientes = r;
    }
    await CrearTareaScreen.abrir(context, repo: repo, modo: ModoTarea.editar, base: t, siguientes: siguientes);
    if (mounted) setState(() {});
  }

  /// Antes de archivar: por cada persona, ¿la terminó? (Victor, 18-12-2026).
  Future<Map<String, String>?> _quienLaTermino(Tarea t, List<PersonaTarea> personas) {
    final elegido = {for (final x in personas) x.username: x.enRevision};
    return abrirHoja<Map<String, String>>(
      context,
      builder: (h) => StatefulBuilder(
        builder: (h, set) {
          final p = h.pivot;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Archivar tarea',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.texto),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Elige quién la terminó, aunque no la haya enviado a revisar. Recibe ${textoPuntos(t.puntos)}; quien no la terminó queda con 0.',
                    style: TextStyle(height: 1.35, color: p.textoSecundario),
                  ),
                  const SizedBox(height: 12),
                  for (final x in personas)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          AvatarPersona(nombre: x.nombreMostrar, foto: x.foto, tamano: 34),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              x.nombreMostrar,
                              style: TextStyle(fontWeight: FontWeight.w600, color: p.texto),
                            ),
                          ),
                          SegmentedButton<bool>(
                            showSelectedIcon: false,
                            segments: const [
                              ButtonSegment(value: true, label: Text('La terminó')),
                              ButtonSegment(value: false, label: Text('No')),
                            ],
                            selected: {elegido[x.username] ?? false},
                            onSelectionChanged: (v) => set(() => elegido[x.username] = v.first),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 6),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(h, {for (final e in elegido.entries) e.key: e.value ? 'terminada' : 'no'}),
                      child: const Text('Archivar'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _asignar(Tarea t) async {
    final elegidas = await elegirPersonas(context, repo: repo, iniciales: {for (final x in t.personas) x.username}, maximo: t.cupos);
    if (elegidas == null) return;
    await _hacer(() => repo.asignar(t, elegidas.toList()), 'Personas actualizadas');
  }

  Future<void> _devolver(PersonaTarea x) async {
    final nota = await editarTexto(
      context,
      titulo: 'Devolver a ${x.nombreMostrar}',
      ayuda: 'Cuéntale qué falta. La tarea vuelve a sus tareas y le llega una notificación.',
      lineas: 4,
      maxLength: 300,
    );
    if (nota == null) return;
    await _hacer(() => repo.validar(x, aprobar: false, nota: nota), 'Tarea devuelta');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final (:t, :mia) = _actual;
        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: BarraPivot(
            title: const Text('Tarea', style: TextStyle(fontWeight: FontWeight.w700)),
            actions: [if (repo.esAdmin) _menuAdmin(t)],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, 40 + MediaQuery.paddingOf(context).bottom),
            children: [
              _Cabecera(tarea: t, mia: mia),
              if (mia != null && mia.notaRechazo.isNotEmpty && !mia.enRevision)
                _Aviso(icono: Symbols.reply_rounded, texto: 'Los Pivots pidieron cambios: ${mia.notaRechazo}'),
              if (mia?.enRevision == true)
                const _Aviso(icono: Symbols.hourglass_top_rounded, texto: 'En revisión. Te llegará una notificación cuando la revisen.'),
              if (t.notas.isNotEmpty)
                GrupoAjustes(
                  titulo: 'DETALLES',
                  filas: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: SelectableText(t.notas, style: const TextStyle(fontSize: 15, height: 1.4)),
                    ),
                  ],
                ),
              // Personas en una sola sección (Victor, 18-12-2026): quién la
              // tiene, los puntos de cada una y Cambiar personas ahí mismo.
              GrupoAjustes(
                titulo: 'PERSONAS',
                pie: t.libres > 0
                    ? (t.libres == 1 ? 'Queda 1 cupo libre de ${t.cupos}.' : 'Quedan ${t.libres} cupos libres de ${t.cupos}.')
                    : 'Sin cupos libres.',
                filas: t.personas.isEmpty
                    ? [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text('Nadie la tomó todavía.', style: TextStyle(color: context.pivot.textoSecundario)),
                        ),
                      ]
                    : [for (final x in t.personas) _filaPersona(x, t)],
              ),
              if (repo.esAdmin && !t.enBaul)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _ocupado ? null : () => _asignar(t),
                    icon: const Icon(Symbols.group_rounded, size: 18),
                    label: Text(t.personas.isEmpty ? 'Asignar personas' : 'Cambiar personas'),
                  ),
                ),
              const SizedBox(height: 4),
              ..._acciones(t, mia),
            ],
          ),
        );
      },
    );
  }

  Widget _filaPersona(PersonaTarea x, Tarea t) {
    final p = context.pivot;
    final revisar = repo.esAdmin && x.enRevision;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          AvatarPersona(nombre: x.nombreMostrar, foto: x.foto, tamano: 36),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Puntos en una pill al lado del nombre (Victor, 18-12-2026);
                // más suave mientras no está aprobada (son los que recibiría).
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        x.nombreMostrar,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: p.texto),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Opacity(
                      opacity: x.estado == 'aprobada' ? 1 : 0.55,
                      child: PillPuntos(
                        puntos: x.estado == 'aprobada' ? (x.puntosCreditados > 0 ? x.puntosCreditados : t.puntos).round() : t.puntos,
                        completo: true,
                      ),
                    ),
                  ],
                ),
                Text(
                  x.estado == 'aprobada' ? 'Aprobada' : (x.enRevision ? 'Enviada a revisión' : 'En curso'),
                  style: TextStyle(fontSize: 13, color: p.textoSecundario),
                ),
              ],
            ),
          ),
          if (repo.esAdmin && x.estado == 'aprobada')
            IconButton(
              tooltip: 'Quitar aprobación',
              onPressed: _ocupado
                  ? null
                  : () async {
                      if (await _confirmar(
                        '¿Quitar la aprobación?',
                        'Vuelve a revisión y a ${x.nombreMostrar} se le restan los puntos de esta tarea.',
                        'Quitar',
                      )) {
                        await _hacer(() => repo.quitarAprobacion(x), 'Aprobación quitada');
                      }
                    },
              icon: const Icon(Symbols.remove_done_rounded),
            ),
          if (revisar) ...[
            IconButton(tooltip: 'Devolver', onPressed: _ocupado ? null : () => _devolver(x), icon: const Icon(Symbols.undo_rounded)),
            IconButton.filled(
              tooltip: 'Aprobar',
              onPressed: _ocupado ? null : () => _hacer(() => repo.validar(x, aprobar: true), 'Tarea aprobada'),
              icon: const Icon(Symbols.check_rounded),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _acciones(Tarea t, MiTarea? mia) {
    final p = context.pivot;
    Widget principal(String texto, IconData icono, VoidCallback? alTocar) => FilledButton.icon(
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
      onPressed: _ocupado ? null : alTocar,
      icon: Icon(icono),
      label: Text(texto),
    );

    // Ya la tiene esta persona (o le fue asignada).
    if (mia != null) {
      if (mia.enRevision || mia.terminada) return const [];
      return [
        principal(repo.esAdmin ? 'Finalizar tarea' : 'Enviar a revisión', Symbols.send_rounded, () async {
          final ok = await _confirmar(
            repo.esAdmin ? '¿Finalizar tarea?' : '¿Enviar a revisión?',
            repo.esAdmin ? 'Se aprueba de una vez y suma sus puntos.' : 'Un Pivot la revisa y, al aprobarla, suma tus puntos.',
            repo.esAdmin ? 'Finalizar' : 'Enviar',
          );
          if (ok) await _hacer(() => repo.enviar(mia), repo.esAdmin ? 'Tarea finalizada' : 'Enviada a revisión', cerrar: true);
        }),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _ocupado
              ? null
              : () async {
                  final ok = await _confirmar('¿Soltar tarea?', 'Vuelve a quedar libre para el resto del equipo.', 'Soltar');
                  if (ok) await _hacer(() => repo.soltar(t), 'Tarea soltada', cerrar: true);
                },
          child: Text('Soltar tarea', style: TextStyle(color: p.marcaTexto)),
        ),
      ];
    }

    // Pivot puede finalizar directamente cualquier tarea del tablero
    // (asignada a otro o sin asignar), sin tomarla primero. Las personas que
    // ya tienen la asignación aprobada no entran: no hay nada que finalizar
    // (A2, 2026-12-13).
    final activas = [
      for (final persona in t.personas)
        if (persona.estado != 'aprobada') persona,
    ];
    if (repo.esAdmin && !t.enBaul && t.estado != 'aprobada' && activas.isNotEmpty) {
      return [
        principal('Finalizar tarea', Symbols.send_rounded, () async {
          // Si hay varias personas asignadas, dejar elegir cuál finalizar.
          PersonaTarea? objetivo;
          if (activas.length == 1) {
            objetivo = activas.first;
          } else {
            objetivo = await mostrarDialogo<PersonaTarea>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('¿A quién finalizar?'),
                content: SizedBox(
                  width: double.maxFinite,
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final persona in activas)
                        ListTile(
                          leading: AvatarPersona(nombre: persona.nombreMostrar, foto: persona.foto, tamano: 36),
                          title: Text(persona.nombreMostrar),
                          subtitle: Text(persona.enRevision ? 'En revisión' : 'En curso'),
                          onTap: () => Navigator.pop(c, persona),
                        ),
                    ],
                  ),
                ),
                actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar'))],
              ),
            );
          }
          if (objetivo == null) {
            if (mounted) Avisos(context).mostrar('No se seleccionó ninguna persona.');
            return;
          }
          final idAsig = objetivo.idAsignacion;
          if (idAsig.isEmpty) {
            if (mounted) {
              Avisos(context).mostrar('La asignación no tiene ID. Refresca la tarea e inténtalo de nuevo.');
            }
            return;
          }
          final ok = await _confirmar('¿Finalizar tarea?', 'Se aprueba de una vez y suma los puntos a ${objetivo.nombreMostrar}.', 'Finalizar');
          if (ok) {
            final r = await repo.finalizarDirecto(idAsig);
            if (r && mounted) {
              Avisos(context).mostrar('Tarea finalizada');
              Navigator.of(context).pop(true);
            } else if (mounted) {
              Avisos(context).mostrar('No se pudo finalizar. Verifica la conexión o recarga la tarea.', error: true);
            }
          }
        }),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _ocupado
              ? null
              : () async {
                  final ok = await _confirmar('¿Soltar tarea?', 'Vuelve a quedar libre para el resto del equipo.', 'Soltar');
                  if (ok) await _hacer(() => repo.soltar(t), 'Tarea soltada', cerrar: true);
                },
          child: Text('Soltar tarea', style: TextStyle(color: p.marcaTexto)),
        ),
      ];
    }

    if (t.tiene(repo.yo) || t.libres == 0) return const [];
    final enLimite = repo.enLimite;
    return [
      principal(
        t.enBaul ? 'Rescatar tarea' : 'Tomar tarea',
        t.enBaul ? Symbols.restore_rounded : Symbols.add_task_rounded,
        enLimite ? null : () => _hacer(() => t.enBaul ? repo.rescatar(t) : repo.tomar(t), t.enBaul ? 'Tarea rescatada' : 'Tarea tomada'),
      ),
      if (enLimite)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Ya tienes ${repo.limite} tareas activas, el máximo. Termina o suelta una para tomar otra.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: p.textoSecundario),
          ),
        ),
    ];
  }

  Widget _menuAdmin(Tarea t) {
    return PopupMenuButton<String>(
      tooltip: 'Más opciones',
      onSelected: (v) async {
        switch (v) {
          case 'editar':
            await _editar(t);
          case 'duplicar':
            await CrearTareaScreen.abrir(context, repo: repo, modo: ModoTarea.duplicar, base: t);
          case 'asignar':
            await _asignar(t);
          case 'pausar':
            if (await _confirmar('¿Pausar la recurrente?', 'Deja de crearse hasta que la reanudes. La que está en curso sigue disponible.', 'Pausar')) {
              await _hacer(() => repo.estadoPlantilla(t.idPlantilla!, 'pausada'), 'Recurrente pausada');
            }
          case 'archivar':
            // Quién la terminó (Victor, 18-12-2026): el Pivot decide por cada
            // persona que la tiene sin aprobar, la haya enviado o no.
            final abiertas = [
              for (final x in t.personas)
                if (x.estado != 'aprobada') x,
            ];
            if (abiertas.isEmpty) {
              if (await _confirmar('¿Archivar tarea?', 'Sale del tablero. Lo ya aprobado se mantiene.', 'Archivar')) {
                await _hacer(() => repo.archivar(t), 'Tarea archivada', cerrar: true);
              }
            } else {
              final decisiones = await _quienLaTermino(t, abiertas);
              if (decisiones != null) await _hacer(() => repo.archivar(t, decisiones: decisiones), 'Tarea archivada', cerrar: true);
            }
          case 'eliminar':
            if (await _confirmar(
              '¿Eliminar tarea?',
              'Se borra con su historial y se restan los puntos que ya dio. No se puede deshacer.',
              'Eliminar',
              peligro: true,
            )) {
              await _hacer(() => repo.eliminar(t), 'Tarea eliminada', cerrar: true);
            }
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'editar', child: Text('Editar')),
        const PopupMenuItem(value: 'duplicar', child: Text('Duplicar')),
        if (t.recurrente) const PopupMenuItem(value: 'pausar', child: Text('Pausar recurrente')),
        const PopupMenuItem(value: 'archivar', child: Text('Archivar')),
        const PopupMenuItem(value: 'eliminar', child: Text('Eliminar')),
      ],
    );
  }
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.tarea, this.mia});
  final Tarea tarea;
  final MiTarea? mia;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final area = tarea.areaInfo;
    final (degradado, sobre) = PivotPaleta.seccion(area.seccion, Theme.of(context).brightness);
    final vence = mia?.vence ?? tarea.vence;
    final vencida = mia != null && !mia!.enRevision && (mia!.dias ?? 0) < 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Hero(
                tag: 'tarea-${tarea.id}',
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(gradient: degradado, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                  child: Icon(area.icono, size: 30, color: sobre),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tarea.areas.join(' · '),
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.textoSecundario),
                    ),
                    const SizedBox(height: 2),
                    Text(tarea.titulo, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PillPuntos(puntos: tarea.puntos, completo: true),
              _Dato(
                icono: Symbols.event_rounded,
                texto: vence == null
                    ? 'Sin fecha límite'
                    : '${textoVence(vence)}${(vence.difference(Fechas.hoy()).inDays).abs() < 7 ? ' · ${Fechas.corta(vence)}' : ''}',
                destacado: vencida,
              ),
              if (tarea.recurrente) const _Dato(icono: Symbols.repeat_rounded, texto: 'Se repite cada mes'),
              if (mia?.rescate == true) const _Dato(icono: Symbols.restore_rounded, texto: 'Rescatada del baúl'),
            ],
          ),
        ],
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.icono, required this.texto, this.destacado = false});
  final IconData icono;
  final String texto;
  final bool destacado;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final c = destacado ? PivotExpresivo.sobreActivo(p) : p.textoSecundario;
    // Pill redonda, sin borde: lo destacado en el tono activo (DISENO.md 0).
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: destacado ? PivotExpresivo.activo(p) : PivotExpresivo.secundaria(p),
        borderRadius: BorderRadius.circular(PivotRadios.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 15, color: c),
          const SizedBox(width: 5),
          Text(
            texto,
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c),
          ),
        ],
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({required this.icono, required this.texto});
  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 20, color: p.sobreSuave),
          const SizedBox(width: 12),
          Expanded(
            child: Text(texto, style: TextStyle(fontSize: 14, height: 1.35, color: p.sobreSuave)),
          ),
        ],
      ),
    );
  }
}
