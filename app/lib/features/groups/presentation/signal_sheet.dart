import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons.dart';
import '../application/group_signals.dart';
import '../domain/group_models.dart';
import '../domain/group_signal.dart';

/// One tap to tell the group something. [groups] are the rider's active ones.
Future<void> showSignals(
  BuildContext context,
  WidgetRef ref,
  List<RideGroup> groups,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final signals = ref.read(groupSignalsProvider.notifier);
  final choice = await showModalBottomSheet<(RideGroup, SignalKind)>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _SignalSheet(groups: groups),
  );
  if (choice == null) return;
  unawaited(HapticFeedback.mediumImpact());
  final (group, kind) = choice;
  final problem = await signals.send(group.id, kind);
  messenger.showSnackBar(
    SnackBar(
      content: Text(problem ?? '"${kind.label}" sent to ${group.name}.'),
    ),
  );
}

class _SignalSheet extends StatefulWidget {
  const _SignalSheet({required this.groups});
  final List<RideGroup> groups;

  @override
  State<_SignalSheet> createState() => _SignalSheetState();
}

class _SignalSheetState extends State<_SignalSheet> {
  late RideGroup _group = widget.groups.first;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          0,
          AppSpacing.page,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Tell ${_group.name}', style: t.headlineMedium),
            const SizedBox(height: AppSpacing.lg),
            if (widget.groups.length > 1) ...[
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final g in widget.groups)
                    ChoiceChip(
                      label: Text(g.name),
                      selected: g.id == _group.id,
                      onSelected: (_) => setState(() => _group = g),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
            ],
            for (final k in SignalKind.values) ...[
              SecondaryButton(
                label: k.label,
                height: AppSpacing.rideControl,
                onPressed: () => Navigator.pop(context, (_group, k)),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Text(
              'Members who are recording a ride hear it, usually within seconds. Someone without internet hears it when they are back within 10 minutes.',
              style: t.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
