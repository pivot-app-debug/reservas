import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/banner_ayuda.dart';
import '../core/config_liga.dart';
import '../core/iconos_marca.dart';
import '../core/paises.dart';
import '../core/tema.dart';
import '../sesion/sesion.dart';
import 'campos.dart';
import 'componentes.dart';
import 'contacto_screen.dart';
import '../eventos/widgets_comunes.dart';

import 'package:material_symbols_icons/symbols.dart';

/// Salud y emergencia (antes "Contactos de emergencia" + "Ficha de salud",
/// Victor 2026-11-07). Arriba, tu ficha de emergencia de un vistazo, como la
/// ve admins si te pasa algo; debajo, los contactos como tarjetas y los datos
/// médicos. Todo se edita tocándolo y se guarda al momento.
class SaludEmergenciaScreen extends StatelessWidget {
  const SaludEmergenciaScreen({super.key, required this.sesion});
  final Sesion sesion;

  // Las listas las edita cada liga en Mi Liga → Salud y seguros (Victor, 2026-11-14).
  List<String> get _seguros => ConfigLiga.de(sesion).segurosPrivados;
  static const _enfermedades = [
    'Diabetes',
    'Hipertensión arterial',
    'Cardiopatía',
    'Epilepsia',
    'Asma',
    'Trastornos de coagulación',
    'Problemas osteomusculares crónicos',
  ];
  static const _antecedentes = ['Cirugías previas', 'Hospitalización en el último año', 'Lesiones deportivas previas'];
  static const _dietas = ['Vegetariano', 'Vegano', 'Pescetariano'];

  // Restricciones alimentarias (Victor, 2026-11-28): se agregaban desde la
  // tarjeta de Comida y ahora también desde el buscador de Mi perfil.
  static const _restricciones = [
    'Intolerancia a la lactosa',
    'Sin gluten',
    'Alergia al maní',
    'Alergia a los frutos secos',
    'Alergia a los mariscos',
    'Sin azúcar',
    'Sin cerdo',
  ];

  static Map<String, dynamic> _comida(Sesion s) {
    try {
      final j = jsonDecode(valorDe(s, 'comidaEventos').isEmpty ? '{}' : valorDe(s, 'comidaEventos'));
      return j is Map<String, dynamic> ? j : {};
    } catch (_) {
      return {};
    }
  }

