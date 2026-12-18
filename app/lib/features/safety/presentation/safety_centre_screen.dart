import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/cards.dart';
import '../../../core/widgets/hold_button.dart';
import '../../../core/widgets/states.dart';
import '../application/contacts_providers.dart';
import '../domain/emergency_contact.dart';

/// Safety centre. Emergency contacts are real (Supabase). The SOS hold
/// button calls 112 (India's single emergency number) via the dialer; SOS
/// alerts to contacts arrive in Stage 7.
class SafetyCentreScreen extends ConsumerWidget {
  const SafetyCentreScreen({super.key});

  Future<void> _call(String number) =>
      launchUrl(Uri(scheme: 'tel', path: number));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final contacts = ref.watch(contactsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Safety centre')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.page),
        children: [
          const SizedBox(height: AppSpacing.lg),
          HoldToConfirmButton(
            label: 'SOS',
            icon: Icons.call_rounded,
            color: AppColors.danger,
            size: 200,
            holdDuration: const Duration(seconds: 2),
            caption: 'Hold for 2 seconds to call 112',
            onConfirmed: () {
              HapticFeedback.heavyImpact();
              _call('112');
            },
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Opens your phone\'s dialer with the emergency number. It doesn\'t alert your contacts yet.',
            style: t.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.section),
          SectionHeader(
            title: 'Emergency contacts',
            actionLabel: 'Add',
            onAction: () =>
                _addContact(context, ref, contacts.value?.length ?? 0),
          ),
          contacts.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(AppSpacing.xl),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => ErrorState(
              message: 'Couldn\'t load contacts',
              onRetry: () => ref.invalidate(contactsProvider),
            ),
            data: (list) => list.isEmpty
                ? Text(
                    'Keep up to 5 people here, so you can call them in one tap.',
                    style: t.bodyMedium,
                  )
                : DividedColumn(
                    children: [
                      for (final person in list)
                        ListTile(
                          title: Text(person.name),
                          subtitle: Text(person.phoneE164),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Remove ${person.name}',
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppColors.textMuted,
                                ),
                                onPressed: () => _remove(context, ref, person),
                              ),
                              IconButton(
                                tooltip: 'Call ${person.name}',
                                icon: const Icon(Icons.call_rounded),
                                onPressed: () => _call(person.phoneE164),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: AppSpacing.section),
          SettingsGroup(
            title: 'Quick dial',
            children: [
              SettingsTile(
                icon: Icons.local_police_outlined,
                title: 'Emergency',
                subtitle: '112',
                onTap: () => _call('112'),
              ),
              SettingsTile(
                icon: Icons.local_hospital_outlined,
                title: 'Ambulance',
                subtitle: '108',
                onTap: () => _call('108'),
              ),
              SettingsTile(
                icon: Icons.add_road_rounded,
                title: 'Highway helpline',
                subtitle: '1033',
                onTap: () => _call('1033'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.section),
          const SettingsGroup(
            title: 'Coming later',
            children: [
              ComingLaterTile(
                icon: Icons.car_crash_outlined,
                title: 'Crash detection',
              ),
              ComingLaterTile(
                icon: Icons.timer_outlined,
                title: 'Check-in timer',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    EmergencyContact c,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${c.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Remove',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await ref.read(contactsProvider.notifier).remove(c.id);
  }

  Future<void> _addContact(
    BuildContext context,
    WidgetRef ref,
    int count,
  ) async {
    if (count >= EmergencyContact.maxContacts) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You can have up to 5 emergency contacts.'),
        ),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AddContactSheet(),
    );
  }
}

class _AddContactSheet extends ConsumerStatefulWidget {
  const _AddContactSheet();

  @override
  ConsumerState<_AddContactSheet> createState() => _AddContactSheetState();
}

class _AddContactSheetState extends ConsumerState<_AddContactSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(contactsProvider.notifier)
          .add(_name.text.trim(), toE164(_phone.text)!);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      final msg = e is PostgrestException && e.message.contains('5')
          ? 'You can have up to 5 emergency contacts.'
          : 'Couldn\'t save. Check your connection.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      AppSpacing.xxl,
      0,
      AppSpacing.xxl,
      MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xxl,
    ),
    child: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Add emergency contact',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.lg),
          TextFormField(
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Name',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
            validator: (v) =>
                (v?.trim().length ?? 0) < 1 ? 'Enter a name' : null,
          ),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Phone',
              hintText: '98765 43210',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
            validator: (v) =>
                toE164(v ?? '') == null ? 'Enter a valid phone number' : null,
          ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            label: 'Save contact',
            loading: _busy,
            onPressed: _save,
          ),
        ],
      ),
    ),
  );
}
