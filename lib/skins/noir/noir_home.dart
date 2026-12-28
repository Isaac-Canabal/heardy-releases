import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../models/playlist.dart';
import '../../models/song.dart';
import '../../providers/music_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/skin_provider.dart';
import '../../screens/history_screen.dart';
import '../../screens/notifications_screen.dart';
import '../../screens/search_screen.dart';
import '../../screens/smart_lists_screen.dart';
import '../../services/audio_player_handler.dart';
import '../../services/database_helper.dart';
import '../../services/smart_lists.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/desktop_shell_scope.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/listening_today_link.dart';
import '../../widgets/playlist_actions.dart';
import '../skin_page.dart';
import 'noir_art.dart';
import 'noir_icons.dart';
import 'noir_shell.dart';
import 'noir_strings.dart';
import 'noir_style.dart';
import 'noir_summary.dart';
import 'noir_widgets.dart';
import 'noir_wordmark.dart';

/// Lo que más se ha escuchado y lo último que llegó, alternados y sin repetir:
/// la fila «Para ti» sale sólo de la biblioteca de este dispositivo.
List<Song> noirForYou(List<SongPlayStat> stats, DateTime now, {int limit = 14}) {
  final playable = [for (final s in stats) if (!s.song.missing) s];
  final most = buildSmartList(SmartListKind.mostPlayed, playable, now);
  final fresh = buildSmartList(SmartListKind.recentlyAdded, playable, now);
  final seen = <String>{};
  final result = <Song>[];
  for (var i = 0; result.length < limit && (i < most.length || i < fresh.length); i++) {
    for (final list in [most, fresh]) {
      if (i < list.length && result.length < limit && seen.add(list[i].song.id)) result.add(list[i].song);
    }
  }
  return result;
}

/// La playlist destacada cambia cada día, no en cada visita.
T? noirOfTheDay<T>(List<T> items, DateTime now) =>
    items.isEmpty ? null : items[DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/ 86400000 % items.length];

class NoirHome extends StatefulWidget {
  final bool active;
  const NoirHome({super.key, required this.active});

  @override
  State<NoirHome> createState() => _NoirHomeState();
}

class _NoirHomeState extends State<NoirHome> {
  List<Song>? _forYou;
  List<Song> _recent = const [];
  int? _version;
  int _load = 0;

  @override
  void didUpdateWidget(NoirHome old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _reload();
  }

  Future<void> _reload() async {
    final load = ++_load;
    try {
      final db = DatabaseHelper.instance;
      final stats = await db.getSongPlayStats();
      final recent = await db.getRecentlyPlayedSongs(limit: 8);
      if (!mounted || load != _load) return;
      setState(() {
        _forYou = noirForYou(stats, DateTime.now());
        _recent = [for (final s in recent) if (!s.missing) s];
      });
    } catch (e) {
      print('Noir: no se pudo cargar Inicio (${e.runtimeType})');
      if (mounted && _forYou == null) setState(() => _forYou = const []);
    }
  }

  Future<void> _play(List<Song> songs, Song song, String label) async {
    DesktopShellScope.maybeOf(context)?.openNowPlaying();
    await context.read<MusicProvider>().playSearchResults(songs, song, context.read<AudioPlayerHandler>(), label);
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final l10n = AppLocalizations.of(context)!;
    if (music.pendingTidyNotice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final moved = context.read<MusicProvider>().takeTidyNotice();
        if (moved == null) return;
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.libraryTidySummarySnack(moved))));
      });
    }
    if (_version != music.librarySongsVersion) {
      _version = music.librarySongsVersion;
      _reload();
    }
    final look = NoirLook.of(context);
    final songs = _forYou;
    final featured = noirOfTheDay(music.playlists, DateTime.now());
    final empty = songs != null && songs.isEmpty && music.playlists.isEmpty;
    return NoirBackdrop(
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 620;
          final gutter = wide ? 32.0 : kNoirGutter;
          final pad = EdgeInsets.symmetric(horizontal: gutter);
          final forYou = NoirStrings.forYou.of(context);
          final recent = NoirStrings.recent.of(context);
          return ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              _Hero(wide: wide, gutter: gutter),
              Padding(
                padding: pad,
                child: GuideTarget(GuideTargetId.skin1, child: const _SearchPill()),
              ),
              if (empty)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: NoirEmpty(
                    title: NoirStrings.emptyHome.of(context),
                    body: NoirStrings.emptyHomeBody.of(context),
                    action: NoirButton(NoirStrings.add.of(context),
                        glyph: NoirGlyph.plus, onTap: () => SkinShellScope.of(context).selectPage(SkinPage.add)),
                  ),
                ),
              if (look.showFeatured && featured != null)
                Padding(padding: pad.copyWith(top: 16), child: _Featured(playlist: featured)),
              if (look.showForYou && songs != null && songs.isNotEmpty) ...[
                Padding(
                  padding: pad.copyWith(top: 8),
                  child: NoirSection(forYou, onMore: () => noirPush(context, () => const SmartListsScreen())),
                ),
                _ForYou(songs: songs, gutter: gutter, size: wide ? 128 : 104, onPlay: (s) => _play(songs, s, forYou)),
              ],
              if (look.showRecent && _recent.isNotEmpty) ...[
                Padding(
                  padding: pad.copyWith(top: 8),
                  child: NoirSection(recent, onMore: () => noirPush(context, () => const HistoryScreen())),
                ),
                Padding(
                  padding: pad,
                  child: wide
                      ? _Columns(children: [for (final s in _recent) _row(s, recent)])
                      : Column(children: [for (final s in _recent) _row(s, recent)]),
                ),
              ],
            ],
          );
        }),
      ),
    );
  }

  Widget _row(Song song, String label) =>
      NoirSongRow(key: ValueKey(song.id), song: song, onTap: () => _play(_recent, song, label));
}

