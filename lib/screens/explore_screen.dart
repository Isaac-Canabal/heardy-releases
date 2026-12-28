import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../widgets/max_width_center.dart';
import '../theme/app_theme.dart';
import '../widgets/remote_track_actions_mixin.dart';
import 'heardy_mixer_screen.dart';
import 'mixes_screen.dart';
import 'search_screen.dart';
import '../models/guide.dart';
import '../widgets/guide_target.dart';
import '../theme/app_colors.dart';
import 'logic/explore_flow_mixin.dart';

/// Pestaña Explorar: estanterías locales (historial, funcionan sin red) y de
/// YouTube Music (radio, tendencias, lanzamientos, Inicio). La búsqueda es una
/// ruta aparte ([SearchScreen]) a la que se llega desde el campo de arriba.
class ExploreScreen extends StatefulWidget {
  /// Es la pestaña visible. El `IndexedStack` construye todas desde el
  /// arranque; sin esto Explorar pediría red al abrir la app aunque nadie la
  /// mire.
  final bool active;

  const ExploreScreen({super.key, this.active = true});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen>
    with RemoteTrackActionsMixin<ExploreScreen>, WidgetsBindingObserver, ExploreFlowMixin<ExploreScreen> {
  @override
  bool get exploreActive => widget.active;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final explore = watchExplore();
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: refreshExplore,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _buildHeader(l10n)),
            SliverList(
              delegate: SliverChildListDelegate([
                if (explore.allHidden)
                  buildAllHidden(l10n)
                else
                  for (final id in explore.shelves) ?buildShelf(id, explore.gate),
                const SizedBox(height: 100),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(kScreenGutter, 12, kScreenGutter, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.exploreTitle,
                  style: TextStyle(
                    color: AppColors.onSurface,
                    fontFamily: AppTheme.displayFont, fontSize: 28,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              GuideTarget(GuideTargetId.mixerButton, child: IconButton(
                key: const Key('explore_mixer_button'),
                tooltip: l10n.mixerTitle,
                icon: Icon(Icons.multitrack_audio_rounded, color: AppColors.onSurface),
                onPressed: () => Navigator.of(context).push(HeardyMixerScreen.route()),
              )),
              IconButton(
                key: const Key('explore_customize_button'),
                tooltip: l10n.exploreCustomizeTooltip,
                icon: Icon(Icons.tune_rounded, color: AppColors.onSurface),
                onPressed: openCustomize,
              ),
              IconButton(
                key: const Key('explore_refresh_button'),
                tooltip: l10n.exploreRefreshTooltip,
                icon: Icon(Icons.refresh_rounded, color: AppColors.onSurface),
                onPressed: refreshExplore,
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Imita un campo de texto, pero abre la pantalla de búsqueda: el
          // teclado y los resultados viven allí (patrón de YouTube Music).
          GuideTarget(GuideTargetId.exploreSearch, child: Material(
            color: AppColors.ink(0.08),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              key: const Key('explore_search_field'),
              borderRadius: BorderRadius.circular(14),
              onTap: openExploreSearch,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                child: Row(
                  children: [
                    Icon(Icons.search_rounded, color: AppTheme.primaryLight),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.exploreSearchHint,
                        style: TextStyle(color: AppColors.ink(0.5), fontSize: 15),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )),
          const SizedBox(height: 10),
          GuideTarget(GuideTargetId.mixesEntry, child: _buildMixesEntry(l10n)),
        ],
      ),
    );
  }

  /// Entrada fija, no una estantería: es local (sin sesión ni red) y no se
  /// oculta ni se ordena con las demás.
  Widget _buildMixesEntry(AppLocalizations l10n) {
    return Material(
      color: AppColors.ink(0.05),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: const Key('explore_mixes_entry'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(MixesScreen.route()),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(Icons.queue_music_rounded, color: AppTheme.primaryLight),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.mixesTitle,
                        style: TextStyle(color: AppColors.onSurface, fontSize: 15, fontWeight: FontWeight.w700)),
                    Text(
                      l10n.mixesEntrySubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.ink(0.5), fontSize: 12),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppColors.ink(0.5)),
            ],
          ),
        ),
      ),
    );
  }

}
