import 'package:flutter/material.dart';

import '../core/espacio_barra.dart';

import '../core/api.dart';
import '../core/cambios_sin_guardar.dart';
import '../core/tarjeta_viva.dart';
import '../core/tema.dart';
import '../core/vidrio.dart';
import '../core/hoja_vidrio.dart';

import 'package:material_symbols_icons/symbols.dart';

import '../core/flotante.dart';

/// Piezas comunes de Ajustes: grupos en tarjeta, filas con valor y hojas
/// de edición (texto, opciones). Mismo lenguaje visual que Equipo.

/// Título de grupo + tarjeta con las filas separadas por una línea fina.
class GrupoAjustes extends StatelessWidget {
  const GrupoAjustes({super.key, this.titulo, required this.filas, this.pie, this.cabecera});

  /// Contenido arriba de las filas dentro de la misma tarjeta (ej. el mapa
  /// de la dirección): queda pegado, sin bordes ni líneas entre ambos.
  final Widget? cabecera;
  final String? titulo;
  final List<Widget> filas;
  final String? pie;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (titulo != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: Text(
                titulo!,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.4, color: p.textoSecundario),
              ),
            ),
          // Grupo conectado (estilo expresivo, 2026-12-11): cada fila es su
          // propia pieza, separadas por un hilo de aire y con las esquinas de
          // adentro apenas redondeadas, en vez de líneas divisorias.
          Builder(
            builder: (context) {
              final piezas = [?cabecera, ...filas];
              const fuera = Radius.circular(PivotRadios.tarjeta), dentro = Radius.circular(PivotRadios.interior);
              return Column(
                children: [
                  for (final (i, f) in piezas.indexed) ...[
                    if (i > 0) const SizedBox(height: 3),
                    TarjetaViva(
                      radio: BorderRadius.vertical(top: i == 0 ? fuera : dentro, bottom: i == piezas.length - 1 ? fuera : dentro),
                      child: Material(
                        color: p.tarjeta,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(top: i == 0 ? fuera : dentro, bottom: i == piezas.length - 1 ? fuera : dentro),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: f,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          if (pie != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
              child: Text(pie!, style: TextStyle(fontSize: 12.5, color: p.textoSecundario)),
            ),
        ],
      ),
    );
  }
}

/// Fila: ícono, título, valor (o "Sin completar") y flecha.
class FilaAjuste extends StatelessWidget {
  const FilaAjuste({
    super.key,
    required this.icono,
    required this.titulo,
    this.valor,
    this.alTocar,
    this.pendiente = false,
    this.peligro = false,
    this.derecha,
    this.seccion,
  });

  /// Si llega, el ícono va en un cuadro con el degradado de esa sección
  /// (`PivotPaleta.seccion`): home de Ajustes y Mi perfil.
  final String? seccion;
  final IconData icono;
  final String titulo;
  final String? valor;
  final VoidCallback? alTocar;

  /// Punto de "falta completar".
  final bool pendiente;

  /// Rojo (cerrar sesión, eliminar cuenta).
  final bool peligro;
  final Widget? derecha;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    final v = valor?.trim();
    return InkWell(
      onTap: alTocar,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            if (seccion != null)
              Builder(
                builder: (context) {
                  final (degradado, sobre) = PivotPaleta.seccion(seccion!, Theme.of(context).brightness);
                  return Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(gradient: degradado, borderRadius: BorderRadius.circular(PivotRadios.chip + 2)),
                    child: Icon(icono, size: 21, color: sobre),
                  );
                },
              )
            else
              // Íconos de subsecciones: siempre del rojo de la app (Victor, 2026-11-08).
              Icon(icono, size: 22, color: p.marcaTexto),
            SizedBox(width: seccion != null ? 14 : 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: peligro ? p.marcaTexto : p.texto),
                  ),
                  if (v != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      v.isEmpty ? 'Sin completar' : v,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: p.textoSecundario, fontStyle: v.isEmpty ? FontStyle.italic : FontStyle.normal),
                    ),
                  ],
                ],
              ),
            ),
            if (pendiente)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(left: 8),
                decoration: BoxDecoration(color: p.marca, shape: BoxShape.circle),
              ),
            ?derecha,
            if (derecha == null && alTocar != null) ...[const SizedBox(width: 4), Icon(Symbols.chevron_right_rounded, color: p.textoSecundario)],
          ],
        ),
      ),
    );
  }
}

