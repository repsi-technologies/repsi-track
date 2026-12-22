import 'package:flutter/foundation.dart';

/// How to allow location again for this site; no website can open that
/// setting itself.
String browserLocationHelp({TargetPlatform? platform}) =>
    (platform ?? defaultTargetPlatform) == TargetPlatform.iOS
    ? 'To allow location on the iPhone, open Settings, Privacy & Security, Location Services, Safari Websites. Choose While Using and turn on Precise Location. Then reload this page.'
    : 'To allow location for this site, click the icon left of the address bar, open Site settings, and set Location to Allow, then refresh.';
