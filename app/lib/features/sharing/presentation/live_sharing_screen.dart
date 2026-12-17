import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/di/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status.dart';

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

  void _start() {
    if (!ref.read(previewDataProvider)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Live links arrive with live sharing (Stage 6).'),
        ),
      );
      return;
    }
    setState(() => _active = true);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Share live location')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: _active
                    ? const LinearGradient(colors: AppColors.energyGradient)
                    : null,
                color: _active ? null : AppColors.surface,
                border: Border.all(
                  color: _active ? Colors.transparent : AppColors.border,
                ),
                boxShadow: _active
                    ? [
                        BoxShadow(
                          color: AppColors.flame.withValues(alpha: 0.4),
                          blurRadius: 36,
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                Icons.share_location_rounded,
                size: 52,
                color: _active ? Colors.white : AppColors.textMuted,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Center(
            child: _active
                ? const StatusPill(
                    label: 'SHARING LIVE',
                    color: AppColors.flame,
                    icon: Icons.podcasts_rounded,
                  )
                : Text('Not sharing', style: t.titleMedium),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Anyone with the link can follow your ride in a browser — no app or account needed.',
            style: t.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xxl),
          if (_active) ...[
            RepsiCard(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _link,
                      style: t.bodyMedium?.copyWith(
                        color: AppColors.flameBright,
                      ),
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
              icon: Icons.send_rounded,
              onPressed: () => SharePlus.instance.share(
                ShareParams(text: 'Follow my ride live on REPSI TRACK: $_link'),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SecondaryButton(
              label: 'Stop sharing',
              icon: Icons.stop_circle_outlined,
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
          RepsiCard(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              children: [
                SwitchListTile(
                  value: _showSpeed,
                  onChanged: (v) => setState(() => _showSpeed = v),
                  title: const Text('Show speed and distance'),
                ),
                const Divider(indent: 16),
                const ListTile(
                  leading: Icon(
                    Icons.privacy_tip_outlined,
                    color: AppColors.flameBright,
                  ),
                  title: Text('Start and end hidden'),
                  subtitle: Text(
                    'The first and last ~300 m of your ride are never shown, so your home stays private.',
                  ),
                ),
              ],
            ),
          ),
          if (!_active) ...[
            const SizedBox(height: AppSpacing.xxl),
            PrimaryButton(
              label: 'Create live link',
              icon: Icons.link_rounded,
              onPressed: _start,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          const PreviewBanner(
            message: 'Preview — real links are created server-side in Stage 6.',
          ),
        ],
      ),
    );
  }
}
