import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../models/playlist.dart';
import '../../providers/music_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../screens/history_screen.dart';
import '../../screens/notifications_screen.dart';
import '../../screens/search_screen.dart';
import '../../screens/smart_lists_screen.dart';
import '../../services/audio_player_handler.dart';
import '../../services/friendly_error.dart';
import '../../services/playlist_filter_logic.dart';
import '../../services/storage_service.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/playlist_actions.dart';
import '../skin_page.dart';
import 'gota_character.dart';
import 'gota_guides.dart';
import 'gota_icons.dart';
import 'gota_options.dart';
import 'gota_palette.dart';
import 'gota_player.dart';
import 'gota_strings.dart';
import 'gota_widgets.dart';

/// Playlists a la vista antes de «Ver todas».
const kGotaHomePlaylists = 9;

class GotaHome extends StatefulWidget {
  const GotaHome({super.key});

  @override
  State<GotaHome> createState() => _GotaHomeState();
}

class _GotaHomeState extends State<GotaHome> {
  final _search = TextEditingController();
  PlaylistKindFilter _filter = PlaylistKindFilter.all;
  bool _expanded = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _tidyNotice(MusicProvider music) {
    if (music.pendingTidyNotice == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final moved = context.read<MusicProvider>().takeTidyNotice();
      if (moved == null) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.libraryTidySummarySnack(moved))));
    });
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    final shell = SkinShellScope.maybeOf(context);
    final desktop = shell?.isDesktop ?? false;
    _tidyNotice(music);

    final all = music.playlists;
    if (all.isEmpty && music.libraryRootUri == null) return const _Welcome();

    final many = all.length > kGotaHomePlaylists;
    final open = _expanded && many;
    final matching = open ? filterHomePlaylists(all, _filter, _search.text.trim().toLowerCase()) : all;
    final shown = many && !open ? all.take(kGotaHomePlaylists).toList() : matching;
    final scaler = MediaQuery.textScalerOf(context);

    return GotaStatusBar(
      onDark: tones.zoneIsDark,
      child: CustomScrollView(
        key: const PageStorageKey('gota_home'),
        slivers: [
          SliverToBoxAdapter(child: _Header(desktop: desktop)),
          SliverToBoxAdapter(
            child: Stack(
              children: [
                GotaPlayingBuilder(builder: (_, playing) => GotaHangingEdge(playing: playing, face: !desktop)),
                Padding(
                  padding: EdgeInsets.fromLTRB(24, desktop ? 34 : 66, desktop ? 230 : 132, 0),
                  child: Row(
                    children: [
                      Flexible(
                        child: Semantics(
                          header: true,
                          child:
                              Text(GotaStrings.playlists.of(context), style: GotaType.heading(22, tones.text)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GuideTarget(
                        GuideTargetId.newPlaylist,
                        child: GotaRound(GotaIcons.add,
                            key: const Key('home_new_playlist'),
                            size: 44,
                            label: l10n.homeNewPlaylistTitle,
                            onTap: () => createPlaylistFlow(context)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (open) SliverToBoxAdapter(child: _filters(l10n)),
          if (all.isEmpty)
            SliverToBoxAdapter(
              child: GuideTarget(
                GuideTargetId.playlistList,
                child: GotaEmpty(
                  title: l10n.homeEmptyTitle,
                  body: l10n.homeEmptyBody,
                  action: GotaPill(l10n.homeNewPlaylistTitle,
                      icon: GotaIcons.add, onTap: () => createPlaylistFlow(context)),
                ),
              ),
            )
          else if (shown.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(l10n.homeFilterNoMatches,
                    textAlign: TextAlign.center, style: GotaType.text(16, tones.muted)),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(12, open ? 8 : 4, 12, 10),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: desktop ? 158 : 138,
                  mainAxisExtent: (desktop ? 108 : 88) + 14 + scaler.scale(14) * 1.25 * 2 + 12,
                  crossAxisSpacing: 4,
                ),
                itemCount: shown.length,
                itemBuilder: (context, i) {
                  final tile = _PlaylistTile(
                      key: ValueKey(shown[i].id), playlist: shown[i], disc: desktop ? 108 : 88);
                  return i == 0 ? GuideTarget(GuideTargetId.playlistList, child: tile) : tile;
                },
              ),
            ),
          if (many)
            SliverToBoxAdapter(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: GotaPill(
                    open ? GotaStrings.showLess.of(context) : GotaStrings.showAll.of(context, {'n': all.length}),
                    key: const Key('gota_show_all'),
                    onTap: () => setState(() {
                      _expanded = !open;
                      _search.clear();
                      _filter = PlaylistKindFilter.all;
                    }),
                  ),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: GuideTarget(GotaGuideTargets.shortcuts, child: _Shortcuts(desktop: desktop)),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 28)),
        ],
      ),
    );
  }

  Widget _filters(AppLocalizations l10n) {
    final labels = {
      PlaylistKindFilter.all: l10n.homeFilterAll,
      PlaylistKindFilter.downloaded: l10n.homeFilterDownloaded,
      PlaylistKindFilter.notDownloaded: l10n.homeFilterNotDownloaded,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GotaField(controller: _search, hint: l10n.homeSearchHint, onChanged: (_) => setState(() {})),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in labels.entries)
                GotaPill(e.value,
                    key: Key('home_filter_${e.key.name}'),
                    selected: _filter == e.key,
                    onTap: () => setState(() => _filter = e.key)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.desktop});
  final bool desktop;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    final shell = SkinShellScope.maybeOf(context);
    final unread = context.watch<NotificationsProvider>().unreadCount;
    return ColoredBox(
      color: tones.zone,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  GotaRound(GotaIcons.search,
                      color: tones.onZone,
                      outline: false,
                      label: MaterialLocalizations.of(context).searchFieldLabel,
                      onTap: () => Navigator.of(context).push(SearchScreen.route())),
                  GotaRound(GotaIcons.bell,
                      color: tones.onZone,
                      outline: false,
                      badge: unread,
                      label: l10n.notificationsTitle,
                      onTap: () => Navigator.of(context)
                          .push(MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()))),
                  if (!desktop)
                    GotaRound(GotaIcons.settings,
                      key: const Key('gota_settings'),
                      color: tones.onZone,
                      outline: false,
                      label: l10n.settingsTitle,
                      onTap: shell == null ? null : () => shell.selectPage(SkinPage.settings)),
                  const SizedBox(width: 6),
                  GuideTarget(
                    GotaGuideTargets.customize,
                    child: GotaRound(GotaIcons.drop,
                        key: const Key('gota_customize'),
                        color: tones.onZone,
                        label: GotaStrings.customize.of(context),
                        onTap: () => showGotaCustomize(context)),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              GuideTarget(
                GotaGuideTargets.now,
                child: GotaNowPlaying(builder: (context, item) {
                  if (item == null) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(GotaStrings.nothingPlaying.of(context), style: GotaType.title(34, tones.onZone)),
                        const SizedBox(height: 8),
                        Text(GotaStrings.nothingPlayingBody.of(context),
                            style: GotaType.text(17, tones.onZoneMuted)),
                      ],
                    );
                  }
                  final length = item.title.length;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GotaTap(
                        onTap: () => openGotaPlayer(context),
                        radius: 16,
                        sink: false,
                        label: '${GotaStrings.openPlayer.of(context)}: ${item.title}, ${item.artist ?? ''}',
                        child: SizedBox(
                          width: double.infinity,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GotaType.title(length <= 14 ? 44 : (length <= 30 ? 36 : 28), tones.onZone)),
                              const SizedBox(height: 6),
                              Text(item.artist ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GotaType.text(17, tones.onZoneMuted)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      GotaPlayingBuilder(
                        builder: (context, playing) => GotaPill(
                          (playing ? GotaStrings.pause : GotaStrings.resume).of(context),
                          key: const Key('gota_home_toggle'),
                          icon: playing ? GotaIcons.pause : GotaIcons.play,
                          accent: true,
                          onTap: () => gotaTogglePlay(context.read<AudioPlayerHandler>()),
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaylistTile extends StatelessWidget {
  const _PlaylistTile({super.key, required this.playlist, required this.disc});
  final Playlist playlist;
  final double disc;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    final shell = SkinShellScope.maybeOf(context);
    return GotaTap(
      onTap: () => shell == null
          ? Navigator.of(context).pushNamed('/playlist', arguments: playlist.id)
          : shell.openPlaylist(playlist.id),
      onLongPress: () => showGotaPlaylistActions(context, playlist),
      radius: 28,
      label: playlist.isOnline ? '${playlist.name}, ${l10n.onlinePlaylistBadge}' : playlist.name,
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                GotaPlaylistDisc(playlist: playlist, size: disc),
                if (playlist.isOnline)
                  Positioned(
                    right: -4,
                    bottom: -2,
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: tones.ink,
                        border: Border.all(color: tones.paper, width: 3),
                      ),
                      child: const GotaIcon(GotaIcons.link, color: Colors.white, size: 15),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(playlist.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: GotaType.strong(14, tones.text).copyWith(height: 1.2)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.desktop});
  final bool desktop;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final shell = SkinShellScope.maybeOf(context);
    final waiting = context.select<MusicProvider, int>((m) => m.inboxCount);
    void push(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    final items = [
      _Shortcut(GotaIcons.inbox, GotaStrings.inbox.of(context),
          key: const Key('gota_inbox'),
          detail: waiting == 0 ? GotaStrings.empty.of(context) : '$waiting',
          onTap: () => shell?.selectPage(SkinPage.inbox)),
      _Shortcut(GotaIcons.compass, l10n.exploreTitle, onTap: () => shell?.selectPage(SkinPage.explore)),
      GuideTarget(GuideTargetId.smartLists,
          child: _Shortcut(GotaIcons.spark, l10n.smartListsTitle, onTap: () => push(const SmartListsScreen()))),
      _Shortcut(GotaIcons.history, l10n.historyTitle, onTap: () => push(const HistoryScreen())),
      GuideTarget(GuideTargetId.friends,
          child: _Shortcut(GotaIcons.friends, l10n.friendsTitle, onTap: () => openFriends(context))),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: LayoutBuilder(builder: (context, box) {
        final columns = box.maxWidth >= 640 ? 2 : 1;
        final width = (box.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [for (final item in items) SizedBox(width: width - .01, child: item)],
        );
      }),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut(this.icon, this.label, {super.key, this.detail, required this.onTap});
  final GotaIcons icon;
  final String label;
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    return GotaTap(
      onTap: onTap,
      radius: 28,
      label: detail == null ? label : '$label, $detail',
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.fromLTRB(20, 6, 14, 6),
        decoration: ShapeDecoration(shape: StadiumBorder(side: BorderSide(color: tones.text, width: 1.8))),
        child: Row(
          children: [
            GotaIcon(icon, color: tones.text),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: GotaType.strong(16, tones.text)),
            ),
            if (detail != null) Text(detail!, style: GotaType.text(16, tones.text)),
            const SizedBox(width: 8),
            GotaIcon(GotaIcons.forward, color: tones.text),
          ],
        ),
      ),
    );
  }
}

/// Primer arranque: todavía no hay carpeta ni playlists.
class _Welcome extends StatelessWidget {
  const _Welcome();

  Future<void> _pick(BuildContext context) async {
    final music = context.read<MusicProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context)!;
    final shell = SkinShellScope.maybeOf(context);
    try {
      final uri = await StorageService().pickLibraryRoot();
      if (uri == null) return;
      music.setLibraryRootUri(uri);
      // La bandeja es donde se escanea lo que ya hay en la carpeta.
      shell?.selectPage(SkinPage.inbox);
    } catch (e) {
      messenger.showSnackBar(
          SnackBar(content: Text(l10n.settingsFolderPickError(localizedErrorReport(l10n, e, area: 'FS')))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final tones = GotaTones.of(context);
    final l10n = AppLocalizations.of(context)!;
    final shell = SkinShellScope.maybeOf(context);
    return GotaStatusBar(
      onDark: tones.isNight,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      GotaRound(GotaIcons.settings,
                          key: const Key('gota_settings'),
                          outline: false,
                          label: l10n.settingsTitle,
                          onTap: shell == null ? null : () => shell.selectPage(SkinPage.settings)),
                      GuideTarget(
                        GotaGuideTargets.customize,
                        child: GotaRound(GotaIcons.drop,
                            label: GotaStrings.customize.of(context), onTap: () => showGotaCustomize(context)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Center(child: SizedBox(width: 330, child: GotaDisc())),
                  const SizedBox(height: 28),
                  Text(GotaStrings.welcomeTitle.of(context), style: GotaType.title(34, tones.text)),
                  const SizedBox(height: 12),
                  Text(GotaStrings.welcomeBody.of(context), style: GotaType.text(17, tones.muted)),
                  const SizedBox(height: 26),
                  GotaPill(GotaStrings.welcomeAction.of(context),
                      key: const Key('gota_choose_folder'), accent: true, big: true, onTap: () => _pick(context)),
                  const SizedBox(height: 10),
                  GuideTarget(
                    GuideTargetId.newPlaylist,
                    child: GotaPill(l10n.homeNewPlaylistTitle, onTap: () => createPlaylistFlow(context)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
