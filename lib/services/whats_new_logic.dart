import 'app_update_source.dart';

/// Qué hacer con las novedades de la versión instalada al cargar.
enum WhatsNewDecision {
  /// Instalación nueva (nada guardado): se fija la versión instalada sin
  /// mostrar nada.
  rememberSilently,

  /// La versión guardada difiere de la instalada: se actualizó.
  show,
  none,
}

/// [hasPriorInstall] distingue una actualización desde una versión que aún no
/// guardaba la clave (aceptó los términos antes) de una instalación nueva.
WhatsNewDecision whatsNewDecision({
  required String? dismissedVersion,
  required String installedVersion,
  bool hasPriorInstall = false,
}) {
  if (installedVersion.isEmpty) return WhatsNewDecision.none;
  if (dismissedVersion == null) {
    return hasPriorInstall ? WhatsNewDecision.show : WhatsNewDecision.rememberSilently;
  }
  return dismissedVersion == installedVersion ? WhatsNewDecision.none : WhatsNewDecision.show;
}

/// El flujo de publicación añade al final del cuerpo un `---` seguido de los
/// enlaces de descarga (ES/EN). Se corta desde el ÚLTIMO separador que ocupa
/// una línea entera, para no tocar un `---` que pudieran traer las notas.
String stripReleaseFooter(String body) {
  final lines = body.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
  final index = lines.lastIndexWhere((line) => line.trim() == '---');
  final kept = index == -1 ? lines : lines.sublist(0, index);
  return kept.join('\n').trim();
}

/// Texto plano de las notas de un release, listo para la tarjeta de novedades.
String releaseNotesForWhatsNew(String body) => releaseNotesToPlainText(stripReleaseFooter(body));
