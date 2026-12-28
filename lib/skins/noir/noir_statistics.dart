import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/period_statistics_controller.dart';
import '../../providers/sync_provider.dart';
import '../../services/period_statistics.dart';
import '../../services/statistics_labels.dart';
import '../../theme/app_colors.dart';
import '../../widgets/guide_target.dart';
import 'noir_art.dart';
import 'noir_charts.dart';
import 'noir_icons.dart';
import 'noir_library.dart';
import 'noir_shell.dart';
import 'noir_strings.dart';
import 'noir_style.dart';
import 'noir_widgets.dart';

/// «11 h 20 min» en trozos, para dar menos peso a las unidades.
List<(String, String)> noirDuration(int seconds) {
  final minutes = seconds ~/ 60;
  if (seconds > 0 && minutes == 0) return [('<1', 'min')];
  return [if (minutes >= 60) ('${minutes ~/ 60}', 'h'), if (minutes < 60 || minutes % 60 > 0) ('${minutes % 60}', 'min')];
}

String noirDurationText(int seconds) => [for (final (n, u) in noirDuration(seconds)) '$n $u'].join(' ');

class NoirStatistics extends StatefulWidget {
  final bool active;

  /// Como ruta lleva su propio fondo y botón de volver.
  final bool route;
  const NoirStatistics({super.key, this.active = true, this.route = false});

  @override
  State<NoirStatistics> createState() => _NoirStatisticsState();
}

