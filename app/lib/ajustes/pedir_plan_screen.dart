import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/api.dart';
import '../core/moneda.dart';
import '../core/tema.dart';
import '../sesion/sesion.dart';
import '../core/flotante.dart';
import '../core/espacio_barra.dart';
import '../core/toast.dart';

/// Pedir un plan de pago (Victor, 2026-12-06): desde Asistiré, quien debe
/// pagar dice cuánto puede pagar por mes y por cuántos meses. Pivots reciben
/// el pedido y arman el plan en Finanzas. Es distinto de una excepción de cuota.
class PedirPlanScreen extends StatefulWidget {
  const PedirPlanScreen({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<PedirPlanScreen> createState() => _PedirPlanScreenState();
}

class _PedirPlanScreenState extends State<PedirPlanScreen> {
  final _monto = TextEditingController();
  final _nota = TextEditingController();
  var _meses = 3;
  var _enviando = false;

  @override
  void dispose() {
    _monto.dispose();
    _nota.dispose();
    super.dispose();
  }

  double get _valor => double.tryParse(_monto.text.replaceAll(',', '.')) ?? 0;

  Future<void> _enviar() async {
    setState(() => _enviando = true);
    try {
      final r = await widget.sesion.api.post('pedirPlanPago', {'monto': _valor, 'meses': _meses, 'nota': _nota.text.trim()});
      if (r['exito'] == false) throw ApiException('${r['error'] ?? 'No se pudo enviar.'}');
      if (!mounted) return;
      Avisos(context).mostrar('${r['mensaje'] ?? 'Pedido enviado.'}');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _enviando = false);
      Avisos(context).mostrar(e is ApiException ? e.message : 'No se pudo enviar. Revisa tu conexión.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pivot;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: BarraPivot(
        title: const Text('Pedir un plan de pago', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16 + BarraAbajo.fundido),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: PivotExpresivo.informativa(p), borderRadius: BorderRadius.circular(PivotRadios.tarjeta)),
              child: Text(
                'Un plan de pago te deja pagar varios meses con un precio armado para ti, según lo que puedes pagar. '
                'Si lo que necesitas es no pagar o pagar menos cada mes, lo que buscas es una excepción de cuota.',
                style: TextStyle(height: 1.4, color: p.sobreSuave),
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _monto,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: '¿Cuánto puedes pagar por mes?', prefixText: '${Moneda.s} '),
            ),
            const SizedBox(height: 18),
            Text(
              '¿Por cuántos meses?',
              style: TextStyle(fontWeight: FontWeight.w700, color: p.texto),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in const [2, 3, 4, 6, 12])
                  ChoiceChip(showCheckmark: false, label: Text('$m meses'), selected: _meses == m, onSelected: (_) => setState(() => _meses = m)),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _nota,
              maxLines: 3,
              maxLength: 400,
              decoration: const InputDecoration(labelText: 'Algo más que quieras contar (opcional)'),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: BarraAbajo(
          child: FilledButton(onPressed: _valor <= 0 || _enviando ? null : _enviar, child: const Text('Enviar pedido')),
        ),
      ),
    );
  }
}
