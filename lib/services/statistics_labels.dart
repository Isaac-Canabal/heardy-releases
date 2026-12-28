import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import 'period_statistics.dart';

/// Textos de las estadísticas por periodo, para que todos los temas digan lo
/// mismo.

String _capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// «Hoy», «Ayer», «Lun, 14 dic», «Esta semana», «7 – 13 dic», «Diciembre 2026».
String statsPeriodTitle(AppLocalizations l10n, StatsPeriod period, DateTime start, {DateTime? now}) {
  final current = now ?? DateTime.now();
  final locale = l10n.localeName;
  if (statsRange(period, current).start == start) {
    if (period == StatsPeriod.day) return l10n.statsToday;
    if (period == StatsPeriod.week) return l10n.statsThisWeek;
  }
  switch (period) {
    case StatsPeriod.day:
      if (shiftPeriod(period, current, -1) == start) return l10n.statsYesterday;
      return _capital(DateFormat.MMMEd(locale).format(start));
    case StatsPeriod.week:
      final last = DateTime(start.year, start.month, start.day + 6);
      final from = start.month == last.month ? '${start.day}' : DateFormat.MMMd(locale).format(start);
      return '$from – ${DateFormat.MMMd(locale).format(last)}';
    case StatsPeriod.month:
      return _capital(DateFormat('MMMM yyyy', locale).format(start));
  }
}

/// Comparación con el periodo anterior en una frase; null si no hay con qué.
String? statsChangeLabel(AppLocalizations l10n, PeriodStatistics data) {
  final change = data.change;
  if (change == null || data.isEmpty) return null;
  final percent = (change.abs() * 100).round();
  if (percent == 0) return l10n.statsSameAsBefore;
  final more = change > 0;
  if (!data.isCurrent) return more ? l10n.statsMoreThanPrevious(percent) : l10n.statsLessThanPrevious(percent);
  return switch (data.period) {
    StatsPeriod.day => more ? l10n.statsMoreThanDay(percent) : l10n.statsLessThanDay(percent),
    StatsPeriod.week => more ? l10n.statsMoreThanWeek(percent) : l10n.statsLessThanWeek(percent),
    StatsPeriod.month => more ? l10n.statsMoreThanMonth(percent) : l10n.statsLessThanMonth(percent),
  };
}

/// Inicial del día de la semana (0 = lunes).
String weekdayInitial(AppLocalizations l10n, int index) =>
    DateFormat('EEEEE', l10n.localeName).format(DateTime(2024, 1, 1 + index)).toUpperCase();

/// Nombre largo de una barra: «21:00», «Martes 15», «15 de diciembre».
String statsBarLabel(AppLocalizations l10n, PeriodStatistics data, int index) {
  final at = data.barStart(index);
  return switch (data.period) {
    StatsPeriod.day => statsHourLabel(index),
    StatsPeriod.week => _capital(DateFormat('EEEE d', l10n.localeName).format(at)),
    StatsPeriod.month => DateFormat.MMMMd(l10n.localeName).format(at),
  };
}

String statsHourLabel(int hour) => '${hour.toString().padLeft(2, '0')}:00';
