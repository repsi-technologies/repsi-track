import 'dart:convert';

import 'package:logging/logging.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/journey.dart';
import 'routes_repository.dart';

final _log = Logger('journeys');

/// The rider's journeys as last seen, for days that start without signal.
/// Cleared on sign-out.
class JourneyCache {
  static const _key = 'journeys';

  Future<List<Journey>?> read(String userId) async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      if (saved == null) return null;
      final m = jsonDecode(saved) as Map<String, dynamic>;
      if (m['user'] != userId) return null;
      return [
        for (final r in m['rows'] as List<dynamic>)
          JourneyRepository.fromRow(r as Map<String, dynamic>),
      ];
    } catch (e) {
      _log.info('journeys not read: $e');
      return null;
    }
  }

  Future<void> write(String userId, List<Journey> list) async {
    try {
      await (await SharedPreferences.getInstance()).setString(
        _key,
        jsonEncode({
          'user': userId,
          'rows': [
            for (final j in list)
              {
                ...JourneyRepository.toRow(j),
                'user_id': j.ownerId,
                'cycling_groups': {'name': j.groupName},
              },
          ],
        }),
      );
    } catch (e) {
      _log.info('journeys not kept: $e');
    }
  }

  Future<void> clear() async {
    try {
      await (await SharedPreferences.getInstance()).remove(_key);
    } catch (e) {
      _log.info('journeys not cleared: $e');
    }
  }
}
