import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:repsi_track/features/auth/data/auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('describeAuthError', () {
    test('per-email resend interval shows the seconds left', () {
      const e = AuthException(
        'For security purposes, you can only request this after 52 seconds.',
        statusCode: '429',
        code: 'over_email_send_rate_limit',
      );
      expect(
        describeAuthError(e),
        'Please wait 52 seconds before requesting another code.',
      );
    });

    test('project-wide email quota', () {
      const e = AuthException(
        'email rate limit exceeded',
        statusCode: '429',
        code: 'over_email_send_rate_limit',
      );
      expect(describeAuthError(e), contains('Too many codes'));
    });

    test('generic 429', () {
      const e = AuthException('Too many requests', statusCode: '429');
      expect(describeAuthError(e), contains('Too many attempts'));
    });

    test('expired code', () {
      const e = AuthException('Token has expired or is invalid');
      expect(describeAuthError(e), contains('wrong or has expired'));
    });

    test('email delivery failure is friendly, never raw JSON', () {
      const e = AuthException(
        '{"code":"unexpected_failure","message":"Error sending confirmation email"}',
        statusCode: '500',
      );
      final msg = describeAuthError(e);
      expect(msg, contains("couldn't send the email"));
      expect(msg, isNot(contains('{')));
    });

    test('unknown raw JSON is hidden', () {
      const e = AuthException('{"code":"x","message":"boom"}');
      expect(describeAuthError(e), isNot(contains('{')));
    });

    test('network error', () {
      expect(describeAuthError(Exception('socket')), contains('connection'));
    });
  });

  test(
    'offline token refresh errors are dropped, others still surface',
    () async {
      final src = StreamController<String>();
      final events = <String>[];
      final errors = <Object>[];
      final done = Completer<void>();
      quietRefreshErrors(src.stream)
          .listen(events.add, onError: errors.add, onDone: done.complete);
      src
        ..add('a')
        ..addError(AuthRetryableFetchException(message: 'Failed to fetch'))
        ..addError(const AuthException('invalid refresh token'))
        ..add('b');
      await src.close();
      await done.future;
      expect(events, ['a', 'b']);
      expect(errors.single, isA<AuthException>());
    },
  );
}
