import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../models/playlist.dart';
import '../../providers/music_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../screens/history_screen.dart';
import '../../screens/mixes_screen.dart';
import '../../screens/notifications_screen.dart';
import '../../screens/search_screen.dart';
import '../../screens/smart_lists_screen.dart';
import '../../services/database_helper.dart';
import '../../services/playlist_filter_logic.dart';
import '../../widgets/guide_target.dart';
import '../../widgets/playlist_actions.dart';
import '../skin_page.dart';
import 'sumi_guides.dart';
import 'sumi_look.dart';
import 'sumi_parts.dart';
import 'sumi_playback.dart';
import 'sumi_print.dart';
import 'sumi_print_sheet.dart';
import 'sumi_strings.dart';

String sumiGreeting(BuildContext context, DateTime now) =>
    (now.hour >= 5 && now.hour < 12
            ? SumiStrings.morning
            : now.hour >= 12 && now.hour < 19
                ? SumiStrings.afternoon
                : SumiStrings.night)
        .of(context);

/// La lista del saludo: la que suena, o la primera de la biblioteca.
Playlist? sumiHeroPlaylist(List<Playlist> playlists, String? playingId) {
  for (final p in playlists) {
    if (p.id == playingId) return p;
  }
  return playlists.isEmpty ? null : playlists.first;
}

class SumiHome extends StatefulWidget {
  const SumiHome({super.key});
  @override
  State<SumiHome> createState() => _SumiHomeState();
}

class _SumiHomeState extends State<SumiHome> {
  final _search = TextEditingController();
  PlaylistKindFilter _kind = PlaylistKindFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _tidyNotice(MusicProvider music) {
    if (music.pendingTidyNotice == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final count = music.takeTidyNotice();
      if (count == null) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AppLocalizations.of(context)!.libraryTidySummarySnack(count))));
    });
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicProvider>();
    _tidyNotice(music);
    final all = music.playlists;
    final shown = filterHomePlaylists(all, _kind, _search.text.trim().toLowerCase());
    final look = SumiLook.of(context);
    return SumiNowItem(builder: (context, handler, item) {
      final hero = sumiHeroPlaylist(all, sumiPlaylistOf(item));
      final art = hero == null ? const SumiArtwork(SumiMotif.velada, SumiEarth.ocre) : look.artworkOf(hero.id);
      return SumiBook(
        plateColor: look.paper.of(art.earth).field,
        plate: (context, {required open}) => _Hero(hero: hero, art: art, look: look, open: open),
        slivers: (context, {required open}) => [
          if (!open && (item != null || hero != null))
            SliverToBoxAdapter(child: _Following(ink: look.paper.text, paper: look.paper.paper, hero: hero)),
          SliverToBoxAdapter(child: _heading(open)),
          if (all.length > 8)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(sumiGutter, 0, sumiGutter, 10),
                child: SumiField(
                  fieldKey: const Key('home_filter_field'),
                  controller: _search,
                  hint: SumiStrings.findList.of(context),
                  onChanged: (_) => setState(() {}),
                  trailing: _search.text.isEmpty
                      ? null
                      : SumiTool(SumiGlyph.cerrar,
                          label: SumiStrings.clear.of(context),
                          color: look.paper.text,
                          size: 18,
                          onTap: () => setState(_search.clear)),
                ),
              ),
            ),
          if (all.any((p) => p.isOnline))
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(sumiGutter, 0, sumiGutter, 14),
                child: SumiTabs<PlaylistKindFilter>(
                  items: [
                    (PlaylistKindFilter.all, AppLocalizations.of(context)!.homeFilterAll),
                    (PlaylistKindFilter.downloaded, AppLocalizations.of(context)!.homeFilterDownloaded),
                    (PlaylistKindFilter.notDownloaded, AppLocalizations.of(context)!.homeFilterNotDownloaded),
                  ],
                  value: _kind,
                  color: look.paper.text,
                  keyOf: (k) => Key('home_filter_${k.name}'),
                  onChanged: (k) => setState(() => _kind = k),
                ),
              ),
            ),
          if (all.isEmpty)
            SliverToBoxAdapter(child: GuideTarget(GuideTargetId.playlistList, child: _empty(context)))
          else if (shown.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(AppLocalizations.of(context)!.homeFilterNoMatches,
                    textAlign: TextAlign.center, style: sumiText(17, look.paper.text2)),
              ),
            )
          else
            _Grid(playlists: shown),
        ],
      );
    });
  }

  Widget _heading(bool open) => SumiSection(
        SumiStrings.yourLists.of(context),
        padding: EdgeInsets.fromLTRB(sumiGutter, open ? 22 : 6, 12, 6),
        trailing: GuideTarget(
          GuideTargetId.newPlaylist,
          child: SumiTool(
            SumiGlyph.anadir,
            key: const Key('home_new_playlist'),
            label: AppLocalizations.of(context)!.homeNewPlaylistTitle,
            color: SumiLook.of(context).paper.text,
            onTap: () => createPlaylistFlow(context),
          ),
        ),
      );

  Widget _empty(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.fromLTRB(sumiGutter, 10, sumiGutter, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.homeEmptyTitle, style: sumiText(19, SumiLook.of(context).paper.text, weight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(l10n.homeEmptyBody, style: sumiText(17, SumiLook.of(context).paper.text2, height: 1.35)),
        const SizedBox(height: 18),
        SumiButton(l10n.homeNewPlaylistTitle, filled: true, onTap: () => createPlaylistFlow(context)),
      ]),
    );
  }
}

