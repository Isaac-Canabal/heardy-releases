/// Estadísticas de un día, una semana o un mes a partir del historial.
///
/// Todo es puro salvo [loadPeriodStatistics]: los temas dibujan los mismos
/// números, cada uno a su manera.
library;

import 'dart:math' as math;

import 'database_helper.dart';

enum StatsPeriod { day, week, month }

typedef StatsRange = ({DateTime start, DateTime end});

/// Una escucha. El historial guarda el momento en que TERMINA, así que ocupa de
/// `end - seconds` a `end`.
class ListenedPlay {
  /// `yt:<videoId>` en las pistas online: puede no existir en `songs`.
  final String id;

  /// Vacío si la canción ya se borró: suma tiempo, pero no sale en las listas.
  final String title;
  final String artist;
  final String artPath;
  final DateTime end;
  final int seconds;

  const ListenedPlay({
    required this.id,
    required this.title,
    required this.artist,
    required this.artPath,
    required this.end,
    required this.seconds,
  });

  DateTime get start => end.subtract(Duration(seconds: seconds));
}

class TopSong {
  final String id;
  final String title;
  final String artist;
  final String artPath;
  final int seconds;
  final int plays;
  const TopSong({
    required this.id,
    required this.title,
    required this.artist,
    required this.artPath,
    required this.seconds,
    required this.plays,
  });
}

class TopArtist {
  final String name;
  final int seconds;
  final int plays;
  const TopArtist({required this.name, required this.seconds, required this.plays});
}

class PeriodStatistics {
  final StatsPeriod period;
  final DateTime start;
  final DateTime end;

  /// El periodo contiene el momento actual (no hay uno siguiente que ver).
  final bool isCurrent;
  final int totalSeconds;

  /// El periodo anterior; si este está en curso, sólo hasta la misma altura.
  final int previousSeconds;

  /// Una barra por hora (día), por día de la semana desde el lunes, o por día
  /// del mes. En segundos.
  final List<int> barSeconds;

  /// Reparto en las 24 horas del día, sea cual sea el periodo.
  final List<int> hourSeconds;
  final int plays;
  final int songCount;
  final int artistCount;
  final List<TopSong> topSongs;
  final List<TopArtist> topArtists;

  /// Días transcurridos del periodo (todos, si ya acabó).
  final int elapsedDays;

  /// Días seguidos escuchando hasta hoy; no depende del periodo.
  final int streakDays;

  const PeriodStatistics({
    required this.period,
    required this.start,
    required this.end,
    required this.isCurrent,
    required this.totalSeconds,
    required this.previousSeconds,
    required this.barSeconds,
    required this.hourSeconds,
    required this.plays,
    required this.songCount,
    required this.artistCount,
    required this.topSongs,
    required this.topArtists,
    required this.elapsedDays,
    this.streakDays = 0,
  });

  bool get isEmpty => totalSeconds == 0;

  /// 0,25 es un 25 % más que antes; null si antes no hubo nada.
  double? get change => previousSeconds == 0 ? null : (totalSeconds - previousSeconds) / previousSeconds;

  int? get favouriteHour => _peak(hourSeconds);
  int? get bestBar => _peak(barSeconds);
  int get dailyAverageSeconds => totalSeconds ~/ math.max(1, elapsedDays);

  /// El día (o la hora, en [StatsPeriod.day]) al que corresponde una barra.
  DateTime barStart(int index) => period == StatsPeriod.day
      ? DateTime(start.year, start.month, start.day, index)
      : DateTime(start.year, start.month, start.day + index);

  static int? _peak(List<int> values) {
    var best = -1;
    for (var i = 0; i < values.length; i++) {
      if (values[i] > 0 && (best < 0 || values[i] > values[best])) best = i;
    }
    return best < 0 ? null : best;
  }
}

