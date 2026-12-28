import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/music_provider.dart';
import '../../services/database_helper.dart';
import '../../theme/app_theme.dart';

typedef NoirPlaylistSummary = ({int songCount, int totalSeconds, String? coverArtPath, String? thumbnailUrl});

/// El resumen de una playlist. Se vuelve a leer cuando cambia la biblioteca, no
/// en cada reconstrucción.
class NoirSummary extends StatefulWidget {
  final String playlistId;
  final Widget Function(BuildContext context, NoirPlaylistSummary? summary) builder;
  const NoirSummary({super.key, required this.playlistId, required this.builder});

  @override
  State<NoirSummary> createState() => _NoirSummaryState();
}

class _NoirSummaryState extends State<NoirSummary> {
  NoirPlaylistSummary? _summary;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.watch<MusicProvider>();
    _load();
  }

  @override
  void didUpdateWidget(NoirSummary old) {
    super.didUpdateWidget(old);
    if (old.playlistId != widget.playlistId) {
      _summary = null;
      _load();
    }
  }

  Future<void> _load() async {
    final id = widget.playlistId;
    try {
      final summary = await DatabaseHelper.instance.getPlaylistSummary(id);
      if (mounted && id == widget.playlistId && summary != _summary) setState(() => _summary = summary);
    } catch (e) {
      print('Noir: no se pudo leer una playlist (${e.runtimeType})');
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _summary);
}

String noirSummaryText(BuildContext context, NoirPlaylistSummary? summary) => summary == null
    ? ''
    : AppLocalizations.of(context)!.homeSongsCount(summary.songCount, AppTheme.formatDuration(summary.totalSeconds));