/// Pantalla de un grupo de Ajustes (lista con margen y transición común).
class SubAjustes extends StatelessWidget {
  const SubAjustes({super.key, required this.titulo, required this.hijos});
  final String titulo;
  final List<Widget> hijos;

  /// Abre una subsección con la transición de toda la app (`RutaPivot`):
  /// entra opaca y tapa a la anterior, sin fundir dos pantallas.
  static Future<T?> abrir<T>(BuildContext context, Widget pantalla) {
    return Navigator.of(context).push<T>(RutaPivot<T>(builder: (_) => pantalla));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
      // Aire de abajo para que el contenido pase por detrás de la barra
      // inferior de la app (Victor, 2026-12-11).
      body: ListView(padding: EdgeInsets.fromLTRB(16, aireArriba(context), 16, aireAbajo(context)), children: hijos),
    );
  }
}

/// Ejecuta un guardado y avisa con un snackbar ("Guardado" o el error).
Future<bool> guardarConAviso(BuildContext context, Future<void> Function() accion, {String ok = 'Guardado'}) async {
  final m = ScaffoldMessenger.of(context);
  try {
    await accion();
    m
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(ok)));
    return true;
  } catch (e) {
    m
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(e is ApiException ? e.toString() : 'No se pudo guardar. Revisa tu conexión.')));
    return false;
  }
}

/// Campo de texto en subsección (regla de Victor, 2026-12-09: nada que se
/// escriba con el teclado va en una hoja de abajo). Devuelve el texto o null
/// si se cancela.
Future<String?> editarTexto(
  BuildContext context, {
  required String titulo,
  String valor = '',
  String? ayuda,
  TextInputType teclado = TextInputType.text,
  int maxLength = 80,
  int lineas = 1,
  String? Function(String)? validar,
}) {
  return abrirFormulario<String>(
    context,
    // Con el botón Guardar fijo abajo (Victor, 2026-12-11).
    pieFijo: true,
    builder: (_) => _HojaTexto(titulo: titulo, valor: valor, ayuda: ayuda, teclado: teclado, maxLength: maxLength, lineas: lineas, validar: validar),
  );
}

class _HojaTexto extends StatefulWidget {
  const _HojaTexto({
    required this.titulo,
    required this.valor,
    required this.ayuda,
    required this.teclado,
    required this.maxLength,
    required this.lineas,
    required this.validar,
  });
  final String titulo;
  final String valor;
  final String? ayuda;
  final TextInputType teclado;
  final int maxLength;
  final int lineas;
  final String? Function(String)? validar;

  @override
  State<_HojaTexto> createState() => _HojaTextoState();
}

class _HojaTextoState extends State<_HojaTexto> {
  late final _c = TextEditingController(text: widget.valor);
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _listo() {
    final v = _c.text.trim();
    final e = widget.validar?.call(v);
    if (e != null) {
      setState(() => _error = e);
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    return HojaBase(
      titulo: widget.titulo,
      ayuda: widget.ayuda,
      hayCambios: _c.text.trim() != widget.valor.trim(),
      accion: ('Guardar', _listo),
      child: TextField(
        controller: _c,
        autofocus: true,
        keyboardType: widget.lineas > 1 ? TextInputType.multiline : widget.teclado,
        maxLength: widget.maxLength,
        minLines: 1,
        maxLines: widget.lineas,
        textCapitalization: widget.teclado == TextInputType.text ? TextCapitalization.sentences : TextCapitalization.none,
        onChanged: (_) => setState(() {}),
        onSubmitted: widget.lineas > 1 ? null : (_) => _listo(),
        decoration: InputDecoration(errorText: _error),
      ),
    );
  }
}

/// Hoja de opciones en pills. `multi`: varias (se guardan separadas por
/// coma). `otro`: agrega un campo libre ("Otro: ..."); con campo libre va en
/// subsección, porque se escribe con el teclado (regla de Victor, 2026-12-09).
Future<String?> elegirOpciones(
  BuildContext context, {
  required String titulo,
  required List<String> opciones,
  String valor = '',
  bool multi = false,
  bool otro = false,
  String? ayuda,
  (String, VoidCallback)? secundaria,
  String Function(String)? etiqueta,
}) {
  final hoja = _HojaOpciones(
    titulo: titulo,
    opciones: opciones,
    valor: valor,
    multi: multi,
    otro: otro,
    ayuda: ayuda,
    secundaria: secundaria,
    etiqueta: etiqueta,
  );
  if (otro) return abrirFormulario<String>(context, pieFijo: true, builder: (_) => hoja);
  // Hoja de vidrio (Victor, 2026-12-09): el fondo se desenfoca de verdad.
  return abrirHoja<String>(context, builder: (_) => hoja);
}

class _HojaOpciones extends StatefulWidget {
  const _HojaOpciones({
    required this.titulo,
    required this.opciones,
    required this.valor,
    required this.multi,
    required this.otro,
    required this.ayuda,
    this.secundaria,
    this.etiqueta,
  });
  final (String, VoidCallback)? secundaria;
  final String Function(String)? etiqueta;
  final String titulo;
  final List<String> opciones;
  final String valor;
  final bool multi;
  final bool otro;
  final String? ayuda;

