import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../application/road_notes_providers.dart';
import '../domain/road_note.dart';
import 'road_note_icon.dart';

/// Marks something on the road where the rider is now: one tap to open, one
/// to say what it is.
Future<void> addRoadNote(BuildContext context, WidgetRef ref) async {
  final messenger = ScaffoldMessenger.of(context);
  final notes = ref.read(roadNotesControllerProvider);
  final NoteHere at;
  switch (notes.here()) {
    case NoNoteHere(:final why):
      messenger.showSnackBar(SnackBar(content: Text(why)));
      return;
    case final NoteHere here:
      at = here;
  }
  final kind = await showModalBottomSheet<RoadNoteKind>(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _KindSheet(),
  );
  if (kind == null) return;
  unawaited(HapticFeedback.mediumImpact());
  final note = await notes.add(kind, at.at);
  messenger.showSnackBar(
    SnackBar(
      content: Text('${kind.label} marked here.'),
      action: SnackBarAction(label: 'Undo', onPressed: () => notes.undo(note)),
    ),
  );
}

class _KindSheet extends StatelessWidget {
  const _KindSheet();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget button(RoadNoteKind k) => Expanded(
      child: SizedBox(
        height: 104,
        child: OutlinedButton(
          onPressed: () => Navigator.pop(context, k),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(roadNoteIcon(k), size: 32),
              const SizedBox(height: AppSpacing.sm),
              FittedBox(child: Text(k.label)),
            ],
          ),
        ),
      ),
    );
    const k = RoadNoteKind.values;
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
            Text('What is here?', style: t.headlineMedium),
            const SizedBox(height: AppSpacing.lg),
            for (var i = 0; i < k.length; i += 2) ...[
              Row(
                children: [
                  button(k[i]),
                  const SizedBox(width: AppSpacing.md),
                  button(k[i + 1]),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            Text(
              'Riders who come this way are told once your ride has ended, never with your name.',
              style: t.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
