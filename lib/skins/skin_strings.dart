import 'package:flutter/widgets.dart';

import '../models/guide.dart' show GuideCopy;

/// Un texto propio de un tema, en los dos idiomas de la app. Vive en
/// `<id>_strings.dart` y no en los arb, que son de todos.
@immutable
class SkinText {
  final String es;
  final String en;
  const SkinText(this.es, this.en);

  /// Para los pasos de una guía: `copy: BastidorStrings.guidePanel.guide`.
  GuideCopy get guide => (l10n, {required desktop}) => resolve(l10n.localeName);

  String resolve(String languageCode) => languageCode == 'es' ? es : en;

  /// [args] sustituye `{clave}` por su valor.
  String of(BuildContext context, [Map<String, Object> args = const {}]) {
    var text = resolve(Localizations.localeOf(context).languageCode);
    for (final entry in args.entries) {
      text = text.replaceAll('{${entry.key}}', '${entry.value}');
    }
    return text;
  }
}
