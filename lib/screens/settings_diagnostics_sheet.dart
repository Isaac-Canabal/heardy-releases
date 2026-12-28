import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../services/exit_diagnostics.dart';
import '../theme/app_theme.dart';
import '../theme/app_colors.dart';

Future<void> showExitDiagnosticsSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.surface,
      builder: (_) => const ExitDiagnosticsSheet(),
    );

/// Por qué se cerró la app las últimas veces (Android). Solo lectura y local.
class ExitDiagnosticsSheet extends StatefulWidget {
  const ExitDiagnosticsSheet({super.key, this.diagnostics = const ExitDiagnostics()});

  final ExitDiagnostics diagnostics;

  @override
  State<ExitDiagnosticsSheet> createState() => _ExitDiagnosticsSheetState();
}

class _ExitDiagnosticsSheetState extends State<ExitDiagnosticsSheet> {
  late final Future<ExitReport> _report = widget.diagnostics.read();
  bool _copied = false;

  String _kind(AppLocalizations l10n, ExitKind kind) => switch (kind) {
        ExitKind.lowMemory => l10n.diagnosticsKindLowMemory,
        ExitKind.crash => l10n.diagnosticsKindCrash,
        ExitKind.notResponding => l10n.diagnosticsKindNotResponding,
        ExitKind.closedByUser => l10n.diagnosticsKindUser,
        ExitKind.closedBySystem => l10n.diagnosticsKindSystem,
        ExitKind.closedItself => l10n.diagnosticsKindItself,
        ExitKind.updated => l10n.diagnosticsKindUpdated,
        ExitKind.unknown => l10n.diagnosticsKindUnknown,
      };

  String _moment(AppLocalizations l10n, ExitMoment moment) => switch (moment) {
        ExitMoment.onScreen => l10n.diagnosticsMomentOnScreen,
        ExitMoment.musicService => l10n.diagnosticsMomentMusic,
        ExitMoment.background => l10n.diagnosticsMomentBackground,
      };

  String _when(BuildContext context, DateTime at) {
    final material = MaterialLocalizations.of(context);
    return '${material.formatShortDate(at)} · ${material.formatTimeOfDay(TimeOfDay.fromDateTime(at))}';
  }

  Future<void> _copy(AppLocalizations l10n, ExitReport report) async {
    final lines = [
      l10n.diagnosticsTitle,
      if (report.device.isNotEmpty) report.device,
      if (ExitDiagnostics.startedWithoutWindow) l10n.diagnosticsStartedWithoutWindow,
      for (final exit in report.exits)
        '${exit.at.toIso8601String()} · ${_kind(l10n, exit.kind)} · ${_moment(l10n, exit.moment)} [${exit.rawCodes}]',
    ];
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    if (mounted) setState(() => _copied = true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final muted = TextStyle(color: AppColors.ink(0.6), fontSize: 13, height: 1.4);
    return FutureBuilder<ExitReport>(
      future: _report,
      builder: (context, snapshot) {
        final report = snapshot.data;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.diagnosticsTitle,
                style: TextStyle(color: AppColors.onSurface, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(l10n.diagnosticsBody, style: muted),
              if (ExitDiagnostics.startedWithoutWindow) ...[
                const SizedBox(height: 10),
                Text(l10n.diagnosticsStartedWithoutWindow, style: muted),
              ],
              const SizedBox(height: 14),
              if (report == null)
                const Center(child: CircularProgressIndicator())
              else if (!report.supported)
                Text(l10n.diagnosticsUnsupported, style: muted)
              else if (report.exits.isEmpty)
                Text(l10n.diagnosticsEmpty, style: muted)
              else
                for (final exit in report.exits)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _kind(l10n, exit.kind),
                          style: TextStyle(color: AppColors.onSurface, fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                        Text('${_when(context, exit.at)} · ${_moment(l10n, exit.moment)}', style: muted),
                      ],
                    ),
                  ),
              const SizedBox(height: 8),
              if (report != null && report.exits.isNotEmpty)
                OutlinedButton.icon(
                  key: const Key('diagnostics_copy'),
                  onPressed: () => _copy(l10n, report),
                  icon: Icon(_copied ? Icons.check_rounded : Icons.copy_rounded, size: 18),
                  label: Text(_copied ? l10n.diagnosticsCopied : l10n.diagnosticsCopy),
                ),
              const SizedBox(height: 8),
              Text(l10n.diagnosticsBatteryBody, style: muted),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('diagnostics_battery'),
                onPressed: widget.diagnostics.openBatterySettings,
                icon: const Icon(Icons.battery_saver_rounded, size: 18),
                label: Text(l10n.diagnosticsBatteryButton),
              ),
            ],
          ),
        );
      },
    );
  }
}
