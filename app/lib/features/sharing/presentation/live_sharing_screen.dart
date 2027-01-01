import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/slash.dart';
import '../../profile/application/profile_providers.dart';
import '../../rides/application/network_status.dart';
import '../../tracking/application/ride_recorder.dart';
import '../../tracking/application/tracking_providers.dart';
import '../application/share_controller.dart';
import '../domain/live_share.dart';
import 'share_link.dart';

/// Share live: one tap makes the link and sends it. Afterwards this is where
/// the rider sees that it is on, changes what it shows and stops it.
class LiveSharingScreen extends ConsumerWidget {
  const LiveSharingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final sharing = ref.watch(shareControllerProvider);
    final link = sharing.link;
    final ShareOptions options =
        link?.options ?? ref.watch(shareOptionsProvider);
    final zoneM = ref.watch(myProfileProvider).value?.privacyZoneM ?? 300;
    final controller = ref.read(shareControllerProvider.notifier);

    void change(ShareOptions o) {
      ref.read(shareOptionsProvider.notifier).set(o);
      if (link != null) controller.show(o);
    }

    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          0,
          AppSpacing.page,
          AppSpacing.section,
        ),
        children: [
          Text(
            link == null ? 'SHARE LIVE' : 'SHARING LIVE',
            semanticsLabel: link == null ? 'Share live' : 'Sharing live',
            style: t.displayLarge,
          ),
          const SizedBox(height: AppSpacing.md),
          if (!sharing.canShare)
            Text(
              'Sign in to share your ride live. The people you send it to only need a browser.',
              style: t.bodyMedium,
            )
          else ...[
            if (link == null)
              Text(
                'Send a link, and anyone who opens it can follow your ride in a browser. They don\'t need the app or an account.',
                style: t.bodyMedium,
              )
            else
              _Status(link: link),
            if (sharing.stopping) ...[
              const SizedBox(height: AppSpacing.lg),
              const InfoRow(
                icon: Icons.link_off_rounded,
                color: AppColors.warning,
                text: 'The link you stopped still opens until this phone is back online.',
              ),
            ],
            const SizedBox(height: AppSpacing.xxl),
            if (link == null)
              PrimaryButton(
                label: 'SHARE LIVE',
                height: AppSpacing.rideControl,
                onPressed: () => shareLiveNow(context, ref),
              )
            else ...[
              PrimaryButton(
                label: 'Send link',
                onPressed: () => sendLink(context, link),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: SecondaryButton(
                      label: 'Copy link',
                      onPressed: () => copyLink(context, link),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: SecondaryButton(
                      label: 'Open it',
                      onPressed: () => launchUrl(
                        Uri.parse(link.url),
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await controller.stop();
                  if (!context.mounted) return;
                  if (!ref.read(shareControllerProvider).stopping) {
                    messenger.showSnackBar(
                      const SnackBar(content: Text('Sharing has stopped')),
                    );
                  }
                },
                child: const Text(
                  'Stop sharing',
                  style: TextStyle(color: AppColors.danger),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.section),
            if (link == null) ...[
              const SectionHeader(title: 'The link works'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final l in ShareLength.values)
                    ChoiceChip(
                      label: Text(l.label),
                      selected: l == options.length,
                      onSelected: (_) => change(options.copyWith(length: l)),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxxl),
            ],
            const SectionHeader(title: 'What people see'),
            SwitchListTile(
              value: options.showName,
              onChanged: (v) => change(options.copyWith(showName: v)),
              title: const Text('Your first name'),
            ),
            const Divider(),
            SwitchListTile(
              value: options.showRoute,
              onChanged: (v) => change(options.copyWith(showRoute: v)),
              title: const Text('The route so far'),
              subtitle: const Text('Off: only where you are now'),
            ),
            const Divider(),
            SwitchListTile(
              value: options.showNumbers,
              onChanged: (v) => change(options.copyWith(showNumbers: v)),
              title: const Text('Speed, distance and time'),
            ),
            const Divider(),
            SwitchListTile(
              value: options.showArrival,
              onChanged: (v) => change(options.copyWith(showArrival: v)),
              title: const Text('Arrival time and phone battery'),
              subtitle: const Text(
                'The arrival time shows while you follow a journey. Where you are going is never shown.',
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            InfoRow(
              icon: Icons.lock_outline_rounded,
              text: zoneM == 0
                  ? 'Your hidden zone is off, so people see exactly where you start and finish. Turn it on in Settings, Privacy.'
                  : 'The first $zoneM m are never shown. The last $zoneM m disappear when you finish the ride; until then, people can see you arrive.',
            ),
          ],
        ],
      ),
    );
  }
}

/// Whether people can see the rider right now, in one sentence.
class _Status extends ConsumerWidget {
  const _Status({required this.link});
  final LiveShare link;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phase = ref.watch(rideRecorderProvider.select((r) => r.phase));
    final offline = ref.watch(networkStatusProvider).value?.online == false;
    final live = link.synced && !offline && phase == RecorderPhase.recording;
    final until = link.options.length == ShareLength.ride
        ? 'The link stops when the ride ends.'
        : 'The link works until ${Fmt.time(link.expiresAt)}.';
    final now = offline
        ? 'Your phone is offline. People see your ride again when it reconnects.'
        : !link.synced
        ? 'You can send the link now. It opens in a moment.'
        : switch (phase) {
            RecorderPhase.idle =>
              'The link is on. It goes live when you start riding.',
            RecorderPhase.paused => 'Your ride is paused, and people see that.',
            RecorderPhase.recording =>
              'Anyone with the link can see where you are.',
          };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: SlashMark(color: live ? AppColors.flame : AppColors.textMuted),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            '$now $until',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      ],
    );
  }
}