  @override
  State<_HojaOpciones> createState() => _HojaOpcionesState();
}

class _HojaOpcionesState extends State<_HojaOpciones> {
  late final Set<String> _sel;
  late final TextEditingController _libre;

  @override
  void initState() {
    super.initState();
    final actuales = widget.multi ? widget.valor.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList() : [widget.valor.trim()];
    _sel = {
      for (final a in actuales)
        if (widget.opciones.contains(a)) a,
    };
    _libre = TextEditingController(
      text: [
        for (final a in actuales)
          if (a.isNotEmpty && !widget.opciones.contains(a)) a,
      ].join(', '),
    );
  }

  @override
  void dispose() {
    _libre.dispose();
    super.dispose();
  }

  List<String> get _elegidas {
    final libre = _libre.text.trim();
    return [...widget.opciones.where(_sel.contains), if (libre.isNotEmpty) libre];
  }

  String get _valorActual {
    final partes = _elegidas;
    return widget.multi ? partes.join(', ') : (partes.isEmpty ? '' : partes.first);
  }

  void _listo() => Navigator.of(context).pop(_valorActual);

  @override
  Widget build(BuildContext context) {
    return HojaBase(
      titulo: widget.titulo,
      ayuda: widget.ayuda,
      hayCambios: _valorActual != widget.valor.trim(),
      accion: ('Guardar', _listo),
      secundaria: widget.secundaria,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final o in widget.opciones)
                ChoiceChip(
                  label: Text(widget.etiqueta?.call(o) ?? o),
                  selected: _sel.contains(o),
                  onSelected: (si) => setState(() {
                    if (!widget.multi) {
                      _sel.clear();
                      _libre.clear();
                    }
                    si ? _sel.add(o) : _sel.remove(o);
                  }),
                ),
            ],
          ),
          if (widget.otro) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _libre,
              maxLength: 120,
              onChanged: (v) {
                setState(() {
                  if (!widget.multi && v.trim().isNotEmpty && _sel.isNotEmpty) _sel.clear();
                });
              },
              decoration: const InputDecoration(labelText: 'Otro (opcional)'),
            ),
          ],
        ],
      ),
    );
  }
}

/// Estructura común de las hojas: título, ayuda, contenido y botón.
/// Título de un formulario o subsección con teclado: grande, como el paso
/// de un asistente (mockup «Asistente»).
TextStyle? tituloFormulario(BuildContext context) =>
    Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: 28, height: 1.1, fontWeight: FontWeight.w800, color: context.pivot.texto);

/// Marca que un formulario se abre con el pie fijo (botón Guardar abajo,
/// encima del teclado). Lo pone [abrirFormulario] con `pieFijo: true` y lo
/// lee [HojaBase] para armar la pantalla en dos partes (Victor, 2026-12-11).
class FormularioFijo extends InheritedWidget {
  const FormularioFijo({super.key, required super.child});

  static bool de(BuildContext context) => context.dependOnInheritedWidgetOfExactType<FormularioFijo>() != null;