  /// Restricciones alimentarias (se guardan en `comidaEventos`).
  static Future<void> editarRestricciones(BuildContext context, Sesion sesion) async {
    final j = _comida(sesion);
    final lista = [for (final x in (j['restricciones'] as List? ?? const [])) '$x'];
    final v = await elegirOpciones(
      context,
      titulo: 'Restricciones alimentarias',
      opciones: _restricciones,
      valor: lista.join(', '),
      multi: true,
      otro: true,
      ayuda: 'Elige todas las que apliquen o escribe otra.',
    );
    if (v == null || !context.mounted) return;
    final nuevas = [
      for (final x in v.split(','))
        if (x.trim().isNotEmpty) x.trim(),
    ];
    await guardarCampos(context, sesion, {
      'comidaEventos': jsonEncode({...j, 'restricciones': nuevas}),
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = sesion;
    return PantallaAjustes(
      sesion: s,
      titulo: 'Salud y emergencia',
      hijos: (context) {
        // Si la liga no configuró salud ni seguros (públicos ni privados), no
        // se muestra la sección de seguros (Victor, 2026-12-15).
        final config = ConfigLiga.de(s);
        final ligaConSalud = config.atencionMedica.any((x) => x.trim().isNotEmpty && x != 'Seguro Privado') || config.segurosPrivados.isNotEmpty;
        final privado = ligaConSalud && (valorDe(s, 'atencionMedica') == 'Seguro Privado' || valorDe(s, 'seguro').isNotEmpty);
        return [
          const AvisoPrivado(),
          _FichaRapida(sesion: s, alEditar: (clave) => SaludEmergenciaScreen.editarDato(context, s, clave)),
          const SizedBox(height: 22),
          _titulo(context, 'Contactos de emergencia'),
          // Una fila por contacto, compacta (Victor, 2026-11-12).
          _TarjetaContacto(sesion: s, n: '1', alTocar: () => _editarContacto(context, '1')),
          const SizedBox(height: 10),
          _TarjetaContacto(sesion: s, n: '2', alTocar: () => _editarContacto(context, '2')),
          const SizedBox(height: 22),
          // Alergias, medicamentos, enfermedades y atención se editan en la
          // ficha de arriba; aquí solo lo que no está en ella.
          _titulo(context, 'Otros datos de salud'),
          GrupoAjustes(
            filas: [
              if (privado) ...[
                FilaAjuste(
                  icono: Symbols.health_and_safety_rounded,
                  titulo: 'Seguro privado',
                  valor: valorDe(s, 'seguro'),
                  alTocar: () => elegirCampo(context, s, 'seguro', 'Seguro privado', _seguros, otro: true),
                ),
                FilaAjuste(
                  icono: Symbols.support_agent_rounded,
                  titulo: 'Contacto del seguro',
                  valor: valorDe(s, 'seguroContacto'),
                  alTocar: () => editarCampo(context, s, 'seguroContacto', 'Contacto del seguro', ayuda: 'Teléfono o correo para emergencias.'),
                ),
              ],
              FilaAjuste(
                icono: Symbols.history_rounded,
                titulo: 'Antecedentes',
                valor: vacioComo(s, 'antecedentes', 'Ninguno'),
                alTocar: () => elegirCampo(context, s, 'antecedentes', 'Antecedentes médicos', _antecedentes, multi: true, otro: true),
              ),
            ],
          ),
          // Dieta y restricciones juntas, con la explicación arriba (Victor, 2026-11-28).
          const SizedBox(height: 22),
          _titulo(context, 'Comida'),
          _Restricciones(
            sesion: s,
            dieta: FilaAjuste(
              icono: Symbols.restaurant_rounded,
              titulo: 'Dieta',
              valor: vacioComo(s, 'dieta', 'Sin dieta especial'),
              alTocar: () => elegirCampo(context, s, 'dieta', 'Dieta', _dietas, otro: true),
            ),
          ),
        ];
      },
    );
  }

  static String _alergias(Sesion s) {
    final a = valorDe(s, 'alergias');
    return a == 'No' || a.isEmpty ? a : [a, valorDe(s, 'alergiasDesc')].where((x) => x.isNotEmpty).join(' · ');
  }

  static String _medicamentos(Sesion s) => valorDe(s, 'medicamentos') == 'Sí' ? 'Sí · ${valorDe(s, 'medicamentosDesc')}' : valorDe(s, 'medicamentos');

  Widget _titulo(BuildContext context, String t) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
    child: Text(
      t,
      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: context.pivot.texto),
    ),
  );

  /// Edita un dato de salud, uno por uno. Estático para que el buscador de Mi
  /// perfil abra directo la edición de ese dato (Victor, 2026-12-11).
  static Future<void> editarDato(BuildContext context, Sesion sesion, String clave) async {
    final s = sesion;
    switch (clave) {
      case 'atencion':
        await elegirCampo(context, s, 'atencionMedica', 'Dónde te atiendes', ConfigLiga.de(s).atencionMedica);
      case 'enfermedad':
        await elegirCampo(context, s, 'enfermedad', 'Enfermedades', _enfermedades, multi: true, otro: true, ayuda: 'Déjalo vacío si no tienes ninguna.');
      case 'alergias':
        final v = await elegirOpciones(context, titulo: 'Alergias', opciones: const ['Sí', 'No'], valor: valorDe(s, 'alergias'));
        if (v == null || !context.mounted) return;
        var desc = '';
        if (v != 'No') {
          final d = await editarTexto(
            context,
            titulo: '¿A qué?',
            valor: valorDe(s, 'alergiasDesc'),
            ayuda: 'Ej: penicilina, mariscos.',
            maxLength: 200,
            lineas: 3,
          );
          if (d == null || !context.mounted) return;
          desc = d;
        }
        await guardarCampos(context, s, {'alergias': v, 'alergiasDesc': desc});
      case 'medicamentos':
        final v = await elegirOpciones(context, titulo: '¿Tomas medicamentos?', opciones: const ['Sí', 'No'], valor: valorDe(s, 'medicamentos'));
        if (v == null || !context.mounted) return;
        var desc = '';
        if (v == 'Sí') {
          final d = await editarTexto(
            context,
            titulo: '¿Cuáles?',
            valor: valorDe(s, 'medicamentosDesc'),
            ayuda: 'Ej: loratadina 10 mg cada 12 horas.',
            maxLength: 200,
            lineas: 3,
          );
          if (d == null || !context.mounted) return;
          desc = d;
        }
        await guardarCampos(context, s, {'medicamentos': v, 'medicamentosDesc': desc});
      case 'seguro':
        await elegirCampo(context, s, 'seguro', 'Seguro privado', ConfigLiga.de(s).segurosPrivados, otro: true);
      case 'seguroContacto':
        await editarCampo(context, s, 'seguroContacto', 'Contacto del seguro', ayuda: 'Teléfono o correo para emergencias.');
      case 'antecedentes':
        await elegirCampo(context, s, 'antecedentes', 'Antecedentes médicos', _antecedentes, multi: true, otro: true);
      case 'dieta':
        await elegirCampo(context, s, 'dieta', 'Dieta', _dietas, otro: true);
      case 'restricciones':
        await editarRestricciones(context, s);
    }
  }

