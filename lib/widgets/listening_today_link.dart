import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../providers/period_statistics_controller.dart';
import '../providers/sync_provider.dart';
import '../screens/statistics_screen.dart';
import '../services/audio_player_handler.dart';
import '../services/statistics_service.dart' show formatListenTime;
import '../skins/skin_page.dart';
import '../theme/app_colors.dart';

/// Tiempo escuchado hoy. Se vuelve a leer al cambiar de canción (es cuando se
/// guarda la escucha anterior) y al importar historial. [builder] recibe los
/// segundos, o null mientras no se sepan.
class ListeningToday extends StatefulWidget {
  final Widget Function(BuildContext context, int? seconds) builder;
  const ListeningToday({super.key, required this.builder});

  @override
  State<ListeningToday> createState() => _ListeningTodayState();
}

class _ListeningTodayState extends State<ListeningToday> {
  final _controller = PeriodStatisticsController();
  late final Stream<Object?>? _track =
      context.read<AudioPlayerHandler?>()?.mediaItem.map((item) => item?.id).distinct();
  late final _subscription = _track?.listen((_) async {
    // El reproductor guarda la escucha justo después de cambiar de pista.
    await Future<void>.delayed(const Duration(seconds: 1));
    if (mounted) await _controller.load();
  });

  @override
  void initState() {
    super.initState();
    _controller.load();
    _subscription;
  }

  int? _revision;

  @override
  void dispose() {
    _subscription?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final revision = context.select<SyncProvider?, int>((s) => s?.historyRevision ?? 0);
    if (_revision != null && _revision != revision) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.load();
      });
    }
    _revision = revision;
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => widget.builder(context, _controller.data?.totalSeconds),
    );
  }
}

void openStatistics(BuildContext context) {
  final shell = SkinShellScope.maybeOf(context);
  shell == null ? Navigator.of(context).push(StatisticsScreen.route()) : shell.openStatistics();
}

/// «Hoy: 56m ›», bajo el título de Inicio.
class ListeningTodayLink extends StatelessWidget {
  const ListeningTodayLink({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListeningToday(
      builder: (context, seconds) => InkWell(
        key: const Key('home_statistics_link'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => openStatistics(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  seconds == null || seconds == 0 ? l10n.statsHomeEmpty : l10n.statsHomeToday(formatListenTime(seconds)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.ink(0.6), fontSize: 13),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppColors.ink(0.5), size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
