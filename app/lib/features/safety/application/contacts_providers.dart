import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';

import '../../../core/di/providers.dart';
import '../../auth/application/auth_providers.dart';
import '../data/contacts_cache.dart';
import '../data/contacts_repository.dart';
import '../domain/emergency_contact.dart';

final _log = Logger('contacts');

final contactsRepositoryProvider = Provider<ContactsRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null ? null : ContactsRepository(client);
});

final contactsCacheProvider = Provider<ContactsCache>((ref) => ContactsCache());

/// The phone's copy first, so SOS works offline and at once; the server's
/// list replaces it as soon as it arrives.
class ContactsNotifier extends AsyncNotifier<List<EmergencyContact>> {
  @override
  Future<List<EmergencyContact>> build() async {
    final user = ref.watch(currentUserIdProvider);
    if (!ref.watch(isSignedInProvider) || user == null) return const [];
    if (ref.watch(contactsRepositoryProvider) == null) return const [];
    final kept = await ref.watch(contactsCacheProvider).read(user);
    if (kept == null) return _fetch(user);
    unawaited(_refresh(user));
    return kept;
  }

  Future<List<EmergencyContact>> _fetch(String user) async {
    final list = await ref.read(contactsRepositoryProvider)!.list();
    if (ref.mounted) await ref.read(contactsCacheProvider).write(user, list);
    return list;
  }

  Future<void> _refresh(String user) async {
    try {
      final list = await _fetch(user);
      if (ref.mounted && ref.read(currentUserIdProvider) == user) {
        state = AsyncData(list);
      }
    } catch (e) {
      _log.info('contacts stay as they were: $e');
    }
  }

  Future<void> add(String name, String phoneE164) async {
    await ref
        .read(contactsRepositoryProvider)
        ?.add(name: name, phoneE164: phoneE164);
    await _reload();
  }

  Future<void> remove(String id) async {
    await ref.read(contactsRepositoryProvider)?.remove(id);
    await _reload();
  }

  Future<void> _reload() async {
    final user = ref.read(currentUserIdProvider);
    if (user == null || ref.read(contactsRepositoryProvider) == null) return;
    state = AsyncData(await _fetch(user));
  }
}

final contactsProvider =
    AsyncNotifierProvider<ContactsNotifier, List<EmergencyContact>>(
      ContactsNotifier.new,
    );