class _Hero extends StatelessWidget {
  final Playlist? hero;
  final SumiArtwork art;
  final SumiLook look;
  final bool open;
  const _Hero({required this.hero, required this.art, required this.look, required this.open});

  @override
  Widget build(BuildContext context) {
    final field = look.paper.of(art.earth).field;
    final name = hero?.name ?? '';
    final vertical = hero != null && look.showsVertical(name);
    final notices = context.select<NotificationsProvider, int>((n) => n.unreadCount);
    final inbox = context.select<MusicProvider, int>((m) => m.inboxCount);
    final shell = SkinShellScope.maybeOf(context);

    final cab = Padding(
      padding: const EdgeInsets.fromLTRB(sumiGutter, 8, 10, 0),
      child: Row(children: [
        if (!(shell?.isDesktop ?? false))
          Semantics(label: 'Heardy', image: true, child: SumiSeal(color: look.paper.seal)),
        const Spacer(),
        SumiTool(SumiGlyph.lupa,
            key: const Key('sumi_search'),
            label: SumiStrings.search.of(context),
            color: sumiInk,
            onTap: () => Navigator.of(context).push(SearchScreen.route())),
        GuideTarget(
          SumiTargets.index,
          child: GuideTarget(
            GuideTargetId.friends,
            child: GuideTarget(
              GuideTargetId.smartLists,
              child: SumiTool(SumiGlyph.indice,
                  key: const Key('sumi_index'),
                  label: SumiStrings.index.of(context),
                  color: sumiInk,
                  dot: notices > 0 || (inbox > 0 && !(shell?.isDesktop ?? false)) ? look.paper.seal : null,
                  onTap: () => showSumiIndex(context)),
            ),
          ),
        ),
        if (!(shell?.isDesktop ?? false))
          SumiTool(SumiGlyph.ajustes,
              key: const Key('sumi_settings'),
              label: SumiStrings.settings.of(context),
              color: sumiInk,
              onTap: () => shell?.selectPage(SkinPage.settings)),
      ]),
    );

    final greeting = Padding(
      padding: const EdgeInsets.fromLTRB(sumiGutter, 10, sumiGutter, 0),
      child: Semantics(
        header: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(sumiGreeting(context, DateTime.now()), style: sumiTitle(36, sumiInk)),
        ),
      ),
    );

