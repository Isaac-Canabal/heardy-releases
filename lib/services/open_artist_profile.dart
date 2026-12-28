import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/explore.dart';
import '../providers/settings_provider.dart';
import '../screens/explore_artist_screen.dart';
import '../widgets/artist_picker_sheet.dart';
import 'artist_resolver.dart';
import 'download_source.dart';
import 'explore_logic.dart';
import 'friendly_error.dart';

/// Abre el perfil de Explorar del artista de la canción que suena. Compartido
/// por Reproduciendo (teléfono) y el panel de escritorio para que la
/// comprobación del servidor, el selector de créditos múltiples y los avisos sean los
/// mismos. [pushRoute] sustituye al `Navigator` raíz (el panel de escritorio
/// lo apunta al navegador de contenido del shell, para que el perfil no tape
/// la barra lateral). [setBusy] enciende y apaga el indicador de carga de quien llama;
/// [isMounted] evita usar el contexto si la pantalla ya se cerró.
Future<void> openArtistProfile(
  BuildContext context,
  String credits, {
  required bool Function() isMounted,
  required ValueChanged<bool> setBusy,
  ValueChanged<Route<void>>? pushRoute,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  void snack(String message) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));

  if (!context.read<SettingsProvider>().hasDownloadServer) {
    snack(l10n.artistProfileNeedsServer);
    return;
  }
  final source = context.read<DownloadSource>();
  final navigator = Navigator.of(context);
  var name = credits.trim();
  final names = splitArtistCredits(name);
  if (names.length > 1) {
    final chosen = await showArtistPickerSheet(context, names);
    if (chosen == null || !isMounted()) return;
    name = chosen;
  }
  setBusy(true);
  ExploreArtistHit? hit;
  String? failure;
  try {
    hit = await resolveArtistHit(name, source.exploreArtistSearch);
  } catch (e) {
    failure = switch (e) {
      DownloadSourceException(kind: DownloadSourceErrorKind.unauthorized) => l10n.artistProfileNeedsLogin,
      DownloadSourceException(kind: DownloadSourceErrorKind.quotaExceeded) => localizedFriendlyError(l10n, e).message,
      _ => l10n.artistProfileUnavailable,
    };
  } finally {
    if (isMounted()) setBusy(false);
  }
  if (!isMounted()) return;
  if (hit == null) {
    snack(failure ?? l10n.artistProfileNotFound);
    return;
  }
  final found = hit;
  final route = ExploreArtistScreen.route(
    name: found.name,
    channelId: found.channelId,
    thumbnailUrl: found.thumbnailUrl,
    loader: () => source.exploreArtist(found.channelId),
  );
  if (pushRoute != null) {
    pushRoute(route);
  } else {
    navigator.push(route);
  }
}
