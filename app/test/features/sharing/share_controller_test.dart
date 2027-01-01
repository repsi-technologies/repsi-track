import 'dart:async';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/features/rides/application/network_status.dart';
import 'package:repsi_track/features/sharing/application/share_controller.dart';
import 'package:repsi_track/features/sharing/domain/live_share.dart';
import 'package:repsi_track/features/sync/application/sync_controller.dart';
import 'package:repsi_track/features/sync/domain/sync_models.dart';
import 'package:repsi_track/features/tracking/application/ride_recorder.dart';
import 'package:repsi_track/features/tracking/application/tracking_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../tracking/track_helpers.dart';

/// Server side of ride uploads and live links: like save_share, it refuses a
/// link to a ride it has never seen.
class FakeBackend implements ShareApi, RideSyncApi {
  bool reachable = true;
  final rides = <String, Map<String, Object?>>{};
  final links = <String, LiveShare>{};
  final stopped = <String>[];
  final saves = <LiveShare>[];
  int uploads = 0;

  void _check() {
    if (!reachable) throw TimeoutException('no answer');
  }

  @override
  Future<void> save(LiveShare share, {required int minutes}) async {
    _check();
    if (share.rideId != null && !rides.containsKey(share.rideId)) {
      throw const RideNotUploaded();
    }
    saves.add(share);
    links[share.id] = share;
  }

  @override
  Future<void> stop(String id) async {
    _check();
    links.remove(id);
    stopped.add(id);
  }

