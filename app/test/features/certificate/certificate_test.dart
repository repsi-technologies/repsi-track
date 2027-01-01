import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/core/theme/app_theme.dart';
import 'package:repsi_track/features/certificate/application/certificate_providers.dart';
import 'package:repsi_track/features/certificate/data/supabase_certificate_api.dart';
import 'package:repsi_track/features/certificate/domain/ride_certificate.dart';
import 'package:repsi_track/features/certificate/presentation/certificate_screen.dart';
import 'package:repsi_track/features/certificate/presentation/qr_view.dart';

final json = <String, dynamic>{
  'id': 'c1',
  'code': '7K3M9QWX2BTA',
  'issued_at': '2026-12-20T10:00:00+00:00',
  'rider_name': 'Asha Rao',
  'title': 'Bengaluru to Hampi',
  'show_route': false,
  'facts': {
    'started_at': '2026-12-19T00:30:00+00:00',
    'ended_at': '2026-12-19T17:45:00+00:00',
    'distance_m': 342100,
    'moving_s': 51000,
    'points': 24811,
    'on_time_pct': 93,
  },
};

class FakeController extends CertificateController {
  FakeController(super.rideId, this.log, {this.problem, this.has = false});
  final List<String> log;
  final String? problem;
  final bool has;

  @override
  Future<RideCertificate?> build() async =>
      has ? RideCertificate.fromJson(json) : null;

  @override
  Future<void> issue({required bool showRoute}) async {
    log.add('issue route=$showRoute');
    if (problem != null) throw CertificateException(problem!);
    state = AsyncData(RideCertificate.fromJson(json));
  }

  @override
  Future<void> withdraw() async {
    log.add('withdraw');
    state = const AsyncData(null);
  }
}

void main() {
  Future<void> open(WidgetTester t, FakeController ctl) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ProviderScope(
        overrides: [certificateProvider('r1').overrideWith(() => ctl)],
        child: MaterialApp(
          theme: AppTheme.dark(),
          home: const CertificateScreen(rideId: 'r1'),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  test('reads the server\'s answer', () {
    final c = RideCertificate.fromJson(json);
    expect(c.prettyCode, '7K3M-9QWX-2BTA');
    expect(c.url, 'https://track.repsi.app/c/#7K3M9QWX2BTA');
    expect(c.elapsed, const Duration(hours: 17, minutes: 15));
  });

  test('refusals in words; an older server too', () {
    String say(String m, [String? code]) =>
        SupabaseCertificateApi.describe(m, code);
    expect(say('ride_not_uploaded'), contains('hasn\'t uploaded'));
    expect(say('ride_imported'), contains('from a file'));
    expect(say('ride_too_short'), contains('1 km'));
    expect(say('Could not find', 'PGRST202'), contains('aren\'t switched on'));
  });

  testWidgets('make, show, withdraw', (t) async {
    final log = <String>[];
    await open(t, FakeController('r1', log));
    expect(find.textContaining('can\'t prove who was on the bike'), findsOne);
    await t.tap(find.text('Show the route'));
    await t.pump();
    await t.scrollUntilVisible(find.text('Make certificate'), 100);
    await t.tap(find.text('Make certificate'));
    await t.pumpAndSettle();
    expect(find.textContaining('342'), findsOne);
    expect(find.byType(QrView), findsOne);
    expect(find.text('7K3M-9QWX-2BTA'), findsOne);

    await t.scrollUntilVisible(find.text('Withdraw'), 100);
    await t.drag(find.byType(ListView), const Offset(0, -300));
    await t.pumpAndSettle();
    await t.tap(find.text('Withdraw'));
    await t.pumpAndSettle();
    await t.tap(find.text('Withdraw').last);
    await t.pumpAndSettle();
    expect(log, ['issue route=true', 'withdraw']);
    expect(find.byType(QrView), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('says why it couldn\'t be made', (t) async {
    await open(
      t,
      FakeController('r1', [], problem: 'Not uploaded completely yet.'),
    );
    await t.scrollUntilVisible(find.text('Make certificate'), 100);
    await t.tap(find.text('Make certificate'));
    await t.pump();
    expect(find.text('Not uploaded completely yet.'), findsOne);
    expect(find.byType(QrView), findsNothing);
  });
}
