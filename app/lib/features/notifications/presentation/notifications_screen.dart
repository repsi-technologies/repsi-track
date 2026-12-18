import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/states.dart';
import '../application/notifications_providers.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final items = ref.watch(notificationsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: items.isEmpty
          ? const EmptyState(
              title: 'All caught up',
              message: 'Group invites, riders joining, SOS alerts and ride summaries show up here.',
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
              itemCount: items.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, i) {
                final n = items[i];
                final color = n.kind == NotificationKind.sos
                    ? AppColors.danger
                    : n.unread
                    ? AppColors.text
                    : AppColors.textMuted;
                return Semantics(
                  label: n.unread ? 'Unread' : null,
                  child: ListTile(
                    leading: Icon(n.kind.icon, color: color),
                    title: Text(
                      n.title,
                      style: t.titleSmall?.copyWith(
                        color: n.unread ? null : AppColors.textSecondary,
                      ),
                    ),
                    subtitle: Text(n.body),
                    trailing: Text(
                      Fmt.ago(DateTime.now().toUtc().difference(n.at)),
                      style: t.labelSmall,
                    ),
                  ),
                );
              },
            ),
    );
  }
}
