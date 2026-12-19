import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens [address] outside the app and says so when nothing can.
Future<void> openLink(BuildContext context, String address) async {
  final messenger = ScaffoldMessenger.of(context);
  var opened = false;
  try {
    opened = await launchUrl(
      Uri.parse(address),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    // No app for it on this phone.
  }
  if (!opened) {
    final shown = address.replaceFirst(RegExp('^(https://|mailto:)'), '');
    messenger.showSnackBar(SnackBar(content: Text("Couldn't open $shown")));
  }
}
