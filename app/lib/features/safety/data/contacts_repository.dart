import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/emergency_contact.dart';

class ContactsRepository {
  ContactsRepository(this._client);
  final SupabaseClient _client;

  Future<List<EmergencyContact>> list() async {
    final rows = await _client
        .from('emergency_contacts')
        .select('id, name, phone_e164')
        .order('created_at');
    return rows.map(EmergencyContact.fromRow).toList();
  }

  /// RLS fills user_id from the JWT; a DB trigger enforces the 5-contact cap.
  Future<void> add({required String name, required String phoneE164}) => _client
      .from('emergency_contacts')
      .insert({'name': name.trim(), 'phone_e164': phoneE164});

  Future<void> remove(String id) =>
      _client.from('emergency_contacts').delete().eq('id', id);
}
