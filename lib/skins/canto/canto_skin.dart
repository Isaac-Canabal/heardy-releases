import 'package:flutter/material.dart';

import '../../theme/app_fonts.dart' show registerAssetLicense;
import '../skin.dart';
import '../skin_options.dart';
import '../skin_page.dart';
import '../skin_palette.dart';
import '../skin_strings.dart';
import 'canto_add.dart';
import 'canto_explore.dart';
import 'canto_guide.dart';
import 'canto_home.dart';
import 'canto_inbox.dart';
import 'canto_options.dart';
import 'canto_options_panel.dart';
import 'canto_player.dart';
import 'canto_playlist.dart';
import 'canto_search.dart';
import 'canto_shell.dart';
import 'canto_stats.dart';
import 'canto_strings.dart';

/// La biblioteca como una estantería de discos vistos de canto.
class CantoSkin extends HeardySkin {
  const CantoSkin();

  @override
  SkinId get id => SkinId.canto;

  @override
  SkinText get name => CantoStrings.name;

  @override
  SkinText get tagline => CantoStrings.tagline;

  @override
  SkinPalette palette(SkinOptions options) => CantoLook(options).palette;

  @override
  SkinTypography typography(SkinOptions options) {
    final look = CantoLook(options);
    return SkinTypography(body: look.bodyFamily, display: look.displayFamily);
  }

  /// Todo a escuadra, como las fundas.
  @override
  ThemeData theme(ThemeData base, SkinOptions options) {
    final look = CantoLook(options);
    const square = RoundedRectangleBorder();
    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: c, width: w));
    return base.copyWith(
      cardTheme: base.cardTheme.copyWith(shape: square),
      dialogTheme: base.dialogTheme.copyWith(shape: square),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(shape: square, backgroundColor: look.paper),
      snackBarTheme: base.snackBarTheme.copyWith(shape: square),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: look.paper,
        hintStyle: TextStyle(color: look.ink2),
        border: border(look.line, 1),
        enabledBorder: border(look.line, 1),
        focusedBorder: border(look.ink, 2),
      ),
      splashFactory: InkRipple.splashFactory,
    );
  }

  @override
  void registerLicenses() {
    for (final font in const ['Archivo', 'Anybody', 'Besley', 'Martian Mono']) {
      registerAssetLicense('$font (OFL)', 'assets/skins/canto/OFL-${font.replaceAll(' ', '')}.txt');
    }
  }

  @override
  List<SkinPage> get navPages => const [SkinPage.home, SkinPage.add];

  @override
  Set<SkinPage> get extraPages => const {SkinPage.statistics};

  @override
  Widget mobileShell(BuildContext context, SkinShell shell, Widget content) => CantoMobileShell(shell: shell, content: content);

  @override
  Widget desktopShell(BuildContext context, SkinShell shell, Widget content) => CantoDesktopShell(shell: shell, content: content);

  @override
  Widget desktopTitleBar(BuildContext context) => const CantoTitleBar();

  @override
  Widget? page(BuildContext context, SkinPage page, {required bool active}) => switch (page) {
        SkinPage.home => const CantoHome(),
        SkinPage.statistics => CantoStats(active: active),
        SkinPage.add => CantoAdd(active: active),
        SkinPage.explore => CantoExplore(active: active),
        SkinPage.inbox => const CantoInbox(),
        _ => null,
      };

  @override
  Widget search(BuildContext context, {String? initialQuery}) => CantoSearch(initialQuery: initialQuery);

  @override
  Widget playlist(BuildContext context, String playlistId) => CantoPlaylist(key: ValueKey(playlistId), playlistId: playlistId);

  @override
  Widget nowPlaying(BuildContext context) => const CantoPlayer();

  @override
  Widget miniPlayer(BuildContext context) => const CantoMiniPlayer();

  @override
  Widget optionsPanel(BuildContext context) => const CantoOptionsPanel();

  @override
  List<SkinGuide> get guides => [cantoGuide, ...super.guides];
}
