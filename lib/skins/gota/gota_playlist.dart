import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/playlist.dart';
import '../../models/song.dart';
import '../../providers/music_provider.dart';
import '../../screens/logic/playlist_detail_mixin.dart';
import '../../screens/online_playlist_detail_screen.dart';
import '../../services/audio_player_handler.dart';
import '../../services/playlist_queue_logic.dart';
import '../../services/remote_track_actions.dart' show formatTrackDuration;
import '../../widgets/mini_player.dart';
import '../../widgets/playlist_actions.dart';
import '../../widgets/rematch_review_sheet.dart';
import '../../widgets/transition_playlist_entry.dart';
import '../skin_page.dart';
import 'gota_icons.dart';
import 'gota_options.dart';
import 'gota_palette.dart';
import 'gota_player.dart';
import 'gota_strings.dart';
import 'gota_widgets.dart';

/// Desde cuántas canciones merece la pena un buscador dentro de la playlist.
const kGotaPlaylistSearchFrom = 8;

class GotaPlaylistScreen extends StatefulWidget {
  final String playlistId;
  const GotaPlaylistScreen({super.key, required this.playlistId});

  @override
  State<GotaPlaylistScreen> createState() => _GotaPlaylistScreenState();
}

class _GotaPlaylistScreenState extends State<GotaPlaylistScreen> with PlaylistDetailMixin {
  @override
  String get playlistId => widget.playlistId;

