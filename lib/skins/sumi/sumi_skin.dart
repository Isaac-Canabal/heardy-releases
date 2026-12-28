import 'package:flutter/material.dart';

import '../../theme/app_fonts.dart';
import '../skin.dart';
import '../skin_options.dart';
import '../skin_page.dart';
import '../skin_palette.dart';
import '../skin_strings.dart';
import 'sumi_add.dart';
import 'sumi_art.dart';
import 'sumi_explore.dart';
import 'sumi_guides.dart';
import 'sumi_home.dart';
import 'sumi_inbox.dart';
import 'sumi_look.dart';
import 'sumi_now_playing.dart';
import 'sumi_options.dart';
import 'sumi_playlist.dart';
import 'sumi_search.dart';
import 'sumi_shell.dart';
import 'sumi_statistics.dart';
import 'sumi_strings.dart';

/// Tema «Sumi».
class SumiSkin extends HeardySkin {
  const SumiSkin();

  @override
  SkinId get id => SkinId.sumi;
  @override
  SkinText get name => SumiStrings.name;
  @override
  SkinText get tagline => SumiStrings.tagline;

  @override
  SkinPalette palette(SkinOptions options) {
    SumiArt.load();
    final p = SumiLook.from(options).paper;
    final dark = p.isDark, kraft = p == SumiPaper.kraft;
    return SkinPalette(
      brightness: dark ? Brightness.dark : Brightness.light,
      backgroundTop: p.paper,
      surface: Color.lerp(p.paper, p.line, dark ? .42 : .34)!,
      surfaceLight: Color.lerp(p.paper, p.line, dark ? .8 : .7)!,
      sheet: p.paper,
      onSurface: p.text,
      primary: p.text,
      onPrimary: p.paper,
      primaryLight: p.earthText,
      accent: p.seal,
      accentPink: p.seal,
      playerAccent: p.earthText,
      primaryGradient: [p.text, p.text],
      navigation: p.paper,
      shadow: const Color(0xFF1E1206),
      danger: dark ? const Color(0xFFF08C74) : Color(kraft ? 0xFF6A1407 : 0xFF85200F),
      warning: dark ? const Color(0xFFE3B184) : Color(kraft ? 0xFF552C04 : 0xFF6B3A08),
      caution: dark ? const Color(0xFFDCC08A) : Color(kraft ? 0xFF453400 : 0xFF55430A),
      success: dark ? const Color(0xFFC2C597) : Color(kraft ? 0xFF2A3D18 : 0xFF33491F),
      mutedFloor: kraft ? .76 : .68,
    );
  }

  @override
  SkinTypography typography(SkinOptions options) =>
      const SkinTypography(body: sumiBodyFont, display: sumiDisplayFont);

  @override
  ThemeData theme(ThemeData base, SkinOptions options) {
    final p = SumiLook.from(options).paper;
    final button = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
    final elevated = ButtonStyle(
      shape: WidgetStatePropertyAll(button),
      minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
    );
    return base.copyWith(
      // La letra de los botones va aquí y no en su `ButtonStyle`: un `textStyle`
      // propio no se puede interpolar con el de otro tema y rompe el cambio en
      // vivo de los botones que están en pantalla.
      textTheme: base.textTheme.copyWith(
        labelLarge: base.textTheme.labelLarge?.copyWith(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      scaffoldBackgroundColor: p.paper,
      dividerColor: p.line,
      filledButtonTheme: FilledButtonThemeData(style: elevated.merge(base.filledButtonTheme.style)),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: elevated.copyWith(
          foregroundColor: WidgetStatePropertyAll(p.text),
          side: WidgetStatePropertyAll(BorderSide(color: p.text, width: 1.5)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(p.text),
          shape: WidgetStatePropertyAll(button),
        ),
      ),
      bottomSheetTheme: base.bottomSheetTheme.copyWith(
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      ),
      dialogTheme: base.dialogTheme.copyWith(
        backgroundColor: p.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      sliderTheme: base.sliderTheme.copyWith(
        trackHeight: 2,
        activeTrackColor: p.text,
        inactiveTrackColor: p.text.withValues(alpha: .38),
        thumbColor: p.text,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8, elevation: 0, pressedElevation: 0),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.seal,
        selectionColor: p.seal.withValues(alpha: .28),
        selectionHandleColor: p.seal,
      ),
    );
  }

  @override
  void registerLicenses() {
    registerAssetLicense('Chonburi (OFL)', 'assets/skins/sumi/OFL-Chonburi.txt');
    registerAssetLicense('Alegreya Sans (OFL)', 'assets/skins/sumi/OFL-AlegreyaSans.txt');
  }

  @override
  List<SkinPage> get navPages => const [SkinPage.home, SkinPage.nowPlaying, SkinPage.add, SkinPage.statistics];

  @override
  Widget mobileShell(BuildContext context, SkinShell shell, Widget content) =>
      SumiMobileShell(shell: shell, content: content);

  @override
  Widget desktopShell(BuildContext context, SkinShell shell, Widget content) =>
      SumiDesktopShell(shell: shell, content: content);

  @override
  Widget desktopTitleBar(BuildContext context) => const SumiTitleBar();

  @override
  Widget? page(BuildContext context, SkinPage page, {required bool active}) => switch (page) {
        SkinPage.home => const SumiHome(),
        SkinPage.inbox => const SumiInbox(),
        SkinPage.add => const SumiAdd(),
        SkinPage.explore => SumiExplore(active: active),
        SkinPage.nowPlaying => SumiNowPlaying(embedded: true, active: active),
        SkinPage.statistics => const SumiStatistics(embedded: true),
        SkinPage.settings => const SumiSettingsFrame(),
        SkinPage.library => null,
      };

  @override
  Widget playlist(BuildContext context, String playlistId) =>
      SumiPlaylist(key: ValueKey(playlistId), playlistId: playlistId);

  @override
  Widget nowPlaying(BuildContext context) => const SumiNowPlaying();

  @override
  Widget miniPlayer(BuildContext context) => const SumiMiniPlayer();

  @override
  Widget search(BuildContext context, {String? initialQuery}) => SumiSearch(initialQuery: initialQuery);

  @override
  Widget statistics(BuildContext context) => const SumiStatistics();

  @override
  Widget optionsPanel(BuildContext context) => const SumiOptions();

  @override
  List<SkinGuide> get guides => [sumiGuide, ...super.guides];
}
