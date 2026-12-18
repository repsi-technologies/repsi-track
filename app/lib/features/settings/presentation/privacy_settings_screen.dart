import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../../profile/application/profile_providers.dart';

/// Real: discovery opt-in and privacy-zone radius are saved to `profiles`.
class PrivacySettingsScreen extends ConsumerWidget {
  const PrivacySettingsScreen({super.key});

  static const _zones = [0, 200, 300, 500, 1000];

  Future<void> _save(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn\'t save. Check your connection.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final profile = ref.watch(myProfileProvider);
    final notifier = ref.read(myProfileProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: profile.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorState(
          message: 'Couldn\'t load settings',
          onRetry: () => ref.invalidate(myProfileProvider),
        ),
        data: (p) => p == null
            ? const SizedBox.shrink()
            : ListView(
                padding: const EdgeInsets.all(AppSpacing.page),
                children: [
                  SettingsGroup(
                    title: 'Discovery',
                    children: [
                      SettingsTile(
                        icon: Icons.radar_rounded,
                        title: 'Let nearby riders find me',
                        subtitle: 'Only while you\'re riding. Others see your first name and rough distance, never your exact location.',
                        trailing: Switch(
                          value: p.discoveryEnabled,
                          // Auto-join needs discovery (DB constraint): both go off together.
                          onChanged: (v) => _save(
                            context,
                            () => notifier.save(
                              discoveryEnabled: v,
                              autoJoinNearby: v ? null : false,
                            ),
                          ),
                        ),
                      ),
                      SettingsTile(
                        icon: Icons.group_add_rounded,
                        title: 'Auto-join nearby groups',
                        subtitle: p.discoveryEnabled
                            ? 'When you ride the same route close to riders who also allow it, join their group without being asked. You can leave in one tap.'
                            : 'Turn on "Let nearby riders find me" first.',
                        trailing: Switch(
                          value: p.autoJoinNearby,
                          onChanged: p.discoveryEnabled
                              ? (v) => _save(
                                  context,
                                  () => notifier.save(autoJoinNearby: v),
                                )
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.section),
                  const SectionHeader(title: 'Hidden start and finish'),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'The start and end of every ride are hidden from share links and other riders, so your home and workplace stay private.',
                        style: t.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final z in _zones)
                            ChoiceChip(
                              label: Text(
                                z == 0
                                    ? 'Off'
                                    : z >= 1000
                                    ? '1 km'
                                    : '$z m',
                              ),
                              selected: p.privacyZoneM == z,
                              onSelected: (_) => _save(
                                context,
                                () => notifier.save(privacyZoneM: z),
                              ),
                            ),
                        ],
                      ),
                      if (p.privacyZoneM == 0) ...[
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 18,
                              color: AppColors.warning,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Your exact start and end points will be visible.',
                                style: t.bodySmall?.copyWith(
                                  color: AppColors.warning,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.section),
                  const SettingsGroup(
                    title: 'Who sees what',
                    children: [
                      SettingsTile(
                        icon: Icons.groups_2_outlined,
                        title: 'Group members',
                        subtitle: 'Your live position while you\'re in the same group',
                      ),
                      SettingsTile(
                        icon: Icons.link_rounded,
                        title: 'Share-link viewers',
                        subtitle: 'Your live position until the link expires or you stop it',
                      ),
                      SettingsTile(
                        icon: Icons.person_search_outlined,
                        title: 'Nearby riders',
                        subtitle: 'First name and approx. distance, only if discovery is on',
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.section),
                  SettingsGroup(
                    title: 'Your data',
                    children: [
                      SettingsTile(
                        icon: Icons.download_outlined,
                        title: 'Export my rides (GPX)',
                        onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'GPX export arrives with ride history (Stage 5).',
                            ),
                          ),
                        ),
                      ),
                      SettingsTile(
                        icon: Icons.delete_forever_outlined,
                        title: 'Delete account',
                        danger: true,
                        onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Account deletion arrives before public release.',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }
}