  void _play(List<Song> ordered, Playlist playlist, {bool shuffle = false}) {
    if (ordered.isEmpty) return;
    final handler = context.read<AudioPlayerHandler>();
    handler.setShuffleMode(shuffle ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none);
    playSong(handler, ordered, shuffle ? ordered[math.Random().nextInt(ordered.length)] : ordered.first,
        playlist.name);
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    final matches = music.playlists.where((p) => p.id == playlistId);
    if (matches.isEmpty) {
      return Scaffold(
        backgroundColor: tones.paper,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              child: GotaEmpty(
                title: l10n.playlistGoneTitle,
                body: l10n.playlistGoneBody,
                action: GotaPill(l10n.commonBack, accent: true, onTap: () => Navigator.of(context).maybePop()),
              ),
            ),
          ),
        ),
      );
    }
    final playlist = matches.first;
    if (playlist.isOnline) return OnlinePlaylistDetailScreen(playlistId: playlist.id);

    final all = music.currentPlaylistSongs;
    final ordered = orderedSongs(all);
    final visible = filterSongsByQuery(ordered, songQuery);
    final desktop = SkinShellScope.maybeOf(context)?.isDesktop ?? false;

    return GotaStatusBar(
      onDark: tones.zoneIsDark,
      child: Scaffold(
        backgroundColor: tones.paper,
        bottomNavigationBar: rematchMode
            ? RematchSelectionBar(
                selectedCount: rematchSelected.length,
                totalCount: visible.length,
                onToggleAll: () => setState(() {
                  final ids = visible.map((s) => s.id);
                  ids.every(rematchSelected.contains) ? rematchSelected.removeAll(ids) : rematchSelected.addAll(ids);
                }),
                onConfirm: () => runRematch(all),
                onCancel: exitRematchMode,
              )
            : null,
        body: rematchMode
            ? SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    GotaPageHeader(
                        title: l10n.rematchSelectedCount(rematchSelected.length), onBack: exitRematchMode),
                    Expanded(
                      child: RematchSelectionList(
                        songs: visible,
                        selected: rematchSelected,
                        onToggle: (id) => setState(() {
                          if (!rematchSelected.add(id)) rematchSelected.remove(id);
                        }),
                      ),
                    ),
                  ],
                ),
              )
            : Column(
                children: [
                  Expanded(child: _scroll(playlist, all, ordered, visible, tones, l10n, desktop)),
                  MediaQuery.removePadding(context: context, removeTop: true, child: const MiniPlayer()),
                ],
              ),
      ),
    );
  }

  Widget _scroll(Playlist playlist, List<Song> all, List<Song> ordered, List<Song> visible, GotaTones tones,
      AppLocalizations l10n, bool desktop) {
    final seconds = all.fold<int>(0, (sum, s) => sum + s.duration);
    final handler = context.read<AudioPlayerHandler>();
    final music = context.read<MusicProvider>();
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: _Header(
            playlist: playlist,
            desktop: desktop,
            onPlay: () => _play(ordered, playlist),
            onShuffle: all.isEmpty ? null : () => _play(ordered, playlist, shuffle: true),
            onMore: () => _showMore(playlist, all),
            subtitle: all.isEmpty ? null : l10n.homeSongsCount(all.length, gotaLongTime(seconds)),
            empty: all.isEmpty,
          ),
        ),
        if (all.isEmpty)
          SliverToBoxAdapter(child: GotaEmpty(title: l10n.playlistEmptyTitle, body: l10n.playlistEmptyBody))
        else ...[
          if (all.length >= 2)
            SliverToBoxAdapter(
              child: _Width(
                child: PlaylistTransitionsEntry(playlistId: playlist.id, playlistName: playlist.name, songs: all),
              ),
            ),
          if (all.length >= kGotaPlaylistSearchFrom && !isReordering)
            SliverToBoxAdapter(
              child: _Width(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                  child: GotaField(
                    controller: songSearchController,
                    hint: l10n.playlistSearchHint,
                    trailing: songQuery.isEmpty
                        ? null
                        : GotaRound(GotaIcons.close,
                            outline: false,
                            label: MaterialLocalizations.of(context).clearButtonTooltip,
                            onTap: songSearchController.clear),
                  ),
                ),
              ),
            ),
          if (isReordering)
            SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: GotaPill(l10n.playlistFinishEditing,
                      icon: GotaIcons.check, accent: true, onTap: () => setState(() => isReordering = false)),
                ),
              ),
            ),
          if (visible.isEmpty)
            SliverToBoxAdapter(
              child: GotaEmpty(title: l10n.playlistNoResultsTitle, body: l10n.playlistNoResultsBody(songQuery)),
            )
          else if (isReordering)
            SliverReorderableList(
              itemCount: visible.length,
              onReorderItem: (from, to) => reorderVisible(visible, from, to > from ? to + 1 : to),
              itemBuilder: (context, i) => Material(
                key: ValueKey(visible[i].id),
                color: tones.paper,
                child: _Width(
                  child: ReorderableDragStartListener(
                    index: i,
                    child: _row(visible[i],
                        trailing: const Padding(padding: EdgeInsets.all(12), child: GotaIcon(GotaIcons.grip))),
                  ),
                ),
              ),
            )
          else
            StreamBuilder<String?>(
              stream: handler.mediaItem.map((item) => item?.id).distinct(),
              initialData: handler.mediaItem.value?.id,
              builder: (context, playing) => SliverList.builder(
                itemCount: visible.length,
                itemBuilder: (context, i) {
                  final song = visible[i];
                  return _Width(
                    child: Dismissible(
                      key: ValueKey(song.id),
                      background: _swipe(tones.accent, tones.onAccent, GotaIcons.queue, Alignment.centerLeft),
                      secondaryBackground: _swipe(Theme.of(context).colorScheme.error,
                          Theme.of(context).colorScheme.onError, GotaIcons.trash, Alignment.centerRight),
                      confirmDismiss: (direction) async {
                        if (direction != DismissDirection.startToEnd) return true;
                        await playNext(song, playlist.name);
                        return false;
                      },
                      onDismissed: (_) => removeSongWithUndo(song),
                      child: _row(
                        song,
                        active: playing.data == song.id,
                        onTap: () => playing.data == song.id
                            ? openGotaPlayer(context)
                            : playSong(handler, ordered, song, playlist.name),
                        onLongPress: () => showSongActions(context, handler, music, song),
                        trailing: desktop
                            ? GotaRound(GotaIcons.dots,
                                outline: false,
                                color: playing.data == song.id ? Colors.white : tones.text,
                                label: GotaStrings.playlistOptions.of(context, {'name': song.title}),
                                onTap: () => showSongActions(context, handler, music, song))
                            : null,
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 28)),
      ],
    );
  }

  Widget _swipe(Color fill, Color color, GotaIcons icon, Alignment alignment) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        alignment: alignment,
        decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
        child: GotaIcon(icon, color: color),
      );

  Widget _row(Song song,
          {bool active = false, VoidCallback? onTap, VoidCallback? onLongPress, Widget? trailing}) =>
      GotaRow(
        leading: GotaCover(
            seed: song.id, artPath: song.artPath, size: 48, ring: active ? BorderSide.none : null),
        title: song.title,
        subtitle: song.artist,
        time: song.duration > 0 ? formatTrackDuration(song.duration) : null,
        active: active,
        onTap: onTap,
        onLongPress: onLongPress,
        trailing: trailing,
      );

  void _showMore(Playlist playlist, List<Song> all) {
    final l10n = AppLocalizations.of(context)!;
    showGotaSheet<void>(
      context,
      title: playlist.name,
      builder: (sheet) {
        final tones = GotaTones.of(sheet);
        void leave(VoidCallback then) {
          Navigator.of(sheet).pop();
          then();
        }

        final sorts = {
          'manual': l10n.playlistSortImportOrder,
          'artist': l10n.playlistSortArtist,
          'title': l10n.playlistSortTitle,
          'duration': l10n.playlistSortDuration,
        };
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (all.length > 1) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(l10n.playlistSortTooltip, style: GotaType.strong(16, tones.text)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in sorts.entries)
                      GotaPill(e.value,
                          selected: sortBy == e.key, onTap: () => leave(() => setState(() => sortBy = e.key))),
                  ],
                ),
              ),
              GotaAction(GotaIcons.sort, l10n.playlistModifyOrder,
                  key: const Key('gota_reorder'),
                  onTap: () => leave(() => setState(() {
                        sortBy = 'manual';
                        isReordering = true;
                      }))),
            ],
            if ((playlist.originalUrl ?? '').isNotEmpty)
              GotaAction(GotaIcons.refresh, l10n.playlistUpdateFromYoutube,
                  onTap: isUpdatingFromYoutube ? null : () => leave(() => updateFromYoutube(playlist))),
            if (all.isNotEmpty)
              GotaAction(GotaIcons.search, l10n.rematchTooltip,
                  key: const Key('rematch_button'),
                  onTap: () => leave(() => setState(() {
                        rematchMode = true;
                        isReordering = false;
                        rematchSelected.clear();
                      }))),
            GotaAction(GotaIcons.image, GotaStrings.changeIcon.of(sheet),
                key: const Key('gota_change_icon'),
                onTap: () => leave(() => showGotaIconPicker(context, playlist))),
            GotaAction(GotaIcons.pencil, l10n.commonRename,
                onTap: () => leave(() => showRenamePlaylist(context, playlist))),
            GotaAction(GotaIcons.trash, l10n.commonDelete,
                color: Theme.of(sheet).colorScheme.error,
                onTap: () => leave(() => confirmDeletePlaylist(context, playlist))),
          ],
        );
      },
    );
  }
}