/// Periodo natural que contiene [anchor], en hora local. Mismos cortes que
/// `loadLocalStatistics`.
StatsRange statsRange(StatsPeriod period, DateTime anchor) {
  final (y, m, d) = (anchor.year, anchor.month, anchor.day);
  // Con el constructor y no sumando 24 h: los cambios de hora no son días.
  return switch (period) {
    StatsPeriod.day => (start: DateTime(y, m, d), end: DateTime(y, m, d + 1)),
    StatsPeriod.week => (
        start: DateTime(y, m, d - (anchor.weekday - 1)),
        end: DateTime(y, m, d - (anchor.weekday - 1) + 7),
      ),
    StatsPeriod.month => (start: DateTime(y, m), end: DateTime(y, m + 1)),
  };
}

/// El principio del periodo que está [delta] más allá del de [anchor].
DateTime shiftPeriod(StatsPeriod period, DateTime anchor, int delta) {
  final start = statsRange(period, anchor).start;
  return switch (period) {
    StatsPeriod.day => DateTime(start.year, start.month, start.day + delta),
    StatsPeriod.week => DateTime(start.year, start.month, start.day + 7 * delta),
    StatsPeriod.month => DateTime(start.year, start.month + delta),
  };
}

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

/// Diferencia en días de calendario (en UTC, para que un día de 23 h cuente).
int _daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

int _overlapSeconds(ListenedPlay play, DateTime from, DateTime to) {
  final start = play.start.isAfter(from) ? play.start : from;
  final end = play.end.isBefore(to) ? play.end : to;
  return math.max(0, end.difference(start).inSeconds);
}

/// Días seguidos con escucha hasta hoy. Si hoy aún no hay nada, cuenta hasta
/// ayer: el día no ha terminado.
int listeningStreak(Set<DateTime> days, DateTime now) {
  var day = _day(now);
  if (!days.contains(day)) day = DateTime(day.year, day.month, day.day - 1);
  var streak = 0;
  while (days.contains(day)) {
    streak++;
    day = DateTime(day.year, day.month, day.day - 1);
  }
  return streak;
}

