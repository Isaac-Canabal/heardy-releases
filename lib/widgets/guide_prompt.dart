import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';

/// `true` si quiere ver la guía. Cerrarlo de cualquier otra forma es «ahora no».
Future<bool> showGuidePrompt(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final wants = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      key: const Key('guide_prompt'),
      scrollable: true,
      title: Text(l10n.guidePromptTitle),
      content: Text(l10n.guidePromptBody),
      actions: [
        TextButton(
          key: const Key('guide_prompt_not_now'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.guidePromptNotNow),
        ),
        FilledButton(
          key: const Key('guide_prompt_show'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.guidePromptShow),
        ),
      ],
    ),
  );
  return wants ?? false;
}
