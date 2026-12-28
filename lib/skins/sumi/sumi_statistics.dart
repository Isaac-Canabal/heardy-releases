import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/period_statistics_controller.dart';
import '../../providers/sync_provider.dart';
import '../../services/period_statistics.dart';
import '../../services/statistics_labels.dart';
import '../../widgets/guide_target.dart';
import '../skin_page.dart';
import 'sumi_charts.dart';
import 'sumi_guides.dart';
import 'sumi_look.dart';
import 'sumi_parts.dart';
import 'sumi_print.dart';
import 'sumi_shell.dart';
import 'sumi_strings.dart';

class SumiStatistics extends StatefulWidget {
  final bool embedded;
  final PeriodStatisticsController? controller;
  const SumiStatistics({super.key, this.embedded = false, this.controller});
  @override
  State<SumiStatistics> createState() => _SumiStatisticsState();
}

class _SumiStatisticsState extends State<SumiStatistics> {
  late final PeriodStatisticsController _stats =
      widget.controller ?? PeriodStatisticsController(period: StatsPeriod.week);
  SyncProvider? _sync;
  int _revision = 0;
  bool _artists = false;
  int? _hour;

  @override
  void initState() {
    super.initState();
    _stats
      ..load()
      ..addListener(_forgetHour);
    _sync = context.read<SyncProvider?>()?..addListener(_onSync);
    _revision = _sync?.historyRevision ?? 0;
  }

  void _forgetHour() {
    if (_stats.loading) _hour = null;
  }

  void _onSync() {
    final revision = _sync!.historyRevision;
    if (revision == _revision) return;
    _revision = revision;
    _stats.load();
  }

