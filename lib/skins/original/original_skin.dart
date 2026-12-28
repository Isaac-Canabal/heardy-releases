import '../skin.dart';
import '../skin_strings.dart';

/// Heardy de siempre: no sobrescribe nada.
class OriginalSkin extends HeardySkin {
  const OriginalSkin();

  @override
  SkinId get id => SkinId.original;

  @override
  SkinText get name => const SkinText('Original', 'Original');

  @override
  SkinText get tagline => const SkinText('El Heardy de siempre, con tus colores.', 'The Heardy you know, in your colours.');
}
