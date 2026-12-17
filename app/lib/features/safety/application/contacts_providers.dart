import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../auth/application/auth_providers.dart';
import '../data/contacts_repository.dart';
import '../domain/emergency_contact.dart';

final contactsRepositoryProvider = Provider<ContactsRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  return client == null ? null : ContactsRepository(client);
});

class ContactsNotifier extends AsyncNotifier<List<EmergencyContact>> {
  @override
  Future<List<EmergencyContact>> build() async {
    if (!ref.watch(isSignedInProvider)) return const [];
    final repo = ref.watch(contactsRepositoryProvider);
    return repo == null ? const [] : repo.list();
  }

  Future<void> add(String name, String phoneE164) async {
    await ref
        .read(contactsRepositoryProvider)
        ?.add(name: name, phoneE164: phoneE164);
    ref.invalidateSelf();
    await future;
  }

  Future<void> remove(String id) async {
    await ref.read(contactsRepositoryProvider)?.remove(id);
    ref.invalidateSelf();
    await future;
  }
}

final contactsProvider =
    AsyncNotifierProvider<ContactsNotifier, List<EmergencyContact>>(
      ContactsNotifier.new,
    );
