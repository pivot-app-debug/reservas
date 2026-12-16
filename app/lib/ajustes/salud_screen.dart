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
/// ve admins si te pasa algo, con todos los datos de salud, los contactos y
/// los seguros; debajo, solo la comida. Todo se edita tocándolo y se guarda
/// al momento.
class SaludEmergenciaScreen extends StatelessWidget {
  const SaludEmergenciaScreen({super.key, required this.sesion});
  final Sesion sesion;

  // Las listas las edita cada liga en Mi Liga → Salud y seguros (Victor, 2026-11-14).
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
        // Si la liga no tiene seguros privados cargados, no se muestra la
        // sección de seguros (Victor, 2026-12-15). La elección vieja «Seguro
        // Privado» se conserva aunque la liga ya no tenga aseguradoras
        // (Victor, 2026-12-16).
        final config = ConfigLiga.de(s);
        final privado = config.segurosPrivados.isNotEmpty && (valorDe(s, 'atencionMedica') == ConfigLiga.marcaSeguroPrivado || valorDe(s, 'seguro').isNotEmpty);
        return [
          const AvisoPrivado(),
          // Contactos, antecedentes y seguro van dentro de la misma ficha
          // roja (Victor, 2026-12-16): fuera solo queda la comida.
          _FichaRapida(
            sesion: s,
            mostrarSeguro: privado,
            alEditar: (clave) => SaludEmergenciaScreen.editarDato(context, s, clave),
            alEditarContacto: (n) => _editarContacto(context, n),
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
        // Salud pública y, aparte, «Seguro privado» solo si la liga tiene
        // aseguradoras cargadas. Al elegirlo se muestra la lista de
        // aseguradoras (Victor, 2026-12-16). Se guarda la marca de siempre
        // para conservar lo que ya eligieron las personas.
        final cfg = ConfigLiga.de(s);
        final actual = valorDe(s, 'atencionMedica');
        final privados = cfg.segurosPrivados;
        final v = await elegirOpciones(
          context,
          titulo: 'Dónde te atiendes',
          opciones: [...cfg.atencionMedica, if (privados.isNotEmpty) ConfigLiga.marcaSeguroPrivado],
          valor: actual,
          etiqueta: (x) => x == ConfigLiga.marcaSeguroPrivado ? 'Seguro privado' : x,
        );
        if (v == null || v.trim().isEmpty || !context.mounted) return;
        if (v == ConfigLiga.marcaSeguroPrivado) {
          if (v != actual) {
            final ok = await guardarCampos(context, s, {'atencionMedica': v});
            if (!ok || !context.mounted) return;
          }
          if (privados.isEmpty) return;
          final seguro = await elegirOpciones(context, titulo: 'Seguro privado', opciones: privados, valor: valorDe(s, 'seguro'), otro: true);
          if (seguro == null || !context.mounted) return;
          if (seguro != valorDe(s, 'seguro')) await guardarCampos(context, s, {'seguro': seguro});
          return;
        }
        if (v == actual) return;
        await guardarCampos(context, s, {'atencionMedica': v});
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
  const _FichaRapida({required this.sesion, required this.alEditar, required this.alEditarContacto, required this.mostrarSeguro});
  final Sesion sesion;
  final void Function(String clave) alEditar;
  final void Function(String n) alEditarContacto;
  final bool mostrarSeguro;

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
          const SizedBox(height: 10),
          _FilaFicha(
            icono: Symbols.history_rounded,
            titulo: 'Antecedentes',
            valor: vacioComo(s, 'antecedentes', 'Ninguno'),
            alTocar: () => alEditar('antecedentes'),
          ),
          if (mostrarSeguro) ...[
            const SizedBox(height: 10),
            _FilaFicha(icono: Symbols.health_and_safety_rounded, titulo: 'Seguro privado', valor: valorDe(s, 'seguro'), alTocar: () => alEditar('seguro')),
            const SizedBox(height: 10),
            _FilaFicha(
              icono: Symbols.support_agent_rounded,
              titulo: 'Contacto del seguro',
              valor: valorDe(s, 'seguroContacto'),
              alTocar: () => alEditar('seguroContacto'),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            'Contactos de emergencia',
            style: TextStyle(color: sobre.withValues(alpha: 0.9), fontSize: 13, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          _TarjetaContacto(sesion: s, n: '1', alTocar: () => alEditarContacto('1')),
          const SizedBox(height: 8),
          _TarjetaContacto(sesion: s, n: '2', alTocar: () => alEditarContacto('2')),
        ],
      ),
    );
  }
}

/// Fila de la ficha de emergencia: se toca para editar el dato en el lugar
/// (Victor, 2026-12-16).
class _FilaFicha extends StatelessWidget {
  const _FilaFicha({required this.icono, required this.titulo, required this.valor, required this.alTocar});
  final IconData icono;
  final String titulo;
  final String valor;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    const sobre = PivotPaleta.sobreSeccion;
    return Material(
      color: sobre.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 4),
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(icono, color: sobre, size: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(color: sobre.withValues(alpha: 0.85), fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    TextoDeslizante(
                      texto: valor.isEmpty ? 'Sin completar' : valor,
                      alineacion: TextAlign.left,
                      estilo: TextStyle(color: sobre, fontSize: 14.5, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Symbols.chevron_right_rounded, color: sobre.withValues(alpha: 0.85), size: 20),
            ],
          ),
        ),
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
    const sobre = PivotPaleta.sobreSeccion;
    final secundario = sobre.withValues(alpha: 0.85);
    final nombre = valorDe(sesion, 'emerg${n}Nombre');
    final relacion = valorDe(sesion, 'emerg${n}Relacion');
    final pref = valorDe(sesion, 'emerg${n}Prefijo').replaceAll(RegExp(r'[^0-9]'), '');
    final num = valorDe(sesion, 'emerg${n}Telefono').replaceAll(RegExp(r'[^0-9]'), '');
    final tel = Paises.telefono(valorDe(sesion, 'emerg${n}Prefijo'), valorDe(sesion, 'emerg${n}Telefono'));
    final completo = num.isEmpty ? '' : '${pref.isEmpty ? '593' : pref}${num.startsWith('0') ? num.substring(1) : num}';
    final vacio = nombre.isEmpty;
    return Material(
      // Misma celda translúcida que los datos de salud de la ficha
      // (Victor, 2026-12-16).
      color: sobre.withValues(alpha: vacio ? 0.10 : 0.14),
      borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(PivotRadios.tarjeta - 4),
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            children: [
              // Sin avatar de iniciales (Victor, 2026-11-28).
              Expanded(
                child: vacio
                    ? Text(n == '1' ? 'Agrega tu contacto principal' : 'Agrega un segundo contacto', style: TextStyle(fontSize: 14, color: secundario))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: nombre,
                                  style: const TextStyle(fontWeight: FontWeight.w800, color: sobre),
                                ),
                                if (relacion.isNotEmpty)
                                  TextSpan(
                                    text: ' · $relacion',
                                    style: TextStyle(color: secundario),
                                  ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 15, color: sobre),
                          ),
                          const SizedBox(height: 2),
                          Text(tel.ifEmpty('Falta el teléfono'), style: TextStyle(fontSize: 13, color: secundario)),
                        ],
                      ),
              ),
              if (!vacio && completo.isNotEmpty) ...[
                IconButton(
                  tooltip: 'Llamar',
                  icon: const Icon(Symbols.call_rounded, color: sobre),
                  onPressed: () => launchUrl(Uri.parse('tel:+$completo')),
                ),
                IconButton(
                  tooltip: 'WhatsApp',
                  icon: Icon(IconosMarca.whatsapp, color: sobre),
                  onPressed: () => launchUrl(Uri.parse('https://wa.me/$completo'), mode: LaunchMode.externalApplication),
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Icon(Symbols.chevron_right_rounded, color: secundario),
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
          texto: 'En fiestas y reuniones, quien lleva comida ve un aviso con las restricciones de quienes van, sin tu nombre.',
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
