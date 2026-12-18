import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/di/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';

enum ShareExpiry {
  rideEnd('When ride ends'),
  oneHour('1 hour'),
  fourHours('4 hours'),
  oneDay('24 hours');

  const ShareExpiry(this.label);
  final String label;
}

/// Live link sharing. The link is created by the `share-create` Edge Function
/// in Stage 6; until then dev builds show a preview link.
class LiveSharingScreen extends ConsumerStatefulWidget {
  const LiveSharingScreen({super.key});

  @override
  ConsumerState<LiveSharingScreen> createState() => _LiveSharingScreenState();
}

class _LiveSharingScreenState extends ConsumerState<LiveSharingScreen> {
  ShareExpiry _expiry = ShareExpiry.rideEnd;
  bool _active = false;
  bool _showSpeed = true;

  String get _link => 'https://track.repsi.app/s/preview-7KQ2';

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ready = ref.watch(previewDataProvider);
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          0,
          AppSpacing.page,
          AppSpacing.page,
        ),
        children: [
          Text(_active ? 'SHARING LIVE' : 'SHARE LIVE', style: t.displayLarge),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Anyone with the link can follow your ride in a browser. They don\'t need the app or an account.',
            style: t.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.xl),
          InfoRow(
            icon: Icons.schedule_rounded,
            color: AppColors.text,
            text: ready ? 'Sample link, shown in development builds only.' : 'Live links aren\'t ready yet. They arrive in a coming update.',
          ),
          const SizedBox(height: AppSpacing.xxl),
          if (_active) ...[
            ColoredBox(
              color: AppColors.surfaceRaised,
              child: Row(
                children: [
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Text(
                      _link,
                      style: t.titleSmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Copy link',
                    icon: const Icon(Icons.copy_rounded),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: _link));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Link copied')),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            PrimaryButton(
              label: 'Send link',
              onPressed: () => SharePlus.instance.share(
                ShareParams(text: 'Follow my ride live on REPSI TRACK: $_link'),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SecondaryButton(
              label: 'Stop sharing',
              onPressed: () => setState(() => _active = false),
            ),
            const SizedBox(height: AppSpacing.xl),
          ],
          const SectionHeader(title: 'Link expires'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in ShareExpiry.values)
                ChoiceChip(
                  label: Text(e.label),
                  selected: e == _expiry,
                  onSelected: _active
                      ? null
                      : (_) => setState(() => _expiry = e),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          SwitchListTile(
            value: _showSpeed,
            onChanged: (v) => setState(() => _showSpeed = v),
            title: const Text('Show speed and distance'),
          ),
          const Divider(),
          const SizedBox(height: AppSpacing.lg),
          const InfoRow(
            icon: Icons.lock_outline_rounded,
            text: 'The first and last 300 m or so of your ride are never shown, so your home stays private.',
          ),
          if (!_active) ...[
            const SizedBox(height: AppSpacing.xxl),
            PrimaryButton(
              label: 'Create live link',
              onPressed: ready ? () => setState(() => _active = true) : null,
            ),
          ],
        ],
      ),
    );
  }
}
