import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/prefs/ride_prefs.dart';
import 'package:repsi_track/features/groups/application/group_signals.dart';
import 'package:repsi_track/features/groups/domain/group_signal.dart';
import 'package:repsi_track/features/safety/application/ride_warner.dart';
import 'package:repsi_track/features/safety/application/ride_watch.dart';
import 'package:repsi_track/features/sync/application/sync_controller.dart';
import 'package:repsi_track/features/voice/application/voice_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../safety/ride_watch_test.dart'
    show FakeAlerts, FakeSpeaker, FixedPrefs;
import '../tracking/live_ride_screen_test.dart' show LiveHarness, settle;

Map<String, dynamic> raw(String id, String signal, {int ago = 3}) => {
  'id': id,
  'signal': signal,
  'name': 'Asha Rao',
  'ago_s': ago,
};

void main() {
  test('in words, with the age when it is old news', () {
    final now = DateTime.utc(2026, 12, 18, 6);
    GroupSignal s(String kind, int ago) =>
        GroupSignal.parse(raw('1', kind, ago: ago), now)!;
    expect(s('puncture', 3).aloud(now), 'Asha has a puncture.');
    expect(s('wait', 300).aloud(now), '5 minutes ago: Asha asks you to wait.');
    expect(s('break', 3).text, 'Asha Rao is taking a break.');
    expect(GroupSignal.parse(raw('1', 'elephant'), now), isNull);
    expect(GroupSignal.parse({'signal': 'wait'}, now), isNull);
  });

  testWidgets('heard once however often it comes, then put away', (t) async {
    SharedPreferences.setMockInitialValues({});
    final alerts = FakeAlerts(), speaker = FakeSpeaker();
    final h = LiveHarness(
      t,
      overrides: [
        ridePrefsProvider.overrideWith(() => FixedPrefs(const RidePrefs())),
        rideAlertsProvider.overrideWithValue(alerts),
        speakerProvider.overrideWithValue(speaker),
        appOnScreenProvider.overrideWithValue(() => false),
      ],
    );
    h.c.listen(groupSignalsProvider, (_, _) {});
    await h.pump();
    final incoming = h.c.read(incomingSignalsProvider);
    incoming.add([raw('0', 'wait')]);
    await settle(t);
    expect(speaker.said, isEmpty, reason: 'no ride');

    await h.recorder.start();
    await h.ride(5);
    for (var i = 0; i < 3; i++) {
      incoming.add([raw('1', 'puncture')]);
      await settle(t);
    }
    expect(speaker.said, ['Asha has a puncture.']);
    expect(alerts.log, ['show signal: Asha Rao has a puncture.']);
    expect(find.text('Asha Rao has a puncture.'), findsOne);
    await t.tap(find.text('OK'));
    await settle(t);
    expect(find.text('Asha Rao has a puncture.'), findsNothing);

    incoming.add([raw('1', 'puncture'), raw('2', 'go')]);
    await settle(t);
    expect(speaker.said.last, 'Asha says all good, ride on.');
    await t.pump(GroupSignals.showFor);
    await t.pump();
    expect(find.textContaining('all good'), findsNothing);
    expect(t.takeException(), isNull);
    await h.dispose();
  });

  testWidgets('sending: says whether it went', (t) async {
    final sent = <(String, SignalKind)>[];
    var reachable = true;
    final h = LiveHarness(
      t,
      overrides: [
        sendSignalProvider.overrideWithValue((g, k, id) async {
          if (!reachable) throw Exception('offline');
          sent.add((g, k));
        }),
      ],
    );
    final ctl = h.c.read(groupSignalsProvider.notifier);
    expect(await ctl.send('g1', .wait), isNull);
    reachable = false;
    expect(await ctl.send('g1', .wait), contains('didn\'t hear it'));
    expect(sent, [('g1', SignalKind.wait)]);
    await h.dispose();
  });
}