/// Dos columnas que comparten el ancho.
class _Columns extends StatelessWidget {
  final List<Widget> children;
  const _Columns({required this.children});

  @override
  Widget build(BuildContext context) {
    final half = (children.length + 1) ~/ 2;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Column(children: children.sublist(0, half))),
      const SizedBox(width: 24),
      Expanded(child: Column(children: children.sublist(half))),
    ]);
  }
}

class _Hero extends StatelessWidget {
  final bool wide;
  final double gutter;
  const _Hero({required this.wide, required this.gutter});

  @override
  Widget build(BuildContext context) {
    final art = wide ? 250.0 : 226.0;
    return Stack(children: [
      Positioned(
        top: 0,
        right: 0,
        width: art,
        height: art,
        child: ExcludeSemantics(
          child: Stack(children: const [
            Positioned.fill(child: NoirArt('heroe', alignment: Alignment.topRight)),
            Positioned.fill(child: NoirFade(stops: [.55, 1])),
            Positioned.fill(
                child: NoirFade(from: Alignment.centerRight, to: Alignment.centerLeft, stops: [.45, 1])),
          ]),
        ),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(gutter, 12, gutter - 3, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!wide)
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const FittedBox(fit: BoxFit.scaleDown, child: NoirWordmark()),
                  const SizedBox(height: 6),
                  Text(NoirStrings.motto.of(context),
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      softWrap: false,
                      textScaler: TextScaler.noScaling,
                      style: noirSans(8.5, color: NoirColors.soft).copyWith(letterSpacing: 2)),
                ]),
              ),
              NoirRound(NoirGlyph.bell,
                  dark: true,
                  label: NoirStrings.notifications.of(context),
                  dot: context.select<NotificationsProvider, int>((n) => n.unreadCount) > 0,
                  onTap: () => noirPush(context, () => const NotificationsScreen())),
              const SizedBox(width: 4),
              const _Profile(),
            ]),
          SizedBox(height: wide ? 22 : 30),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: wide ? 420 : 240),
            child: NoirHeadline(NoirStrings.discover.of(context), NoirStrings.discoverAccent.of(context),
                size: wide ? 48 : 41),
          ),
          const SizedBox(height: 10),
          Text(NoirStrings.discoverBody.of(context), style: noirSans(15, color: NoirColors.soft, height: 1.27)),
          const ListeningTodayLink(),
        ]),
      ),
      if (wide) Positioned(top: 14, right: gutter - 3, child: const _Profile()),
    ]);
  }
}

class _Profile extends StatelessWidget {
  const _Profile();

  @override
  Widget build(BuildContext context) => GuideTarget(
        GuideTargetId.skin2,
        child: GuideTarget(
          GuideTargetId.friends,
          child: GuideTarget(
            GuideTargetId.smartLists,
            child: NoirRound(NoirGlyph.person,
                key: const Key('noir_profile'),
                dark: true,
                label: NoirStrings.more.of(context),
                onTap: () => showNoirProfile(context)),
          ),
        ),
      );
}

class _SearchPill extends StatelessWidget {
  const _SearchPill();

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: const Color(0xF2100B0C),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: NoirColors.line),
        ),
        child: Row(children: [
          Expanded(
            child: NoirPress(
              key: const Key('noir_search'),
              onTap: () => SkinShellScope.of(context).push(SearchScreen.route()),
              label: NoirStrings.searchHint.of(context),
              scale: false,
              radius: BorderRadius.circular(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 46),
                child: Row(children: [
                  const SizedBox(width: 15),
                  const NoirIcon(NoirGlyph.search, size: 20, color: NoirColors.soft),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(NoirStrings.searchHint.of(context),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: noirSans(14, color: NoirColors.soft)),
                  ),
                ]),
              ),
            ),
          ),
          Container(width: 1, height: 22, color: NoirColors.line),
          NoirIconButton(NoirGlyph.tune,
              size: 20,
              box: 46,
              color: NoirColors.soft,
              label: NoirStrings.customizeHome.of(context),
              onTap: () => showNoirSheet(context,
                  title: NoirStrings.homeSections.of(context), builder: (_) => const NoirHomeSections())),
        ]),
      );
}

