import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:repsi_track/features/auth/data/google_account_sheet.dart';

void main() {
  SheetResult of(GoogleSignInExceptionCode code, [String? text]) =>
      GoogleAccountSheet.resultFor(
        GoogleSignInException(code: code, description: text),
      );

  test('closing the sheet does not open a browser', () {
    expect(
      of(GoogleSignInExceptionCode.canceled, 'activity is cancelled'),
      isA<SheetDismissed>(),
    );
  });

  test('a build Google refuses falls back to the browser', () {
    expect(
      of(GoogleSignInExceptionCode.canceled, '[16] Account reauth failed.'),
      isA<SheetUnavailable>(),
    );
    expect(
      of(GoogleSignInExceptionCode.unknownError, 'No credential available'),
      isA<SheetUnavailable>(),
    );
    expect(
      of(GoogleSignInExceptionCode.providerConfigurationError),
      isA<SheetUnavailable>(),
    );
  });
}
