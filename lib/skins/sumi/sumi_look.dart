import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/skin_provider.dart';
import '../skin_options.dart';

/// Tinta y corte no cambian con el papel: sobre un campo de tierra siempre se
/// imprime con la misma tinta, también en Noche.
const sumiInk = Color(0xFF17120E);
const sumiCut = Color(0xFFF5ECDB);

const sumiDisplayFont = 'Sumi Chonburi';
const sumiBodyFont = 'Sumi Alegreya Sans';

enum SumiEarth { ocre, indigo, musgo, caqui, barro, arena }

enum SumiSeason { primavera, verano, otono, invierno }

enum SumiMotif {
  velada,
  aguacero,
  sierra,
  tambora,
  madera,
  sobremesa,
  radio,
  acordeon,
  trompeta,
  piano,
  microfono,
  marimba,
  caja,
}

/// Color de campo y del sol que se imprime encima.
typedef SumiTone = ({Color field, Color sun});

enum SumiPaper {
  arroz(
    background: Color(0xFFDCCDB2),
    paper: Color(0xFFF3EBDB),
    text: Color(0xFF17120E),
    text2: Color(0xFF5E5244),
    line: Color(0xFFD8CAB1),
    seal: Color(0xFFA5301F),
    earthText: Color(0xFF6E4517),
    fields: [
      (field: Color(0xFFD5A55E), sun: Color(0xFFEFCE93)),
      (field: Color(0xFF8B9FA9), sun: Color(0xFFCDD3C9)),
      (field: Color(0xFF98A26D), sun: Color(0xFFD0CC99)),
      (field: Color(0xFFD98D58), sun: Color(0xFFF3BD87)),
      (field: Color(0xFFC68C70), sun: Color(0xFFE8BC9D)),
      (field: Color(0xFFCBB083), sun: Color(0xFFEAD9B0)),
    ],
  ),
  kraft(
    background: Color(0xFFA98A5F),
    paper: Color(0xFFCFB48A),
    text: Color(0xFF17120E),
    text2: Color(0xFF46392A),
    line: Color(0xFFB2966C),
    seal: Color(0xFF8C2415),
    earthText: Color(0xFF4F2D0C),
    fields: [
      (field: Color(0xFFBF8A43), sun: Color(0xFFDFB16C)),
      (field: Color(0xFF7B909C), sun: Color(0xFFB8C1B9)),
      (field: Color(0xFF87925C), sun: Color(0xFFBCB980)),
      (field: Color(0xFFC87A47), sun: Color(0xFFE6A670)),
      (field: Color(0xFFB67A5D), sun: Color(0xFFD9A588)),
      (field: Color(0xFFB99A69), sun: Color(0xFFDCC496)),
    ],
  ),
  cal(
    background: Color(0xFFC3C7BA),
    paper: Color(0xFFE6E7DD),
    text: Color(0xFF17170F),
    text2: Color(0xFF53564A),
    line: Color(0xFFCBCFC0),
    seal: Color(0xFFA5301F),
    earthText: Color(0xFF4B5530),
    fields: [
      (field: Color(0xFFC2AB72), sun: Color(0xFFE2D3A2)),
      (field: Color(0xFF8DA0A4), sun: Color(0xFFCFD7D0)),
      (field: Color(0xFF93A37E), sun: Color(0xFFCED5B0)),
      (field: Color(0xFFCC977A), sun: Color(0xFFEBC5A9)),
      (field: Color(0xFFB69585), sun: Color(0xFFDCC4B5)),
      (field: Color(0xFFBCB698), sun: Color(0xFFDFDBC3)),
    ],
  ),
  noche(
    background: Color(0xFF0F0C0A),
    paper: Color(0xFF1F1915),
    text: Color(0xFFF0E6D3),
    text2: Color(0xFFB7A78F),
    line: Color(0xFF3B3128),
    seal: Color(0xFFE0745A),
    earthText: Color(0xFFDCC08A),
    fields: [
      (field: Color(0xFFA87F46), sun: Color(0xFFDCC08A)),
      (field: Color(0xFF71889A), sun: Color(0xFFC3CED0)),
      (field: Color(0xFF7E8A58), sun: Color(0xFFC2C597)),
      (field: Color(0xFFB87548), sun: Color(0xFFE3B184)),
      (field: Color(0xFFAB775F), sun: Color(0xFFDCB097)),
      (field: Color(0xFFA08863), sun: Color(0xFFD9C69D)),
    ],
  );

  final Color background, paper, text, text2, line, seal;

