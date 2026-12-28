import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/period_statistics_controller.dart';
import '../../providers/sync_provider.dart';
import '../../services/open_artist_profile.dart';
import '../../services/period_statistics.dart';
import '../../services/statistics_labels.dart';
import '../../services/statistics_service.dart' show formatListenTime;
import '../../widgets/guide_target.dart';
import '../skin_page.dart';
import 'canto_lettering.dart';
import 'canto_logic.dart';
import 'canto_options.dart';
import 'canto_strings.dart';
import 'canto_widgets.dart';

/// Las estadísticas, colocadas en estantes: cada hora o cada día es un lomo.
class CantoStats extends StatefulWidget {
  final bool active;
  const CantoStats({super.key, required this.active});

  @override
  State<CantoStats> createState() => _CantoStatsState();
}

class _CantoStatsState extends State<CantoStats> {
  final _controller = PeriodStatisticsController();
  bool _artists = false;
  int? _revision;

  @override
  void initState() {
    super.initState();
    if (widget.active) _controller.load();
  }

  @override
  void didUpdateWidget(CantoStats old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _controller.load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = CantoLook.of(context);
    final revision = context.select<SyncProvider?, int>((s) => s?.historyRevision ?? 0);
    if (_revision != null && _revision != revision && widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.load();
      });
    }
    _revision = revision;
    final shell = SkinShellScope.maybeOf(context);
    return SafeArea(
      bottom: false,
      child: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 760;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CantoHeader(
                  CantoStrings.statistics.of(context),
                  size: 25,
                  onBack: shell == null || shell.isDesktop ? null : () => shell.selectPage(SkinPage.home),
                ),
                GuideTarget(GuideTargetId.statistics, child: _periods(look)),
                Expanded(child: _body(look, wide)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _periods(CantoLook look) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            for (final (p, text) in [(StatsPeriod.day, CantoStrings.day), (StatsPeriod.week, CantoStrings.week), (StatsPeriod.month, CantoStrings.month)])
              Flexible(
                child: CantoLink(
                  key: Key('statistics_period_${p.name}'),
                  text.of(context),
                  selected: _controller.period == p,
                  onTap: () => _controller.setPeriod(p),
                ),
              ),
          ],
        ),
      );

  Widget _body(CantoLook look, bool wide) {
    final l10n = AppLocalizations.of(context)!;
    final data = _controller.data;
    final head = Padding(
      padding: const EdgeInsets.fromLTRB(kCantoGutter, 10, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(statsPeriodTitle(l10n, _controller.period, _controller.periodStart, now: _controller.now),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink, fontSize: 16, fontWeight: FontWeight.w600)),
          ),
          IconButton(
            key: const Key('statistics_previous'),
            tooltip: l10n.statsPrevious,
            icon: Icon(Icons.chevron_left_rounded, color: look.ink),
            onPressed: _controller.previous,
          ),
          IconButton(
            key: const Key('statistics_next'),
            tooltip: CantoStrings.next.of(context),
            icon: Icon(Icons.chevron_right_rounded, color: _controller.canGoNext ? look.ink : look.bar),
            onPressed: _controller.canGoNext ? _controller.next : null,
          ),
        ],
      ),
    );
    if (data == null) return ListView(children: [head]);
    if (data.isEmpty) {
      return Column(children: [
        head,
        Expanded(child: CantoEmpty(title: CantoStrings.nothingHere.of(context), body: CantoStrings.nothingHereBody.of(context))),
      ]);
    }
    final chart = [
      _total(look, l10n, data),
      const SizedBox(height: 10),
      switch (data.period) {
        StatsPeriod.day => _HourShelf(values: data.barSeconds, look: look, height: 176, selected: _controller.selectedBar ?? data.bestBar, onSelect: _controller.selectBar),
        StatsPeriod.week => _WeekShelf(data: data, look: look, selected: _controller.selectedBar ?? data.bestBar, onSelect: _controller.selectBar),
        StatsPeriod.month => _MonthShelves(data: data, look: look, selected: _controller.selectedBar ?? data.bestBar, onSelect: _controller.selectBar),
      },
      const SizedBox(height: 26),
      _facts(look, data),
    ];
    final rest = [
      _ranking(look, data),
      if (data.period != StatsPeriod.day) ...[
        const SizedBox(height: 22),
        Padding(
          padding: const EdgeInsets.fromLTRB(kCantoGutter, 0, kCantoGutter, 10),
          child: Text(CantoStrings.hours.of(context), style: CantoLettering.heading(look, 19)),
        ),
        _HourShelf(values: data.hourSeconds, look: look, height: 96, selected: data.favouriteHour),
      ],
      const SizedBox(height: 30),
    ];
    if (!wide) return ListView(children: [head, ...chart, const SizedBox(height: 26), ...rest]);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(flex: 11, child: ListView(children: [head, ...chart, const SizedBox(height: 30)])),
        Expanded(flex: 10, child: ListView(primary: false, children: [const SizedBox(height: 10), ...rest])),
      ],
    );
  }

  Widget _total(CantoLook look, AppLocalizations l10n, PeriodStatistics data) {
    final change = statsChangeLabel(l10n, data);
    final bar = _controller.selectedBar ?? data.bestBar;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kCantoGutter),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(formatListenTime(data.totalSeconds), style: CantoLettering.heading(look, 46))),
          if (change != null) Text(change, style: TextStyle(color: look.ink2, fontSize: 14)),
          const SizedBox(height: 8),
          if (bar != null)
            Text.rich(
              TextSpan(children: [
                TextSpan(text: '${statsBarLabel(l10n, data, bar)}: '),
                TextSpan(text: formatListenTime(data.barSeconds[bar]), style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
              style: TextStyle(color: look.ink, fontSize: 14),
            ),
        ],
      ),
    );
  }

  Widget _facts(CantoLook look, PeriodStatistics data) {
    final facts = [
      ('${data.plays}', CantoStrings.playsLabel),
      ('${data.songCount}', CantoStrings.songsHeard),
      if (data.period != StatsPeriod.day) (formatListenTime(data.dailyAverageSeconds), CantoStrings.dailyAverage),
      if (data.streakDays > 1) ('${data.streakDays}', CantoStrings.streak),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kCantoGutter),
      child: LayoutBuilder(
        builder: (context, box) => Wrap(
          runSpacing: 14,
          children: [
            for (final (value, label) in facts)
              SizedBox(
                width: box.maxWidth / 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value, style: CantoLettering.heading(look, 23)),
                    Text(label.of(context), style: TextStyle(color: look.ink2, fontSize: 13)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _ranking(CantoLook look, PeriodStatistics data) {
    final l10n = AppLocalizations.of(context)!;
    final rows = _artists
        ? [for (final a in data.topArtists) (a.name.isEmpty ? l10n.statsUnknownArtist : a.name, '', a.seconds)]
        : [for (final s in data.topSongs) (s.title.isEmpty ? l10n.statsUntitledSong : spineTitleOf(s.title, s.artist), s.artist, s.seconds)];
    final most = rows.fold<int>(1, (m, r) => math.max(m, r.$3));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 14, bottom: 8),
          child: Row(children: [
            Flexible(child: CantoLink(CantoStrings.topSongs.of(context), selected: !_artists, onTap: () => setState(() => _artists = false))),
            Flexible(child: CantoLink(CantoStrings.topArtists.of(context), selected: _artists, onTap: () => setState(() => _artists = true))),
          ]),
        ),
        for (final (title, artist, seconds) in rows)
          Semantics(
            label: '$title $artist, ${formatListenTime(seconds)}',
            excludeSemantics: true,
            button: _artists,
            child: InkWell(
              onTap: _artists ? () => openArtistProfile(context, title, isMounted: () => mounted, setBusy: (_) {}) : null,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(kCantoGutter, 0, kCantoGutter, 3),
                child: Stack(
                  children: [
                    // El lomo tumbado llega hasta lo que se escuchó.
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: math.max(.02, seconds / most),
                        child: ColoredBox(color: look.barSoft),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 46),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink, fontSize: 15, fontWeight: FontWeight.w700)),
                                  if (artist.isNotEmpty) Text(artist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: look.ink2, fontSize: 12)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(formatListenTime(seconds), style: TextStyle(color: look.ink, fontSize: 13)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Una fila de lomos sobre su tabla; la altura es el tiempo.
class _Bars extends StatelessWidget {
  final List<int> values;
  final int most;
  final CantoLook look;
  final double height, board, gap, maxWidth;
  final int? selected;
  final ValueChanged<int>? onSelect;
  final String Function(int i) labelOf;
  final String? Function(int i)? nameOf;
  const _Bars(
      {required this.values,
      required this.most,
      required this.look,
      required this.height,
      required this.labelOf,
      this.board = 6,
      this.gap = 2,
      this.maxWidth = double.infinity,
      this.selected,
      this.onSelect,
      this.nameOf});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kCantoGutter),
            child: SizedBox(
              height: height,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [for (final (i, v) in values.indexed) Expanded(child: _bar(i, v))],
              ),
            ),
          ),
          Container(height: board, color: look.calm ? look.line : look.wall.board),
        ],
      );

  Widget _bar(int i, int v) {
    final on = i == selected;
    final (fill, ink) = on ? (look.pop, look.onPop) : look.softTones[const [2, 1, 3, 2, 1][i % 5]];
    final h = v <= 0 ? 0.0 : math.max(3.0, height * v / math.max(1, most));
    final name = nameOf?.call(i);
    return Semantics(
      label: '${labelOf(i)}: ${formatListenTime(v)}',
      selected: on,
      button: onSelect != null,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onSelect == null ? null : () => onSelect!(i),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            width: maxWidth.isFinite ? maxWidth : null,
            margin: EdgeInsets.symmetric(horizontal: gap / 2),
            height: h,
            color: fill,
            alignment: Alignment.topCenter,
            child: name != null && h > 90
                ? RotatedBox(
                    quarterTurns: 1,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(name, maxLines: 1, overflow: TextOverflow.clip, softWrap: false, textScaler: TextScaler.noScaling, style: CantoLettering.heading(look, 16, color: ink)),
                      ),
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

class _HourShelf extends StatelessWidget {
  final List<int> values;
  final CantoLook look;
  final double height;
  final int? selected;
  final ValueChanged<int>? onSelect;
  const _HourShelf({required this.values, required this.look, required this.height, this.selected, this.onSelect});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Bars(values: values, most: values.fold(1, math.max), look: look, height: height, selected: selected, onSelect: onSelect, labelOf: statsHourLabel),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kCantoGutter),
            child: ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [for (final h in const [0, 6, 12, 18, 24]) Text('$h', style: TextStyle(color: look.ink2, fontSize: 12))],
              ),
            ),
          ),
        ],
      );
}

