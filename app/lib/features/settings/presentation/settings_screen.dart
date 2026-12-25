import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/prefs/ride_prefs.dart';
import '../../../core/routing/router.dart';
import '../../tracking/application/location_access_providers.dart';
import '../../tracking/presentation/browser_location_help.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/cards.dart';
import '../../auth/application/auth_providers.dart';
import '../../tracking/application/tracking_providers.dart';
import '../../../core/di/providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(ridePrefsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          SettingsGroup(
            title: 'Riding',
            children: [
              SettingsTile(
                icon: Icons.pedal_bike_rounded,
                title: 'Your bikes',
                subtitle: 'Add bikes, pick the default, km on each',
                onTap: () => context.push(Routes.garage),
              ),
              SettingsTile(
                icon: Icons.watch_outlined,
                title: 'Garmin',
                subtitle: 'Import ride files. Garmin Connect: coming soon',
                onTap: () => context.push(Routes.garmin),
              ),
              SettingsTile(
                icon: Icons.watch_rounded,
                title: 'Samsung Health',
                subtitle: 'Import ride files, heart rate from your watch',
                onTap: () => context.push(Routes.samsung),
              ),
            ],
          ),
          SettingsGroup(
            title: 'Privacy and safety',
            children: [
              SettingsTile(
                icon: Icons.lock_outline_rounded,
                title: 'Privacy',
                subtitle: 'Auto-join, hidden zones, your account',
                onTap: () => context.push(Routes.privacy),
              ),
              SettingsTile(
                icon: Icons.health_and_safety_outlined,
                title: 'Emergency contacts',
                onTap: () => context.push(Routes.safety),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.section),
          SettingsGroup(
            title: 'Riding',
            children: [
              SwitchListTile(
                value: prefs.autoPause,
                onChanged: (v) => ref
                    .read(ridePrefsProvider.notifier)
                    .set(prefs.copyWith(autoPause: v)),
                title: const Text('Auto-pause'),
                subtitle: const Text(
                  'The ride clock stops when you stand still and runs on when you move.',
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.section),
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
                      SnackBar(content: Text(browserLocationHelp())),
                    );
                  }
                },
              ),
              SettingsTile(
                icon: Icons.wifi_rounded,
                title: 'Connection and upload',
                onTap: () => context.push(Routes.network),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.section),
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
                trailing: const SizedBox.shrink(),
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
                            : pending == 1
                            ? '1 ride point hasn\'t uploaded yet. It stays on this phone and uploads after you sign back in with this account.'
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