    final plate = GuideTarget(
      SumiTargets.hero,
      child: Semantics(
        button: hero != null,
        label: hero == null ? null : SumiStrings.openList.of(context, {'name': name}),
        child: GestureDetector(
          key: const Key('sumi_hero'),
          behavior: HitTestBehavior.opaque,
          onTap: hero == null ? null : () => shell?.openPlaylist(hero!.id),
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, box) => Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(
                  child: SumiPrint(
                    print: art.motif.name,
                    earth: art.earth,
                    look: look,
                    inset: EdgeInsets.only(left: open ? 20 : 8, right: open ? 4 : 0, bottom: open ? 0 : -26),
                  ),
                ),
                if (vertical)
                  Positioned(
                    left: sumiGutter,
                    top: 24,
                    child: SumiVertical(name, size: 20, maxHeight: 150),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );

    final caption = hero != null && !vertical
        ? Padding(
            padding: const EdgeInsets.fromLTRB(sumiGutter, 6, sumiGutter, 0),
            child: Text(name,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: sumiText(18, sumiInk, weight: FontWeight.w700)),
          )
        : null;

    if (open) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        cab,
        greeting,
        ?caption,
        Expanded(child: plate),
        _Following(ink: sumiInk, paper: sumiCut, hero: hero, onField: true),
      ]);
    }
    final width = MediaQuery.sizeOf(context).width;
    return SumiPaperBox(
      color: field,
      child: ClipRect(
        child: Padding(
          padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            cab,
            greeting,
            ?caption,
            Transform.translate(
              offset: Offset(0, caption == null ? -14 : -4),
              child: SizedBox(height: (width * 1.02).clamp(300.0, 430.0), child: plate),
            ),
          ]),
        ),
      ),
    );
  }
}

/// La canción que sigue bajo la lámina: seguir donde se quedó o empezar la lista.
class _Following extends StatelessWidget {
  final Color ink, paper;
  final Playlist? hero;

  /// Sobre el campo de color el segundo tono no se lee: va en tinta.
  final bool onField;
  const _Following({required this.ink, required this.paper, required this.hero, this.onField = false});

  @override
  Widget build(BuildContext context) => SumiNowItem(builder: (context, handler, item) {
        final look = SumiLook.of(context);
        final second = onField ? ink : look.paper.text2;
        if (item == null && hero == null) return const SizedBox.shrink();
        final shell = SkinShellScope.maybeOf(context);
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, sumiGutter, 14),
          child: Row(children: [
            Expanded(
              child: SumiTap(
                sink: false,
                onTap: item == null ? () => shell?.openPlaylist(hero!.id) : () => shell?.openNowPlaying(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(item?.title ?? hero!.name,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: sumiTitle(21, ink, height: 1.2)),
                    const SizedBox(height: 2),
                    if (item != null)
                      Text(item.artist ?? AppLocalizations.of(context)!.commonUnknownArtist,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: sumiText(16, second))
                    else
                      _Count(playlist: hero!, color: second),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: 12),
            if (item != null)
              SumiPlayButton(color: ink, onColor: paper)
            else
              SumiRound(SumiGlyph.play,
                  label: SumiStrings.playList.of(context, {'name': hero!.name}),
                  color: ink,
                  onColor: paper,
                  onTap: () => playWholePlaylist(context, hero!)),
          ]),
        );
      });
}

class _Count extends StatefulWidget {
  final Playlist playlist;
  final Color color;
  const _Count({required this.playlist, required this.color});
  @override
  State<_Count> createState() => _CountState();
}

class _CountState extends State<_Count> {
  late var _summary = DatabaseHelper.instance.getPlaylistSummary(widget.playlist.id);

  @override
  void didUpdateWidget(_Count old) {
    super.didUpdateWidget(old);
    _summary = DatabaseHelper.instance.getPlaylistSummary(widget.playlist.id);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _summary,
        builder: (context, snapshot) => Text(
          snapshot.data == null ? '' : sumiSongCount(context, snapshot.data!.songCount),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: sumiText(16, widget.color),
        ),
      );
}

String sumiSongCount(BuildContext context, int n) =>
    n == 1 ? SumiStrings.oneSong.of(context) : SumiStrings.songs.of(context, {'n': n});

class _Grid extends StatelessWidget {
  final List<Playlist> playlists;
  const _Grid({required this.playlists});

