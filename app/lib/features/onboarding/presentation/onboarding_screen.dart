import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/photos.dart';
import '../../../core/widgets/readable_width.dart';
import '../../../core/widgets/repsi_logo.dart';
import '../../../core/widgets/slash.dart';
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
      RidePhotos.golden,
      'Every ride counts',
      'Distance, speed, climbing and your route. Points are saved on your phone first, so a dead zone never costs you a ride.',
    ),
    (
      RidePhotos.group,
      'Better together',
      'Ride with people heading your way. You choose whether you can be found, and nobody sees exactly where you are until you join them.',
    ),
    (
      RidePhotos.cliff,
      'Home can follow',
      'Send a link and family can follow you in a browser, without an app. Stop sharing whenever you like.',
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
      body: Stack(
        children: [
          PageView(
            controller: _pages,
            onPageChanged: (i) => setState(() => _index = i),
            children: [
              for (final p in _intro)
                _IntroPage(photo: p.$1, title: p.$2, body: p.$3),
              _ProfilePage(
                experience: _experience,
                bike: _bike,
                onExperience: (e) => setState(() => _experience = e),
                onBike: (b) => setState(() => _bike = b),
              ),
            ],
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.page,
                vertical: AppSpacing.md,
              ),
              child: Column(
                children: [
                  SizedBox(
                    height: AppSpacing.minTouchTarget,
                    child: Row(
                      children: [
                        const RepsiLogo(height: 22),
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
                  const Spacer(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _Steps(count: _pageCount, index: _index),
                      const SizedBox(width: AppSpacing.xxl),
                      Flexible(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 360),
                          child: PrimaryButton(
                            label: _onProfilePage ? 'Continue' : 'Next',
                            loading: _saving,
                            onPressed: _next,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Space the logo row and the button row take over each page.
const _topBar = 72.0;
const _bottomBar = 96.0;

class _IntroPage extends StatelessWidget {
  const _IntroPage({
    required this.photo,
    required this.title,
    required this.body,
  });
  final String photo;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        PhotoBackdrop(asset: photo, fadeStart: 0.35),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              _topBar,
              AppSpacing.page,
              _bottomBar,
            ),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                  reverse: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title.toUpperCase(),
                        semanticsLabel: title,
                        style: t.displayLarge,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Text(body, style: t.bodyLarge),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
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
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: _topBar, bottom: _bottomBar),
        child: ReadableWidth(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            children: [
              Text('How you ride', style: t.displaySmall),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Helps us suggest groups at your pace. You can change this later.',
                style: t.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.xxxl),
              const SectionHeader(title: 'Experience'),
              DividedColumn(
                children: [
                  for (final e in Experience.values)
                    _Choice(
                      selected: e == experience,
                      title: e.label,
                      subtitle: e.description,
                      onTap: () => onExperience(e),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xxl),
              const SectionHeader(title: 'Bike'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final b in BikeType.values)
                    ChoiceChip(
                      label: Text(b.label),
                      selected: b == bike,
                      onSelected: (_) => onBike(b),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
          ),
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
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
  Widget build(BuildContext context) => ListTile(
    selected: selected,
    selectedColor: AppColors.text,
    onTap: onTap,
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: Icon(
      selected ? Icons.check_circle_rounded : Icons.circle_outlined,
      color: selected ? AppColors.text : AppColors.borderStrong,
    ),
  );
}

/// Where you are in the introduction: one slash per page.
class _Steps extends StatelessWidget {
  const _Steps({required this.count, required this.index});
  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Step ${index + 1} of $count',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          SlashMark(
            height: 12,
            color: i == index ? AppColors.flame : AppColors.borderStrong,
          ),
      ],
    ),
  );
}
