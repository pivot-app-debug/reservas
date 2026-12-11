import 'package:flutter/material.dart';

import 'componentes.dart' show abrirFormulario, tituloFormulario;

import 'package:url_launcher/url_launcher.dart';

import '../core/grupo_conectado.dart';
import '../core/tema.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Enviar comentarios (web "Feedback"): un error, una sugerencia u otra cosa,
/// por WhatsApp o por correo al equipo que mantiene la app.
Future<void> enviarComentarios(BuildContext context) async {
  // Correo de Pivot (antes iba al de Quindes, QA 2026-12-04).
  const whatsapp = '593962773052', correo = 'pivot.app.support@gmail.com';
  var tipo = 'Sugerencia';
  final texto = TextEditingController();
  await abrirFormulario<void>(
    context,
    builder: (h) => StatefulBuilder(
      builder: (h, set) {
        final p = h.pivot;
        final listo = texto.text.trim().isNotEmpty;
        final mensaje = '[$tipo] ${texto.text.trim()}';
        return SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.viewInsetsOf(h).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Formato nuevo (Victor, 2026-12-11): título grande, el tipo
                // como grupo conectado y botones redondos de 56.
                Text('Enviar comentarios', style: tituloFormulario(h)),
                const SizedBox(height: 8),
                Text('¿Algo no funciona o tienes una idea? Cuéntanos.', style: TextStyle(fontSize: 14.5, height: 1.4, color: p.textoSecundario)),
                const SizedBox(height: 18),
                GrupoConectado<String>(
                  segments: const [
                    ButtonSegment(value: 'Error', label: Text('Error'), icon: Icon(Symbols.bug_report_rounded)),
                    ButtonSegment(value: 'Sugerencia', label: Text('Idea'), icon: Icon(Symbols.lightbulb_rounded)),
                    ButtonSegment(value: 'Otro', label: Text('Otro'), icon: Icon(Symbols.chat_bubble_rounded)),
                  ],
                  selected: {tipo},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => set(() => tipo = v.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: texto,
                  minLines: 4,
                  maxLines: 8,
                  maxLength: 1000,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => set(() {}),
                  decoration: const InputDecoration(hintText: 'Escribe aquí. Si es un error, cuenta qué estabas haciendo.'),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  onPressed: listo
                      ? () {
                          launchUrl(Uri.parse('https://wa.me/$whatsapp?text=${Uri.encodeComponent(mensaje)}'), mode: LaunchMode.externalApplication);
                          Navigator.of(h).pop();
                        }
                      : null,
                  icon: const Icon(Symbols.chat_rounded),
                  label: const Text('Enviar por WhatsApp'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56), side: BorderSide.none, backgroundColor: PivotExpresivo.secundaria(p)),
                  onPressed: listo
                      ? () {
                          final asunto = Uri.encodeComponent('App Pivot — $tipo');
                          launchUrl(Uri.parse('mailto:$correo?subject=$asunto&body=${Uri.encodeComponent(mensaje)}'));
                          Navigator.of(h).pop();
                        }
                      : null,
                  icon: const Icon(Symbols.mail_outline_rounded),
                  label: const Text('Enviar por correo'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
