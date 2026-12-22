import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/db/app_database.dart';
import 'package:repsi_track/core/di/providers.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/features/rides/application/network_status.dart';
import 'package:repsi_track/features/sharing/application/share_controller.dart';
import 'package:repsi_track/features/sharing/domain/live_share.dart';
import 'package:repsi_track/features/sharing/presentation/live_sharing_screen.dart';
import 'package:repsi_track/features/tracking/application/tracking_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Api implements ShareApi {
  final saved = <LiveShare>[];
  @override
  Future<void> save(LiveShare share, {required int minutes}) async =>
      saved.add(share);
  @override
  Future<void> stop(String id) async {}
}

void main() {
  const share = MethodChannel('dev.fluttercommunity.plus/share');

  Future<(ProviderContainer, List<String>, _Api)> open(
    WidgetTester tester, {
    bool canRecord = true,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(412, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sent = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(share, (
      call,
    ) async {
      sent.add((call.arguments as Map)['text'] as String);
      return 'ok';
    });
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final api = _Api();
    final c = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        supabaseClientProvider.overrideWithValue(null),
        previewDataProvider.overrideWithValue(false),
        recordingSupportedProvider.overrideWithValue(canRecord),
        shareApiProvider.overrideWithValue(api),
        currentUserIdProvider.overrideWithValue('u1'),
        networkStatusProvider.overrideWith((ref) => const Stream.empty()),
      ],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const LiveSharingScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    return (c, sent, api);
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  testWidgets('one tap makes the link and opens the share sheet', (t) async {
    final (c, sent, api) = await open(t);
    expect(find.textContaining('ready yet'), findsNothing);
    await t.tap(find.text('SHARE LIVE').last);
    await settle(t);

    final link = c.read(shareControllerProvider).link!;
    expect(sent, ['Follow my ride live: ${link.url}']);
    expect(api.saved.single.id, link.id);
    expect(find.text('SHARING LIVE'), findsOneWidget);
    expect(find.textContaining('goes live when you start'), findsOneWidget);

    await t.tap(find.text('Speed, distance and time'));
    await settle(t);
    expect(api.saved.last.options.showNumbers, isFalse);
    expect(api.saved.last.token, link.token);

    await t.tap(find.text('Stop sharing'));
    await settle(t);
    expect(c.read(shareControllerProvider).sharing, isFalse);
    expect(find.text('Sharing has stopped'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('no sharing without an account: says so', (t) async {
    await open(t, canRecord: false);
    expect(find.textContaining('Sign in to share'), findsOneWidget);
    expect(find.text('Send link'), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
