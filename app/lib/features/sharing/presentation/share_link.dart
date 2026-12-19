import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/routing/router.dart';
import '../application/share_controller.dart';
import '../domain/live_share.dart';

/// Share live in one tap: makes the link and opens the phone's share sheet.
/// While a link is already on, opens it instead. Never waits for the network.
Future<void> shareLiveNow(BuildContext context, WidgetRef ref) async {
  final sharing = ref.read(shareControllerProvider);
  if (!sharing.canShare || sharing.sharing) {
    await context.push(Routes.share);
    return;
  }
  final link = await ref
      .read(shareControllerProvider.notifier)
      .start(ref.read(shareOptionsProvider));
  if (context.mounted) await sendLink(context, link);
}

/// Hands the link to the share sheet on phones, or copies it on computers.
Future<void> sendLink(BuildContext context, LiveShare link) async {
  final phone =
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  if (phone) {
    final box = context.findRenderObject() as RenderBox?;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: 'Follow my ride live: ${link.url}',
          subject: 'Follow my ride live',
          sharePositionOrigin: box == null || !box.hasSize
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
      return;
    } catch (_) {
      // No share sheet on this phone: copying still gets the link out.
    }
  }
  if (context.mounted) await copyLink(context, link);
}

Future<void> copyLink(BuildContext context, LiveShare link) async {
  final messenger = ScaffoldMessenger.of(context);
  await Clipboard.setData(ClipboardData(text: link.url));
  messenger.showSnackBar(const SnackBar(content: Text('Link copied')));
}
