import 'package:flutter/widgets.dart';

import '../models/nav_tab.dart';

/// Las secciones que puede tener una navegación. Las cinco primeras existen
/// siempre (son las pestañas de Heardy); las demás sólo si el tema las declara
/// en `HeardySkin.extraPages`.
enum SkinPage {
  home,
  inbox,
  add,
  explore,
  settings,
  nowPlaying,
  statistics,
  library;

  static SkinPage ofTab(NavTabId tab) => values.byName(tab.name);

  /// La pestaña de siempre más parecida; null si no tiene.
  NavTabId? get tab => index < NavTabId.values.length ? NavTabId.values.byName(name) : null;
}

/// La sección que queda abierta al cambiar de tema o al arrancar: la misma si
/// el tema nuevo la tiene, y si no, Inicio.
SkinPage resolveSkinPage(SkinPage current, Set<SkinPage> extraPages) =>
    current.tab != null || extraPages.contains(current) ? current : SkinPage.home;

/// Lo que el armazón de la app (`MainShellScreen`) ofrece a quien dibuja la
/// navegación: estado y órdenes, sin ningún aspecto. Se obtiene con
/// [SkinShellScope.of].
abstract interface class SkinShell {
  bool get isDesktop;
  SkinPage get page;
  void selectPage(SkinPage page);

  /// Canciones en la bandeja o descargas pendientes; 0 en las demás.
  int badgeOf(SkinPage page);

  /// Abre una playlist: en el móvil, encima de todo; en el escritorio, dentro
  /// del contenido.
  void openPlaylist(String playlistId);

  /// Empuja una pantalla con la misma regla que [openPlaylist].
  void push(Route<void> route);

  /// El reproductor a pantalla completa: la sección `nowPlaying` si el tema la
  /// declara, el panel en el escritorio o una ruta en el móvil.
  void openNowPlaying();

  /// El panel lateral de escritorio.
  bool get panelOpen;
  void setPanelOpen(bool open);

  /// Estadísticas: la sección si el tema la declara, o una ruta.
  void openStatistics();
}

/// Reconstruye a quien lo lee cuando cambia la sección, un contador o el panel.
class SkinShellScope extends InheritedWidget {
  final SkinShell shell;

  /// Lo que se compara para avisar; [shell] es siempre el mismo objeto.
  final Object revision;

  const SkinShellScope({super.key, required this.shell, required this.revision, required super.child});

  static SkinShell of(BuildContext context) => maybeOf(context)!;

  /// null fuera del armazón (una pantalla suelta en una prueba, o una ruta
  /// empujada en el `Navigator` raíz).
  static SkinShell? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SkinShellScope>()?.shell;

  @override
  bool updateShouldNotify(SkinShellScope oldWidget) => oldWidget.revision != revision || oldWidget.shell != shell;
}
