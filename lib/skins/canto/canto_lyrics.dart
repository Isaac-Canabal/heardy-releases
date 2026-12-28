import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/settings_provider.dart';
import '../../screens/logic/lyrics_mixin.dart';
import '../../services/audio_player_handler.dart';
import '../../theme/app_fonts.dart';
import '../../theme/area_colors.dart';
import '../../widgets/mix_split_lyrics.dart';
import 'canto_options.dart';
import 'canto_strings.dart';

/// La letra, al dorso de la funda.
class CantoLyrics extends StatefulWidget {
  final MediaItem item;
  final AudioPlayerHandler handler;
  final double size;
  const CantoLyrics({super.key, required this.item, required this.handler, this.size = 23});

  @override
  State<CantoLyrics> createState() => _CantoLyricsState();
}

class _CantoLyricsState extends State<CantoLyrics> with LyricsMixin {
  @override
  MediaItem get lyricsInitialItem => widget.item;
  @override
  AudioPlayerHandler get lyricsHandler => widget.handler;

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    lyricsScale = context.select<SettingsProvider, AppTextScale>((s) => s.lyricsTextScale);
    final size = lyricsLineFontSize(widget.size, lyricsScale, cinemaMode: false);
    final colors = LyricsColors(active: look.ink, inactive: look.ink2, plain: look.ink, translation: look.ink2);
    final Widget body;
    final sources = mixSources;
    if (lyricsLoading) {
      body = Center(child: CircularProgressIndicator(color: look.ink));
    } else if (sources != null) {
      body = MixSplitLyrics(sources: sources, fetch: fetchMixSideLyrics, textColor: look.ink, headerColor: look.ink, fontFamily: look.bodyFamily, fontSize: 16);
    } else if (lyricsText == null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(AppLocalizations.of(context)!.lyricsUnavailable, textAlign: TextAlign.center, style: TextStyle(color: look.ink2, fontSize: 16)),
        ),
      );
    } else {
      body = _lines(look, colors, size);
    }
    return Stack(
      children: [
        Positioned.fill(child: body),
        if (lyricsText != null && !lyricsLoading)
          Positioned(
            right: 4,
            bottom: 4,
            child: Material(
              color: look.softTones[1].$1,
              child: isTranslating
                  ? Padding(
                      padding: const EdgeInsets.all(14),
                      child: SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: look.softTones[1].$2)),
                    )
                  : IconButton(
                      tooltip: CantoStrings.translate.of(context),
                      isSelected: showTranslation,
                      icon: Icon(showTranslation ? Icons.translate_rounded : Icons.translate_outlined, color: look.softTones[1].$2, size: 20),
                      onPressed: toggleTranslation,
                    ),
            ),
          ),
      ],
    );
  }

  Widget _lines(CantoLook look, LyricsColors colors, double size) {
    final synced = lyricLines.isNotEmpty;
    final lines = synced ? [for (final l in lyricLines) l.text] : lyricsText!.split('\n');
    return NotificationListener<UserScrollNotification>(
      onNotification: (n) {
        if (n.direction != ScrollDirection.idle) {
          userScrolling = true;
          lastScrollTime = DateTime.now();
        }
        return false;
      },
      // Todas construidas: si no, la línea que suena no existe aún cuando toca
      // llevarla a la vista (al abrir la letra a media canción).
      child: SingleChildScrollView(
        controller: lyricsScroll,
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 64),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: List.generate(lines.length, (i) {
          final active = synced && i == activeLine;
          final translated = showTranslation && translatedLines != null && i < translatedLines!.length ? translatedLines![i].trim() : '';
          final text = Padding(
            padding: EdgeInsets.symmetric(vertical: synced ? 7 : 3),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DefaultTextStyle.merge(
                  style: TextStyle(
                    color: active ? colors.active : (synced ? colors.inactive.withValues(alpha: .8) : colors.plain),
                    fontSize: synced ? size : size * .78,
                    height: 1.25,
                    fontWeight: synced ? FontWeight.w700 : FontWeight.w500,
                  ),
                  child: synced ? buildLineText(i, lyricLines[i], active, colors) : Text(lines[i]),
                ),
                if (translated.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(translated, style: TextStyle(color: colors.translation, fontSize: size * .68, height: 1.3)),
                  ),
              ],
            ),
          );
          if (!synced) return text;
          return InkWell(
            key: lyricKeys[i],
            onTap: () {
              widget.handler.seek(lyricLines[i].time);
              setState(() {
                activeLine = i;
                userScrolling = false;
              });
              scrollToActiveLine(i);
            },
            child: text,
          );
        })),
      ),
    );
  }
}
