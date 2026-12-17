import 'package:flutter/material.dart';

import '../../../core/config/env.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/repsi_logo.dart';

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
          const SizedBox(height: AppSpacing.xl),
          const Center(child: RepsiMark(size: 72)),
          const SizedBox(height: AppSpacing.lg),
          const Center(child: RepsiLogo(height: 30)),
          const SizedBox(height: 4),
          Center(
            child: Text(
              'TRACK',
              style: AppTypography.overline.copyWith(
                letterSpacing: 6,
                color: AppColors.flameBright,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(
            child: Text(
              Env.isDev
                  ? 'Version ${Env.appVersion} · ${Env.flavor.name}'
                  : 'Version ${Env.appVersion}',
              style: t.bodySmall,
            ),
          ),
          const SizedBox(height: AppSpacing.xxl),
          Text(
            'REPSI TRACK records your rides reliably — even without signal — shares your live location with people you trust, '
            'and helps you find riders heading the same way. It\'s part of the REPSI family, built for riders in India first.',
            style: t.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xxl),
          const SettingsGroup(
            children: [
              SettingsTile(
                icon: Icons.description_outlined,
                title: 'Terms of service',
              ),
              SettingsTile(
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy policy',
              ),
              SettingsTile(
                icon: Icons.mail_outline_rounded,
                title: 'Contact support',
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
              const SettingsTile(
                icon: Icons.map_outlined,
                title: 'Map data',
                subtitle: '© OpenStreetMap contributors · © CARTO',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxl),
          Center(child: Text('Made for riders. 🔥', style: t.bodySmall)),
        ],
      ),
    );
  }
}