  @override
  Future<SyncAck> upload(
    Map<String, Object?> ride,
    List<Map<String, Object?>> points,
  ) async {
    _check();
    uploads++;
    rides[ride['id']! as String] = ride;
    return SyncAck(acked: {for (final p in points) p['id']! as String});
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const online = NetworkStatus(kind: NetworkKind.wifi, internetReachable: true);
  const offline = NetworkStatus(
    kind: NetworkKind.none,
    internetReachable: false,
  );

  late AppDatabase db;
  late FakeBackend server;
  late FakeGps gps;
  late StreamController<NetworkStatus> net;
  late ProviderContainer c;
  var now = DateTime.utc(2026, 12, 18, 6);

  ProviderContainer boot({String? user = 'u1'}) {
    net = StreamController<NetworkStatus>.broadcast();
    addTearDown(net.close);
    final box = c = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        supabaseClientProvider.overrideWithValue(null),
        shareApiProvider.overrideWithValue(server),
        rideSyncApiProvider.overrideWithValue(server),
        currentUserIdProvider.overrideWithValue(user),
        clockProvider.overrideWithValue(() => now),
        networkStatusProvider.overrideWith((ref) => net.stream),
        syncRandomProvider.overrideWithValue(Random(1)),
        locationProviderProvider.overrideWithValue(gps),
        riderWeightProvider.overrideWithValue(null),
      ],
    );
    addTearDown(box.dispose);
    box.listen(syncControllerProvider, (_, _) {});
    box.listen(shareControllerProvider, (_, _) {});
    return box;
  }

  ShareController ctl() => c.read(shareControllerProvider.notifier);
  SharingState state() => c.read(shareControllerProvider);
  RideRecorder recorder() => c.read(rideRecorderProvider.notifier);

  Future<void> until(bool Function() done, String what) async {
    for (var i = 0; i < 200; i++) {
      if (done()) return;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    fail('never happened: $what');
  }

  Future<void> rest() => Future<void>.delayed(const Duration(milliseconds: 60));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    server = FakeBackend();
    gps = FakeGps();
    now = DateTime.utc(2026, 12, 18, 6);
  });
  tearDown(() => db.close());

  test('battery goes along only while a link shows it; then "safe"', () async {
    boot();
    net.add(online);
    await recorder().start();
    final id = c.read(rideRecorderProvider).rideId!;
    await ctl().start(const ShareOptions());
    await until(
      () => server.rides[id]?.containsKey('phone') ?? false,
      'phone status uploaded',
    );
    final phone = server.rides[id]!['phone']! as Map<String, Object?>;
    expect(phone.keys, {'battery', 'charging', 'eta'});

    await ctl().show(const ShareOptions(showArrival: false));
    gps.emit(fixAt(now));
    await recorder().drained;
    await c.read(syncControllerProvider.notifier).syncNow(force: true);
    await until(
      () => !server.rides[id]!.containsKey('phone'),
      'phone status left out',
    );

    await recorder().finish(reachedSafely: true);
    await until(
      () => server.rides[id]!['reached_safely'] == true,
      'reached safely uploaded',
    );
  });

  test('the link is there at once, also without a network', () async {
    boot();
    server.reachable = false;
    net.add(offline);
    await rest();

    final link = await ctl().start(const ShareOptions());
    expect(link.url, startsWith('https://track.repsi.app/live/#'));
    expect(link.token, hasLength(43));
    expect(state().sharing, isTrue);
    expect(state().link!.synced, isFalse);

    // Network back: the server hears about it without the rider doing a thing.
    server.reachable = true;
    net.add(online);
    await until(() => state().link?.synced ?? false, 'link sent');
    expect(server.links.values.single.tokenHash, link.tokenHash);
  });

  test('tapping twice keeps the same link', () async {
    boot();
    final a = await ctl().start(const ShareOptions());
    final b = await ctl().start(const ShareOptions());
    expect(b.token, a.token);
  });

  test('a ride the server has not seen is uploaded first', () async {
    boot();
    await recorder().start();
    await ctl().start(const ShareOptions());
    await until(() => state().link?.synced ?? false, 'link sent');
    final rideId = c.read(rideRecorderProvider).rideId;
    expect(server.rides, contains(rideId));
    expect(server.links.values.single.rideId, rideId);
  });

  test('a link made before the ride follows the ride once it starts', () async {
    boot();
    await ctl().start(const ShareOptions());
    await until(() => state().link?.synced ?? false, 'link sent');
    expect(server.links.values.single.rideId, isNull);

    await recorder().start();
    final rideId = c.read(rideRecorderProvider).rideId;
    await until(
      () => server.links.values.single.rideId == rideId,
      'link follows the ride',
    );
    expect(server.links, hasLength(1), reason: 'same link, not a second one');
  });

  test(
    '"until the ride ends" ends with the ride; a timed link stays',
    () async {
      for (final (length, stays) in [
        (ShareLength.ride, false),
        (ShareLength.oneDay, true),
      ]) {
        boot();
        await recorder().start();
        await ctl().start(ShareOptions(length: length));
        await until(() => state().link?.synced ?? false, 'link sent');
        await recorder().discard();
        await rest();
        expect(state().sharing, stays, reason: length.label);
        c.dispose();
        await db.delete(db.localShares).go();
      }
    },
  );

  test(
    'stopped offline: says so, and stops when the network is back',
    () async {
      boot();
      final link = await ctl().start(const ShareOptions());
      await until(() => state().link?.synced ?? false, 'link sent');

      server.reachable = false;
      net.add(offline);
      await rest();
      await ctl().stop();
      expect(state().sharing, isFalse);
      expect(state().stopping, isTrue);
      expect(server.links, contains(link.id));

      server.reachable = true;
      net.add(online);
      await until(() => !state().stopping, 'link stopped');
      expect(server.stopped, [link.id]);
      expect(await db.select(db.localShares).get(), isEmpty);
    },
  );

  test('a stop asked for offline survives closing the app', () async {
    boot();
    final link = await ctl().start(const ShareOptions());
    await until(() => state().link?.synced ?? false, 'link sent');
    server.reachable = false;
    await ctl().stop();
    c.dispose();

    server.reachable = true;
    boot();
    await until(() => server.stopped.contains(link.id), 'link stopped');
  });

  test('the link survives closing the app, until it runs out', () async {
    boot();
    final link = await ctl().start(
      const ShareOptions(length: ShareLength.oneHour, showName: false),
    );
    await until(() => state().link?.synced ?? false, 'link sent');
    c.dispose();

    boot();
    await until(() => state().sharing, 'link restored');
    expect(state().link!.token, link.token);
    expect(state().link!.options.showName, isFalse);
    expect(state().link!.synced, isTrue);
    c.dispose();

    now = now.add(const Duration(hours: 1));
    boot();
    await rest();
    expect(state().sharing, isFalse);
  });

  test('changing what people see updates the same link', () async {
    boot();
    final link = await ctl().start(const ShareOptions());
    await until(() => state().link?.synced ?? false, 'link sent');
    await ctl().show(link.options.copyWith(showNumbers: false));
    await until(() => state().link?.synced ?? false, 'change sent');
    expect(server.links.values.single.options.showNumbers, isFalse);
    expect(server.links.values.single.tokenHash, link.tokenHash);
  });

  test('another rider on this phone does not see the link', () async {
    boot();
    await ctl().start(const ShareOptions());
    await until(() => state().link?.synced ?? false, 'link sent');
    c.dispose();
    boot(user: 'u2');
    await rest();
    expect(state().sharing, isFalse);
  });

  test('signed out or in the browser: no sharing from here', () {
    boot(user: null);
    expect(state().canShare, isFalse);
  });

  test('while sharing, a rider who stands still stays in touch', () async {
    boot();
    await recorder().start();
    await ctl().start(const ShareOptions());
    await until(() => state().link?.synced ?? false, 'link sent');
    await rest();
    final sync = c.read(syncControllerProvider.notifier);

    var before = server.uploads;
    await sync.syncNow(live: true);
    expect(server.uploads, before, reason: 'nothing new, spoke just now');

    now = now.add(SyncController.liveTouch);
    before = server.uploads;
    await sync.syncNow();
    expect(server.uploads, before, reason: 'nobody follows: stay quiet');
    await sync.syncNow(live: true);
    expect(server.uploads, before + 1);
    expect(server.rides.values.single['summary'], isNotNull);
  });

  test('retries quickly first, then every 30 s', () {
    expect(
      [for (var i = 1; i < 8; i++) ShareController.retryDelay(i).inSeconds],
      [2, 4, 8, 15, 30, 30, 30],
    );
  });

  test('tokens are random and the server only gets their hash', () {
    final tokens = {for (var i = 0; i < 200; i++) LiveShare.newToken()};
    expect(tokens, hasLength(200));
    expect(tokens.every(RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch), isTrue);
  });
}