/// Ancho de lectura en ventanas grandes.
class _Width extends StatelessWidget {
  const _Width({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 820), child: child));
}

class _Header extends StatelessWidget {
  const _Header({
    required this.playlist,
    required this.desktop,
    required this.onPlay,
    required this.onShuffle,
    required this.onMore,
    required this.subtitle,
    required this.empty,
  });

  final Playlist playlist;
  final bool desktop;
  final VoidCallback onPlay;
  final VoidCallback? onShuffle;
  final VoidCallback onMore;
  final String? subtitle;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final handler = context.read<AudioPlayerHandler>();
    final top = MediaQuery.paddingOf(context).top;
    const disc = 176.0;
    final zone = top + 154;
    return Column(
      children: [
        Stack(
          alignment: Alignment.topCenter,
          children: [
            // El aro y el botón sobresalen de la cabecera.
            SizedBox(height: zone + 88, width: double.infinity),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: zone,
              child: CustomPaint(painter: _CurvePainter(tones.zoneIsDark ? tones.zone : tones.paper)),
            ),
            Positioned(
              left: 16,
              right: 16,
              top: top + 10,
              child: Row(
                children: [
                  GotaRound(GotaIcons.back,
                      color: tones.onZone,
                      label: GotaStrings.back.of(context),
                      onTap: () => Navigator.of(context).maybePop()),
                  const Spacer(),
                  GotaRound(GotaIcons.shuffle,
                      color: tones.onZone, label: GotaStrings.shufflePlay.of(context), onTap: onShuffle),
                  const SizedBox(width: 8),
                  GotaRound(GotaIcons.dots,
                      key: const Key('gota_playlist_more'),
                      color: tones.onZone,
                      label: GotaStrings.more.of(context),
                      onTap: onMore),
                ],
              ),
            ),
            Positioned(
              top: zone + 80 - disc,
              child: SizedBox(
                width: disc + 48,
                height: disc + 8,
                child: Stack(
                  children: [
                    Positioned(
                      left: 24,
                      top: 0,
                      child: GotaPlaylistDisc(
                        playlist: playlist,
                        size: disc,
                        ring: tones.zoneIsDark ? BorderSide(color: tones.paper, width: 7) : null,
                      ),
                    ),
                    if (!empty)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(shape: BoxShape.circle, color: tones.paper),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: GotaNowPlaying(
                              builder: (context, item) => GotaPlayingBuilder(builder: (context, playing) {
                                final mine = item?.extras?['playlist_id'] == playlist.id;
                                return GotaRound(
                                  mine && playing ? GotaIcons.pause : GotaIcons.play,
                                  key: const Key('gota_playlist_play'),
                                  label: (mine && playing ? GotaStrings.pause : GotaStrings.play).of(context),
                                  fill: tones.accent,
                                  color: tones.onAccent,
                                  size: 68,
                                  onTap: mine ? () => gotaTogglePlay(handler) : onPlay,
                                );
                              }),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Semantics(
            header: true,
            child: Text(playlist.name,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: GotaType.title(playlist.name.length > 30 ? 26 : 32, tones.text)),
          ),
        ),
        if (subtitle != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
            child: Text(subtitle!, textAlign: TextAlign.center, style: GotaType.text(16, tones.muted)),
          ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _CurvePainter extends CustomPainter {
  const _CurvePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height - 34)
        ..quadraticBezierTo(size.width / 2, size.height + 34, 0, size.height - 34)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_CurvePainter old) => old.color != color;
}

/// «38 min», «2 h 5 min»; por debajo del minuto, segundos.
String gotaLongTime(int seconds) {
  if (seconds > 0 && seconds < 60) return '$seconds s';
  final minutes = (seconds / 60).floor();
  if (minutes < 60) return '$minutes min';
  return minutes % 60 == 0 ? '${minutes ~/ 60} h' : '${minutes ~/ 60} h ${minutes % 60} min';
}
