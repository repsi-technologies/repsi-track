import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../tracking/application/location_access_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/cards.dart';
import '../../auth/application/auth_providers.dart';
import '../../tracking/application/tracking_providers.dart';
import '../../../core/di/providers.dart';

enum Units { metric, imperial }

class _SettingsState {
  const _SettingsState({
    this.units = Units.metric,
    this.voiceCues = false,
    this.autoPause = true,
    this.highAccuracy = true,
  });
  final Units units;
  final bool voiceCues;
  final bool autoPause;
  final bool highAccuracy;
  _SettingsState copyWith({
    Units? units,
    bool? voiceCues,
    bool? autoPause,
    bool? highAccuracy,
  }) => _SettingsState(
    units: units ?? this.units,
    voiceCues: voiceCues ?? this.voiceCues,
    autoPause: autoPause ?? this.autoPause,
    highAccuracy: highAccuracy ?? this.highAccuracy,
  );
}

/// Local UI preferences. Persisted with the ride engine (Stage 4).
class _SettingsNotifier extends Notifier<_SettingsState> {
  @override
  _SettingsState build() => const _SettingsState();
  void update(_SettingsState s) => state = s;
}

final _settingsProvider = NotifierProvider<_SettingsNotifier, _SettingsState>(
  _SettingsNotifier.new,
);

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(_settingsProvider);
    final set = ref.read(_settingsProvider.notifier).update;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          SettingsGroup(
            title: 'Ride',
            children: [
              SettingsTile(
                icon: Icons.straighten_rounded,
                title: 'Units',
                trailing: SegmentedButton<Units>(
                  segments: const [
                    ButtonSegment(value: Units.metric, label: Text('km')),
                    ButtonSegment(value: Units.imperial, label: Text('mi')),
                  ],
                  selected: {s.units},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => set(s.copyWith(units: v.first)),
                ),
              ),
              SettingsTile(
                icon: Icons.pause_circle_outline_rounded,
                title: 'Auto-pause',
                subtitle: 'Pause the timer when you stop',
                trailing: Switch(
                  value: s.autoPause,
                  onChanged: (v) => set(s.copyWith(autoPause: v)),
                ),
              ),
              SettingsTile(
                icon: Icons.record_voice_over_outlined,
                title: 'Voice cues',
                subtitle: 'Distance and speed every km',
                trailing: Switch(
                  value: s.voiceCues,
                  onChanged: (v) => set(s.copyWith(voiceCues: v)),
                ),
              ),
              SettingsTile(
                icon: Icons.gps_fixed_rounded,
                title: 'High-accuracy GPS',
                subtitle: 'Best route detail, uses more battery',
                trailing: Switch(
                  value: s.highAccuracy,
                  onChanged: (v) => set(s.copyWith(highAccuracy: v)),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          SettingsGroup(
            title: 'Privacy & safety',
            children: [
              SettingsTile(
                icon: Icons.lock_outline_rounded,
                title: 'Privacy',
                subtitle: 'Discovery, hidden zones',
                onTap: () => context.push(Routes.privacy),
              ),
              SettingsTile(
                icon: Icons.health_and_safety_outlined,
                title: 'Emergency contacts',
                onTap: () => context.push(Routes.safety),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          SettingsGroup(
            title: 'Device',
            children: [
              SettingsTile(
                icon: Icons.app_settings_alt_outlined,
                title: 'App permissions',
                subtitle: kIsWeb
                    ? 'Location is set in your browser for this site'
                    : 'Location, notifications, battery',
                onTap: () async {
                  final opened = await ref
                      .read(locationAccessServiceProvider)
                      .openSettings();
                  if (!opened && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Click the icon left of the address bar → Site settings to change location access.',
                        ),
                      ),
                    );
                  }
                },
              ),
              SettingsTile(
                icon: Icons.wifi_rounded,
                title: 'Connection & sync',
                onTap: () => context.push(Routes.network),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          SettingsGroup(
            title: 'Account',
            children: [
              SettingsTile(
                icon: Icons.info_outline_rounded,
                title: 'About REPSI',
                onTap: () => context.push(Routes.about),
              ),
              SettingsTile(
                icon: Icons.logout_rounded,
                title: 'Sign out',
                danger: true,
                onTap: () async {
                  if (ref.read(rideRecorderProvider).active) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Finish or discard your ride first.'),
                      ),
                    );
                    return;
                  }
                  final pending =
                      ref.read(pendingPointCountProvider).value ?? 0;
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Sign out?'),
                      content: Text(
                        pending == 0
                            ? 'Your rides are uploaded.'
                            : '$pending ride points haven\'t uploaded yet. They stay on this phone and upload after you sign back in with this account.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text(
                            'Sign out',
                            style: TextStyle(color: AppColors.danger),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await ref.read(authRepositoryProvider)?.signOut();
                    if (context.mounted) context.go(Routes.login);
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
