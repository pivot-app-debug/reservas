import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:share_plus/share_plus.dart';

import '../core/api.dart';
import '../core/hoja_vidrio.dart';
import '../core/tema.dart';
import '../core/toast.dart';

/// Invitar a un equipo (Victor, 18-12-2026): registro rápido para una clase de
/// prueba o registro completo para usar Pivot, con lo que es cada uno para
/// elegir el correcto. Cada enlace se copia o se comparte. Lo usan la tarjeta
/// del equipo y el botón flotante de Liga.
Future<void> abrirInvitarEquipo(BuildContext context, {required String nombre, required String codigo}) async {
  final completo = '${ApiConfig.webAppUrl}/inscripcion/?equipo=$codigo';
  final rapido = '${ApiConfig.webAppUrl}/registro-express/?equipo=$codigo';
  final opciones = [
    (
      Symbols.bolt_rounded,
      'Registro rápido',
      'Para una clase de prueba o la primera clase. Pide pocos datos y la persona no necesita usar la app todavía.',
      rapido,
      'Prueba una clase de $nombre. Regístrate aquí: $rapido',
    ),
    (
      Symbols.badge_rounded,
      'Registro completo',
      'Para quien ya se suma a la liga: completa sus datos y su perfil para usar Pivot, ir a los eventos del calendario y todas las funciones.',
      completo,
      'Únete a $nombre en Pivot: $completo',
    ),
  ];
  await abrirHoja<void>(
    context,
    builder: (h) {
      final p = h.pivot;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Invitar a $nombre',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.texto),
              ),
              const SizedBox(height: 4),
              Text('Elige cómo se registra la persona.', style: TextStyle(color: p.textoSecundario)),
              const SizedBox(height: 12),
              for (final (icono, titulo, texto, enlace, mensaje) in opciones)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                  decoration: BoxDecoration(color: PivotExpresivo.secundaria(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
                  child: Row(
                    children: [
                      Icon(icono, color: p.marcaTexto),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              titulo,
                              style: TextStyle(fontWeight: FontWeight.w800, color: p.texto),
                            ),
                            const SizedBox(height: 2),
                            Text(texto, style: TextStyle(fontSize: 13, height: 1.35, color: p.textoSecundario)),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Copiar',
                        icon: const Icon(Symbols.content_copy_rounded),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: enlace));
                          if (h.mounted) Avisos(h).mostrar('Enlace copiado');
                        },
                      ),
                      IconButton(
                        tooltip: 'Compartir',
                        icon: const Icon(Symbols.share_rounded),
                        onPressed: () => SharePlus.instance.share(ShareParams(text: mensaje)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