  @override
  bool updateShouldNotify(FormularioFijo oldWidget) => false;
}

class HojaBase extends StatelessWidget {
  const HojaBase({super.key, required this.titulo, this.ayuda, required this.child, this.accion, this.secundaria, this.hayCambios = false});
  final String titulo;
  final String? ayuda;
  final Widget child;
  final (String, VoidCallback?)? accion;

  /// Botón de texto debajo del principal (ej. "Agregar o editar roles").
  final (String, VoidCallback?)? secundaria;

  /// Hay texto escrito que se perdería: al volver atrás se pregunta antes de
  /// salir (Victor, 2026-12-11). Solo se usa con el pie fijo.
  final bool hayCambios;

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
<<<<<<< Updated upstream
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Como los asistentes (Victor, 2026-12-11): título grande y
              // botón principal redondo de 56.
              // En un formulario de pantalla completa el título va en su pill,
              // al lado de la × (Victor, 2026-12-11 noche: quedaba pegado
              // debajo de la ×). En una hoja, grande como siempre.
              if (!_TituloEnBarra.publicar(context, titulo)) Text(titulo, style: tituloFormulario(context)),
              if (ayuda != null) ...[
                if (!_TituloEnBarra.hay(context)) const SizedBox(height: 8),
                Text(ayuda!, style: TextStyle(fontSize: 14.5, height: 1.4, color: p.textoSecundario)),
              ],
              const SizedBox(height: 18),
              child,
              if (accion != null) ...[
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56), shape: const StadiumBorder()),
                  onPressed: accion!.$2,
                  child: Text(accion!.$1),
                ),
=======
    // Como los asistentes (Victor, 2026-12-11): título grande y botón
    // principal redondo de 56.
    final contenido = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(titulo, style: tituloFormulario(context)),
        if (ayuda != null) ...[const SizedBox(height: 8), Text(ayuda!, style: TextStyle(fontSize: 14.5, height: 1.4, color: p.textoSecundario))],
        const SizedBox(height: 18),
        child,
      ],
    );
    final botones = [
      if (accion != null)
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56), shape: const StadiumBorder()),
          onPressed: accion!.$2,
          child: Text(accion!.$1),
        ),
      if (secundaria != null) ...[const SizedBox(height: 4), TextButton(onPressed: secundaria!.$2, child: Text(secundaria!.$1))],
    ];
    // Hoja de abajo: todo junto y con scroll, como siempre.
    if (!FormularioFijo.de(context)) {
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                contenido,
                if (botones.isNotEmpty) ...[const SizedBox(height: 16), ...botones],
>>>>>>> Stashed changes
              ],
            ),
          ),
        ),
      );
    }
    // Pantalla completa: el cuerpo con scroll y el botón fijo abajo, que sube
    // con el teclado porque el Scaffold se achica (Victor, 2026-12-11).
    return ProtegerCambios(
      hayCambios: hayCambios,
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), child: contenido),
          ),
          if (botones.isNotEmpty)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: botones),
              ),
            ),
        ],
      ),
    );
  }
}

/// Aviso de datos sensibles (salud, identidad, dirección): escudo + texto.
class AvisoPrivado extends StatelessWidget {
  const AvisoPrivado({super.key, this.texto = AvisoPrivado.textoSensible});
  final String texto;

  static const textoSensible =
      'Información visible solo para Pivots de tu equipo, por motivos de emergencia, logística de viajes u operativos del equipo. '
      'Todos tus datos personales están cifrados y son seguros.';

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(14),
      // Tarjeta informativa, sin borde (DISENO.md 0).
      decoration: BoxDecoration(color: PivotExpresivo.informativa(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Symbols.verified_user_rounded, size: 20, color: p.sobreSuave),
          const SizedBox(width: 12),
          Expanded(
            child: Text(texto, style: TextStyle(fontSize: 13, height: 1.35, color: p.sobreSuave)),
          ),
        ],
      ),
    );
  }
}