  @override
  void dispose() {
    _sync?.removeListener(_onSync);
    _stats.removeListener(_forgetHour);
    if (widget.controller == null) _stats.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final look = SumiLook.of(context), paper = look.paper;
    final body = ListenableBuilder(
      listenable: _stats,
      builder: (context, _) => SumiBook(
        platePinned: false,
        plateColor: paper.of(SumiEarth.ocre).field,
        plate: (context, {required open}) => _plate(look, open),
        slivers: (context, {required open}) => [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(sumiGutter, open ? 26 : 30, sumiGutter, 0),
            sliver: SliverList.list(children: _paper(look, open)),
          ),
        ],
      ),
    );
    if (widget.embedded) return body;
    final desktop = SkinShellScope.maybeOf(context)?.isDesktop ?? false;
    return Scaffold(
      backgroundColor: paper.paper,
      body: Column(children: [
        Expanded(child: SumiPaperBox(color: paper.paper, child: body)),
        if (!desktop) const SafeArea(top: false, child: SumiMiniPlayer()),
      ]),
    );
  }

  Widget _plate(SumiLook look, bool open) {
    final l10n = AppLocalizations.of(context)!;
    final data = _stats.data;
    final content = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(height: open ? 18 : MediaQuery.paddingOf(context).top + 8),
      if (!widget.embedded)
        Align(
          alignment: Alignment.centerLeft,
          child: SumiTool(SumiGlyph.atras,
              key: const Key('statistics_back'),
              label: l10n.commonBack,
              color: sumiInk,
              onTap: () => Navigator.of(context).maybePop()),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: sumiGutter),
        child: GuideTarget(
          GuideTargetId.statistics,
          child: SumiTabs<StatsPeriod>(
            items: [
              (StatsPeriod.day, l10n.statsDay),
              (StatsPeriod.week, l10n.statsWeek),
              (StatsPeriod.month, l10n.statsMonth),
            ],
            value: _stats.period,
            color: sumiInk,
            keyOf: (p) => Key('statistics_period_${p.name}'),
            onChanged: _stats.setPeriod,
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
        child: Row(children: [
          SumiTool(SumiGlyph.atras,
              key: const Key('statistics_previous'),
              label: l10n.statsPrevious,
              color: sumiInk,
              size: 20,
              onTap: _stats.previous),
          Expanded(
            child: Semantics(
              header: true,
              liveRegion: true,
              child: Text(
                statsPeriodTitle(l10n, _stats.period, _stats.periodStart, now: _stats.now),
                key: const Key('statistics_period_title'),
                textAlign: TextAlign.center,
                style: sumiTitle(20, sumiInk),
              ),
            ),
          ),
          SumiTool(SumiGlyph.adelante,
              key: const Key('statistics_next'),
              label: l10n.statsNext,
              color: sumiInk,
              size: 20,
              onTap: _stats.canGoNext ? _stats.next : null),
        ]),
      ),
      if (data == null && _stats.failed)
        Padding(
          padding: const EdgeInsets.all(sumiGutter),
          child: SumiButton(l10n.exploreShelfRetry, ink: sumiInk, paper: sumiCut, onTap: _stats.load),
        )
      else if (data == null)
        const SizedBox(height: 330)
      else if (data.isEmpty)
        SumiEmpty(
          key: const Key('statistics_empty'),
          title: SumiStrings.nothingHeard.of(context),
          body: l10n.statsPeriodEmptyBody,
          ink: sumiInk,
          earth: SumiEarth.ocre,
          action: _stats.isCurrent
              ? null
              : SumiButton(
                  switch (_stats.period) {
                    StatsPeriod.day => SumiStrings.backToday,
                    StatsPeriod.week => SumiStrings.backWeek,
                    StatsPeriod.month => SumiStrings.backMonth,
                  }
                      .of(context),
                  ink: sumiInk,
                  paper: sumiCut,
                  onTap: _backToNow),
        )
      else
        ..._chart(data, l10n),
      const SizedBox(height: 16),
    ]);
    return open ? content : SumiPaperBox(color: look.paper.of(SumiEarth.ocre).field, child: content);
  }

  /// El control compartido no salta a hoy: cambiar de periodo sí lo hace.
  Future<void> _backToNow() async {
    final period = _stats.period;
    await _stats.setPeriod(period == StatsPeriod.day ? StatsPeriod.week : StatsPeriod.day);
    if (mounted) await _stats.setPeriod(period);
  }

  int _selected(PeriodStatistics data) {
    final selected = _stats.selectedBar;
    if (selected != null && selected < data.barSeconds.length) return selected;
    return sumiTopIndex(data.barSeconds);
  }

  List<Widget> _chart(PeriodStatistics data, AppLocalizations l10n) {
    final selected = _selected(data);
    String valueAt(int i) {
      final future = data.barStart(i).isAfter(_stats.now);
      final value = future ? SumiStrings.notYet.of(context) : sumiSpan(data.barSeconds[i]);
      return '${statsBarLabel(l10n, data, i)}: $value';
    }

    void pick(int i) {
      if (i != _selected(data)) _stats.selectBar(i);
    }

    return [
      const SizedBox(height: 4),
      Semantics(
        label: sumiSpan(data.totalSeconds),
        child: ExcludeSemantics(
          key: const Key('statistics_total'),
          child: FittedBox(fit: BoxFit.scaleDown, child: _Total(data.totalSeconds)),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(sumiGutter, 6, sumiGutter, 0),
        child: Text(statsChangeLabel(l10n, data) ?? '', textAlign: TextAlign.center, style: sumiText(17, sumiInk)),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(sumiGutter, 16, sumiGutter, 6),
        child: Text(valueAt(selected),
            key: const Key('statistics_bar_value'),
            textAlign: TextAlign.center,
            style: sumiText(17, sumiInk, weight: FontWeight.w700).copyWith(fontFeatures: sumiFigures)),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: sumiGutter),
        child: GuideTarget(
          SumiTargets.chart,
          child: SumiPick(
            label: SumiStrings.barsLabel.of(context),
            valueAt: valueAt,
            count: data.barSeconds.length,
            index: selected,
            onPick: pick,
            hit: (at, size) => data.period == StatsPeriod.month
                ? SumiCalendar.hit(at, size, data)
                : SumiBars.hit(at, size, data.barSeconds.length),
            child: data.period == StatsPeriod.month
                ? AspectRatio(
                    aspectRatio: SumiCalendar.aspect(data),
                    child: CustomPaint(
                      painter: SumiCalendar(
                          data: data,
                          selected: selected,
                          now: _stats.now,
                          initials: [for (var i = 0; i < 7; i++) weekdayInitial(l10n, i)]),
                    ),
                  )
                : AspectRatio(
                    aspectRatio: SumiBars.aspect,
                    child: CustomPaint(
                      painter: SumiBars(
                        seconds: data.barSeconds,
                        selected: selected,
                        day: data.period == StatsPeriod.day,
                        labels: data.period == StatsPeriod.day
                            ? [for (final h in const [0, 6, 12, 18]) statsHourLabel(h)]
                            : [for (var i = 0; i < 7; i++) weekdayInitial(l10n, i)],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    ];
  }

  List<Widget> _paper(SumiLook look, bool open) {
    final l10n = AppLocalizations.of(context)!;
    final paper = look.paper;
    final data = _stats.data;
    if (data == null || data.isEmpty) return const [];
    final hour = _hour ?? data.favouriteHour ?? sumiTopIndex(data.hourSeconds);
    final tops = _artists
        ? [for (final a in data.topArtists) (name: a.name, note: '', seconds: a.seconds)]
        : [for (final s in data.topSongs) (name: s.title, note: s.artist, seconds: s.seconds)];
    final top = tops.isEmpty ? 1 : tops.first.seconds;
    return [
      if (data.period != StatsPeriod.day) ...[
        Text(SumiStrings.hoursTitle.of(context), style: sumiTitle(23, paper.text)),
        const SizedBox(height: 10),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: GuideTarget(
              SumiTargets.dial,
              child: SumiPick(
                label: SumiStrings.dialLabel.of(context),
                valueAt: (h) => '${statsHourLabel(h)}, ${sumiSpan(data.hourSeconds[h])}',
                count: 24,
                index: hour,
                wraps: true,
                onPick: (h) => setState(() => _hour = h),
                hit: SumiDial.hit,
                child: AspectRatio(
                  aspectRatio: SumiDial.aspect,
                  child: CustomPaint(
                    painter: SumiDial(
                      seconds: data.hourSeconds,
                      hour: hour,
                      value: sumiSpan(data.hourSeconds[hour]),
                      hourLabel: statsHourLabel(hour),
                      noon: SumiStrings.noon.of(context),
                      midnight: SumiStrings.midnight.of(context),
                      morning: statsHourLabel(6),
                      evening: statsHourLabel(18),
                      ink: paper.text,
                      inks: sumiInksFor(paper, SumiEarth.ocre),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 26),
      ],
      SumiTabs<bool>(
        items: [(false, SumiStrings.songsTab.of(context)), (true, SumiStrings.artistsTab.of(context))],
        value: _artists,
        color: paper.text,
        onChanged: (v) => setState(() => _artists = v),
      ),
      const SizedBox(height: 10),
      for (final (i, t) in tops.indexed)
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(text: t.name, children: [
                      if (t.note.isNotEmpty) TextSpan(text: '  ${t.note}', style: sumiText(15, paper.text2)),
                    ]),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: sumiText(18, paper.text),
                  ),
                ),
                const SizedBox(width: 14),
                Text(sumiSpan(t.seconds), style: sumiText(16, paper.text2).copyWith(fontFeatures: sumiFigures)),
              ]),
              const SizedBox(height: 5),
              SizedBox(
                height: 7,
                child: CustomPaint(painter: SumiInkBar(t.seconds / (top <= 0 ? 1 : top), i + 3, paper.text)),
              ),
            ]),
          ),
        ),
      const SizedBox(height: 22),
      Wrap(spacing: 28, runSpacing: 18, children: [
        _Figure(l10n.statsStreakDays(data.streakDays), SumiStrings.streak.of(context), paper),
        if (data.favouriteHour != null)
          _Figure(statsHourLabel(data.favouriteHour!), SumiStrings.favourite.of(context), paper),
        if (data.period != StatsPeriod.day)
          _Figure(sumiSpan(data.dailyAverageSeconds.round()), l10n.statsDailyAverage, paper),
        _Figure('${data.plays}', l10n.statsPlaysLabel, paper),
      ]),
    ];
  }
}

class _Figure extends StatelessWidget {
  final String value, label;
  final SumiPaper paper;
  const _Figure(this.value, this.label, this.paper);
  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: SizedBox(
          width: 140,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(value, style: sumiTitle(23, paper.text, height: 1.2)),
            Text(label, style: sumiText(16, paper.text2)),
          ]),
        ),
      );
}

class _Total extends StatelessWidget {
  final int seconds;
  const _Total(this.seconds);
  @override
  Widget build(BuildContext context) {
    final m = (seconds / 60).round();
    final big = sumiTitle(50, sumiInk, height: 1.1), small = sumiTitle(23, sumiInk, height: 1.1);
    return Text.rich(TextSpan(style: big, children: [
      if (m >= 60) ...[TextSpan(text: '${m ~/ 60}'), TextSpan(text: ' h ', style: small)],
      if (m < 60 || m % 60 > 0) ...[TextSpan(text: '${m % 60}'), TextSpan(text: ' min', style: small)],
    ]));
  }
}
