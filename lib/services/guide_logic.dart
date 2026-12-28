import 'dart:ui';

import '../models/guide.dart';

/// Se pregunta una sola vez, a todo el mundo (también a quien actualiza).
/// [shellVisible] es falso con una hoja o pantalla encima, la ventana mini o la
/// puerta de actualización: se reintenta luego sin darla por contestada.
bool shouldShowGuidePrompt({required bool loaded, required bool answered, required bool shellVisible}) =>
    loaded && !answered && shellVisible;

/// El siguiente paso que toca después de [from], o `null` si la guía termina.
int? nextGuideStep(List<GuideStep> steps, int from, GuideFacts facts) {
  for (var i = from + 1; i < steps.length; i++) {
    if (!(steps[i].skip?.call(facts) ?? false)) return i;
  }
  return null;
}

/// Posición y total sin contar los pasos que se saltan; los ya vistos cuentan
/// aunque ahora se saltarían (la carpeta ya elegida), para no retroceder, y los
/// que esperan a la carpeta también, para que el total no crezca al elegirla.
({int position, int total}) guideProgress(List<GuideStep> steps, int index, Set<int> visited, GuideFacts facts) {
  bool counts(int i) =>
      i == index ||
      visited.contains(i) ||
      (i > index && steps[i].requires == GuideRequirement.folder && !facts.hasFolder) ||
      !(steps[i].skip?.call(facts) ?? false);
  var position = 0, total = 0;
  for (var i = 0; i < steps.length; i++) {
    if (!counts(i)) continue;
    total++;
    if (i <= index) position++;
  }
  return (position: position, total: total);
}

bool guideRequirementMet(GuideRequirement? requirement, GuideFacts facts) => switch (requirement) {
      null => true,
      GuideRequirement.folder => facts.hasFolder,
      GuideRequirement.transitionPlaylist => facts.hasTransitionPlaylist,
    };

enum GuideCardSide { below, above, right, left, over, center }

const double _minCardHeight = 210;
const double _minCardWidth = 300;
const double _tightCardHeight = 170;
const double _lastCardHeight = 110;
const double _tightCardWidth = 190;
const double _gap = 12;

/// Dónde cabe la tarjeta: la zona libre más cómoda junto al hueco. [host] es la
/// zona útil (sin barras del sistema ni teclado).
({GuideCardSide side, Rect region}) placeGuideCard(Rect host, Rect? hole) {
  if (hole == null) return (side: GuideCardSide.center, region: host);
  final below = Rect.fromLTRB(host.left, hole.bottom + _gap, host.right, host.bottom);
  final above = Rect.fromLTRB(host.left, host.top, host.right, hole.top - _gap);
  final right = Rect.fromLTRB(hole.right + _gap, host.top, host.right, host.bottom);
  final left = Rect.fromLTRB(host.left, host.top, hole.left - _gap, host.bottom);
  // Algo alto y estrecho (la barra lateral) se explica al lado, no debajo.
  if (hole.height > hole.width && right.width >= _minCardWidth) return (side: GuideCardSide.right, region: right);
  if (below.height >= _minCardHeight && below.height >= above.height) return (side: GuideCardSide.below, region: below);
  if (above.height >= _minCardHeight) return (side: GuideCardSide.above, region: above);
  if (below.height >= _minCardHeight) return (side: GuideCardSide.below, region: below);
  if (right.width >= _minCardWidth && right.width >= left.width) return (side: GuideCardSide.right, region: right);
  if (left.width >= _minCardWidth) return (side: GuideCardSide.left, region: left);
  if (right.width >= _minCardWidth) return (side: GuideCardSide.right, region: right);
  // Poco sitio (teclado abierto, teléfono en horizontal): la tarjeta se desplaza
  // por dentro antes que tapar el control que hay que tocar.
  double area(Rect r) => r.width * r.height;
  for (final height in const [_tightCardHeight, _lastCardHeight]) {
    final tight = [
      if (below.height >= height) (side: GuideCardSide.below, region: below),
      if (above.height >= height) (side: GuideCardSide.above, region: above),
      if (right.width >= _tightCardWidth) (side: GuideCardSide.right, region: right),
      if (left.width >= _tightCardWidth) (side: GuideCardSide.left, region: left),
    ];
    if (tight.isNotEmpty) return tight.reduce((a, b) => area(b.region) > area(a.region) ? b : a);
  }
  return (side: hole.center.dy > host.center.dy ? GuideCardSide.above : GuideCardSide.over, region: host);
}
