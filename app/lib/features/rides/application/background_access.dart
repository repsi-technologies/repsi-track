import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

/// Whether Android may stop the app in the background to save battery. The
/// most common reason why phones end a long recording (docs/04).
abstract interface class BackgroundAccess {
  /// Null where the question doesn't exist (iOS, desktop).
  Future<bool?> unrestricted();

  /// Opens the settings where the rider can allow it.
  Future<void> request();
}

/// Asks Android directly (MainActivity.kt) and sends the rider to the app's
/// own settings page. The one-tap system prompt needs a permission that Google
/// Play allows only for a few kinds of app (ADR-023).
class AndroidBackgroundAccess implements BackgroundAccess {
  const AndroidBackgroundAccess();

  static const channel = MethodChannel('app.repsi.track/battery');

  @override
  Future<bool?> unrestricted() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await channel.invokeMethod<bool>('unrestricted');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> request() => openAppSettings();
}

final backgroundAccessProvider = Provider<BackgroundAccess>(
  (ref) => const AndroidBackgroundAccess(),
);
