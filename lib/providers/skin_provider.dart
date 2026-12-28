import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../skins/skin.dart';
import '../skins/skin_options.dart';
import '../skins/skin_palette.dart';
import '../skins/skin_registry.dart';
import '../theme/app_colors.dart';

/// El tema activo y las opciones de cada uno. Cambiarlo no toca la
/// reproducción, las descargas ni la navegación: sólo qué dibuja la app.
class SkinProvider extends ChangeNotifier {
  SkinProvider() {
    _loading = _load();
  }

  static const skinKey = 'skin_id';
  static const guideOfferedKey = 'skin_guides_offered';
  static const guidesCompletedKey = 'skin_guides_completed';
  static String optionsKey(SkinId id) => 'skin_options_${id.name}';

  late final Future<void> _loading;
  SkinId _id = SkinId.original;
  Map<SkinId, SkinOptions> _options = const {};
  Set<String> _guideOffered = const {};
  Set<String> _guidesCompleted = const {};
  bool _loaded = false;
  bool _picked = false;

  bool get isLoaded => _loaded;
  Future<void> ensureLoaded() => _loading;

  SkinId get id => _id;
  HeardySkin get skin => SkinRegistry.of(_id);
  bool get isOriginal => _id == SkinId.original;

  SkinOptions get options => optionsOf(_id);
  SkinOptions optionsOf(SkinId id) => _options[id] ?? const SkinOptions();

  SkinPalette? get palette => skin.palette(options);
  SkinTypography get typography => skin.typography(options);

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = SkinRegistry.parse(prefs.get(skinKey));
      _options = {
        for (final id in SkinId.values) id: _options[id] ?? SkinOptions.decode(prefs.get(optionsKey(id))),
      };
      if (!_picked) _id = stored;
      _guideOffered = {..._guideOffered, ..._strings(prefs.get(guideOfferedKey))};
      _guidesCompleted = {..._guidesCompleted, ..._strings(prefs.get(guidesCompletedKey))};
    } finally {
      _loaded = true;
      _changed();
    }
  }

  static Iterable<String> _strings(Object? stored) => stored is List ? stored.whereType<String>() : const [];

  /// `AppColors` se actualiza antes de avisar: quien se reconstruya ya lee los
  /// colores nuevos.
  void _changed() {
    AppColors.skin = palette;
    notifyListeners();
  }

  Future<void> apply(SkinId id) async {
    if (id == _id && _loaded) return;
    _picked = true;
    _id = id;
    _changed();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(skinKey, id.name);
  }

  /// Guarda una opción del tema activo (o de [of]); null la restablece.
  Future<void> setOption(String key, Object? value, {SkinId? of}) async {
    final id = of ?? _id;
    final next = optionsOf(id).copyWith(key, value);
    _options = {..._options, id: next};
    _changed();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(optionsKey(id), next.encode());
  }

  Future<void> resetOptions([SkinId? of]) async {
    final id = of ?? _id;
    _options = {..._options, id: const SkinOptions()};
    _changed();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(optionsKey(id));
  }

  /// La guía de un tema se ofrece una sola vez, la primera vez que se estrena.
  /// El original tiene su propio aviso de primer arranque.
  bool get shouldOfferGuide =>
      _loaded && !isOriginal && !_guideOffered.contains(_id.name) && skin.guides.isNotEmpty;

  Future<void> markGuideOffered(SkinId id) async {
    _guideOffered = {..._guideOffered, id.name};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(guideOfferedKey, _guideOffered.toList());
  }

  /// Completadas de los temas; las de siempre las lleva `SettingsProvider`.
  bool isGuideCompleted(String key) => _guidesCompleted.contains(key);

  Future<void> markGuideCompleted(String key) async {
    if (_guidesCompleted.contains(key)) return;
    _guidesCompleted = {..._guidesCompleted, key};
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(guidesCompletedKey, _guidesCompleted.toList());
  }
}