  /// Asistente para crear o editar el contacto (Victor, 2026-11-08).
  Future<void> _editarContacto(BuildContext context, String n) => ContactoScreen.abrir(context, sesion, n);
}

/// Resumen tipo "ficha médica" en la tarjeta roja de la sección.
class _FichaRapida extends StatelessWidget {
  const _FichaRapida({required this.sesion, required this.alEditar});
  final Sesion sesion;
  final void Function(String clave) alEditar;

  @override
  Widget build(BuildContext context) {
    final s = sesion;
    const sobre = PivotPaleta.sobreSeccion;
    String corto(String v, String vacio) => v.isEmpty ? vacio : v;
    final atencion = valorDe(s, 'atencionMedica');
    final seguro = valorDe(s, 'seguro');
    final datos = [
      ('alergias', Symbols.coronavirus_rounded, 'Alergias', corto(SaludEmergenciaScreen._alergias(s), 'Sin completar')),
      ('medicamentos', Symbols.medication_rounded, 'Medicamentos', corto(SaludEmergenciaScreen._medicamentos(s), 'Sin completar')),
      ('enfermedad', Symbols.monitor_heart_rounded, 'Enfermedades', corto(vacioComo(s, 'enfermedad', 'Ninguna'), 'Sin completar')),
      ('atencion', Symbols.local_hospital_rounded, 'Atención', corto(seguro.isNotEmpty ? seguro : atencion.split(' (').first, 'Sin completar')),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(gradient: PivotPaleta.degradadoSalud, borderRadius: BorderRadius.circular(PivotRadios.grande)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Symbols.emergency_rounded, color: sobre, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tu ficha de emergencia',
                  style: TextStyle(color: sobre, fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('Lo que los Pivots ven si te pasa algo en un entrenamiento o un viaje.', style: TextStyle(color: sobre.withValues(alpha: 0.85), fontSize: 12.5)),
          const SizedBox(height: 14),
          for (var i = 0; i < datos.length; i += 2)
            Padding(
              padding: EdgeInsets.only(bottom: i + 2 < datos.length ? 10 : 0),
              // Sin IntrinsicHeight: el texto deslizante usa LayoutBuilder;
              // las tarjetas ya miden lo mismo (una línea cada una).
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (j, d) in datos.skip(i).take(2).indexed) ...[
                    if (j > 0) const SizedBox(width: 10),
                    Expanded(
                      child: Material(
                        color: sobre.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 4),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 4),
                          onTap: () => alEditar(d.$1),
                          // Alto fijo: todas las celdas iguales, con o sin texto deslizante.
                          child: Container(
                            height: 76,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(d.$2, color: sobre, size: 16),
                                    const SizedBox(width: 6),
                                    Text(
                                      d.$3,
                                      style: TextStyle(color: sobre.withValues(alpha: 0.85), fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                // Valores largos se deslizan con fundido (Victor, 2026-11-08).
                                TextoDeslizante(
                                  texto: d.$4,
                                  alineacion: TextAlign.left,
                                  estilo: TextStyle(color: sobre, fontSize: 14.5, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Contacto de emergencia como tarjeta; vacía, invita a agregarlo.
class _TarjetaContacto extends StatelessWidget {
  const _TarjetaContacto({required this.sesion, required this.n, required this.alTocar});
  final Sesion sesion;
  final String n;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final nombre = valorDe(sesion, 'emerg${n}Nombre');
    final relacion = valorDe(sesion, 'emerg${n}Relacion');
    final pref = valorDe(sesion, 'emerg${n}Prefijo').replaceAll(RegExp(r'[^0-9]'), '');
    final num = valorDe(sesion, 'emerg${n}Telefono').replaceAll(RegExp(r'[^0-9]'), '');
    final tel = Paises.telefono(valorDe(sesion, 'emerg${n}Prefijo'), valorDe(sesion, 'emerg${n}Telefono'));
    final completo = num.isEmpty ? '' : '${pref.isEmpty ? '593' : pref}${num.startsWith('0') ? num.substring(1) : num}';
    final vacio = nombre.isEmpty;
    return Material(
      // Vacío: superficie secundaria, sin borde (DISENO.md 0).
      color: vacio ? PivotExpresivo.secundaria(p) : p.tarjeta,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: InkWell(
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta),
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            children: [
              // Sin avatar de iniciales (Victor, 2026-11-28).
              Expanded(
                child: vacio
                    ? Text(n == '1' ? 'Agrega tu contacto principal' : 'Agrega un segundo contacto', style: TextStyle(fontSize: 14, color: p.textoSecundario))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: nombre,
                                  style: TextStyle(fontWeight: FontWeight.w800, color: p.texto),
                                ),
                                if (relacion.isNotEmpty)
                                  TextSpan(
                                    text: ' · $relacion',
                                    style: TextStyle(color: p.textoSecundario),
                                  ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Text(tel.ifEmpty('Falta el teléfono'), style: TextStyle(fontSize: 13, color: p.textoSecundario)),
                        ],
                      ),
              ),
              if (!vacio && completo.isNotEmpty) ...[
                IconButton(
                  tooltip: 'Llamar',
                  icon: Icon(Symbols.call_rounded, color: p.marcaTexto),
                  onPressed: () => launchUrl(Uri.parse('tel:+$completo')),
                ),
                IconButton(
                  tooltip: 'WhatsApp',
                  icon: Icon(IconosMarca.whatsapp, color: p.marcaTexto),
                  onPressed: () => launchUrl(Uri.parse('https://wa.me/$completo'), mode: LaunchMode.externalApplication),
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Icon(Symbols.chevron_right_rounded, color: p.textoSecundario),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String otro) => isEmpty ? otro : this;
}

/// Restricciones alimentarias (Victor, 2026-11-28): se agregan varias y se
/// guardan en `comidaEventos.restricciones`. Siempre se usan, sin nombre, en
/// el aviso de la comida de fiestas; la dieta suma un plato para la persona.
class _Restricciones extends StatelessWidget {
  const _Restricciones({required this.sesion, required this.dieta});
  final Sesion sesion;
  final Widget dieta;

  Map<String, dynamic> _actual() => SaludEmergenciaScreen._comida(sesion);

  @override
  Widget build(BuildContext context) {
    final j = _actual();
    final lista = [for (final x in (j['restricciones'] as List? ?? const [])) '$x'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const BannerAyuda(
          clave: 'ayuda.restricciones',
          titulo: '¿Para qué sirve?',
          texto: 'En fiestas y reuniones, quien lleva comida ve un aviso con las restricciones de quienes van, sin tu nombre. Tu dieta suma un plato para ti.',
        ),
        const SizedBox(height: 10),
        GrupoAjustes(
          filas: [
            dieta,
            FilaAjuste(
              icono: Symbols.no_food_rounded,
              titulo: 'Restricciones alimentarias',
              valor: lista.isEmpty ? 'Ninguna' : lista.join(', '),
              alTocar: () => SaludEmergenciaScreen.editarRestricciones(context, sesion),
            ),
          ],
        ),
      ],
    );
  }
}