PeriodStatistics computePeriodStatistics({
  required StatsPeriod period,
  required DateTime anchor,
  required DateTime now,
  required Iterable<ListenedPlay> plays,
  Set<DateTime> listenedDays = const {},
  int topLimit = 5,
}) {
  final range = statsRange(period, anchor);
  final previous = statsRange(period, shiftPeriod(period, anchor, -1));
  final isCurrent = !now.isBefore(range.start) && now.isBefore(range.end);

  // Mismo día y misma hora del periodo anterior, sin salirse de él: el 31 de
  // marzo se compara con todo febrero.
  var previousEnd = previous.end;
  if (isCurrent) {
    final sameMoment = DateTime(previous.start.year, previous.start.month,
        previous.start.day + _daysBetween(range.start, now), now.hour, now.minute, now.second);
    if (sameMoment.isBefore(previousEnd)) previousEnd = sameMoment;
  }

  final bars = List<int>.filled(
      switch (period) {
        StatsPeriod.day => 24,
        StatsPeriod.week => 7,
        StatsPeriod.month => _daysBetween(range.start, range.end),
      },
      0);
  final hours = List<int>.filled(24, 0);
  final songs = <String, ({ListenedPlay play, int seconds, int plays})>{};
  final artists = <String, _ArtistTime>{};
  var total = 0, before = 0, count = 0;

  for (final play in plays) {
    if (play.seconds <= 0) continue;
    before += _overlapSeconds(play, previous.start, previousEnd);
    final inside = _overlapSeconds(play, range.start, range.end);
    if (inside == 0) continue;
    total += inside;
    count++;

    var cursor = play.start.isAfter(range.start) ? play.start : range.start;
    final stop = play.end.isBefore(range.end) ? play.end : range.end;
    while (cursor.isBefore(stop)) {
      // La hora siguiente por duración: en el cambio de hora, el constructor
      // podría devolver el mismo instante y no avanzar nunca.
      final hourEnd = cursor.add(Duration(
        hours: 1,
        minutes: -cursor.minute,
        seconds: -cursor.second,
        milliseconds: -cursor.millisecond,
        microseconds: -cursor.microsecond,
      ));
      final next = hourEnd.isBefore(stop) ? hourEnd : stop;
      final seconds = next.difference(cursor).inSeconds;
      hours[cursor.hour] += seconds;
      bars[period == StatsPeriod.day ? cursor.hour : _daysBetween(range.start, cursor)] += seconds;
      cursor = next;
    }

    if (play.title.isEmpty) continue;
    final song = songs[play.id];
    songs[play.id] = (play: play, seconds: (song?.seconds ?? 0) + inside, plays: (song?.plays ?? 0) + 1);
    final key = play.artist.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
    if (key.isNotEmpty) (artists[key] ??= _ArtistTime()).add(play.artist, inside);
  }

  final topSongs = [
    for (final s in songs.values)
      TopSong(
        id: s.play.id,
        title: s.play.title,
        artist: s.play.artist,
        artPath: s.play.artPath,
        seconds: s.seconds,
        plays: s.plays,
      ),
  ]..sort((a, b) => b.seconds.compareTo(a.seconds));
  final topArtists = [
    for (final a in artists.values) TopArtist(name: a.name, seconds: a.seconds, plays: a.plays),
  ]..sort((a, b) => b.seconds.compareTo(a.seconds));

  final days = _daysBetween(range.start, range.end);
  return PeriodStatistics(
    period: period,
    start: range.start,
    end: range.end,
    isCurrent: isCurrent,
    totalSeconds: total,
    previousSeconds: before,
    barSeconds: bars,
    hourSeconds: hours,
    plays: count,
    songCount: songs.length,
    artistCount: artists.length,
    topSongs: topSongs.take(topLimit).toList(),
    topArtists: topArtists.take(topLimit).toList(),
    elapsedDays: isCurrent ? _daysBetween(range.start, now) + 1 : days,
    streakDays: listeningStreak(listenedDays, now),
  );
}

/// Un artista con las distintas formas en que aparece escrito; se muestra la
/// más escuchada (igual que `foldTopArtists`).
class _ArtistTime {
  final Map<String, int> _variants = {};
  int seconds = 0;
  int plays = 0;

  void add(String name, int listened) {
    seconds += listened;
    plays++;
    _variants[name] = (_variants[name] ?? 0) + listened;
  }

  String get name => _variants.entries.reduce((a, b) => b.value > a.value ? b : a).key.trim();
}

Future<PeriodStatistics> loadPeriodStatistics({
  required StatsPeriod period,
  required DateTime anchor,
  DateTime? now,
  DatabaseHelper? db,
}) async {
  final helper = db ?? DatabaseHelper.instance;
  final moment = now ?? DateTime.now();
  final range = statsRange(period, anchor);
  final from = statsRange(period, shiftPeriod(period, anchor, -1)).start;
  final (rows, days) = await (
    // Un día de margen: una escucha que cruza el final acaba después.
    helper.getListenedPlays(from, DateTime(range.end.year, range.end.month, range.end.day + 1)),
    helper.getListenedDays(),
  ).wait;
  return computePeriodStatistics(
    period: period,
    anchor: anchor,
    now: moment,
    plays: [
      for (final row in rows)
        if (DateTime.tryParse('${row['endedAt']}') case final end?)
          ListenedPlay(
            id: '${row['id']}',
            title: row['title'] as String? ?? '',
            artist: row['artist'] as String? ?? '',
            artPath: row['artPath'] as String? ?? '',
            end: end,
            seconds: (row['seconds'] as num?)?.toInt() ?? 0,
          ),
    ],
    listenedDays: {
      for (final day in days)
        if (DateTime.tryParse(day) case final parsed?) _day(parsed),
    },
  );
}
