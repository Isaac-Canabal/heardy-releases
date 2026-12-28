import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/guide.dart';
import '../providers/period_statistics_controller.dart';
import '../providers/sync_provider.dart';
import '../services/period_statistics.dart';
import '../services/statistics_labels.dart';
import '../services/statistics_service.dart' show formatListenTime;
import '../skins/skin_slot.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/guide_target.dart';
import '../widgets/max_width_center.dart';
import '../widgets/mini_player.dart';

/// Estadísticas por día, semana y mes en el estilo original.
class StatisticsScreen extends StatefulWidget {
  /// Como sección de la navegación: sin fondo propio ni botón de volver.
  final bool embedded;

  /// Inyectable en pruebas; la pantalla no lo desecha.
  final PeriodStatisticsController? controller;

  const StatisticsScreen({super.key, this.embedded = false, this.controller});

  static Route<void> route() => MaterialPageRoute<void>(
        builder: (_) => SkinSlot(
          skinned: (context, skin) => skin.statistics(context),
          original: (_) => const StatisticsScreen(),
        ),
      );

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  late final PeriodStatisticsController _controller = widget.controller ?? PeriodStatisticsController();
  SyncProvider? _sync;
  int _revision = 0;

  @override
  void initState() {
    super.initState();
    _controller.load();
    _sync = context.read<SyncProvider?>()?..addListener(_onSync);
    _revision = _sync?.historyRevision ?? 0;
  }

  void _onSync() {
    final revision = _sync!.historyRevision;
    if (revision == _revision) return;
    _revision = revision;
    _controller.load();
  }

