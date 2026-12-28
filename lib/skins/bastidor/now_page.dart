import 'package:flutter/material.dart';

import '../skin_page.dart';
import 'bastidor_strings.dart';
import 'rack_kit.dart';
import 'rack_layout.dart';
import 'rack_look.dart';
import 'rack_modules.dart';

/// En el escritorio el panel está siempre a la derecha; su página en el centro
/// da toda la altura a la letra y la cola.
class NowPage extends StatefulWidget {
  final bool active;
  const NowPage({super.key, required this.active});

  @override
  State<NowPage> createState() => _NowPageState();
}

class _NowPageState extends State<NowPage> {
  @override
  void initState() {
    super.initState();
    if (widget.active) _showPanel();
  }

  @override
  void didUpdateWidget(NowPage old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _showPanel();
  }

  /// Los mandos están en el panel: al venir aquí tiene que verse.
  void _showPanel() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final shell = SkinShellScope.maybeOf(context);
        if (shell != null && shell.isDesktop && !shell.panelOpen) shell.setPanelOpen(true);
      });

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    const lyrics = RackModule(slot: RackSlot('lyrics', 0, 4, 6));
    const queue = RackModule(slot: RackSlot('queue', 0, 4, 4));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      RackHeader(title: BastidorStrings.nowPage.of(context)),
      Expanded(
        child: Padding(
          padding: EdgeInsets.fromLTRB(look.margin, 0, look.margin, look.margin),
          child: LayoutBuilder(
            builder: (context, box) => Flex(
              direction: box.maxWidth > 720 ? Axis.horizontal : Axis.vertical,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Expanded(flex: 3, child: lyrics),
                SizedBox(width: look.gap, height: look.gap),
                const Expanded(flex: 2, child: queue),
              ],
            ),
          ),
        ),
      ),
    ]);
  }
}
