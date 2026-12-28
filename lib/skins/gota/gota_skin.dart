
import 'package:flutter/widgets.dart';

import '../../theme/app_fonts.dart';
import '../skin.dart';
import '../skin_options.dart';
import '../skin_page.dart';
import '../skin_palette.dart';
import '../skin_strings.dart';
import 'gota_add.dart';
import 'gota_desktop.dart';
import 'gota_explore.dart';
import 'gota_guides.dart';
import 'gota_home.dart';
import 'gota_inbox.dart';
import 'gota_options.dart';
import 'gota_palette.dart';
import 'gota_player.dart';
import 'gota_playlist.dart';
import 'gota_search.dart';
import 'gota_shell.dart';
import 'gota_stats.dart';
import 'gota_strings.dart';

/// Gota: la música es tinta que cuelga, cae y se acumula.
class GotaSkin extends HeardySkin {
  const GotaSkin();

  @override
  SkinId get id => SkinId.gota;

  @override
  SkinText get name => GotaStrings.name;

  @override
  SkinText get tagline => GotaStrings.tagline;

  @override
  SkinPalette palette(SkinOptions options) => GotaTones.resolve(options).palette;

  @override
  SkinTypography typography(SkinOptions options) =>
      const SkinTypography(body: GotaType.body, display: GotaType.display);

  @override
  void registerLicenses() => registerAssetLicense('Nunito (OFL)', 'assets/skins/gota/OFL-Nunito.txt');

  @override
  List<SkinPage> get navPages => const [SkinPage.home, SkinPage.add, SkinPage.statistics];

  @override
  Widget? mobileShell(BuildContext context, SkinShell shell, Widget content) =>
      GotaMobileShell(shell: shell, content: content);

  @override
  Widget? desktopShell(BuildContext context, SkinShell shell, Widget content) =>
      GotaDesktopShell(shell: shell, content: content);

  @override
  Widget? desktopTitleBar(BuildContext context) => const GotaTitleBar();

  @override
  Widget? page(BuildContext context, SkinPage page, {required bool active}) {
    final Widget? child = switch (page) {
      SkinPage.home => const GotaHome(),
      SkinPage.statistics => const GotaStatistics(),
      SkinPage.add => const GotaAdd(),
      SkinPage.explore => GotaExplore(active: active),
      SkinPage.inbox => const GotaInbox(),
      _ => null,
    };
    // Una sección oculta no anima.
    return child == null ? null : TickerMode(enabled: active, child: child);
  }

  @override
  Widget? playlist(BuildContext context, String playlistId) => GotaPlaylistScreen(playlistId: playlistId);

  @override
  Widget? search(BuildContext context, {String? initialQuery}) => GotaSearch(initialQuery: initialQuery);

  @override
  Widget? statistics(BuildContext context) => const GotaStatistics(route: true);

  @override
  Widget? nowPlaying(BuildContext context) => const GotaPlayerScreen();

  @override
  Widget? miniPlayer(BuildContext context) => const GotaMiniPlayer();

  @override
  Widget? optionsPanel(BuildContext context) => const GotaOptionsPanel();

  @override
  List<SkinGuide> get guides => [gotaGuide, ...super.guides];
}
