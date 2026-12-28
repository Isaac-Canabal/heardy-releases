import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import '../models/guide.dart';
import '../models/nav_tab.dart';
import '../services/guide_logic.dart';
import '../skins/skin.dart';

/// Lo que el shell pone al servicio de las guías.
abstract interface class GuideHost {
  bool get hasFolder;
  int get playlistCount;
  NavTabId get currentTab;

  /// Id de una playlist local con dos canciones o más, si la hay.
  Future<String?> findTransitionPlaylist();

  /// Heardy Mixer funciona en este dispositivo.
  Future<bool> isMixerSupported();

  /// Vuelve a la raíz, muestra [tab] y abre [place] encima si lo hay.
  Future<void> goTo(NavTabId? tab, GuidePlace? place, {String? playlistId});

  /// Deja la app como estaba, en [tab].
  void finish(NavTabId tab);

  /// Hay un diálogo, una hoja o un menú abierto por encima.
  bool get hasModal;
}

/// Un control o una lista registrados por las pantallas. Puede haber varios con
/// el mismo id (dos rutas montadas a la vez): sólo cuenta el que se ve.
abstract interface class GuideAnchor {
  BuildContext get anchorContext;
  bool get isShown;
}

class GuideController extends ChangeNotifier with WidgetsBindingObserver {
  final void Function(GuideId id)? onCompleted;

  /// Las guías propias de un tema, por su clave.
  final void Function(String key)? onSkinGuideCompleted;

  GuideController({this.onCompleted, this.onSkinGuideCompleted});

  final Map<Object, List<GuideAnchor>> _anchors = {};
  GuideHost? _host;
  SkinGuide? _guide;
  List<GuideStep> _steps = const [];
  int _index = 0;
  final List<int> _history = [];
  String? _transitionPlaylist;
  NavTabId _startTab = kDefaultStartTab;
  GuideFacts _entry = const GuideFacts();
  bool _hasMixer = true;
  bool _seen = false;
  bool _armed = false;

  bool get active => _guide != null;
  GuideId? get guide => _guide?.base;
  String title(AppLocalizations l10n) => _guide?.title(l10n) ?? '';
  String? get guideKey => _guide?.key;
  GuideStep? get step => active ? _steps[_index] : null;
  int get index => _index;
  bool get canGoBack => _history.isNotEmpty;
  bool get suspended => active && _suspended;
  bool _suspended = false;

  /// Cambia en cada paso: la capa lo usa para reiniciar la búsqueda del objetivo.
  int get stepToken => _token;
  int _token = 0;

  ({int position, int total}) get progress => guideProgress(_steps, _index, _history.toSet(), facts);

  bool get requirementMet => guideRequirementMet(step?.requires, facts);

  GuideFacts get facts => GuideFacts(
        hasFolder: _host?.hasFolder ?? false,
        playlistCount: _host?.playlistCount ?? 0,
        hasTransitionPlaylist: _transitionPlaylist != null,
        hasMixer: _hasMixer,
        visible: {for (final id in GuideTargetId.values) if (anchorOf(id) != null) id},
        visibleAreas: {for (final id in GuideAreaId.values) if (anchorOf(id) != null) id},
      );

  void attachHost(GuideHost host) => _host = host;

  void detachHost(GuideHost host) {
    if (!identical(_host, host)) return;
    _host = null;
    _guide = null;
  }

  void register(Object id, GuideAnchor anchor) => (_anchors[id] ??= []).add(anchor);

  void unregister(Object id, GuideAnchor anchor) => _anchors[id]?.remove(anchor);

  GuideAnchor? anchorOf(Object id) {
    for (final anchor in (_anchors[id] ?? const <GuideAnchor>[]).reversed) {
      if (anchor.isShown) return anchor;
    }
    return null;
  }

  Future<void> start(GuideId id) => startGuide(SkinGuide.standard(id));

  Future<void> startGuide(SkinGuide guide) async {
    final id = guide.base;
    final host = _host;
    if (host == null || active) return;
    _transitionPlaylist = id == GuideId.mixes ? await host.findTransitionPlaylist() : null;
    _hasMixer = id != GuideId.mixes || await host.isMixerSupported();
    if (!identical(_host, host) || active) return;
    _guide = guide;
    _suspended = false;
    _steps = guide.steps;
    _startTab = host.currentTab;
    _history.clear();
    _enter(nextGuideStep(_steps, -1, facts) ?? 0);
  }

  void next() {
    if (!active) return;
    final target = nextGuideStep(_steps, _index, facts);
    if (target == null) {
      final done = _guide!;
      _guide = null;
      _host?.finish(_startTab);
      GuideId.values.any((id) => id.name == done.key) ? onCompleted?.call(done.base) : onSkinGuideCompleted?.call(done.key);
      notifyListeners();
      return;
    }
    _history.add(_index);
    _enter(target);
  }

  void back() {
    if (!active || _history.isEmpty) return;
    _enter(_history.removeLast());
  }

  /// Desde un paso que necesita la carpeta: lleva al paso que la elige.
  void goToFolderStep() {
    if (!active) return;
    final target = _steps.indexWhere((s) => s.target == GuideTargetId.chooseFolder);
    if (target < 0 || target == _index) return;
    _history.removeWhere((i) => i >= target);
    _enter(target);
  }

  /// Cierra la guía donde esté; no cuenta como completada.
  void close() {
    if (!active) return;
    _guide = null;
    notifyListeners();
  }

  void _enter(int index) {
    _index = index;
    _token++;
    _seen = false;
    _armed = false;
    final step = _steps[index];
    _entry = facts;
    // La pestaña se comprueba aparte: lo visible sólo se actualiza al redibujar.
    final alreadyThere = (step.tab == null || step.tab == _host?.currentTab) &&
        (anchorOf(step.target) != null || (step.area != null && anchorOf(step.area!) != null));
    if (!alreadyThere && requirementMet) {
      _host?.goTo(step.tab, step.place, playlistId: _transitionPlaylist);
    } else if (!requirementMet) {
      _host?.goTo(step.tab, null);
    }
    notifyListeners();
  }

  /// La capa lo llama tras cada fotograma: avanza cuando la acción del paso se
  /// cumple. Sólo cuenta el cambio de falso a verdadero, para poder volver atrás
  /// a un paso ya cumplido.
  void observe() {
    if (!active) return;
    final modal = _host?.hasModal ?? false;
    if (modal != _suspended) {
      _suspended = modal;
      notifyListeners();
    }
    if (modal) return;
    final done = step!.done;
    final now = facts;
    if (now.visible.contains(step!.target)) _seen = true;
    if (done == null) return;
    if (!done(now, _entry, _seen)) {
      _armed = true;
    } else if (_armed) {
      next();
    }
  }

  /// Registrado antes de `runApp`, como la puerta de actualización: el botón
  /// atrás de Android retrocede un paso, y en el primero cierra la guía.
  void attachBackGuard() => WidgetsBinding.instance.addObserver(this);

  @override
  Future<bool> didPopRoute() async {
    if (!active || (_host?.hasModal ?? false)) return false;
    canGoBack ? back() : close();
    return true;
  }
}