/// Interruptores de las secciones de Inicio; también están en Ajustes > Temas.
class NoirHomeSections extends StatelessWidget {
  const NoirHomeSections({super.key});

  @override
  Widget build(BuildContext context) {
    final look = NoirLook.of(context);
    final skins = context.read<SkinProvider>();
    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (final (key, label, value) in [
        (NoirLook.kFeatured, NoirStrings.featured, look.showFeatured),
        (NoirLook.kForYou, NoirStrings.forYou, look.showForYou),
        (NoirLook.kRecent, NoirStrings.recent, look.showRecent),
      ])
        NoirSwitchRow(label: label.of(context), value: value, onChanged: (v) => skins.setOption(key, v)),
    ]);
  }
}

class _Featured extends StatelessWidget {
  final Playlist playlist;
  const _Featured({required this.playlist});

  @override
  Widget build(BuildContext context) => NoirSummary(
        playlistId: playlist.id,
        builder: (context, summary) => Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: AppTheme.primaryLight.withValues(alpha: .38)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(alignment: Alignment.centerLeft, children: [
            const Positioned.fill(
                child: ExcludeSemantics(child: NoirArt('destacada', alignment: Alignment(.2, -.4), cacheWidth: 1080))),
            const Positioned.fill(
                child: NoirFade(from: Alignment.centerRight, to: Alignment.centerLeft, stops: [.35, 1.15])),
            Positioned.fill(
              child: NoirPress(
                scale: false,
                onTap: () => SkinShellScope.of(context).openPlaylist(playlist.id),
                label: '${playlist.name}, ${noirSummaryText(context, summary)}',
                child: const SizedBox.expand(),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 146),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 16, 14),
                child: Row(children: [
                  Expanded(
                    child: IgnorePointer(
                      child: ExcludeSemantics(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(NoirStrings.featuredKicker.of(context),
                                style: noirSans(10.5, color: const Color(0xFFCDBFBF)).copyWith(letterSpacing: 1.6)),
                            const SizedBox(height: 8),
                            Text(playlist.name,
                                maxLines: 2, overflow: TextOverflow.ellipsis, style: noirSerif(27, height: 1.06)),
                            const SizedBox(height: 7),
                            Text(noirSummaryText(context, summary),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: noirSans(13, color: const Color(0xFFCDBFBF))),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  if ((summary?.songCount ?? 0) > 0)
                    NoirPress(
                      onTap: () => playWholePlaylist(context, playlist),
                      label: NoirStrings.play.of(context, {'name': playlist.name}),
                      radius: BorderRadius.circular(24),
                      child: Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppTheme.primary,
                          boxShadow: [BoxShadow(color: NoirLook.of(context).glowColor(.5), blurRadius: 18)],
                        ),
                        child: NoirIcon(NoirGlyph.play, size: 22, color: AppColors.onPrimary),
                      ),
                    ),
                ]),
              ),
            ),
          ]),
        ),
      );
}

class _ForYou extends StatelessWidget {
  final List<Song> songs;
  final double gutter;
  final double size;
  final ValueChanged<Song> onPlay;
  const _ForYou({required this.songs, required this.gutter, required this.size, required this.onPlay});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: size + 14 + MediaQuery.textScalerOf(context).scale(26) * 1.4,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.symmetric(horizontal: gutter),
          itemCount: songs.length,
          separatorBuilder: (_, __) => const SizedBox(width: 11),
          itemBuilder: (context, i) {
            final song = songs[i];
            return NoirPress(
              onTap: () => onPlay(song),
              label: NoirStrings.play.of(context, {'name': '${song.title}, ${song.artist}'}),
              child: SizedBox(
                width: size,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Stack(children: [
                    NoirCover(path: song.artPath, seed: song.id, size: size, radius: 10),
                    Positioned(
                      right: 7,
                      bottom: 7,
                      child: Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xCC080405),
                          border: Border.all(color: AppTheme.primaryLight, width: 1.2),
                        ),
                        child: const NoirIcon(NoirGlyph.play, size: 13),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 8),
                  Text(song.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: noirSans(13.5)),
                  Text(song.artist,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: noirSans(12.5, color: NoirColors.faint)),
                ]),
              ),
            );
          },
        ),
      );
}
