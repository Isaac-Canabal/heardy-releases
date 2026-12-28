import 'package:flutter/material.dart';

import '../../theme/app_fonts.dart';
import '../skin.dart';
import '../skin_options.dart';
import '../skin_page.dart';
import '../skin_palette.dart';
import '../skin_strings.dart';
import 'noir_add.dart';
import 'noir_explore.dart';
import 'noir_guides.dart';
import 'noir_home.dart';
import 'noir_inbox.dart';
import 'noir_library.dart';
import 'noir_options.dart';
import 'noir_player.dart';
import 'noir_playlist.dart';
import 'noir_search.dart';
import 'noir_shell.dart';
import 'noir_statistics.dart';
import 'noir_strings.dart';
import 'noir_style.dart';
import 'noir_title_bar.dart';

/// Noir: negro, una sola luz de color y un vinilo.
class NoirSkin extends HeardySkin {
  const NoirSkin();

  @override
  SkinId get id => SkinId.noir;

  @override
  SkinText get name => NoirStrings.name;

  @override
  SkinText get tagline => NoirStrings.tagline;

  @override
  SkinPalette palette(SkinOptions options) => noirPalette(options);

  @override
  SkinTypography typography(SkinOptions options) => const SkinTypography(body: kNoirSans, display: kNoirSerif);

  @override
  void registerLicenses() {
    registerAssetLicense('Figtree (OFL)', 'assets/skins/noir/OFL-Figtree.txt');
    registerAssetLicense('Frank Ruhl Libre (OFL)', 'assets/skins/noir/OFL-FrankRuhlLibre.txt');
  }

  @override
  List<SkinPage> get navPages => kNoirPages;

  @override
  Widget mobileShell(BuildContext context, SkinShell shell, Widget content) =>
      NoirMobileShell(shell: shell, content: content);

  @override
  Widget desktopShell(BuildContext context, SkinShell shell, Widget content) =>
      NoirDesktopShell(shell: shell, content: content);

  @override
  Widget desktopTitleBar(BuildContext context) => const NoirTitleBar();

  @override
  Widget? page(BuildContext context, SkinPage page, {required bool active}) => switch (page) {
        SkinPage.home => NoirHome(active: active),
        SkinPage.explore => NoirExplore(active: active),
        SkinPage.library => const NoirLibrary(),
        SkinPage.statistics => NoirStatistics(active: active),
        SkinPage.inbox => const NoirInbox(),
        SkinPage.add => const NoirAdd(),
        _ => null,
      };

  @override
  Widget playlist(BuildContext context, String playlistId) => NoirPlaylist(playlistId: playlistId);

  @override
  Widget onlinePlaylist(BuildContext context, String playlistId) => NoirOnlinePlaylist(playlistId: playlistId);

  @override
  Widget nowPlaying(BuildContext context) => const NoirNowPlaying();

  @override
  Widget miniPlayer(BuildContext context) => const NoirMiniPlayer();

  @override
  Widget search(BuildContext context, {String? initialQuery}) => NoirSearch(initialQuery: initialQuery);

  @override
  Widget statistics(BuildContext context) => const NoirStatistics(route: true);

  @override
  Widget optionsPanel(BuildContext context) => const NoirOptions();

  @override
  List<SkinGuide> get guides => [noirTour, for (final g in super.guides) noirRelocated(g)];
}
