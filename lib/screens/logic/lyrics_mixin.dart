import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:audio_service/audio_service.dart';
import '../../services/audio_player_handler.dart';
import '../../services/lyrics_logic.dart';
import '../../services/database_helper.dart';
import '../../services/lyrics_service.dart';
import '../../services/mix/mix_lyrics_logic.dart';
import '../../services/translation_service.dart';
import '../../providers/settings_provider.dart';
import '../../theme/app_fonts.dart';
import '../../theme/area_colors.dart';
import '../../services/app_log.dart';

/// La letra de lo que suena, sin su aspecto: la busca, sigue la línea activa
/// (y la palabra, con [wordPosition]), traduce y se desplaza sola.
///
/// Para el desplazamiento, la lista usa [lyricsScroll] y cada línea la clave de
/// [lyricKeys]; al tocarla el usuario, `userScrolling = true`.
mixin LyricsMixin<W extends StatefulWidget> on State<W> {
  MediaItem get lyricsInitialItem;
  AudioPlayerHandler get lyricsHandler;

  // La canción que se muestra ahora mismo. Antes el sheet sólo tenía el
  // `MediaItem` que le pasó el constructor (fijo mientras el sheet vive), así
  // que al pasar a la siguiente canción con el sheet abierto la letra
  // (y su resaltado) se quedaban congelados en la anterior. Ahora se
  // escucha `audioHandler.mediaItem` y este campo es lo único que el resto
  // de la clase lee — nunca `lyricsInitialItem` fuera de `initState`.
  late MediaItem lyricsItem;
  StreamSubscription<MediaItem?>? _mediaItemSub;
  bool lyricsLoading = true;
  String? lyricsText;
  List<LyricLine> lyricLines = [];

  /// Los dos orígenes del mix que suena; con ellos la letra son dos paneles
  /// estáticos en vez de la letra del título combinado.
  MixLyricSources? mixSources;
  AppTextScale lyricsScale = AppTextScale.normal;
  int activeLine = -1;
  bool showTranslation = false;
  bool isTranslating = false;
  List<String>? translatedLines;
  final ScrollController lyricsScroll = ScrollController();
  final List<GlobalKey> lyricKeys = [];
  StreamSubscription<Duration>? _positionSub;
  final ValueNotifier<Duration> wordPosition = ValueNotifier(Duration.zero);
  bool userScrolling = false;
  DateTime lastScrollTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    lyricsItem = lyricsInitialItem;
    // Antes esto vivía en un StreamBuilder<Duration> envolviendo TODA la
    // ListView de letras, así que cada tick de posición (varias veces por
    // segundo) reconstruía las líneas visibles enteras — con la traducción
    // sumando un segundo Text por línea, el costo se duplicaba y el
    // resaltado se sentía trabado/desincronizado. `activeLine` ahora es
    // estado real: sólo dispara `setState` cuando la línea activa cambia de
    // verdad (una vez cada tantos segundos), no en cada tick de posición.
    _positionSub = lyricsHandler.player.positionStream.listen(
      _onPosition,
    );
    _mediaItemSub = lyricsHandler.mediaItem.listen(_onMediaItemChanged);
    _loadLyrics();
  }

  // Un mix no tiene letra propia: se resuelven sus dos canciones originales
  // antes de buscar nada, para no buscar ni cachear la letra del título
  // combinado.
  Future<void> _loadLyrics({bool reTranslateAfter = false}) async {
    final requestedSongId = lyricsItem.id;
    final sources = await resolveMixLyricSources(
      itemId: requestedSongId,
      extras: lyricsItem.extras,
      byMixId: DatabaseHelper.instance.getMixById,
      bySavedSongId: DatabaseHelper.instance.getMixBySavedSongId,
    );
    if (!mounted || lyricsItem.id != requestedSongId) return;
    if (sources != null) {
      setState(() {
        mixSources = sources;
        lyricsLoading = false;
      });
      return;
    }
    fetchLyrics(reTranslateAfter: reTranslateAfter);
  }

  Future<String?> fetchMixSideLyrics(MixLyricSource source) =>
      LyricsService.instance.getLyrics(
        songId: source.id,
        title: source.title,
        artist: source.artist,
        durationSeconds: 0,
      );

  void _onMediaItemChanged(MediaItem? item) {
    if (item == null || item.id == lyricsItem.id) return;
    final wasShowingTranslation = showTranslation;
    setState(() {
      lyricsItem = item;
      lyricsLoading = true;
      lyricsText = null;
      lyricLines = [];
      mixSources = null;
      lyricKeys.clear();
      activeLine = -1;
      translatedLines = null;
      showTranslation = false;
    });
    _loadLyrics(reTranslateAfter: wasShowingTranslation);
  }

  void _onPosition(Duration position) {
    wordPosition.value = position;
    if (lyricLines.isEmpty) return;
    int newActiveIndex = -1;
    for (int i = 0; i < lyricLines.length; i++) {
      final lineTime = lyricLines[i].time;
      final nextLineTime = i < lyricLines.length - 1
          ? lyricLines[i + 1].time
          : const Duration(hours: 1);
      if (position >= lineTime && position < nextLineTime) {
        newActiveIndex = i;
        break;
      }
    }
    if (newActiveIndex != activeLine && newActiveIndex != -1) {
      setState(() => activeLine = newActiveIndex);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        scrollToActiveLine(activeLine);
      });
    }
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _mediaItemSub?.cancel();
    lyricsScroll.dispose();
    wordPosition.dispose();
    super.dispose();
  }

  Widget buildLineText(
    int index,
    LyricLine line,
    bool isActive,
    LyricsColors colors,
  ) {
    if (!isActive || line.words.isEmpty) {
      return Text(line.text, textAlign: TextAlign.left);
    }
    final lineEnd =
        line.wordsEnd ??
        (index + 1 < lyricLines.length
            ? lyricLines[index + 1].time
            : line.words.last.start + const Duration(seconds: 4));
    return ValueListenableBuilder<Duration>(
      valueListenable: wordPosition,
      builder: (context, position, _) {
        final p = wordProgressAt(line.words, lineEnd, position);
        return Text.rich(
          TextSpan(
            children: [
              for (var i = 0; i < line.words.length; i++)
                TextSpan(
                  text: line.words[i].text,
                  style: TextStyle(
                    color: i < p.index
                        ? colors.active
                        : i == p.index
                        ? Color.lerp(colors.inactive, colors.active, p.progress)
                        : colors.inactive,
                  ),
                ),
            ],
          ),
          textAlign: TextAlign.left,
        );
      },
    );
  }

  void fetchLyrics({bool reTranslateAfter = false}) async {
    // Se captura el id pedido: si la canción vuelve a cambiar mientras esta
    // petición está en vuelo, la respuesta llega tarde y no debe pisar la
    // letra de la canción que ya está sonando ahora.
    final requestedSongId = lyricsItem.id;
    try {
      final lyrics = await LyricsService.instance.getLyrics(
        songId: requestedSongId,
        title: lyricsItem.title,
        artist: lyricsItem.artist ?? '',
        durationSeconds: lyricsItem.duration?.inSeconds ?? 0,
      );
      if (!mounted || lyricsItem.id != requestedSongId) return;

      if (lyrics != null && lyrics.isNotEmpty) {
        final lines = LyricsService.instance.parseLrc(lyrics);
        setState(() {
          lyricsText = lyrics;
          lyricLines = lines;
          lyricKeys.clear();
          lyricKeys.addAll(List.generate(lines.length, (_) => GlobalKey()));
          lyricsLoading = false;
        });
      } else {
        setState(() {
          lyricsText = null;
          lyricsLoading = false;
        });
      }
    } catch (e) {
      appLog('Error fetching lyrics: $e');
      if (mounted && lyricsItem.id == requestedSongId) {
        setState(() {
          lyricsText = null;
          lyricsLoading = false;
        });
      }
      return;
    }
    if (reTranslateAfter &&
        lyricsText != null &&
        lyricsItem.id == requestedSongId) {
      await toggleTranslation();
    }
  }

  Future<void> toggleTranslation() async {
    if (lyricsText == null) return;
    if (showTranslation) {
      setState(() => showTranslation = false);
      return;
    }
    if (translatedLines != null) {
      setState(() => showTranslation = true);
      return;
    }

    setState(() => isTranslating = true);
    final targetLang = context.read<SettingsProvider>().language.name;
    final requestedSongId = lyricsItem.id;
    final sourceLines = lyricLines.isNotEmpty
        ? lyricLines.map((l) => l.text).toList()
        : lyricsText!.split('\n');
    try {
      final translated = await TranslationService.instance.translateLines(
        songId: requestedSongId,
        lines: sourceLines,
        targetLang: targetLang,
        onProgress: (partial) {
          // Muestra la traducción a medida que van llegando las tandas, en
          // vez de esperar a que la canción entera termine de traducirse.
          if (!mounted || lyricsItem.id != requestedSongId) return;
          setState(() {
            translatedLines = partial;
            showTranslation = true;
            isTranslating = false;
          });
        },
      );
      if (mounted && lyricsItem.id == requestedSongId) {
        setState(() {
          translatedLines = translated;
          showTranslation = true;
          isTranslating = false;
        });
      }
    } catch (e) {
      appLog('Error traduciendo letra: $e');
      if (mounted && lyricsItem.id == requestedSongId) {
        setState(() => isTranslating = false);
      }
    }
  }

  void scrollToActiveLine(int index) {
    if (index < 0 || index >= lyricKeys.length) return;

    if (userScrolling &&
        DateTime.now().difference(lastScrollTime).inSeconds < 3) {
      return;
    }

    userScrolling = false;

    final key = lyricKeys[index];
    if (key.currentContext != null) {
      Scrollable.ensureVisible(
        key.currentContext!,
        duration: const Duration(milliseconds: 300),
        alignment: 0.5,
      );
    }
  }
}
