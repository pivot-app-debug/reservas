import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/cambios_sin_guardar.dart';
import '../core/flotante.dart';
import '../core/grupo_conectado.dart';
import '../core/tema.dart';
import '../core/vidrio.dart' show aireArriba;
import 'componentes.dart' show SubAjustes;
import '../core/espacio_barra.dart';

/// Enviar comentarios (web "Feedback"): un error, una sugerencia u otra cosa,
/// por WhatsApp o por correo al equipo que mantiene la app.
Future<void> enviarComentarios(BuildContext context) => SubAjustes.abrir<void>(context, const ComentariosScreen());

/// Pantalla de Enviar comentarios (Victor, 2026-12-11): con el título en pill
/// en la barra, como las demás subsecciones, y el contenido debajo de la
/// barra (aire de [altoBarra]) hasta 96 más el borde del sistema.
class ComentariosScreen extends StatefulWidget {
  const ComentariosScreen({super.key});

  @override
  State<ComentariosScreen> createState() => _ComentariosScreenState();
}

class _ComentariosScreenState extends State<ComentariosScreen> {
  // Correo de Pivot (antes iba al de Quindes, QA 2026-12-04).
  static const _whatsapp = '593962773052', _correo = 'pivot.app.support@gmail.com';

  String _tipo = 'Sugerencia';
  final _texto = TextEditingController();

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  bool get _listo => _texto.text.trim().isNotEmpty;

  /// Texto o tipo cambiados: al volver atrás se pregunta antes de salir.
  bool get _cambios => _texto.text.isNotEmpty || _tipo != 'Sugerencia';

  String get _mensaje => '[$_tipo] ${_texto.text.trim()}';

  void _enviarWhatsapp() {
    launchUrl(Uri.parse('https://wa.me/$_whatsapp?text=${Uri.encodeComponent(_mensaje)}'), mode: LaunchMode.externalApplication);
    Navigator.of(context).pop();
  }

  void _enviarCorreo() {
    final asunto = Uri.encodeComponent('App Pivot — $_tipo');
    launchUrl(Uri.parse('mailto:$_correo?subject=$asunto&body=${Uri.encodeComponent(_mensaje)}'));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return ProtegerCambios(
      hayCambios: _cambios,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: BarraPivot(
          title: const Text('Enviar comentarios', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        body: ListView(
          padding: EdgeInsets.fromLTRB(20, aireArriba(context), 20, aireAbajo(context)),
          children: [
            Text('¿Algo no funciona o tienes una idea? Cuéntanos.', style: TextStyle(fontSize: 14.5, height: 1.4, color: p.textoSecundario)),
            const SizedBox(height: 18),
            // El tipo, como grupo conectado (Victor, 2026-12-11).
            GrupoConectado<String>(
              segments: const [
                ButtonSegment(value: 'Error', label: Text('Error'), icon: Icon(Symbols.bug_report_rounded)),
                ButtonSegment(value: 'Sugerencia', label: Text('Idea'), icon: Icon(Symbols.lightbulb_rounded)),
                ButtonSegment(value: 'Otro', label: Text('Otro'), icon: Icon(Symbols.chat_bubble_rounded)),
              ],
              selected: {_tipo},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => _tipo = v.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _texto,
              minLines: 4,
              maxLines: 8,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: 'Escribe aquí. Si es un error, cuenta qué estabas haciendo.'),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              onPressed: _listo ? _enviarWhatsapp : null,
              icon: const Icon(Symbols.chat_rounded),
              label: const Text('Enviar por WhatsApp'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56), side: BorderSide.none, backgroundColor: PivotExpresivo.secundaria(p)),
              onPressed: _listo ? _enviarCorreo : null,
              icon: const Icon(Symbols.mail_outline_rounded),
              label: const Text('Enviar por correo'),
            ),
          ],
        ),
      ),
    );
  }
}