  @override
  void dispose() {
    _sync?.removeListener(_onSync);
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final body = SafeArea(
      child: MaxWidthCenter(
        child: ListenableBuilder(
          listenable: _controller,
          builder: (context, _) => _buildBody(context),
        ),
      ),
    );
    if (widget.embedded) return body;
    return Scaffold(
      body: Container(
        decoration: AppTheme.gradientScaffold(),
        child: Stack(
          children: [
            body,
            const Positioned(left: 0, right: 0, bottom: 0, child: MiniPlayer()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final data = _controller.data;
    return ListView(
      padding: const EdgeInsets.fromLTRB(kScreenGutter, 12, kScreenGutter, 100),
      children: [
        Row(
          children: [
            if (!widget.embedded)
              IconButton(
                key: const Key('statistics_back'),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: Icon(Icons.arrow_back_rounded, color: AppColors.onSurface),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            Expanded(
              child: Text(
                l10n.statsScreenTitle,
                style: TextStyle(
                  color: AppColors.onSurface,
                  fontFamily: AppTheme.displayFont,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        GuideTarget(
          GuideTargetId.statistics,
          child: Row(
            children: [
              for (final period in StatsPeriod.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: Key('statistics_period_${period.name}'),
                    label: Text(switch (period) {
                      StatsPeriod.day => l10n.statsDay,
                      StatsPeriod.week => l10n.statsWeek,
                      StatsPeriod.month => l10n.statsMonth,
                    }),
                    selected: _controller.period == period,
                    onSelected: (_) => _controller.setPeriod(period),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton(
              key: const Key('statistics_previous'),
              tooltip: l10n.statsPrevious,
              icon: const Icon(Icons.chevron_left_rounded),
              color: AppColors.onSurface,
              onPressed: _controller.previous,
            ),
            Expanded(
              child: Text(
                statsPeriodTitle(l10n, _controller.period, _controller.periodStart, now: _controller.now),
                key: const Key('statistics_period_title'),
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.onSurface, fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              key: const Key('statistics_next'),
              tooltip: l10n.statsNext,
              icon: const Icon(Icons.chevron_right_rounded),
              color: AppColors.onSurface,
              disabledColor: AppColors.ink(0.2),
              onPressed: _controller.canGoNext ? _controller.next : null,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (data == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 80),
            child: Center(
              child: _controller.failed
                  ? TextButton.icon(
                      onPressed: _controller.load,
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(l10n.exploreShelfRetry),
                    )
                  : const CircularProgressIndicator(),
            ),
          )
        else if (data.isEmpty)
          _Empty(l10n)
        else
          ..._charts(l10n, data),
      ],
    );
  }

  List<Widget> _charts(AppLocalizations l10n, PeriodStatistics data) {
    final change = statsChangeLabel(l10n, data);
    final hour = data.favouriteHour;
    const gap = SizedBox(height: 12);
    return [
      _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.statsListenTimeLabel, style: _label),
            const SizedBox(height: 2),
            Text(
              formatListenTime(data.totalSeconds),
              key: const Key('statistics_total'),
              style: TextStyle(
                color: AppColors.onSurface,
                fontFamily: AppTheme.displayFont,
                fontSize: 36,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
              ),
            ),
            if (change != null) Text(change, style: _label.copyWith(color: AppTheme.primaryLight)),
            const SizedBox(height: 20),
            Text(data.period == StatsPeriod.day ? l10n.statsBarsHours : l10n.statsBarsDays, style: _label),
            const SizedBox(height: 10),
            _Bars(data: data, selected: _controller.selectedBar, onSelected: _controller.selectBar),
          ],
        ),
      ),
      gap,
      if (data.period != StatsPeriod.day) ...[
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.statsClockTitle, style: _label),
              const SizedBox(height: 12),
              _HourStrip(hours: data.hourSeconds),
            ],
          ),
        ),
        gap,
      ],
      _Card(
        child: Wrap(
          spacing: 28,
          runSpacing: 14,
          children: [
            if (hour != null) _Figure(l10n.statsFavouriteHour, statsHourLabel(hour)),
            _Figure(l10n.statsStreak, l10n.statsStreakDays(data.streakDays)),
            if (data.period != StatsPeriod.day)
              _Figure(l10n.statsDailyAverage, formatListenTime(data.dailyAverageSeconds)),
            _Figure(l10n.statsPlaysLabel, '${data.plays}'),
          ],
        ),
      ),
      if (data.topSongs.isNotEmpty) ...[
        gap,
        _Ranking(
          title: l10n.statsTopSongsByTime,
          rows: [
            for (final s in data.topSongs)
              (title: s.title, subtitle: s.artist, seconds: s.seconds, leading: _Art(path: s.artPath, title: s.title)),
          ],
        ),
      ],
      if (data.topArtists.isNotEmpty) ...[
        gap,
        _Ranking(
          title: l10n.statsTopArtistsByTime,
          rows: [
            for (final a in data.topArtists) (title: a.name, subtitle: '', seconds: a.seconds, leading: null),
          ],
        ),
      ],
    ];
  }
}

TextStyle get _label => TextStyle(color: AppColors.ink(0.6), fontSize: 13);

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        decoration: AppTheme.glassCard(),
        padding: const EdgeInsets.all(18),
        child: child,
      );
}

class _Empty extends StatelessWidget {
  final AppLocalizations l10n;
  const _Empty(this.l10n);

  @override
  Widget build(BuildContext context) => Padding(
        key: const Key('statistics_empty'),
        padding: const EdgeInsets.symmetric(vertical: 64, horizontal: 24),
        child: Column(
          children: [
            Icon(Icons.bar_chart_rounded, size: 56, color: AppColors.ink(0.3)),
            const SizedBox(height: 14),
            Text(
              l10n.statsPeriodEmptyTitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.onSurface, fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            Text(l10n.statsPeriodEmptyBody, textAlign: TextAlign.center, style: _label),
          ],
        ),
      );
}

class _Figure extends StatelessWidget {
  final String label;
  final String value;
  const _Figure(this.label, this.value);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: TextStyle(color: AppColors.onSurface, fontSize: 18, fontWeight: FontWeight.w700)),
          Text(label, style: _label.copyWith(fontSize: 12)),
        ],
      );
}

class _Bars extends StatelessWidget {
  final PeriodStatistics data;
  final int? selected;
  final ValueChanged<int?> onSelected;
  const _Bars({required this.data, required this.selected, required this.onSelected});

  static const double _height = 132;

  String _axis(AppLocalizations l10n, int i) => switch (data.period) {
        StatsPeriod.day => i % 6 == 0 ? '$i' : '',
        StatsPeriod.week => weekdayInitial(l10n, i),
        StatsPeriod.month => i == 0 || (i + 1) % 5 == 0 && i < 30 ? '${i + 1}' : '',
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bars = data.barSeconds;
    final top = bars.reduce(math.max);
    final shown = selected ?? data.bestBar!;
    final radius = Radius.circular(data.period == StatsPeriod.week ? 6 : 3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${statsBarLabel(l10n, data, shown)} · ${formatListenTime(bars[shown])}',
          key: const Key('statistics_bar_value'),
          style: TextStyle(color: AppColors.onSurface, fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: _height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < bars.length; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    label: '${statsBarLabel(l10n, data, i)}, ${formatListenTime(bars[i])}',
                    child: GestureDetector(
                      key: Key('statistics_bar_$i'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSelected(i),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          margin: EdgeInsets.symmetric(horizontal: data.period == StatsPeriod.week ? 6 : 1.5),
                          height: math.max(2, _height * bars[i] / top),
                          decoration: BoxDecoration(
                            color: i == shown
                                ? AppTheme.primaryLight
                                : bars[i] == 0
                                    ? AppColors.ink(0.1)
                                    : AppTheme.primary.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.vertical(top: radius),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        ExcludeSemantics(
          child: Row(
            children: [
              for (var i = 0; i < bars.length; i++)
                Expanded(
                  // Los números son más anchos que su barra: se salen a los lados.
                  child: SizedBox(
                    height: MediaQuery.textScalerOf(context).scale(14),
                    child: OverflowBox(
                      maxWidth: 40,
                      child: Text(
                        _axis(l10n, i),
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.ink(0.5), fontSize: 10, height: 1.2),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Las 24 horas del día en una franja: más intenso, más tiempo.
class _HourStrip extends StatelessWidget {
  final List<int> hours;
  const _HourStrip({required this.hours});

  @override
  Widget build(BuildContext context) {
    final top = math.max(1, hours.reduce(math.max));
    return Column(
      children: [
        Row(
          children: [
            for (var h = 0; h < 24; h++)
              Expanded(
                child: Tooltip(
                  message: '${statsHourLabel(h)} · ${formatListenTime(hours[h])}',
                  child: Container(
                    height: 34,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      color: hours[h] == 0
                          ? AppColors.ink(0.07)
                          : AppTheme.primaryLight.withValues(alpha: 0.2 + 0.8 * hours[h] / top),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final h in const [0, 6, 12, 18])
              Expanded(child: Text(statsHourLabel(h), style: TextStyle(color: AppColors.ink(0.5), fontSize: 10))),
          ],
        ),
      ],
    );
  }
}

typedef _RankingRow = ({String title, String subtitle, int seconds, Widget? leading});

class _Ranking extends StatelessWidget {
  final String title;
  final List<_RankingRow> rows;
  const _Ranking({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    final top = math.max(1, rows.first.seconds);
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: _label),
          for (final (i, row) in rows.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Row(
                children: [
                  if (row.leading case final leading?) ...[leading, const SizedBox(width: 12)] else
                    SizedBox(
                      width: 26,
                      child: Text('${i + 1}', style: TextStyle(color: AppColors.ink(0.5), fontWeight: FontWeight.w700)),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: AppColors.onSurface, fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        if (row.subtitle.isNotEmpty)
                          Text(
                            row.subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _label.copyWith(fontSize: 12),
                          ),
                        const SizedBox(height: 5),
                        FractionallySizedBox(
                          widthFactor: (row.seconds / top).clamp(0.02, 1.0),
                          child: Container(
                            height: 3,
                            decoration: BoxDecoration(
                              color: AppTheme.primaryLight.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(formatListenTime(row.seconds), style: _label),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Art extends StatelessWidget {
  final String path;
  final String title;
  const _Art({required this.path, required this.title});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(gradient: AppTheme.gradientForTitle(title)),
      child: const Icon(Icons.music_note_rounded, color: Colors.white70, size: 18),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: path.isEmpty
          ? placeholder
          : Image.file(
              File(path),
              width: 40,
              height: 40,
              fit: BoxFit.cover,
              cacheWidth: 120,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }
}
