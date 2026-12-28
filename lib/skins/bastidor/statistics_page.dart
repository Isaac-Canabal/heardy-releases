import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../models/guide.dart';
import '../../providers/period_statistics_controller.dart';
import '../../services/period_statistics.dart';
import '../../services/statistics_labels.dart';
import '../../services/statistics_service.dart' show formatListenTime;
import '../../widgets/guide_target.dart';
import 'bastidor_strings.dart';
import 'rack_gauges.dart';
import 'rack_kit.dart';
import 'rack_look.dart';
import 'rack_modules.dart';
import 'rack_now.dart';

/// Estadísticas: contador de tambores, barras de segmentos y registrador.
class StatisticsPage extends StatelessWidget {
  const StatisticsPage({super.key});

  @override
  Widget build(BuildContext context) => RackScaffold(
        title: AppLocalizations.of(context)!.statsScreenTitle,
        backKey: const Key('statistics_back'),
        body: StatsLoader(period: StatsPeriod.week, builder: (context, stats) => _Body(stats)),
      );
}

class _Body extends StatefulWidget {
  final PeriodStatisticsController stats;
  const _Body(this.stats);

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  bool _artists = false;

  @override
  Widget build(BuildContext context) {
    final look = RackLook.of(context);
    final l10n = AppLocalizations.of(context)!;
    final stats = widget.stats;
    final data = stats.data;
    final empty = data == null || data.isEmpty;
    return LayoutBuilder(builder: (context, box) {
      final gap = SizedBox(height: look.gap, width: look.gap);
      final counter = _counter(look, l10n, data);
      final bars = empty ? null : _bars(look, l10n, data);
      final recorder = empty || data.period == StatsPeriod.day ? null : _recorder(look, l10n, data);
      final top = empty ? null : _top(look, l10n, data);
      final facts = empty ? null : _facts(look, l10n, data);
      final Widget? blank = data == null
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 64),
              child: Center(
                child: stats.failed
                    ? RackKey(icon: Icons.refresh_sharp, label: l10n.exploreShelfRetry, onPressed: stats.load)
                    : const CircularProgressIndicator(),
              ),
            )
          : data.isEmpty
              ? RackNotice(
                  key: const Key('statistics_empty'),
                  icon: Icons.bar_chart_sharp,
                  title: l10n.statsPeriodEmptyTitle,
                  body: l10n.statsPeriodEmptyBody,
                )
              : null;
      List<Widget> stack(List<Widget?> parts) => [
            for (final part in parts)
              if (part != null) ...[part, gap],
          ];
      final padding = EdgeInsets.fromLTRB(look.margin, 0, look.margin, 20);
      if (box.maxWidth >= 720 && blank == null) {
        return SingleChildScrollView(
          padding: padding,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch, children: stack([counter, bars, facts])),
            ),
            gap,
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: stack([top, recorder])),
            ),
          ]),
        );
      }
      return ListView(padding: padding, children: stack([counter, blank, bars, recorder, top, facts]));
    });
  }

  Widget _counter(RackLook look, AppLocalizations l10n, PeriodStatistics? data) {
    final p = look.paint;
    final stats = widget.stats;
    final change = data == null ? null : statsChangeLabel(l10n, data);
    return RackPanel(
      padding: const EdgeInsets.all(12),
      child: Column(children: [
        GuideTarget(
          GuideTargetId.statistics,
          child: RackChoice<StatsPeriod>(
            items: [
              (StatsPeriod.day, l10n.statsDay),
              (StatsPeriod.week, l10n.statsWeek),
              (StatsPeriod.month, l10n.statsMonth),
            ],
            keyOf: (period) => Key('statistics_period_${period.name}'),
            selected: stats.period,
            onSelected: stats.setPeriod,
          ),
        ),
        const SizedBox(height: 10),
        Row(children: [
          RackKey(
            key: const Key('statistics_previous'),
            icon: Icons.arrow_back_sharp,
            tooltip: l10n.statsPrevious,
            onPressed: stats.previous,
          ),
          Expanded(
            child: Text(
              statsPeriodTitle(l10n, stats.period, stats.periodStart, now: stats.now),
              key: const Key('statistics_period_title'),
              textAlign: TextAlign.center,
              style: RackType.title(p.ink, size: 19),
            ),
          ),
          RackKey(
            key: const Key('statistics_next'),
            icon: Icons.arrow_forward_sharp,
            tooltip: l10n.statsNext,
            onPressed: stats.canGoNext ? stats.next : null,
          ),
        ]),
        if (data != null) ...[
          const SizedBox(height: 14),
          FittedBox(
            key: const Key('statistics_total'),
            fit: BoxFit.scaleDown,
            child: DrumTime(seconds: data.totalSeconds, height: 58, unitColor: look.paint.ink),
          ),
          if (change != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(change, textAlign: TextAlign.center, style: RackType.body(p.ink2, size: 14.5)),
            ),
        ],
      ]),
    );
  }

  Widget _bars(RackLook look, AppLocalizations l10n, PeriodStatistics data) {
    final p = look.paint;
    final selected = widget.stats.selectedBar;
    return RackPanel(
      sheet: RackSheet.well,
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(key: const Key('statistics_bar_value'), children: [
          Expanded(
            child: Text(
              selected == null
                  ? (data.period == StatsPeriod.day ? l10n.statsBarsHours : l10n.statsBarsDays)
                  : statsBarLabel(l10n, data, selected),
              style: RackType.row(p.wellInk),
            ),
          ),
          if (selected != null)
            Text(formatListenTime(data.barSeconds[selected]), style: RackType.row(p.lamp)),
        ]),
        const SizedBox(height: 10),
        LedBars(
          values: data.barSeconds,
          selected: selected,
          onSelected: widget.stats.selectBar,
          axis: (i) => switch (data.period) {
            StatsPeriod.day => i % 6 == 0 ? '$i' : '',
            StatsPeriod.week => weekdayInitial(l10n, i),
            StatsPeriod.month => i == 0 || (i + 1) % 5 == 0 ? '${i + 1}' : '',
          },
          describe: (i) => '${statsBarLabel(l10n, data, i)}: ${formatListenTime(data.barSeconds[i])}',
        ),
      ]),
    );
  }

  Widget _recorder(RackLook look, AppLocalizations l10n, PeriodStatistics data) {
    final p = look.paint;
    final hour = data.favouriteHour;
    final peak = hour == null
        ? ''
        : BastidorStrings.clockPeak.of(context).replaceAll('{hour}', statsHourLabel(hour));
    return RackPanel(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(BastidorStrings.clockTitle.of(context), style: RackType.title(p.ink, size: 19)),
        if (peak.isNotEmpty) Text(peak, style: RackType.body(p.ink2)),
        const SizedBox(height: 10),
        ChartRecorder(hours: data.hourSeconds, semantics: '${BastidorStrings.clockTitle.of(context)}. $peak'),
      ]),
    );
  }

  Widget _top(RackLook look, AppLocalizations l10n, PeriodStatistics data) {
    final p = look.paint;
    final rows = _artists
        ? [for (final a in data.topArtists) (title: a.name, subtitle: '', art: '', seconds: a.seconds)]
        : [for (final s in data.topSongs) (title: s.title, subtitle: s.artist, art: s.artPath, seconds: s.seconds)];
    final most = rows.fold(1, (m, r) => r.seconds > m ? r.seconds : m);
    return RackPanel(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(BastidorStrings.top.of(context), style: RackType.title(p.ink, size: 19)),
        const SizedBox(height: 10),
        RackChoice<bool>(
          items: [
            (false, BastidorStrings.topSongs.of(context)),
            (true, BastidorStrings.topArtists.of(context)),
          ],
          selected: _artists,
          onSelected: (v) => setState(() => _artists = v),
        ),
        const SizedBox(height: 6),
        for (final r in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(children: [
              if (!_artists) ...[RackCover(path: r.art, title: r.title, size: 42), const SizedBox(width: 12)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(r.title,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: RackType.row(p.ink)),
                    ),
                    const SizedBox(width: 10),
                    Text(formatListenTime(r.seconds), style: RackType.digits(p.ink)),
                  ]),
                  if (r.subtitle.isNotEmpty)
                    Text(r.subtitle,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: RackType.body(p.ink2, size: 13)),
                  const SizedBox(height: 5),
                  FractionallySizedBox(
                    widthFactor: (r.seconds / most).clamp(.02, 1),
                    child: Container(height: 4, color: p.ink),
                  ),
                ]),
              ),
            ]),
          ),
      ]),
    );
  }

  Widget _facts(RackLook look, AppLocalizations l10n, PeriodStatistics data) {
    final p = look.paint;
    final hour = data.favouriteHour;
    final facts = [
      (l10n.statsStreak, l10n.statsStreakDays(data.streakDays)),
      if (hour != null) (l10n.statsFavouriteHour, statsHourLabel(hour)),
      if (data.period != StatsPeriod.day) (l10n.statsDailyAverage, formatListenTime(data.dailyAverageSeconds)),
      (l10n.statsPlaysLabel, '${data.plays}'),
    ];
    Widget plate((String, String) f) => RackPanel(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(f.$1, style: RackType.body(p.ink2, size: 13)),
            const SizedBox(height: 3),
            Text(f.$2, style: RackType.title(p.ink, size: 21)),
          ]),
        );
    return Column(children: [
      for (var i = 0; i < facts.length; i += 2) ...[
        if (i > 0) SizedBox(height: look.gap),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: plate(facts[i])),
            if (i + 1 < facts.length) ...[SizedBox(width: look.gap), Expanded(child: plate(facts[i + 1]))],
          ]),
        ),
      ],
    ]);
  }
}