/// Formularios con teclado (regla de Victor, 2026-11-26): nunca en una hoja
/// de abajo, porque al tocar fuera o cerrar el teclado se cerraba y se perdía
/// lo escrito. Abre el mismo contenido como subsección de pantalla completa,
/// con la transición común; se sale solo con atrás o con su botón. El
/// contenido sigue cerrando con `Navigator.of(c).pop(valor)`.
<<<<<<< Updated upstream
Future<T?> abrirFormulario<T>(BuildContext context, {required WidgetBuilder builder}) {
  return Navigator.of(context, rootNavigator: true).push<T>(RutaPivot<T>(fullscreenDialog: true, builder: (_) => _Formulario(builder: builder)));
}

/// El título de un [HojaBase] abierto con [abrirFormulario]: lo muestra la
/// barra de arriba, en su pill al lado de la × (como `BarraPivot` con
/// `TituloFlotante`).
class _TituloEnBarra extends InheritedWidget {
  const _TituloEnBarra({required this.titulo, required super.child});
  final ValueNotifier<String?> titulo;

  static bool hay(BuildContext context) => context.getInheritedWidgetOfExactType<_TituloEnBarra>() != null;

  /// Pasa [t] a la barra. Devuelve false si no hay barra que lo muestre.
  static bool publicar(BuildContext context, String t) {
    final w = context.getInheritedWidgetOfExactType<_TituloEnBarra>();
    if (w == null) return false;
    if (w.titulo.value != t) WidgetsBinding.instance.addPostFrameCallback((_) => w.titulo.value = t);
    return true;
  }

  @override
  bool updateShouldNotify(_TituloEnBarra o) => o.titulo != titulo;
}

class _Formulario extends StatefulWidget {
  const _Formulario({required this.builder});
  final WidgetBuilder builder;

  @override
  State<_Formulario> createState() => _FormularioState();
}

class _FormularioState extends State<_Formulario> {
  final _titulo = ValueNotifier<String?>(null);

  @override
  void dispose() {
    _titulo.dispose();
    super.dispose();
  }

  WidgetBuilder get builder => widget.builder;

  @override
  Widget build(BuildContext context) => _TituloEnBarra(titulo: _titulo, child: _cuerpo(context));

  Widget _cuerpo(BuildContext context) => Scaffold(
    appBar: PreferredSize(
      preferredSize: const Size.fromHeight(BarraPivot.alto),
      child: ValueListenableBuilder<String?>(
        valueListenable: _titulo,
        builder: (context, t, _) => BarraPivot(title: t == null ? null : Text(t)),
      ),
    ),
    // El contenido (HojaBase) ya sube con el teclado; si el Scaffold también
    // lo hace, se suma dos veces el espacio.
    resizeToAvoidBottomInset: false,
    extendBodyBehindAppBar: true,
    body: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.only(top: aireArriba(context)),
        child: Builder(builder: builder),
      ),
=======
///
/// Con `pieFijo: true` el formulario lleva el botón Guardar fijo abajo, encima
/// del teclado, y pregunta antes de salir con cambios (Victor, 2026-12-11).
Future<T?> abrirFormulario<T>(BuildContext context, {required WidgetBuilder builder, bool pieFijo = false}) {
  return Navigator.of(context, rootNavigator: true).push<T>(
    RutaPivot<T>(
      fullscreenDialog: true,
      builder: (_) => _Formulario(builder: builder, pieFijo: pieFijo),
>>>>>>> Stashed changes
    ),
  );
}

class _Formulario extends StatelessWidget {
  const _Formulario({required this.builder, this.pieFijo = false});
  final WidgetBuilder builder;
  final bool pieFijo;

  @override
  Widget build(BuildContext context) {
    final cuerpo = Builder(builder: builder);
    return Scaffold(
      appBar: const BarraPivot(),
      // Con el pie fijo, el Scaffold se achica con el teclado y el botón sube.
      // Sin pie, el contenido (HojaBase) ya sube con `viewInsets`.
      resizeToAvoidBottomInset: pieFijo,
      extendBodyBehindAppBar: true,
      body: SafeArea(
        top: false,
        child: pieFijo
            ? FormularioFijo(
                child: Padding(
                  padding: EdgeInsets.only(top: altoBarra(context) + 8),
                  child: cuerpo,
                ),
              )
            : SingleChildScrollView(
                padding: EdgeInsets.only(top: altoBarra(context) + 8),
                child: cuerpo,
              ),
      ),
    );
  }
}