class _NoirStatisticsState extends State<NoirStatistics> {
  final _stats = PeriodStatisticsController(period: StatsPeriod.week);
  SyncProvider? _sync;
  int _revision = 0;
  int? _hour;
  bool _artists = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) _stats.load();
    _sync = context.read<SyncProvider?>()?..addListener(_onSync);
    _revision = _sync?.historyRevision ?? 0;
  }

  @override
  void didUpdateWidget(NoirStatistics old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _stats.load() : null);
  }

  void _onSync() {
    final revision = _sync!.historyRevision;
    if (revision == _revision) return;
    _revision = revision;
    if (widget.active) _stats.load();
  }

  @override
  void dispose() {
    _sync?.removeListener(_onSync);
    _stats.dispose();
    super.dispose();
  }

  void _go(VoidCallback move) {
    setState(() => _hour = null);
    move();
  }

  @override
  Widget build(BuildContext context) {
    final body = NoirBackdrop(
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, box) => ListenableBuilder(listenable: _stats, builder: (context, _) => _body(context, box.maxWidth)),
        ),
      ),
    );
    if (!widget.route) return body;
    return Scaffold(
        backgroundColor: NoirColors.ground, body: Column(children: [Expanded(child: body), const NoirRouteMini()]));
  }

  Widget _body(BuildContext context, double width) {
    final l10n = AppLocalizations.of(context)!;
    final data = _stats.data;
    final wide = width >= 720;
    final gutter = width >= 620 ? 32.0 : kNoirGutter;
    final ready = data != null && data.period == _stats.period;
    return ListView(
      padding: EdgeInsets.fromLTRB(gutter, width >= 620 ? 26 : 22, gutter, 32),
      children: [
        Row(children: [
          if (widget.route)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: NoirRound(NoirGlyph.previous, label: l10n.commonBack, onTap: () => Navigator.of(context).maybePop()),
            ),
          Expanded(child: NoirHeadline(NoirStrings.your.of(context), NoirStrings.listening.of(context))),
        ]),
        const SizedBox(height: 18),
        GuideTarget(
          GuideTargetId.statistics,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: NoirSegments<StatsPeriod>(
                items: {
                  StatsPeriod.day: l10n.statsDay,
                  StatsPeriod.week: l10n.statsWeek,
                  StatsPeriod.month: l10n.statsMonth,
                },
                value: _stats.period,
                onChanged: (p) => _go(() => _stats.setPeriod(p)),
                keyOf: (p) => 'statistics_period_${p.name}',
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Row(children: [
              NoirIconButton(NoirGlyph.previous,
                  key: const Key('statistics_previous'), label: l10n.statsPrevious, onTap: () => _go(_stats.previous)),
              Expanded(
                child: Text(statsPeriodTitle(l10n, _stats.period, _stats.periodStart, now: _stats.now),
                    textAlign: TextAlign.center, style: noirSans(15, weight: FontWeight.w500)),
              ),
              NoirIconButton(NoirGlyph.next,
                  key: const Key('statistics_next'),
                  label: l10n.statsNext,
                  onTap: _stats.canGoNext ? () => _go(_stats.next) : null),
            ]),
          ),
        ),
        if (_stats.failed && !ready)
          NoirEmpty(
              title: l10n.statsPeriodEmptyTitle,
              body: '',
              action: NoirButton(l10n.exploreShelfRetry, filled: false, onTap: _stats.load))
        else if (!ready)
          const Padding(padding: EdgeInsets.all(60), child: Center(child: CircularProgressIndicator()))
        else if (data.isEmpty)
          NoirEmpty(title: l10n.statsPeriodEmptyTitle, body: l10n.statsPeriodEmptyBody)
        else ...[
          _figure(context, l10n, data),
          const SizedBox(height: 24),
          if (!wide) ...[
            _bars(context, l10n, data),
            if (data.period != StatsPeriod.day) ...[const SizedBox(height: 34), _dial(context, l10n, data)],
            const SizedBox(height: 28),
            _facts(context, l10n, data),
            const SizedBox(height: 24),
            _ranking(context, l10n, data),
          ] else
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(children: [
                  _bars(context, l10n, data),
                  const SizedBox(height: 28),
                  _facts(context, l10n, data),
                  if (data.period != StatsPeriod.day) ...[const SizedBox(height: 28), _dial(context, l10n, data)],
                ]),
              ),
              const SizedBox(width: 36),
              Expanded(child: _ranking(context, l10n, data)),
            ]),
        ],
      ],
    );
  }

  Widget _figure(BuildContext context, AppLocalizations l10n, PeriodStatistics data) {
    final change = statsChangeLabel(l10n, data);
    return Column(children: [
      const SizedBox(height: 12),
      Semantics(
        label: noirDurationText(data.totalSeconds),
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(children: [
              for (final (n, unit) in noirDuration(data.totalSeconds)) ...[
                TextSpan(text: n),
                TextSpan(text: ' $unit  ', style: noirSerif(27, color: NoirColors.soft)),
              ],
            ]),
            textScaler: TextScaler.noScaling,
            style: noirSerif(58).copyWith(fontFeatures: const [FontFeature.liningFigures()]),
          ),
        ),
      ),
      if (change != null) ...[
        const SizedBox(height: 9),
        Text(change, textAlign: TextAlign.center, style: noirSans(14, color: NoirColors.soft)),
      ],
    ]);
  }

  /// Título de una gráfica y lo que se está señalando.
  Widget _readout(String title, String at, int seconds) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Text(title, style: noirSans(16, weight: FontWeight.w500))),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(text: '$at  ', children: [
                TextSpan(
                    text: noirDurationText(seconds),
                    style: noirSans(14, weight: FontWeight.w600, color: AppColors.onSurface)),
              ]),
              textAlign: TextAlign.end,
              style: noirSans(14, color: NoirColors.soft).copyWith(fontFeatures: kNoirFigures),
            ),
          ),
        ]),
      );

  Widget _bars(BuildContext context, AppLocalizations l10n, PeriodStatistics data) {
    final i = (_stats.selectedBar ?? data.bestBar ?? 0).clamp(0, data.barSeconds.length - 1);
    final title = data.period == StatsPeriod.day ? l10n.statsBarsHours : l10n.statsBarsDays;
    final at = statsBarLabel(l10n, data, i);
    void select(int? index) {
      if (index != _stats.selectedBar) _stats.selectBar(index);
    }

    return GuideTarget(
      GuideTargetId.skin7,
      child: Column(children: [
        _readout(title, at, data.barSeconds[i]),
        if (data.period == StatsPeriod.month)
          NoirCalendar(
            seconds: data.barSeconds,
            offset: data.start.weekday - 1,
            elapsed: data.isCurrent ? data.elapsedDays : data.barSeconds.length,
            weekdays: [for (var d = 0; d < 7; d++) weekdayInitial(l10n, d)],
            selected: i,
            onSelect: select,
            dayLabel: (d) => '${statsBarLabel(l10n, data, d)}, ${noirDurationText(data.barSeconds[d])}',
          )
        else
          NoirBars(
            seconds: data.barSeconds,
            labels: [
              for (var b = 0; b < data.barSeconds.length; b++)
                data.period == StatsPeriod.week
                    ? weekdayInitial(l10n, b)
                    : switch (b) { 0 => '0 h', 6 || 12 || 18 || 23 => '$b', _ => '' },
            ],
            selected: i,
            onSelect: select,
            label: title,
            describe: (b) => '${statsBarLabel(l10n, data, b)}, ${noirDurationText(data.barSeconds[b])}',
          ),
      ]),
    );
  }

  Widget _dial(BuildContext context, AppLocalizations l10n, PeriodStatistics data) {
    final h = _hour ?? data.favouriteHour ?? 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l10n.statsClockTitle, style: noirSans(16, weight: FontWeight.w500)),
      const SizedBox(height: 10),
      NoirDial(
        hours: data.hourSeconds,
        selected: h,
        onSelect: (v) => setState(() => _hour = v),
        label: l10n.statsClockTitle,
        describe: (v) => '${statsHourLabel(v)}, ${noirDurationText(data.hourSeconds[v])}',
        value: noirDurationText(data.hourSeconds[h]),
        caption: '$h – ${(h + 1) % 24} h',
      ),
    ]);
  }

  Widget _facts(BuildContext context, AppLocalizations l10n, PeriodStatistics data) => Row(children: [
        for (final (label, value) in [
          (l10n.statsStreak, l10n.statsStreakDays(data.streakDays)),
          (l10n.statsFavouriteHour, data.favouriteHour == null ? '–' : statsHourLabel(data.favouriteHour!)),
          if (data.period != StatsPeriod.day) (l10n.statsDailyAverage, noirDurationText(data.dailyAverageSeconds)),
        ])
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: noirSerif(24))),
                const SizedBox(height: 5),
                Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: noirSans(12.5, color: NoirColors.soft)),
              ]),
            ),
          ),
      ]);

  Widget _ranking(BuildContext context, AppLocalizations l10n, PeriodStatistics data) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_artists ? l10n.statsTopArtistsByTime : l10n.statsTopSongsByTime, style: noirSans(16, weight: FontWeight.w500)),
        const SizedBox(height: 12),
        NoirSegments<bool>(
          items: {false: l10n.searchKindSongs, true: l10n.searchKindArtists},
          value: _artists,
          onChanged: (v) => setState(() => _artists = v),
        ),
        const SizedBox(height: 6),
        if (_artists)
          for (final (i, a) in data.topArtists.indexed)
            NoirRow(leading: _place(i), title: a.name, subtitle: '${a.plays} ${l10n.statsPlaysLabel}', time: noirDurationText(a.seconds))
        else
          for (final (i, s) in data.topSongs.indexed)
            NoirRow(
              leading: Row(mainAxisSize: MainAxisSize.min, children: [
                _place(i),
                NoirCover(path: s.artPath, seed: s.id, size: 46, radius: 9),
              ]),
              title: s.title,
              subtitle: s.artist,
              time: noirDurationText(s.seconds),
            ),
      ]);

  Widget _place(int i) => SizedBox(
        width: 28,
        child: Text('${i + 1}',
            textScaler: TextScaler.noScaling, style: noirSerif(21, color: i == 0 ? null : NoirColors.soft)),
      );
}
