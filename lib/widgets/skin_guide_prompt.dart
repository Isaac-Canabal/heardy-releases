import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../skins/skin.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Ofrece la guía de un tema recién estrenado. Cerrar el diálogo es omitirla.
Future<bool> showSkinGuidePrompt(BuildContext context, HeardySkin skin) async {
  final l10n = AppLocalizations.of(context)!;
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          key: const Key('skin_guide_prompt'),
          backgroundColor: AppTheme.surface,
          scrollable: true,
          title: Text(
            l10n.skinGuidePromptTitle(skin.name.of(context)),
            style: TextStyle(color: AppColors.onSurface, fontFamily: AppTheme.displayFont),
          ),
          content: Text(l10n.skinGuidePromptBody, style: TextStyle(color: AppColors.ink(0.7))),
          actions: [
            TextButton(
              key: const Key('skin_guide_skip'),
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.skinGuidePromptSkip),
            ),
            FilledButton(
              key: const Key('skin_guide_show'),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.skinGuidePromptShow),
            ),
          ],
        ),
      ) ??
      false;
}
