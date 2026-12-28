/// Qué hay que resolver antes de mostrar o accionar pistas remotas.
enum RemoteAccessGate { ok, noServer, needsLogin }

/// Explorar funciona sin cuenta; sólo un servidor anterior la exige, y eso no
/// se sabe hasta que responde 401 ([loginRequired], `ExploreProvider`).
RemoteAccessGate remoteAccessGate({
  required bool hasServer,
  required bool isSignedIn,
  required bool loginRequired,
}) {
  if (!hasServer) return RemoteAccessGate.noServer;
  if (!isSignedIn && loginRequired) return RemoteAccessGate.needsLogin;
  return RemoteAccessGate.ok;
}

/// mm:ss, no `AppTheme.formatDuration`: ése es para la duración TOTAL de una
/// playlist ("3h 20m"), no para una pista suelta.
String formatTrackDuration(int seconds) {
  final mins = seconds ~/ 60;
  final secs = seconds % 60;
  return '$mins:${secs.toString().padLeft(2, '0')}';
}
