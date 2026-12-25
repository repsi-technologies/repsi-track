import 'dart:convert';
import 'dart:typed_data';

import 'package:logging/logging.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'bike_store.dart';

final _log = Logger('bikes');

/// Brings the garage to and from the server's `bikes` table and the private
/// `bike-photos` bucket (ADR-026). RLS lets riders touch their own rows
/// and their own folder only.
class BikeSync {
  BikeSync(this._client, this._store);
  final SupabaseClient _client;
  final BikeStore _store;

  static const bucket = 'bike-photos';
  static const _timeout = Duration(seconds: 30);

  /// Uploads what changed here, then reads the server's list. Throws when
  /// offline; nothing is lost, the next call tries again.
  Future<void> run(String userId) async {
    await push(userId);
    await pull(userId);
  }

  Future<void> push(String userId) async {
    final dirty = await _store.dirty(userId);
    // Defaults last: the server allows one default bike per rider, so the
    // old one must be cleared first.
    dirty.sort((a, b) => (a.isDefault ? 1 : 0).compareTo(b.isDefault ? 1 : 0));
    for (final b in dirty) {
      if (b.deleted) {
        await _client.from('bikes').delete().eq('id', b.id).timeout(_timeout);
        if (b.photoPath != null) {
          await _removePhoto(b.photoPath!);
        }
        await _store.markClean(b.id, b.updatedAt);
        continue;
      }
      String? path = b.photoPath;
      if (b.photoDirty) {
        if (b.photo != null) {
          path = '$userId/${b.id}.jpg';
          await _client.storage
              .from(bucket)
              .uploadBinary(
                path,
                b.photo!,
                fileOptions: const FileOptions(
                  contentType: 'image/jpeg',
                  upsert: true,
                ),
              )
              .timeout(_timeout);
        } else {
          await _removePhoto('$userId/${b.id}.jpg');
          path = null;
        }
      }
      final row = {
        'id': b.id,
        'user_id': userId,
        'type': b.type,
        'brand': b.brand,
        'model': b.model,
        'nickname': b.nickname,
        'photo_path': path,
        'is_default': b.isDefault,
      };
      Future<void> send(Map<String, Object?> row) =>
          _client.from('bikes').upsert(row).timeout(_timeout);
      if (b.serviceJson == null) {
        await send(row);
      } else {
        try {
          await send({...row, 'service': jsonDecode(b.serviceJson!)});
        } on PostgrestException catch (e) {
          // A server from before service reminders: they stay on this phone,
          // and go up once it takes them (BikeStore.merge).
          if (e.code != 'PGRST204') rethrow;
          await send(row);
        }
      }
      await _store.markClean(b.id, b.updatedAt, photoPath: path);
      // Rides uploaded before the bike existed on the server lost the link.
      await _store.requeueRidesOf(b.id);
    }
  }

  Future<void> pull(String userId) async {
    final rows = await _client
        .from('bikes')
        .select()
        .eq('user_id', userId)
        .timeout(_timeout);
    final local = {for (final b in await _store.all(userId)) b.id: b};
    final remote = <RemoteBike>[];
    for (final r in rows) {
      final path = r['photo_path'] as String?;
      final mine = local[r['id']];
      final needPhoto =
          path != null && (mine == null || mine.photoPath != path);
      remote.add(
        RemoteBike.fromRow(r, photo: needPhoto ? await _download(path) : null),
      );
    }
    await _store.merge(userId, remote);
  }

  Future<void> _removePhoto(String path) async {
    try {
      await _client.storage.from(bucket).remove([path]).timeout(_timeout);
    } catch (e) {
      _log.info('photo $path not removed: $e');
    }
  }

  Future<Uint8List?> _download(String path) async {
    try {
      return await _client.storage
          .from(bucket)
          .download(path)
          .timeout(_timeout);
    } catch (e) {
      _log.info('photo $path not downloaded: $e');
      return null;
    }
  }
}
