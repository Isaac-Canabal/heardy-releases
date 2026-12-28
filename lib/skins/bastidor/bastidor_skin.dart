import 'package:flutter/material.dart';

import '../../theme/app_fonts.dart';
import '../skin.dart';
import '../skin_options.dart';
import '../skin_page.dart';
import '../skin_palette.dart';
import '../skin_strings.dart';
import 'add_page.dart';
import 'bastidor_guides.dart';
import 'bastidor_strings.dart';
import 'explore_page.dart';
import 'folder_page.dart';
import 'folders_page.dart';
import 'inbox_page.dart';
import 'now_page.dart';
import 'options_panel.dart';
import 'rack_look.dart';
import 'rack_now.dart';
import 'rack_panel.dart';
import 'rack_shell.dart';
import 'rack_title_bar.dart';
import 'search_page.dart';
import 'statistics_page.dart';

/// Bastidor: un aparato modular. Las carpetas son lomos de canciones y el
/// reproductor, un panel de módulos que se monta a gusto.
class BastidorSkin extends HeardySkin {
  const BastidorSkin();

  @override
  SkinId get id => SkinId.bastidor;

  @override
  SkinText get name => BastidorStrings.name;

  @override
  SkinText get tagline => BastidorStrings.tagline;

  @override
  SkinPalette palette(SkinOptions options) => RackLook.from(options).palette;

  @override
  SkinTypography typography(SkinOptions options) =>
      const SkinTypography(body: kRackBody, display: kRackNarrow);

  @override
  void registerLicenses() => registerAssetLicense('Archivo', 'assets/skins/bastidor/OFL-Archivo.txt');

  /// Las pantallas compartidas también son de chapa: cantos casi rectos.
  @override
  ThemeData theme(ThemeData base, SkinOptions options) {
    final p = RackLook.from(options).paint;
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(3));
    final button = ButtonStyle(shape: WidgetStatePropertyAll(shape));
    final label = RackType.label(p.ink, size: 14);
    InputBorder? square(InputBorder? b) =>
        b is OutlineInputBorder ? b.copyWith(borderRadius: BorderRadius.circular(3)) : b;
    final input = base.inputDecorationTheme;
    return base.copyWith(
      splashFactory: NoSplash.splashFactory,
      // Aquí y no en el `ButtonStyle`: un `textStyle` propio no se interpola con
      // el de otro tema y rompe el cambio en vivo.
      textTheme: base.textTheme.copyWith(
        labelLarge: base.textTheme.labelLarge?.copyWith(
          fontFamily: label.fontFamily,
          fontSize: label.fontSize,
          fontWeight: label.fontWeight,
          letterSpacing: label.letterSpacing,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(style: button.merge(base.filledButtonTheme.style)),
      elevatedButtonTheme: ElevatedButtonThemeData(style: button.merge(base.elevatedButtonTheme.style)),
      outlinedButtonTheme: OutlinedButtonThemeData(style: button.merge(base.outlinedButtonTheme.style)),
      cardTheme: base.cardTheme.copyWith(shape: shape),
      dialogTheme: base.dialogTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        titleTextStyle: RackType.title(p.ink, size: 22),
      ),
      popupMenuTheme: base.popupMenuTheme.copyWith(shape: shape),
      chipTheme: base.chipTheme.copyWith(shape: shape),
      snackBarTheme: base.snackBarTheme.copyWith(
        shape: shape,
        backgroundColor: p.dark ? p.label : p.ink,
        contentTextStyle: RackType.body(p.dark ? p.onLabel : p.plate, size: 14),
        actionTextColor: p.dark ? p.onLabel : p.plate,
      ),
      inputDecorationTheme: input.copyWith(
        border: square(input.border),
        enabledBorder: square(input.enabledBorder),
        focusedBorder: square(input.focusedBorder),
        errorBorder: square(input.errorBorder),
        focusedErrorBorder: square(input.focusedErrorBorder),
      ),
    );
  }

  @override
  List<SkinPage> get navPages => const [SkinPage.home, SkinPage.nowPlaying, SkinPage.add, SkinPage.settings];

  @override
  Widget mobileShell(BuildContext context, SkinShell shell, Widget content) =>
      MobileRack(shell: shell, content: content);

  @override
  Widget desktopShell(BuildContext context, SkinShell shell, Widget content) =>
      DesktopRack(shell: shell, content: content);

  @override
  Widget desktopTitleBar(BuildContext context) => const RackTitleBar();

  @override
  Widget? page(BuildContext context, SkinPage page, {required bool active}) => switch (page) {
        SkinPage.home => const FoldersPage(),
        SkinPage.nowPlaying =>
          SkinShellScope.of(context).isDesktop ? NowPage(active: active) : PanelPage(active: active),
        SkinPage.add => const AddPage(),
        SkinPage.explore => ExplorePage(active: active),
        SkinPage.inbox => const InboxPage(),
        _ => null,
      };

  @override
  Widget playlist(BuildContext context, String playlistId) => FolderPage(playlistId: playlistId);

  @override
  Widget nowPlaying(BuildContext context) => Builder(
        builder: (context) => Scaffold(
          backgroundColor: RackLook.of(context).paint.chassis,
          body: const PanelPage(active: true, route: true),
        ),
      );

  @override
  Widget miniPlayer(BuildContext context) => const RackMiniBar();

  @override
  Widget search(BuildContext context, {String? initialQuery}) => SearchPage(initialQuery: initialQuery);

  @override
  Widget statistics(BuildContext context) => const StatisticsPage();

  @override
  Widget optionsPanel(BuildContext context) => const RackOptionsPanel();

  @override
  List<SkinGuide> get guides => [bastidorGuide, ...super.guides];
}
