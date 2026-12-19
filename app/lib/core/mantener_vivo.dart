import 'package:flutter/widgets.dart';

/// Mantiene viva una pestaña de un `TabBarView` al cambiar de pestaña
/// (Victor, 19-12-2026): sin esto, al volver se armaba de nuevo, el scroll se
/// recortaba mientras el contenido se volvía a abrir y la vista daba un tirón.
class MantenerVivo extends StatefulWidget {
  const MantenerVivo({super.key, required this.child});
  final Widget child;

  @override
  State<MantenerVivo> createState() => _MantenerVivoState();
}

class _MantenerVivoState extends State<MantenerVivo> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
