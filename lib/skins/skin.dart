import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/guide.dart';
import '../services/guide_catalog.dart';
import 'skin_options.dart';
import 'skin_page.dart';
import 'skin_palette.dart';
import 'skin_strings.dart';

/// Los nombres se guardan en preferencias y son el nombre de su carpeta en
/// `lib/skins/` y `assets/skins/`.
enum SkinId { original, bastidor, canto, gota, sumi, noir }

/// Una guía de Ajustes > Guías. [key] es estable: se guarda al completarla.
@immutable
class SkinGuide {
  final String key;

  /// Guía de Heardy de la que parte: decide lo que se prepara al empezar (una
  /// playlist con transiciones y el Mixer, para `mixes`).
  final GuideId base;
  final String Function(AppLocalizations l10n) title;
  final String Function(AppLocalizations l10n) description;
  final List<GuideStep> steps;

  const SkinGuide({
    required this.key,
    this.base = GuideId.basic,
    required this.title,
    required this.description,
    required this.steps,
  });

  /// Una de las guías de siempre, con sus textos y sus pasos.
  factory SkinGuide.standard(GuideId id) => SkinGuide(
        key: id.name,
        base: id,
        title: (l) => guideTitle(l, id),
        description: (l) => guideDescription(l, id),
        steps: guideSteps(id),
      );
}

/// Contrato de un tema. Todo es opcional: lo que devuelva null (o no se
/// sobrescriba) lo dibuja el diseño original con los colores y las letras del
/// tema. Ver `lib/skins/README.md`.
abstract class HeardySkin {
  const HeardySkin();

  SkinId get id;
  SkinText get name;
  SkinText get tagline;

  /// Colores con las opciones elegidas; null deja los del tema original.
  SkinPalette? palette(SkinOptions options) => null;

  SkinTypography typography(SkinOptions options) => const SkinTypography();

  /// Último retoque al `ThemeData` ya hecho con [palette] (formas, etc.).
  ThemeData theme(ThemeData base, SkinOptions options) => base;

  /// Miniatura de la tarjeta de Ajustes > Temas. Si el archivo no existe se
  /// dibuja una con la paleta.
  String get previewAsset => 'assets/skins/${id.name}/preview.png';

  /// Licencias de las tipografías y los recursos del tema (`LicenseRegistry`).
  void registerLicenses() {}

  // --- Navegación -----------------------------------------------------------

  /// Secciones de la navegación propia, en orden; la primera es la de inicio.
  /// Vacía: la barra y el orden de siempre.
  List<SkinPage> get navPages => const [];

  /// Las de [navPages] que Heardy no tiene de serie (`nowPlaying`,
  /// `statistics`, `library`).
  Set<SkinPage> get extraPages => {for (final p in navPages) if (p.tab == null) p};

  /// Armazón del móvil alrededor de [content] (todas las secciones apiladas):
  /// navegación y mini reproductor.
  Widget? mobileShell(BuildContext context, SkinShell shell, Widget content) => null;

  /// Armazón de escritorio completo. [content] es el `Navigator` interno y tiene
  /// que aparecer una sola vez.
  Widget? desktopShell(BuildContext context, SkinShell shell, Widget content) => null;

  // Piezas sueltas para quien se quede con el armazón original.
  Widget? desktopSidebar(BuildContext context, SkinShell shell) => null;
  Widget? desktopPlaybackBar(BuildContext context, SkinShell shell) => null;
  Widget? desktopNowPlayingPanel(BuildContext context, SkinShell shell) => null;

  /// Altura fija `desktopTitleBarHeight`; va por encima del `Navigator`.
  Widget? desktopTitleBar(BuildContext context) => null;

  // --- Pantallas ------------------------------------------------------------

  /// Contenido de una sección. [active] es false mientras está oculta.
  Widget? page(BuildContext context, SkinPage page, {required bool active}) => null;

  /// Detalle de una playlist del dispositivo. Las online usan [onlinePlaylist].
  Widget? playlist(BuildContext context, String playlistId) => null;
  Widget? onlinePlaylist(BuildContext context, String playlistId) => null;

  /// Reproductor como ruta a pantalla completa (móvil).
  Widget? nowPlaying(BuildContext context) => null;

  /// El mini reproductor de las rutas empujadas (búsqueda, un álbum…).
  Widget? miniPlayer(BuildContext context) => null;

  /// La búsqueda como ruta. Con [initialQuery] empieza en Internet.
  Widget? search(BuildContext context, {String? initialQuery}) => null;

  /// Estadísticas como ruta; como sección, `page(SkinPage.statistics)`.
  Widget? statistics(BuildContext context) => null;

  // --- Ajustes y guías ------------------------------------------------------

  /// Controles de las opciones propias, bajo las tarjetas de Ajustes > Temas.
  /// Leen y escriben con `SkinProvider`.
  Widget? optionsPanel(BuildContext context) => null;

  /// La primera es la que se ofrece al estrenar el tema.
  List<SkinGuide> get guides => [for (final id in GuideId.values) SkinGuide.standard(id)];
}
