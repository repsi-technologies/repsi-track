import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/motion.dart';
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
              icon: Icons.notifications_none_rounded,
              title: 'All caught up',
              message: 'Group invites, riders joining, SOS alerts and ride summaries show up here.',
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
              itemCount: items.length,
              separatorBuilder: (_, _) => const Divider(indent: 76),
              itemBuilder: (context, i) {
                final n = items[i];
                final urgent = n.kind == NotificationKind.sos;
                return FadeSlideIn(
                  delay: Duration(milliseconds: 35 * i),
                  child: Container(
                    color: n.unread
                        ? AppColors.flame.withValues(alpha: 0.05)
                        : null,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.page,
                      vertical: AppSpacing.md,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: urgent
                                ? AppColors.danger.withValues(alpha: 0.15)
                                : AppColors.flameSoft,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusInput,
                            ),
                          ),
                          child: Icon(
                            n.kind.icon,
                            color: urgent
                                ? AppColors.danger
                                : AppColors.flameBright,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(n.title, style: t.titleSmall),
                                  ),
                                  Text(
                                    Fmt.ago(
                                      DateTime.now().toUtc().difference(n.at),
                                    ),
                                    style: t.labelSmall,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(n.body, style: t.bodySmall),
                            ],
                          ),
                        ),
                        if (n.unread)
                          Container(
                            margin: const EdgeInsets.only(
                              left: AppSpacing.sm,
                              top: 6,
                            ),
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AppColors.flame,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
