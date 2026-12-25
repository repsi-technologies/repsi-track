import 'dart:convert';

import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/emergency_contact.dart';

final _log = Logger('contacts');

/// The signed-in rider's emergency contacts on this phone, so SOS knows them
/// without internet. Cleared on sign-out.
class ContactsCache {
  static const _key = 'emergency_contacts';

  Future<List<EmergencyContact>?> read(String userId) async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      if (saved == null) return null;
      final m = jsonDecode(saved) as Map<String, dynamic>;
      if (m['user'] != userId) return null;
      return [
        for (final c in m['contacts'] as List<dynamic>)
          EmergencyContact.fromRow(c as Map<String, dynamic>),
      ];
    } catch (e) {
      _log.info('contacts not read: $e');
      return null;
    }
  }

  Future<void> write(String userId, List<EmergencyContact> list) async {
    try {
      await (await SharedPreferences.getInstance()).setString(
        _key,
        jsonEncode({
          'user': userId,
          'contacts': [for (final c in list) c.toRow()],
        }),
      );
    } catch (e) {
      _log.info('contacts not kept: $e');
    }
  }

  Future<void> clear() async {
    try {
      await (await SharedPreferences.getInstance()).remove(_key);
    } catch (e) {
      _log.info('contacts not cleared: $e');
    }
  }
}