  @override
  Widget build(BuildContext context) {
    final label = MediaQuery.textScalerOf(context).scale(17) * 1.2;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(sumiGutter, 4, sumiGutter, 0),
      sliver: SliverLayoutBuilder(builder: (context, box) {
        final columns = (box.crossAxisExtent / (box.crossAxisExtent < 520 ? 132 : 176)).ceil().clamp(2, 8);
        final side = (box.crossAxisExtent - 12 * (columns - 1)) / columns;
        return SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 12,
            mainAxisSpacing: 14,
            mainAxisExtent: side + 8 + label * 2 + 2,
          ),
          itemCount: playlists.length,
          itemBuilder: (context, i) {
            final tile = _Tile(playlist: playlists[i]);
            return i == 0 ? GuideTarget(GuideTargetId.playlistList, child: tile) : tile;
          },
        );
      }),
    );
  }
}

class _Tile extends StatelessWidget {
  final Playlist playlist;
  const _Tile({required this.playlist});

  @override
  Widget build(BuildContext context) {
    final look = SumiLook.of(context);
    return Semantics(
      button: true,
      child: SumiTap(
        radius: BorderRadius.circular(14),
        onTap: () => SkinShellScope.maybeOf(context)?.openPlaylist(playlist.id),
        onLongPress: () => showSumiPlaylistActions(context, playlist),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AspectRatio(
            aspectRatio: 1,
            child: SumiPictogram(artwork: look.artworkOf(playlist.id), paper: look.paper),
          ),
          const SizedBox(height: 7),
          Text(
            playlist.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            semanticsLabel:
                playlist.isOnline ? '${playlist.name}, ${SumiStrings.inCloud.of(context)}' : null,
            style: sumiText(17, look.paper.text, height: 1.2),
          ),
        ]),
      ),
    );
  }
}

/// Todo lo que no cabe en la navegación, en una sola hoja.
Future<void> showSumiIndex(BuildContext context) {
  final shell = SkinShellScope.maybeOf(context);
  final page = Navigator.of(context);
  final l10n = AppLocalizations.of(context)!;
  final notices = context.read<NotificationsProvider>().unreadCount;
  final paper = SumiLook.read(context).paper;
  return showSumiSheet<void>(
    context,
    title: SumiStrings.index.of(context),
    builder: (sheet) {
      void go(VoidCallback action) {
        Navigator.pop(sheet);
        action();
      }

      Widget count(int n) =>
          n == 0 ? const SizedBox.shrink() : Text('$n', style: sumiText(17, paper.seal, weight: FontWeight.w700));
      Widget screen(SumiGlyph glyph, String label, Widget target, {int n = 0}) => SumiLine(label,
          glyph: glyph,
          trailing: count(n),
          onTap: () => go(() => page.push(MaterialPageRoute<void>(builder: (_) => target))));
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SumiLine(l10n.exploreTitle,
            glyph: SumiGlyph.explorar, onTap: () => go(() => shell?.selectPage(SkinPage.explore))),
        SumiLine(l10n.navInbox,
            glyph: SumiGlyph.bandeja,
            trailing: count(shell?.badgeOf(SkinPage.inbox) ?? 0),
            onTap: () => go(() => shell?.selectPage(SkinPage.inbox))),
        screen(SumiGlyph.libro, SumiStrings.smartLists.of(context), const SmartListsScreen()),
        SumiLine(SumiStrings.mixes.of(context),
            glyph: SumiGlyph.mezcla, onTap: () => go(() => page.push(MixesScreen.route()))),
        SumiLine(SumiStrings.friends.of(context),
            glyph: SumiGlyph.suena, onTap: () => go(() => openFriends(context))),
        screen(SumiGlyph.letra, SumiStrings.notices.of(context), const NotificationsScreen(), n: notices),
        screen(SumiGlyph.tiempo, SumiStrings.history.of(context), const HistoryScreen()),
        SumiLine(SumiStrings.settings.of(context),
            glyph: SumiGlyph.ajustes, onTap: () => go(() => shell?.selectPage(SkinPage.settings))),
      ]);
    },
  );
}
