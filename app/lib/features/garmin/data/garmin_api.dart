import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// Where the Garmin link stands.
class GarminStatus {
  const GarminStatus({
    required this.available,
    this.connected = false,
    this.connectedAt,
  });

  /// REPSI has Garmin's approval and keys, and the server switched it on.
  /// False until then: the app says "coming soon" and never pretends.
  final bool available;
  final bool connected;
  final DateTime? connectedAt;

  static const unavailable = GarminStatus(available: false);
}

/// A finished activity Garmin sent to our server, waiting to be imported.
class GarminInboxItem {
  const GarminInboxItem({
    required this.id,
    required this.filePath,
    this.startTime,
    this.name,
  });
  final String id;
  final String filePath;
  final DateTime? startTime;
  final String? name;
}

/// The `garmin` Edge Function and its tables (ADR-028). Garmin's Activity
/// API pushes finished activities after an approved app's OAuth; nothing
/// here is live tracking.
class GarminApi {
  GarminApi(this._client);
  final SupabaseClient _client;

  static const _timeout = Duration(seconds: 20);
  static const bucket = 'garmin-files';

  Future<Map<String, dynamic>> _call(String action) async {
    final res = await _client.functions
        .invoke('garmin', body: {'action': action})
        .timeout(_timeout);
    return res.data as Map<String, dynamic>;
  }

  /// Unavailable when the function isn't deployed or switched off.
  Future<GarminStatus> status() async {
    try {
      final d = await _call('status');
      return GarminStatus(
        available: d['enabled'] == true,
        connected: d['connected'] == true,
        connectedAt: d['connected_at'] == null
            ? null
            : DateTime.parse(d['connected_at'] as String),
      );
    } catch (_) {
      return GarminStatus.unavailable;
    }
  }

  /// Garmin's consent page, to open in the browser.
  Future<Uri> authorizeUrl() async {
    final d = await _call('start');
    return Uri.parse(d['url'] as String);
  }

  Future<void> disconnect() => _call('disconnect');

  Future<List<GarminInboxItem>> inbox() async {
    final rows = await _client
        .from('garmin_inbox')
        .select('id, file_path, start_time, name')
        .eq('status', 'pending')
        .order('start_time')
        .timeout(_timeout);
    return [
      for (final r in rows)
        GarminInboxItem(
          id: r['id'] as String,
          filePath: r['file_path'] as String,
          startTime: r['start_time'] == null
              ? null
              : DateTime.parse(r['start_time'] as String),
          name: r['name'] as String?,
        ),
    ];
  }

  Future<Uint8List> download(GarminInboxItem item) =>
      _client.storage.from(bucket).download(item.filePath).timeout(_timeout);

  Future<void> mark(String id, String status) => _client
      .from('garmin_inbox')
      .update({'status': status})
      .eq('id', id)
      .timeout(_timeout);
}
