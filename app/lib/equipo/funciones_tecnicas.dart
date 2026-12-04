import 'package:flutter/material.dart';

import '../core/tema.dart';
import 'equipo_repo.dart' show nombreRol;

/// Pills con las funciones técnicas de una persona («Coach», «Bench»), junto
/// a su nombre en Liga › Equipo técnico y en Progreso (Victor, 2026-12-03).
/// Sin funciones: una sola pill «Equipo técnico» si [siempre].
class PillsFunciones extends StatelessWidget {
  const PillsFunciones({super.key, required this.funciones, this.siempre = false});
  final List<String> funciones;
  final bool siempre;

  static Widget pill(BuildContext context, String texto) {
    final p = context.pivot;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(color: p.suave, borderRadius: BorderRadius.circular(PivotRadios.chip)),
      child: Text(
        texto,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.sobreSuave),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = funciones.isEmpty && siempre ? const ['Equipo técnico'] : [for (final f in funciones) nombreRol(f)];
    if (l.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 4, runSpacing: 4, children: [for (final f in l) pill(context, f)]);
  }
}
