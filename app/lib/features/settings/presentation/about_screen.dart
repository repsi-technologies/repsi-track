import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/env.dart';
import '../../../core/config/links.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/open_link.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/repsi_logo.dart';
import '../../updates/application/update_providers.dart';
import '../../updates/presentation/update_banner.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: RepsiLogo(height: 36),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            Env.isDev
                ? 'Version ${Env.appVersion} (${Env.flavor.name})'
                : 'Version ${Env.appVersion}',
            style: t.bodySmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'REPSI TRACK records your rides even without signal, shares them live with people you trust, and helps you find riders heading the same way. Built for riders in India first.',
            style: t.bodyLarge,
          ),
          const SizedBox(height: AppSpacing.xxl),
          // Google Play updates its own copy.
          if (Env.distribution != 'play') ...[
            const SettingsGroup(children: [_UpdateTile()]),
            const SizedBox(height: AppSpacing.xl),
          ],
          SettingsGroup(
            children: [
              SettingsTile(
                icon: Icons.description_outlined,
                title: 'Terms of service',
                onTap: () => openLink(context, Links.terms),
              ),
              SettingsTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy policy',
                onTap: () => openLink(context, Links.privacy),
              ),
              SettingsTile(
                icon: Icons.mail_outline_rounded,
                title: 'Contact support',
                subtitle: Links.support,
                onTap: () => openLink(context, 'mailto:${Links.support}'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          SettingsGroup(
            children: [
              SettingsTile(
                icon: Icons.code_rounded,
                title: 'Open-source licences',
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'REPSI TRACK',
                  applicationVersion: Env.appVersion,
                ),
              ),
              SettingsTile(
                icon: Icons.map_outlined,
                title: 'Map data',
                subtitle: 'OpenFreeMap © OpenMapTiles, data from OpenStreetMap. Tap to report a map mistake.',
                onTap: _reportMap,
              ),
              const SettingsTile(
                icon: Icons.photo_outlined,
                title: 'Photos',
                subtitle: RidePhotos.credits,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// OpenStreetMap's own page for fixing mistakes on the map.
void _reportMap() => launchUrl(
  Uri.parse('https://www.openstreetmap.org/fixthemap'),
  mode: LaunchMode.externalApplication,
);

class _UpdateTile extends ConsumerWidget {
  const _UpdateTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(appUpdateProvider);
    final u = st.value;
    return SettingsTile(
      icon: Icons.system_update_alt_rounded,
      title: u == null ? 'Check for updates' : 'Update to ${u.version}',
      subtitle: st.isLoading
          ? 'Checking…'
          : u != null
          ? (u.reload
                ? 'A new version is live. Tap to reload.'
                : 'Tap to download and install')
          : Env.appVersion == 'dev'
          ? 'Off in development builds'
          : "You're on the latest version",
      onTap: () =>
          u != null ? installUpdate(u) : ref.invalidate(appUpdateProvider),
    );
  }
}
