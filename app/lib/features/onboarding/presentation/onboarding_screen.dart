import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/repsi_logo.dart';
import '../../profile/application/profile_providers.dart';
import '../../profile/domain/profile.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();
  int _index = 0;
  Experience? _experience;
  BikeType? _bike;
  bool _saving = false;

  static const _intro = [
    (
      Icons.route_rounded,
      RidePhotos.golden,
      'Every ride, recorded',
      'Distance, speed, climbing and your route — even when the network drops. Points are saved on your phone first and sync later.',
    ),
    (
      Icons.groups_2_rounded,
      RidePhotos.group,
      'Ride together',
      'Riders heading the same way can form a group. You choose whether you\'re discoverable, and nobody sees your exact location until you join.',
    ),
    (
      Icons.share_location_rounded,
      RidePhotos.cliff,
      'Share your ride live',
      'Send a link to family. They follow you in a browser, no app needed. Links expire and you can stop sharing any time.',
    ),
  ];

  int get _pageCount => _intro.length + 1;
  bool get _onProfilePage => _index == _intro.length;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    if (!_onProfilePage) {
      await _pages.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(myProfileProvider.notifier)
          .save(experience: _experience, bikeType: _bike, markOnboarded: true);
      if (mounted) context.go(Routes.permissions);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Couldn\'t save your profile. Check your connection and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xxl,
                AppSpacing.lg,
                AppSpacing.sm,
                0,
              ),
              child: Row(
                children: [
                  const RepsiLogo(height: 24),
                  const Spacer(),
                  if (!_onProfilePage)
                    TextButton(
                      onPressed: () => _pages.animateToPage(
                        _intro.length,
                        duration: const Duration(milliseconds: 420),
                        curve: Curves.easeOutCubic,
                      ),
                      child: const Text('Skip'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _index = i),
                children: [
                  for (final p in _intro)
                    _IntroPage(
                      icon: p.$1,
                      photo: p.$2,
                      title: p.$3,
                      body: p.$4,
                    ),
                  _ProfilePage(
                    experience: _experience,
                    bike: _bike,
                    onExperience: (e) => setState(() => _experience = e),
                    onBike: (b) => setState(() => _bike = b),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.xxl),
              child: Column(
                children: [
                  _Dots(count: _pageCount, index: _index),
                  const SizedBox(height: AppSpacing.xl),
                  PrimaryButton(
                    label: _onProfilePage ? 'Continue' : 'Next',
                    icon: Icons.arrow_forward_rounded,
                    loading: _saving,
                    onPressed: _next,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IntroPage extends StatelessWidget {
  const _IntroPage({
    required this.icon,
    required this.photo,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String photo;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, c) {
        // Photo shrinks on short screens so text never overflows.
        final photoH = (c.maxHeight * 0.48).clamp(0.0, 320.0);
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (photoH >= 110) ...[
                  PhotoBadge(asset: photo, icon: icon, height: photoH - 22),
                  const SizedBox(height: AppSpacing.xxl),
                ],
                Text(title, style: t.displaySmall),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  body,
                  style: t.bodyLarge?.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ProfilePage extends StatelessWidget {
  const _ProfilePage({
    required this.experience,
    required this.bike,
    required this.onExperience,
    required this.onBike,
  });
  final Experience? experience;
  final BikeType? bike;
  final ValueChanged<Experience> onExperience;
  final ValueChanged<BikeType> onBike;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xxl,
        vertical: AppSpacing.xl,
      ),
      children: [
        Text('About your riding', style: t.headlineMedium),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Helps us suggest groups at your pace. You can change this later.',
          style: t.bodyMedium,
        ),
        const SizedBox(height: AppSpacing.xxl),
        Text('EXPERIENCE', style: AppTypography.overline),
        const SizedBox(height: AppSpacing.sm),
        for (final e in Experience.values) ...[
          _ChoiceCard(
            selected: e == experience,
            title: e.label,
            subtitle: e.description,
            onTap: () => onExperience(e),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text('BIKE', style: AppTypography.overline),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final b in BikeType.values)
              ChoiceChip(
                label: Text(b.label),
                selected: b == bike,
                onSelected: (_) => onBike(b),
                labelStyle: TextStyle(
                  color: b == bike
                      ? AppColors.flameBright
                      : AppColors.textSecondary,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: selected ? AppColors.flameSoft : AppColors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
        border: Border.all(
          color: selected ? AppColors.flame : AppColors.border,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? AppColors.flame : AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});
  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < count; i++)
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: i == index ? 22 : 7,
          height: 7,
          decoration: BoxDecoration(
            color: i == index ? AppColors.flame : AppColors.surfaceHigh,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
    ],
  );
}
