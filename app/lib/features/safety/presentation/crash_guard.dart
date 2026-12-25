import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../application/ride_watch.dart';
import 'sos_panel.dart';

/// Covers any screen with "Are you OK?" after a likely crash (ADR-032).
class CrashGuard extends ConsumerWidget {
  const CrashGuard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crash = ref.watch(rideWatchProvider.select((w) => w.crash));
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(
          excluding: crash,
          child: ExcludeFocus(excluding: crash, child: child),
        ),
        if (crash) const _AreYouOk(),
      ],
    );
  }
}

class _AreYouOk extends ConsumerStatefulWidget {
  const _AreYouOk();

  @override
  ConsumerState<_AreYouOk> createState() => _AreYouOkState();
}

class _AreYouOkState extends ConsumerState<_AreYouOk> {
  late final Timer _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final watch = ref.watch(rideWatchProvider);
    final now = ref.watch(clockProvider)();
    if (!watch.crash) return const SizedBox.shrink();
    final left = watch.answerBy!.difference(now).inSeconds;
    final late = watch.unanswered(now);
    return Material(
      color: AppColors.ink,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    late ? 'HELP NEEDED' : 'ARE YOU OK?',
                    style: t.displayLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    late
                        ? 'This cyclist may have had a crash and isn\'t answering. If you are nearby, call 112.'
                        : 'That looked like a crash. In $left seconds this phone asks people nearby for help, out loud. It can\'t call or message anyone by itself.',
                    style: t.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  PrimaryButton(
                    label: 'I\'M OK',
                    height: AppSpacing.rideControl,
                    onPressed: ref.read(rideWatchProvider.notifier).imOk,
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                  const SosPanel(hold: false),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
