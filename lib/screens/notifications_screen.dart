import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_notification.dart';
import '../providers/notifications_provider.dart';
import '../theme/app_theme.dart';
import '../l10n/app_localizations.dart';
import '../theme/app_colors.dart';

/// Ruta empujada, igual que `FriendsScreen` — un mismo motivo: no hay hueco
/// para una sexta pestaña, y esto necesita bandeja + detalle, no un ícono
/// suelto en Ajustes.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final provider = context.watch<NotificationsProvider>();
    final items = provider.items;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(l10n.notificationsTitle),
        backgroundColor: Colors.transparent,
      ),
      body: Container(
        decoration: AppTheme.gradientScaffold(),
        child: SafeArea(
          child: !provider.hasLoadedOnce
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: provider.refresh,
                  child: items.isEmpty
                      ? ListView(
                          children: [
                            SizedBox(
                              height: MediaQuery.sizeOf(context).height * 0.6,
                              child: Center(
                                child: Text(
                                  l10n.notificationsEmpty,
                                  style: TextStyle(color: AppColors.ink54),
                                ),
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: items.length,
                          itemBuilder: (context, index) => _tile(context, l10n, provider, items[index]),
                        ),
                ),
        ),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    AppLocalizations l10n,
    NotificationsProvider provider,
    AppNotification item,
  ) {
    switch (item.type) {
      case AppNotificationType.friendRequest:
        return _friendRequestTile(l10n, provider, item);
      case AppNotificationType.whatsNew:
        return _whatsNewTile(l10n, provider, item);
    }
  }

  Widget _whatsNewTile(
    AppLocalizations l10n,
    NotificationsProvider provider,
    AppNotification item,
  ) {
    return Card(
      color: AppColors.ink(0.06),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.notificationsWhatsNewTitle(item.whatsNewVersion ?? ''),
              style: TextStyle(color: AppColors.onSurface, fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            // Las notas pueden ser largas: se desplazan dentro de la tarjeta
            // para que el botón de descartar nunca quede lejos.
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(right: 8),
                child: Text(item.body, style: TextStyle(color: AppColors.ink70, height: 1.4)),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: provider.dismissWhatsNew,
                child: Text(l10n.notificationsWhatsNewDismiss),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _friendRequestTile(
    AppLocalizations l10n,
    NotificationsProvider provider,
    AppNotification item,
  ) {
    final username = item.friendUsername!;
    return Card(
      color: AppColors.ink(0.06),
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.person_rounded)),
        title: Text(item.title, style: TextStyle(color: AppColors.onSurface)),
        subtitle: Text(l10n.notificationsFriendRequestSubtitle, style: TextStyle(color: AppColors.ink54)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Icon(Icons.check_rounded, color: AppColors.success),
              onPressed: () => provider.respondToFriendRequest(username, accept: true),
            ),
            IconButton(
              icon: Icon(Icons.close_rounded, color: AppColors.danger),
              onPressed: () => provider.respondToFriendRequest(username, accept: false),
            ),
          ],
        ),
      ),
    );
  }
}
