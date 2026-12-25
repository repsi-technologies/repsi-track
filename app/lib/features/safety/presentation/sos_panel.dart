import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/hold_button.dart';
import '../application/contacts_providers.dart';
import '../application/sos_controller.dart';

final _log = Logger('sos');

/// Everything that gets help: a message to the rider's contacts and 112.
/// The app opens the SMS app or the dialer; the rider sends or calls (ADR-032).
class SosPanel extends ConsumerStatefulWidget {
  const SosPanel({super.key, this.hold = true});

  /// The big press-and-hold button; without it, plain buttons for a rider
  /// who was just asked if they're OK.
  final bool hold;

  @override
  ConsumerState<SosPanel> createState() => _SosPanelState();
}

class _SosPanelState extends ConsumerState<SosPanel> {
  bool _busy = false;
  String? _status;

  Future<void> _call() async {
    final ok = await _open(Uri(scheme: 'tel', path: '112'));
    if (!ok && mounted) {
      setState(() => _status = 'This device can\'t call. Dial 112 on a phone.');
    }
  }

  Future<bool> _open(Uri uri) async {
    try {
      return await ref.read(openOutsideProvider)(uri);
    } catch (e) {
      _log.warning('can\'t open ${uri.scheme}: $e');
      return false;
    }
  }

  Future<void> _message({bool otherApp = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = 'Finding your place…';
    });
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null || !box.hasSize
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    String status;
    try {
      final sos = ref.read(sosControllerProvider);
      final text = await sos.message();
      status = !otherApp && await sos.openSms(text)
          ? 'Your message is ready. Press send in your SMS app.'
          : await _elsewhere(text, origin);
    } catch (e) {
      _log.warning('SOS message: $e');
      status = 'Couldn\'t write the message. Call 112.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = status;
    });
  }

  Future<String> _elsewhere(String text, Rect? origin) async {
    try {
      final r = await SharePlus.instance.share(
        ShareParams(text: text, sharePositionOrigin: origin),
      );
      if (r.status != ShareResultStatus.unavailable) {
        return 'Nobody is told until you send the message.';
      }
    } catch (e) {
      _log.info('no share sheet: $e');
    }
    await Clipboard.setData(ClipboardData(text: text));
    return 'Message copied. Paste it into any chat.';
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final people = ref.watch(contactsProvider).value ?? const [];
    final names = [for (final p in people) p.name].join(', ');
    final canMessage = people.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.hold) ...[
          HoldToConfirmButton(
            label: 'SOS',
            icon: canMessage ? Icons.sms_rounded : Icons.call_rounded,
            color: AppColors.danger,
            size: 200,
            holdDuration: const Duration(seconds: 2),
            caption: canMessage
                ? 'Hold for 2 seconds to message your contacts'
                : 'Hold for 2 seconds to call 112',
            onConfirmed: canMessage ? _message : _call,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            canMessage
                ? 'Opens your SMS app with your place and, during a ride, a live link for 24 hours. To: $names. Nobody is told until you press send.'
                : 'Opens your phone\'s dialer. Add emergency contacts and SOS writes them a message with your place.',
            style: t.bodySmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (_status != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              _status!,
              style: t.titleSmall,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (canMessage || !widget.hold) ...[
          PrimaryButton(
            label: 'Call 112',
            icon: Icons.call_rounded,
            onPressed: _call,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (!widget.hold && canMessage) ...[
          SecondaryButton(
            label: 'Message my contacts',
            icon: Icons.sms_rounded,
            onPressed: _busy ? null : _message,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        TextButton(
          onPressed: _busy ? null : () => _message(otherApp: true),
          child: const Text('Send my place another way'),
        ),
      ],
    );
  }
}
