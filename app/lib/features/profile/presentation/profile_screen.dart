import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/avatar.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/metrics.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status.dart';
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
        title: const Text('Profile'),
        centerTitle: false,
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
                icon: Icons.person_off_outlined,
                title: 'Signed out',
                message: 'Sign in to see your profile.',
              )
            : ListView(
                padding: const EdgeInsets.all(AppSpacing.page),
                children: [
                  Center(
                    child: RiderAvatar(
                      name: p.displayName,
                      size: 88,
                      ringColor: AppColors.flame,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    p.displayName,
                    style: t.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  if (email != null)
                    Text(
                      email,
                      style: t.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (p.experience != null)
                        StatusPill(
                          label: p.experience!.label,
                          color: AppColors.flame,
                          dense: true,
                        ),
                      if (p.bikeType != null)
                        StatusPill(
                          label: '${p.bikeType!.label} bike',
                          color: AppColors.textSecondary,
                          dense: true,
                        ),
                      StatusPill(
                        label: p.discoveryEnabled ? 'Discoverable' : 'Hidden',
                        color: p.discoveryEnabled
                            ? AppColors.success
                            : AppColors.textMuted,
                        icon: p.discoveryEnabled
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        dense: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  RepsiCard(
                    child: MetricRow(
                      children: [
                        MetricTile(
                          label: 'Total',
                          value: totalKm.toStringAsFixed(0),
                          unit: 'km',
                          size: MetricSize.small,
                        ),
                        MetricTile(
                          label: 'Rides',
                          value: '${rides.length}',
                          size: MetricSize.small,
                        ),
                        MetricTile(
                          label: 'Climbed',
                          value: climb.toStringAsFixed(0),
                          unit: 'm',
                          size: MetricSize.small,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  SettingsGroup(
                    children: [
                      SettingsTile(
                        icon: Icons.edit_outlined,
                        title: 'Edit profile',
                        onTap: () => _edit(context, p),
                      ),
                      SettingsTile(
                        icon: Icons.insights_rounded,
                        title: 'Analytics',
                        onTap: () => context.push(Routes.analytics),
                      ),
                      SettingsTile(
                        icon: Icons.health_and_safety_outlined,
                        title: 'Safety centre',
                        onTap: () => context.push(Routes.safety),
                      ),
                      SettingsTile(
                        icon: Icons.lock_outline_rounded,
                        title: 'Privacy',
                        onTap: () => context.push(Routes.privacy),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  SettingsGroup(
                    children: [
                      SettingsTile(
                        icon: Icons.settings_outlined,
                        title: 'Settings',
                        onTap: () => context.push(Routes.settings),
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
              Text('Edit profile', style: t.titleLarge),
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
              Text('EXPERIENCE', style: AppTypography.overline),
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
              Text('BIKE', style: AppTypography.overline),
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
