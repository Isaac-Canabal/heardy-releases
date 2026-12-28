import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/app_log.dart';
import '../services/mix/mix_lyrics_logic.dart';
import '../theme/app_colors.dart';

typedef MixLyricsFetcher = Future<String?> Function(MixLyricSource source);

const double kMixLyricsSideBySideMinWidth = 600;

bool mixLyricsSideBySide(double width) => width >= kMixLyricsSideBySideMinWidth;

/// Las letras de las dos canciones originales de un mix en dos paneles
/// independientes y estáticos: la línea de tiempo del mix no se guarda, así que
/// no hay resaltado ni avance con la reproducción. Lado a lado si cabe, uno
/// encima del otro si no.
class MixSplitLyrics extends StatelessWidget {
  final MixLyricSources sources;
  final MixLyricsFetcher fetch;
  /// null: los tonos del tema.
  final Color? textColor;
  final Color? headerColor;
  final double fontSize;
  final String? fontFamily;

  const MixSplitLyrics({
    super.key,
    required this.sources,
    required this.fetch,
    this.textColor,
    this.headerColor,
    this.fontSize = 16,
    this.fontFamily,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final paneA = _LyricsPane(
      key: ValueKey('mix-lyrics-pane-a-${sources.a.id}'),
      listKey: const ValueKey('mix-lyrics-list-a'),
      source: sources.a,
      header: l10n.mixLyricsSongA(mixLyricSourceLabel(sources.a)),
      fetch: fetch,
      textColor: textColor,
      headerColor: headerColor,
      fontSize: fontSize,
      fontFamily: fontFamily,
    );
    final paneB = _LyricsPane(
      key: ValueKey('mix-lyrics-pane-b-${sources.b.id}'),
      listKey: const ValueKey('mix-lyrics-list-b'),
      source: sources.b,
      header: l10n.mixLyricsSongB(mixLyricSourceLabel(sources.b)),
      fetch: fetch,
      textColor: textColor,
      headerColor: headerColor,
      fontSize: fontSize,
      fontFamily: fontFamily,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (mixLyricsSideBySide(constraints.maxWidth)) {
          return Row(
            children: [
              Expanded(child: paneA),
              VerticalDivider(color: AppColors.divider, width: 1),
              Expanded(child: paneB),
            ],
          );
        }
        return Column(
          children: [
            Expanded(child: paneA),
            Divider(color: AppColors.divider, height: 1),
            Expanded(child: paneB),
          ],
        );
      },
    );
  }
}

class _LyricsPane extends StatefulWidget {
  final Key listKey;
  final MixLyricSource source;
  final String header;
  final MixLyricsFetcher fetch;
  /// null: los tonos del tema.
  final Color? textColor;
  final Color? headerColor;
  final double fontSize;
  final String? fontFamily;

  const _LyricsPane({
    super.key,
    required this.listKey,
    required this.source,
    required this.header,
    required this.fetch,
    required this.textColor,
    required this.headerColor,
    required this.fontSize,
    required this.fontFamily,
  });

  @override
  State<_LyricsPane> createState() => _LyricsPaneState();
}

class _LyricsPaneState extends State<_LyricsPane> {
  bool _loading = true;
  List<String> _lines = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var lines = <String>[];
    try {
      final raw = await widget.fetch(widget.source);
      if (raw != null) lines = plainLyricLines(raw);
    } catch (e) {
      appLog('Error cargando la letra de un lado del mix: $e');
    }
    if (!mounted) return;
    setState(() {
      _lines = lines;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Text(
            widget.header,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: widget.fontFamily,
              color: widget.headerColor ?? AppColors.onSurface,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        Expanded(child: _body(context)),
      ],
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_lines.isEmpty) {
      return Center(
        child: Text(
          AppLocalizations.of(context)!.lyricsUnavailable,
          style: TextStyle(color: AppColors.ink38, fontSize: 16),
        ),
      );
    }
    return ListView.builder(
      key: widget.listKey,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: _lines.length,
      itemBuilder: (context, i) => _lines[i].isEmpty
          ? SizedBox(height: widget.fontSize)
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(
                _lines[i],
                style: TextStyle(
                  fontFamily: widget.fontFamily,
                  color: widget.textColor ?? AppColors.ink70,
                  fontSize: widget.fontSize,
                  height: 1.5,
                ),
              ),
            ),
    );
  }
}
