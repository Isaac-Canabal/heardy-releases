import 'package:flutter/foundation.dart';

import 'bastidor/bastidor_skin.dart';
import 'canto/canto_skin.dart';
import 'gota/gota_skin.dart';
import 'noir/noir_skin.dart';
import 'original/original_skin.dart';
import 'skin.dart';
import 'sumi/sumi_skin.dart';

/// Los temas, en el orden en que se muestran.
abstract final class SkinRegistry {
  static const List<HeardySkin> _all = [
    OriginalSkin(),
    BastidorSkin(),
    CantoSkin(),
    GotaSkin(),
    SumiSkin(),
    NoirSkin(),
  ];

  /// Sustituye al tema con su mismo id, para probar el contrato con uno a medida.
  @visibleForTesting
  static HeardySkin? debugReplacement;

  static List<HeardySkin> get all {
    final replacement = debugReplacement;
    return replacement == null ? _all : [for (final s in _all) s.id == replacement.id ? replacement : s];
  }

  static HeardySkin of(SkinId id) => all.firstWhere((s) => s.id == id);

  /// Un valor desconocido (de una versión más nueva, o dañado) es el original.
  static SkinId parse(Object? stored) =>
      SkinId.values.where((id) => id.name == stored).firstOrNull ?? SkinId.original;

  static void registerLicenses() {
    for (final skin in all) {
      skin.registerLicenses();
    }
  }
}