class _WeekShelf extends StatelessWidget {
  final PeriodStatistics data;
  final CantoLook look;
  final int? selected;
  final ValueChanged<int> onSelect;
  const _WeekShelf({required this.data, required this.look, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Bars(
          values: data.barSeconds,
          most: data.barSeconds.fold(1, math.max),
          look: look,
          height: 192,
          gap: 3,
          selected: selected,
          onSelect: onSelect,
          labelOf: (i) => statsBarLabel(l10n, data, i),
          nameOf: (i) => i == selected ? statsBarLabel(l10n, data, i).split(' ').first : null,
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: kCantoGutter),
          child: ExcludeSemantics(
            child: Row(children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Text(weekdayInitial(l10n, i),
                      textAlign: TextAlign.center, style: TextStyle(color: i == selected ? look.ink : look.ink2, fontSize: 13, fontWeight: i == selected ? FontWeight.w800 : FontWeight.w400)),
                ),
            ]),
          ),
        ),
      ],
    );
  }
}

/// El mes: una balda por semana, con los días en su columna.
class _MonthShelves extends StatelessWidget {
  final PeriodStatistics data;
  final CantoLook look;
  final int? selected;
  final ValueChanged<int> onSelect;
  const _MonthShelves({required this.data, required this.look, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final lead = data.start.weekday - 1;
    final days = data.barSeconds.length;
    final most = data.barSeconds.fold(1, math.max);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var from = -lead; from < days; from += 7) ...[
          _Bars(
            values: [for (var i = from; i < from + 7; i++) i >= 0 && i < days ? data.barSeconds[i] : 0],
            most: most,
            look: look,
            height: 46,
            board: 3,
            maxWidth: 34,
            selected: selected == null ? null : selected! - from,
            onSelect: (i) {
              if (from + i >= 0 && from + i < days) onSelect(from + i);
            },
            labelOf: (i) => from + i >= 0 && from + i < days ? statsBarLabel(l10n, data, from + i) : '',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(kCantoGutter, 3, kCantoGutter, 8),
            child: ExcludeSemantics(
              child: Row(children: [
                for (var i = from; i < from + 7; i++)
                  Expanded(
                    child: Text(i >= 0 && i < days ? '${i + 1}' : '',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: i == selected ? look.ink : look.ink2, fontSize: 12, fontWeight: i == selected ? FontWeight.w800 : FontWeight.w400)),
                  ),
              ]),
            ),
          ),
        ],
      ],
    );
  }
}
