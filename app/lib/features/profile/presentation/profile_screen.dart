import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/metrics.dart';
import '../../../core/widgets/states.dart';
import '../../auth/application/auth_providers.dart';
import '../../rides/application/rides_providers.dart';
import '../application/profile_providers.dart';
import '../domain/profile.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final profile = ref.watch(myProfileProvider);
    final email = ref.watch(authRepositoryProvider)?.currentEmail;
    final rides = ref.watch(rideHistoryProvider).value ?? const [];
    final totalKm = rides.fold<double>(0, (a, r) => a + r.distanceM) / 1000;
    final climb = rides.fold<double>(0, (a, r) => a + r.elevationGainM);

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Settings',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(Routes.settings),
          ),
        ],
      ),
      body: profile.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorState(
          message: 'Couldn\'t load your profile',
          onRetry: () => ref.invalidate(myProfileProvider),
        ),
        data: (p) => p == null
            ? const EmptyState(
                title: 'Signed out',
                message: 'Sign in to see your profile.',
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.page,
                  0,
                  AppSpacing.page,
                  AppSpacing.section,
                ),
                children: [
                  Text(
                    p.displayName.toUpperCase(),
                    semanticsLabel: p.displayName,
                    style: t.displayLarge,
                  ),
                  if (email != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(email, style: t.bodyMedium),
                  ],
                  const SizedBox(height: AppSpacing.xxxl),
                  MetricRow(
                    children: [
                      MetricTile(
                        label: 'Ridden',
                        value: totalKm.toStringAsFixed(0),
                        unit: 'km',
                      ),
                      MetricTile(label: 'Rides', value: '${rides.length}'),
                      MetricTile(
                        label: 'Climbed',
                        value: climb.toStringAsFixed(0),
                        unit: 'm',
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.section),
                  DividedColumn(
                    children: [
                      SettingsTile(
                        icon: Icons.person_outline_rounded,
                        title: 'Edit profile',
                        subtitle: [
                          if (p.experience != null) p.experience!.label,
                          if (p.bikeType != null) '${p.bikeType!.label} bike',
                        ].join(', ').nullIfEmpty,
                        onTap: () => _edit(context, p),
                      ),
                      SettingsTile(
                        icon: Icons.bar_chart_rounded,
                        title: 'All stats',
                        onTap: () => context.push(Routes.analytics),
                      ),
                      SettingsTile(
                        icon: Icons.lock_outline_rounded,
                        title: 'Privacy',
                        subtitle: p.discoveryEnabled
                            ? 'Nearby riders can find you'
                            : 'Hidden from nearby riders',
                        onTap: () => context.push(Routes.privacy),
                      ),
                      SettingsTile(
                        icon: Icons.health_and_safety_outlined,
                        title: 'Safety centre',
                        onTap: () => context.push(Routes.safety),
                      ),
                      SettingsTile(
                        icon: Icons.info_outline_rounded,
                        title: 'About REPSI',
                        onTap: () => context.push(Routes.about),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, Profile p) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => _EditProfileSheet(profile: p),
      );
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}

class _EditProfileSheet extends ConsumerStatefulWidget {
  const _EditProfileSheet({required this.profile});
  final Profile profile;

  @override
  ConsumerState<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends ConsumerState<_EditProfileSheet> {
  late final _name = TextEditingController(text: widget.profile.displayName);
  late final _weight = TextEditingController(
    text: widget.profile.weightKg?.toStringAsFixed(0) ?? '',
  );
  late Experience? _exp = widget.profile.experience;
  late BikeType? _bike = widget.profile.bikeType;
  final _form = GlobalKey<FormState>();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _weight.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final w = double.tryParse(_weight.text.trim());
      await ref
          .read(myProfileProvider.notifier)
          .save(
            displayName: _name.text,
            experience: _exp,
            bikeType: _bike,
            weightKg: w,
            clearWeight: _weight.text.trim().isEmpty,
          );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn\'t save. Check your connection.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xxl,
        0,
        AppSpacing.xxl,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xxl,
      ),
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Edit profile', style: t.headlineMedium),
              const SizedBox(height: AppSpacing.lg),
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Display name'),
                validator: (v) {
                  final s = v?.trim() ?? '';
                  return s.length < 2 || s.length > 40
                      ? '2–40 characters'
                      : null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _weight,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Weight (optional)',
                  suffixText: 'kg',
                  helperText: 'Used only to estimate calories',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  final w = double.tryParse(v.trim());
                  return w == null || w < 20 || w > 300
                      ? 'Enter 20–300 kg'
                      : null;
                },
              ),
              const SizedBox(height: AppSpacing.lg),
              const Text('Experience', style: AppTypography.label),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in Experience.values)
                    ChoiceChip(
                      label: Text(e.label),
                      selected: e == _exp,
                      onSelected: (_) => setState(() => _exp = e),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              const Text('Bike', style: AppTypography.label),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final b in BikeType.values)
                    ChoiceChip(
                      label: Text(b.label),
                      selected: b == _bike,
                      onSelected: (_) => setState(() => _bike = b),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              PrimaryButton(label: 'Save', loading: _busy, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