  /// Tierra oscura que se lee como texto sobre el papel.
  final Color earthText;
  final List<SumiTone> fields;

  const SumiPaper({
    required this.background,
    required this.paper,
    required this.text,
    required this.text2,
    required this.line,
    required this.seal,
    required this.earthText,
    required this.fields,
  });

  bool get isDark => this == noche;
  SumiTone of(SumiEarth earth) => fields[earth.index];
}

/// Estampa y color de una lista.
@immutable
class SumiArtwork {
  final SumiMotif motif;
  final SumiEarth earth;
  const SumiArtwork(this.motif, this.earth);

  /// La misma lista recibe siempre la misma estampa, en cualquier aparato. No
  /// usa `hashCode`, que Dart no garantiza estable entre ejecuciones.
  factory SumiArtwork.forId(String id) {
    var hash = 0x811C9DC5;
    for (final unit in id.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
    }
    hash ^= hash >> 15;
    final motif = SumiMotif.values[hash % SumiMotif.values.length];
    final earth = SumiEarth.values[(hash ~/ SumiMotif.values.length) % SumiEarth.values.length];
    return SumiArtwork(motif, earth);
  }

  /// Elección guardada por el usuario; lo que falte o no se entienda cae a la
  /// estampa que le toca por su id.
  factory SumiArtwork.resolve(String id, Object? stored) {
    final base = SumiArtwork.forId(id);
    if (stored is! Map) return base;
    return SumiArtwork(
      SumiMotif.values.asNameMap()[stored['print']] ?? base.motif,
      SumiEarth.values.asNameMap()[stored['earth']] ?? base.earth,
    );
  }

  Map<String, String> toMap() => {'print': motif.name, 'earth': earth.name};

  @override
  bool operator ==(Object other) => other is SumiArtwork && other.motif == motif && other.earth == earth;
  @override
  int get hashCode => Object.hash(motif, earth);
}

/// Los nombres cortos van en vertical; uno largo no se leería.
bool sumiFitsVertical(String name) {
  final text = name.trim();
  return text.isNotEmpty && text.length <= 11 && RegExp(r"^[\p{Script=Latin}\d .'&-]+$", unicode: true).hasMatch(text);
}

/// Aspecto elegido: papel, estación y opciones del tema.
@immutable
class SumiLook {
  static const paperKey = 'paper';
  static const seasonKey = 'season';
  static const verticalKey = 'vertical';
  static const coversKey = 'covers';
  static const playerCoverKey = 'player_cover';
  static const printsKey = 'prints';

  final SumiPaper paper;
  final SumiSeason season;
  final bool vertical;

  /// Carátulas de verdad en las filas de canciones.
  final bool covers;

  /// El reproductor enseña la carátula sobre la mesa en vez de la lámina.
  final bool playerCover;
  final Map<String, Object?> prints;

  const SumiLook({
    this.paper = SumiPaper.arroz,
    this.season = SumiSeason.primavera,
    this.vertical = true,
    this.covers = false,
    this.playerCover = false,
    this.prints = const {},
  });

  factory SumiLook.from(SkinOptions options) => SumiLook(
        paper: options.choice(paperKey, SumiPaper.values, or: SumiPaper.arroz),
        season: options.choice(seasonKey, SumiSeason.values, or: SumiSeason.primavera),
        vertical: options.flag(verticalKey, or: true),
        covers: options.flag(coversKey, or: false),
        playerCover: options.flag(playerCoverKey, or: false),
        prints: options.object(printsKey),
      );

  /// `Provider.of` y no `select`: se llama también desde dentro de un
  /// `LayoutBuilder`, donde `select` no se permite.
  static SumiLook of(BuildContext context) => SumiLook.from(Provider.of<SkinProvider>(context).options);

  static SumiLook read(BuildContext context) => SumiLook.from(context.read<SkinProvider>().options);

  SumiArtwork artworkOf(String id) => SumiArtwork.resolve(id, prints[id]);

  bool showsVertical(String name) => vertical && sumiFitsVertical(name);
}

/// Guarda la estampa de una lista; `null` la devuelve a la suya.
Future<void> saveSumiArtwork(SkinProvider skins, String id, SumiArtwork? artwork) {
  final prints = Map<String, Object?>.of(SumiLook.from(skins.options).prints);
  if (artwork == null || artwork == SumiArtwork.forId(id)) {
    prints.remove(id);
  } else {
    prints[id] = artwork.toMap();
  }
  return skins.setOption(SumiLook.printsKey, prints.isEmpty ? null : prints);
}
